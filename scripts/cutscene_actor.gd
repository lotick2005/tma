class_name CutsceneActor
extends Node3D
## Персонаж катсцены (вестник во вступлении): модель Meshy на скелете Mixamo (CharacterModel) с мокап-анимациями.
## Двигает его проигрыватель катсцен (Cutscenes, шаги «actor»): идти по точкам, повернуться, анимация.
## Сам актёр выбирает походку по скорости (walk / run, speed_scale — чтобы ноги не скользили) и звучит шагами.
##
## Разовая анимация (yell, point…) играет один раз и стоит в последнем кадре, пока не сменить anim.
## Анимации (поле anim): любое имя из Anims.LIST (animations/README.md) или старые имена шагов катсцен:
## "idle" — стоит, дышит; "panic" — ужас, озирается (terrified); "sway" — покачивается (молится, поёт —
## pray_stand); "kneel" — опускается на колени (kneel_down). Пока идёт (позиция меняется), походка — сама.

## Старые имена анимаций катсцен → мокап.
const ALIASES := {"panic": "terrified", "sway": "pray_stand", "kneel": "kneel_down"}

## Кто: 0, 2 — горожанин, 1, 3 — горожанка (как варианты толпы). Пусто model — по варианту.
@export var variant := 0
@export var cast_shadows := false
@export var model := ""
@export var anim := "idle"
## Добавка к реестру: у героя шаги тише на 3 дБ (ходьба) и 4,5 дБ (бег) — людям катсцен возвращаем прежнюю громкость.
const CROWD_STEP_WALK_DB := 3.0
const CROWD_STEP_RUN_DB := 4.5
## Звук шагов: идёт — step_stone, бежит (быстрее run_from м/с) — step_stone_run. false — без шагов.
@export var steps := true
@export var run_from := 2.6
## Ходьба: эта анимация, пока скорость ниже run_from; бег — run (или run_fast быстрее 5 м/с).
@export var walk_anim := "walk"
## Святой: тело ведёт слой SaintBody (ступни, вес, ткань), как у святых уровня. Толпе и вестнику — нет.
@export var saint_body := false

var character: CharacterModel
var body: SaintBody

var _last_pos := Vector3.ZERO
var _speed := 0.0
var _walked := 0.0
var _head := -1


## Модель по варианту толпы: 0–3 — чётные горожанин, нечётные горожанка; 4 — торговец, 5 — старик, 6 — пожилая
## женщина (полировка демо 9: models/merchant, old_man, matron); 7 — римский солдат вспомогательной когорты со щитом и
## копьём в руках (полировка демо 11: models/soldier, Crowd.GEAR).
const VARIANT_MODELS := {4: "merchant", 5: "old_man", 6: "matron", 7: "soldier"}


static func model_for_variant(v: int) -> String:
	if VARIANT_MODELS.has(v):
		return VARIANT_MODELS[v]
	return "townswoman" if posmod(v, 2) == 1 else "townsman"


func _ready() -> void:
	character = CharacterModel.new()
	character.name = "Model"
	character.cast_shadows = cast_shadows
	character.model = model if model != "" else model_for_variant(variant)
	add_child(character)
	character.build()
	_head = character.skeleton.find_bone("Head")
	if saint_body:
		body = SaintBody.attach(self, character)
	_last_pos = global_position
	_update_anim()


## Точка головы в мире (камера смотрит сюда, голос звучит отсюда).
func head_point() -> Vector3:
	if character and _head >= 0:
		var sk := character.skeleton
		return sk.global_transform * sk.get_bone_global_pose(_head).origin + Vector3.UP * 0.08
	return global_position + Vector3.UP * 1.58


## Повернуться лицом (−Z) к точке по горизонтали — мгновенно.
func face(point: Vector3) -> void:
	var d := point - global_position
	if Vector2(d.x, d.z).length_squared() > 1e-6:
		rotation.y = atan2(-d.x, -d.z)


func _process(delta: float) -> void:
	var moved := global_position - _last_pos
	moved.y = 0.0
	_last_pos = global_position
	var inst := moved.length() / maxf(delta, 1e-4)
	_speed = lerpf(_speed, inst, 1.0 - exp(-10.0 * delta))
	if _speed > 0.2 and steps:
		var running := _speed > run_from
		var step_len := 1.2 if running else 0.75
		var was := floori(_walked / step_len)
		_walked += moved.length()
		if floori(_walked / step_len) != was:
			# Реестр понижен под свои шаги героя (доделка 6, пункт 7); у людей катсцен громкость прежняя
			AudioManager.play_3d("step_stone_run" if running else "step_stone", global_position,
				{"db": CROWD_STEP_RUN_DB if running else CROWD_STEP_WALK_DB})
	_update_anim()


func _update_anim() -> void:
	if character == null:
		return
	if body:
		if _speed > 0.2:
			body.walk(body.stroll, _speed)
		else:
			body.stand(ALIASES.get(anim, anim))
		return
	if _speed > 0.2:
		var a := walk_anim
		if _speed > run_from:
			a = "run_fast" if _speed > 5.0 else "run"
		character.play(a, 0.2, clampf(Anims.scale_for(a, _speed), 0.4, 2.5))
	else:
		var a: String = ALIASES.get(anim, anim)
		# Разовая (кричит, показывает рукой) доиграла — стоит в последнем кадре, а не начинает заново
		if a == character.current and not Anims.is_loop(a) and character.is_finished():
			return
		character.play(a, 0.3, 1.0)
