extends Node
## Глобальное состояние игры (autoload GameState).
## Пока только данные, без логики: её добавят следующие этапы.

## Текущий уровень (путь к сцене или id уровня).
var current_level: String = ""
## Текущий чекпойнт внутри уровня (id точки возрождения).
var current_checkpoint: String = ""
## id прочитанных записок, в порядке прочтения.
var read_notes: Array[String] = []
## Надписи в мире, уже прочитанные (оригинал показывается только в первый раз): id -> true.
var read_signs: Dictionary = {}
## Сюжетные флаги: имя флага -> значение.
var story_flags: Dictionary = {}
## Есть ли у героя ключ от калитки южных ворот (уровень 2, Антония).
var has_key: bool = false
## Светильник в руке (true) или убран (false). Клавиша F, см. scripts/hero_arms.gd.
var lamp_out: bool = false
## Герой уже подобрал светильник (scripts/lamp_pickup.gd). Пока нет — F ничего не делает, в руке пусто.
var has_lamp: bool = false
## Вступление (уровень 1: день на площади, вестник, тьма) пройдено — уровень сразу начинается во тьме.
var intro_done: bool = false
## Где герой очнётся, если его поймают (чекпойнт, этап 5): точка ног и взгляд. Пишет триггер-зона чекпойнта.
var checkpoint_position: Vector3 = Vector3.ZERO
var checkpoint_yaw: float = 0.0
var has_checkpoint: bool = false
## Сколько раз герой «очнулся» (поймали, сжёг ангел) — смерть в игре не смерть (CLAUDE.md §1).
var wakes: int = 0
## Режим бога (полировка демо 11, отладка — клавиша 7 и кнопка в панели 0): полёт сквозь стены, святые героя
## не слышат и не видят, смерти нет. Переключает Player.set_god().
var god_mode: bool = false
## Цепочка ключей заставы (уровень 1, CLAUDE.md §3): сколько ключей найдено (0–4), какие взяты (номер — порядок в
## data/level_1_western_street.gd KEY_CHAIN.keys и четвёртый из колодца), сколько замков снято, где лестница ("yard" — во дворе торговца,
## "placed" — поставлена у обвала), открыта ли решётка (scripts/key_chain.gd).
## keys — сколько найдено всего (снятые замки + ключи в кармане), keys_order — номера ключей в порядке находки:
## первые locks_open из них ушли в замки, остальные — в кармане. Ключи в кармане при смерти теряются (возвращаются
## на места), снятые замки, лестница и решётка — остаются.
var keys: int = 0
var keys_taken: Array[bool] = [false, false, false, false]
var keys_order: Array[int] = []
var locks_open: int = 0
var ladder_state: String = "yard"
var gate_open: bool = false
## Игрок уже кликнул по странице (браузер разрешил звук): после «В главное меню» экран «Кликни» не нужен.
var clicked_once: bool = false
## Подсказки управления, которые уже показаны (Hints, этап 5б): id -> true. Каждая — один раз.
var hints_shown: Dictionary = {}


## «В главное меню» (конец демо, пауза): всё как при первом запуске игры. Настройки игрока (Settings) не трогаются.
func reset_run() -> void:
	current_checkpoint = ""
	read_notes.clear()
	read_signs.clear()
	story_flags.clear()
	has_key = false
	lamp_out = false
	has_lamp = false
	intro_done = false
	checkpoint_position = Vector3.ZERO
	checkpoint_yaw = 0.0
	has_checkpoint = false
	wakes = 0
	hints_shown.clear()
	keys = 0
	keys_taken = [false, false, false, false]
	keys_order.clear()
	locks_open = 0
	ladder_state = "yard"
	gate_open = false


## «В главное меню» (пауза, конец демо): забег заново, сцена уровня перезагружается и открывается главное меню (уже без
## «Кликни, чтобы начать»). Идущая катсцена прерывается сразу, звук — с начала.
func to_main_menu() -> void:
	Cutscenes.abort()
	reset_run()
	AudioManager.stop_one_shots()
	for layer_id in ["cellar", "menu"]:
		AudioManager.clear_layer(layer_id, 0.2)
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Master"), false)
	get_tree().paused = false
	if current_level != "level_1":
		get_tree().change_scene_to_file(LEVEL_1)
	else:
		get_tree().reload_current_scene()


# ─── Тестовый уровень «Коридор ангела» (отладочная панель, страница «Ангел») ──

const LEVEL_1 := "res://scenes/levels/level_1_western_street.tscn"
const TEST_ANGEL := "res://scenes/levels/test_angel.tscn"
## Что было до входа: пройдено ли вступление, взят ли светильник.
var _before_test := {}


func enter_test_level() -> void:
	if Awaken.busy:
		return
	_before_test = {"intro_done": intro_done, "has_lamp": has_lamp, "lamp_out": lamp_out}
	_travel(TEST_ANGEL)


## Назад: уровень 1 с начала (вступление, если уже пройдено, не повторяется), светильник — как был.
func leave_test_level() -> void:
	if Awaken.busy:
		return
	_travel(LEVEL_1)
	for key: String in _before_test:
		set(key, _before_test[key])


func _travel(path: String) -> void:
	Cutscenes.abort()
	reset_run()
	god_mode = false
	Awaken.respawn_handler = Callable()
	ThreatDirector.manual_threat = 0.0
	AudioManager.stop_one_shots()
	for layer_id in ["cellar", "menu", "panic", "stampede"]:
		AudioManager.clear_layer(layer_id, 0.2)
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Master"), false)
	get_tree().paused = false
	# Клик по кнопке — жест игрока: браузер разрешает захватить курсор сразу
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	get_tree().change_scene_to_file(path)


# ─── Уровень 2 (этап 8) ───────────────────────────────────────────────────────

const LEVEL_2 := "res://scenes/levels/level_2_camp.tscn"


## Из прорыва: чернота уже на экране. Загрузка в браузере рвёт звук, поэтому — в полной тишине; звук включает уровень 2.
func to_camp() -> void:
	var black := TravelBlack.cover(get_tree())
	AudioManager.stop_one_shots()
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Master"), true)
	if not ResourceLoader.exists(LEVEL_2):
		black.show_title()
		return
	await get_tree().create_timer(0.4, true).timeout
	_enter_camp()


## Панель (0), кнопка «Лагерь»: сразу на уровень 2, с начала.
func debug_to_camp() -> void:
	if not Awaken.busy:
		_travel(LEVEL_2)


func _enter_camp() -> void:
	Awaken.respawn_handler = Callable()
	has_checkpoint = false
	current_checkpoint = ""
	for layer_id in ["cellar", "menu", "bg", "wind"]:
		AudioManager.clear_layer(layer_id, 0.0)
	get_tree().paused = false
	get_tree().change_scene_to_file(LEVEL_2)
