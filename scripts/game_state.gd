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
## Цепочка ключей заставы (уровень 1, CLAUDE.md §3): сколько ключей найдено (0–3), какие взяты (номер — порядок в
## data/level_1_western_street.gd KEY_CHAIN.keys), сколько замков снято, где лестница ("yard" — во дворе торговца,
## "placed" — поставлена у обвала), открыт ли засов шорткута и решётка. После смерти не теряется (scripts/key_chain.gd).
var keys: int = 0
var keys_taken: Array[bool] = [false, false, false]
var locks_open: int = 0
var ladder_state: String = "yard"
var bolt_open: bool = false
var gate_open: bool = false
## Подсказки управления, которые уже показаны (Hints, этап 5б): id -> true. Каждая — один раз.
var hints_shown: Dictionary = {}


## «Начать заново» (конец демо): всё как при первом запуске игры. Настройки игрока (Settings) не трогаются.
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
	keys_taken = [false, false, false]
	locks_open = 0
	ladder_state = "yard"
	bolt_open = false
	gate_open = false
