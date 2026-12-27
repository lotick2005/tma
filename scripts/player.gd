class_name Player
extends CharacterBody3D
## Герой: вид от первого лица, ходьба, бег с выносливостью, присед.
## Узел Player повёрнут туда, куда смотрит мышь (по нему считается движение WASD); тело — отдельно
## (hero_body.gd: стоит, пока взгляд не ушёл далеко, на ходу доворачивается). Камера — в голове тела:
## её ставит hero_body.gd (place_camera), отдельного покачивания нет — качает анимация шагов.
## Руки и светильник — hero_arms.gd (F — достать / убрать).
## Отладка (tma/debug/keys): клавиша 6 — камера со стороны, облёт мышью, колесо — ближе / дальше.
## Курсором управляет экран «Кликни, чтобы начать» (scripts/click_to_start.gd),
## здесь только обзор, пока курсор захвачен.

enum MoveMode { STAND, CROUCH, WALK, RUN }

## Слой отрисовки тела героя: от своего светильника тело тень не отбрасывает (от других — да).
const BODY_LAYER := 2
## Слой рук и модели светильника: свой огонь их напрямую не освещает (вплотную пересвечивал бы),
## они подсвечены через self_illum.
const VIEW_LAYER := 3
## Слой целого меша тела (с головой и волосами) — только для теней. Камера героя этот слой не рисует:
## голова и волосы не могут попасть в кадр, как бы ни повернулось тело (hero_body.gd, «Shadow»).
const HEAD_LAYER := 5

## Сменился режим движения: стоит / присел / идёт / бежит. Нужен для шума (этап 5).
signal move_mode_changed(mode: MoveMode)
## Нога встала на землю (по ступне анимации, hero_body.gd) — для звука шагов (HeroAudio).
signal footstep(mode: MoveMode)
## Выглядывание (Q / E): наклонился или выпрямился — переступил на месте (шум и звук тише шага: HeroHands, HeroAudio).
signal lean_shift

@export_group("Скорость")
@export var walk_speed := 2.2
@export var run_speed := 4.6
@export var crouch_speed := 1.0
## Разгон и торможение, м/с².
@export var acceleration := 14.0

@export_group("Выносливость")
## Запас бега, секунд.
@export var stamina_max := 5.0
## Восстановление, секунд запаса за секунду без бега.
@export var stamina_regen := 0.8
## Если выдохся до нуля, бег вернётся, только когда запас дорастёт до этого значения.
@export var stamina_recover := 1.5

@export_group("Рост и присед")
## Высота коллизии стоя и в приседе, м. Глаза — из анимации (кость головы): стоя ≈1,64, в приседе ≈1,3.
## В приседе проходит под потолком от 1,4 м — это и есть самый низкий проход (канал, уровень 6, CLAUDE.md §3).
@export var stand_height := 1.8
@export var crouch_height := 1.4
## true — C переключает присед, false — надо держать.
@export var crouch_toggle := true
## Радиус коллизии: покрывает тело вместе с коленями в приседе.
@export var collision_radius := 0.35
## Через препятствие не выше этого герой перешагивает сам (пороги, камни, ступени), м.
@export var step_height := 0.35

@export_group("Выглядывание")
## Q — влево, E — вправо (держать): камера уходит вбок на lean_offset м с наклоном lean_roll градусов за lean_time с.
## Сквозь стены не проходит (сфера lean_wall_radius от глаз вбок). На ходу и на бегу не наклоняется.
@export var lean_offset := 0.35
@export var lean_roll := 12.0
@export var lean_time := 0.15
@export var lean_wall_radius := 0.15

@export_group("Режим бога (отладка)")
## Полёт сквозь стены (клавиша 7): скорость — ходьба × god_speed, с Shift — × god_fast; вверх — Пробел, вниз — C.
@export var god_speed := 4.0
@export var god_fast := 10.0

@export_group("Обзор")
## Радиан на пиксель экрана.
@export var mouse_sensitivity := 0.0022
@export_range(10.0, 89.0) var pitch_limit_deg := 85.0

var move_mode: MoveMode = MoveMode.STAND
var stamina := 0.0
## Управление отобрано (катсцена): нет обзора мышью, движения, приседа и светильника по клавишам.
## Взгляд, присед и светильник катсцена меняет сама — через set_look(), crouch(), set_lamp().
var locked := false

var cover: Node3D
var nook := ""
var nook_eye := 0.0

func concealed_from(observer: Vector3) -> bool:
	if nook != "":
		return true
	if not cover or not _crouched or GameState.lamp_out or carrying:
		return false
	var p := cover.to_local(observer)
	return absf(p.x) > 0.66 or absf(p.z) > 0.52


## «Закрыть глаза» (зажать Пробел, действие kneel; этап 6): ладонь на лице, голова опущена — виден только пол у ног,
## скорость как в приседе. Включает уровень с ангелом (AngelVeil.setup); на уровне 1 Пробел ничего не делает.
var can_cover_eyes := false
## Ладонь на лице 0…1 (плавно) и куда опущен взгляд, град.
var eye_cover := 0.0
@export var cover_time := 0.22
@export var cover_pitch := -56.0
var _cover_want := false
var _cover_from_pitch := 0.0

var _crouched := false
## Когда последний раз встал из приседа, с (Time): шум шагов после этого нарастает (HeroHands, STAND_RISE_*).
var stood_up_at := -100.0
var _exhausted := false
var _debug_keys := false
var _orbit: Camera3D
var _orbit_angles := Vector2(PI, -0.25)
var _orbit_dist := 2.2
## Камера со стороны смотрит на эту точку (в осях героя, от середины тела) — для крупных планов.
var orbit_focus := Vector3.ZERO
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
## Наклон: −1 — влево, 1 — вправо (плавный), и куда наклоняется сейчас (по клавишам).
var lean := 0.0
## Цепочка ключей (scripts/key_chain.gd): несёт лестницу на плече — только шаг, скорость × carry_speed, без бега
## и приседа.
var carrying := false
var carry_speed := 0.6
## Только шагом (полировка демо 12: балки сгоревшего дома) — бег не включается
var walk_only := false
## Прорыв (scripts/breakout.gd): бег не тратит выносливость; pinned — с места не сойти, но смотреть можно (растаскивает
## завал, схватили); drive — ведёт сценарий: скорость в мире, м/с (управление при этом отнято).
var free_run := false
var pinned := false
var drive := Vector3.ZERO
## Приставные лестницы: [{foot (точка у стены, низ), n (от стены наружу), top (верх стены — край крыши, Y)}].
var ladders: Array = []
## Лестница, на которой герой сейчас ({} — не на лестнице): ступни встают на её перекладины (HeroLegs).
var climbing := {}
## Скорость подъёма по лестнице, м/с.
const CLIMB_SPEED := 1.4
## Лестница: низ в LADDER_FOOT м от стены, верх — на LADDER_RISE м выше низа (как меш ladder_leaning).
const LADDER_FOOT := 1.2
const LADDER_RISE := 3.92
var _lean_want := 0.0

@onready var _collision: CollisionShape3D = $CollisionShape3D
@onready var _head: Node3D = $Head
@onready var _camera: Camera3D = $Head/Camera3D
@onready var _arms: Node3D = $Head/Camera3D/Arms
@onready var _body: HeroBody = $Body


func _ready() -> void:
	add_to_group("player")
	stamina = stamina_max
	# Своя копия формы, чтобы присед не менял общий ресурс сцены
	_collision.shape = CapsuleShape3D.new()
	_collision.shape.radius = collision_radius
	_set_body_height(stand_height)
	_head.position.y = 1.6
	_camera.cull_mask = 0xFFFFF & ~(1 << (HEAD_LAYER - 1))
	_arms.set_lamp_out(GameState.lamp_out, true)
	_arms.lamp_changed.connect(func(out: bool) -> void: GameState.lamp_out = out)
	_body.foot_down.connect(func() -> void: footstep.emit(move_mode))
	_debug_keys = ProjectSettings.get_setting_with_override("tma/debug/keys")
	BlobShadow.attach(self, Vector2(0.55, 0.45))


func _unhandled_input(event: InputEvent) -> void:
	if _debug_keys and event.is_action_pressed("debug_6"):
		set_orbit(_orbit == null or not _orbit.current)
		return
	if _debug_keys and event.is_action_pressed("debug_7"):
		set_god(not GameState.god_mode)
		return
	if _orbit and _orbit.current:
		if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			var o: Vector2 = event.screen_relative * mouse_sensitivity
			_orbit_angles = Vector2(_orbit_angles.x - o.x, clampf(_orbit_angles.y - o.y, -1.4, 1.4))
			return
		if event is InputEventMouseButton and event.pressed:
			if event.button_index == MOUSE_BUTTON_WHEEL_UP:
				_orbit_dist = maxf(0.6, _orbit_dist - 0.2)
			elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				_orbit_dist = minf(6.0, _orbit_dist + 0.2)
	if locked or (nook != "" and not event is InputEventMouseMotion):
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if _orbit and _orbit.current:
			return
		# screen_relative — в пикселях экрана, не зависит от растяжения 320×240
		var d: Vector2 = event.screen_relative * mouse_sensitivity * Settings.mouse
		rotate_y(-d.x)
		var limit := deg_to_rad(pitch_limit_deg)
		if eye_cover <= 0.0:
			_head.rotation.x = clampf(_head.rotation.x - d.y, -limit, limit)
	elif event.is_action_pressed("crouch") and crouch_toggle and not GameState.god_mode and not carrying:
		_set_crouched(not _crouched)
	elif event.is_action_pressed("lamp_toggle") and GameState.has_lamp:
		if _arms.toggle_lamp():
			GameState.hints_shown.lamp = true
			AudioManager.play_3d("lamp_on" if _arms.lamp_out else "lamp_off", eye_camera().to_global(Vector3(0.2, -0.3, -0.4)),
				{"occlude": false})


func _physics_process(delta: float) -> void:
	if nook != "":
		velocity = Vector3.ZERO
		_head.position = Vector3.UP*nook_eye
		return
	if GameState.god_mode:
		_fly(delta)
		return
	climbing = {}
	if not locked and _climb(delta):
		return
	if not is_on_floor():
		velocity.y -= _gravity * delta

	if not crouch_toggle and not locked and not carrying:
		_set_crouched(Input.is_action_pressed("crouch"))

	var led := drive.length_squared() > 0.0001
	var input := Vector2.ZERO if locked or pinned or led else Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var has_input := input.length_squared() > 0.01
	var covering := _cover_want or eye_cover > 0.5
	var wants_run := has_input and Input.is_action_pressed("run") and not carrying and not walk_only and not covering
	if wants_run and _crouched:
		_set_crouched(false)
	var running := wants_run and not _crouched and not _exhausted

	if running and free_run:
		pass
	elif running:
		stamina = maxf(0.0, stamina - delta)
		if stamina <= 0.0:
			_exhausted = true
	else:
		stamina = minf(stamina_max, stamina + stamina_regen * delta)
		if _exhausted and stamina >= stamina_recover:
			_exhausted = false

	var speed := crouch_speed if _crouched else (run_speed if running else walk_speed)
	if carrying:
		speed = walk_speed * carry_speed
	if covering:
		speed = minf(speed, crouch_speed)
	var dir := transform.basis * Vector3(input.x, 0.0, input.y)
	var target := drive if led else dir * speed
	var horizontal := Vector2(velocity.x, velocity.z).move_toward(Vector2(target.x, target.z), acceleration * delta)
	velocity.x = horizontal.x
	velocity.z = horizontal.y
	var from := global_position
	move_and_slide()
	_try_step(from, Vector3(target.x, 0.0, target.z) * delta)

	if led:
		running = drive.length() > (walk_speed + run_speed) * 0.5
	var moving := (has_input or led) and horizontal.length() > 0.1
	var mode := MoveMode.STAND
	if _crouched:
		mode = MoveMode.CROUCH
	elif moving:
		mode = MoveMode.RUN if running else MoveMode.WALK
	if mode != move_mode:
		move_mode = mode
		move_mode_changed.emit(move_mode)

	_body.set_motion(Vector3(velocity.x, 0.0, velocity.z) if moving else Vector3.ZERO, _crouched, walk_speed, run_speed)


func _process(delta: float) -> void:
	_update_lean(delta)
	_update_cover(delta)
	if _orbit and _orbit.current:
		var center := global_position + Vector3.UP * (0.8 if _crouched else 1.1) + global_basis * orbit_focus
		var dir := Basis.from_euler(Vector3(_orbit_angles.y, _orbit_angles.x, 0.0)) * Vector3.BACK
		_orbit.global_position = center + dir * _orbit_dist
		_orbit.look_at(center)


## Режим бога (полировка демо 11, клавиша 7 и кнопка в панели 0): полёт сквозь стены, святые героя не слышат и не
## видят (Saint._look, NoiseSystem), смерти нет (Awaken). Выключили — герой опускается на пол там, где стоит.
## Взять / положить лестницу (цепочка ключей).
func set_carrying(on: bool) -> void:
	carrying = on
	if on:
		_set_crouched(false)


## Подъём по приставной лестнице: в объёме у лестницы «вперёд, к стене» — вверх, «от стены» — вниз, без ввода —
## висит. Сверху: шагнул с края крыши на лестницу — спускается. Вернёт true, если герой сейчас на лестнице.
func _climb(delta: float) -> bool:
	if ladders.is_empty():
		return false
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var dir := transform.basis * Vector3(input.x, 0.0, input.y)
	for lad: Dictionary in ladders:
		var foot: Vector3 = lad.foot
		var n: Vector3 = lad.n
		var side := Vector3(-n.z, 0.0, n.x)
		var rel := global_position - foot
		var d := rel.dot(n)
		var lat := rel.dot(side)
		var y := rel.y
		var top: float = float(lad.top) - foot.y
		if absf(lat) > 0.6 or d < -0.7 or d > LADDER_FOOT + 0.5 or y < -0.3 or y > top + 0.6:
			continue
		var toward := dir.dot(-n)
		if is_on_floor():
			# Внизу: шагнул к стене — полез; на крыше — обычная ходьба (спуск — когда шагнёт с края)
			if not (y < 0.5 and toward > 0.3):
				continue
		var vy := 0.0
		if toward > 0.3:
			vy = CLIMB_SPEED
		elif toward < -0.3:
			vy = -CLIMB_SPEED
		# Где стоять: на линии лестницы (наклон — как у меша), над краем крыши — на крышу
		var want_d := maxf(collision_radius, LADDER_FOOT * (1.0 - clampf(y / LADDER_RISE, 0.0, 1.0)) + 0.25)
		if y > top + 0.03 and toward > 0.3:
			want_d = -1.0
			vy = 0.0
		var vh := n * clampf((want_d - d) * 4.0, -1.5, 1.5) - side * clampf(lat * 3.0, -1.0, 1.0)
		velocity = Vector3(vh.x, vy, vh.z)
		move_and_slide()
		if move_mode != MoveMode.STAND:
			move_mode = MoveMode.STAND
			move_mode_changed.emit(move_mode)
		climbing = lad
		_body.set_motion(Vector3.ZERO, false, walk_speed, run_speed)
		return true
	return false


func set_god(on: bool) -> void:
	GameState.god_mode = on
	_collision.disabled = on
	velocity = Vector3.ZERO
	if on:
		_set_crouched(false)
		# Кто уже гонится — теряет след
		for s in get_tree().get_nodes_in_group("saints"):
			if s.has_method("reset") and s.get("state") == Saint.State.CHASE:
				s.reset()
		return
	# На пол под собой: первый пол ниже ног (до 60 м), а если под ногами пусто (над крышей, в стене) — выше
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.5, global_position + Vector3.DOWN * 60.0, 1)
	q.exclude = [get_rid()]
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		q = PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 30.0, global_position + Vector3.DOWN * 60.0, 1)
		q.exclude = [get_rid()]
		hit = space.intersect_ray(q)
	if not hit.is_empty():
		global_position = (hit.position as Vector3) + Vector3.UP * 0.02
	_body.snap()


## Полёт режима бога: WASD — по взгляду (по горизонтали), Пробел — вверх, C — вниз; сквозь стены.
func _fly(delta: float) -> void:
	var input := Vector2.ZERO if locked else Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var up := 0.0
	if not locked:
		up = (1.0 if Input.is_action_pressed("kneel") else 0.0) - (1.0 if Input.is_action_pressed("crouch") else 0.0)
	var speed := walk_speed * (god_fast if Input.is_action_pressed("run") else god_speed)
	var v := transform.basis * Vector3(input.x, 0.0, input.y) + Vector3.UP * up
	global_position += v.normalized() * speed * delta if v.length_squared() > 0.01 else Vector3.ZERO
	velocity = Vector3.ZERO
	_body.set_motion(Vector3.ZERO, false, walk_speed, run_speed)


## Камера со стороны (клавиша 6): облёт героя мышью, WASD по-прежнему двигает героя относительно его взгляда.
func set_orbit(on: bool) -> void:
	if on and _orbit == null:
		_orbit = Camera3D.new()
		_orbit.name = "OrbitCamera"
		_orbit.top_level = true
		_orbit.near = 0.05
		add_child(_orbit)
	if _orbit == null:
		return
	_orbit.fov = _camera.fov
	_orbit.far = _camera.far
	if on:
		_orbit_angles.x = rotation.y + PI
		_orbit.make_current()
	else:
		_camera.make_current()
	_body.set_head_visible(on)


## Наклон взгляда, рад (вниз — минус).
func get_pitch() -> float:
	return _head.rotation.x


## Базис взгляда в мире (как у камеры в глазах).
func eye_basis() -> Basis:
	return _head.global_basis


## Камеру ставит тело (hero_body.gd): глаза — на кости головы. pos — в осях Player. Плюс выглядывание (lean):
## вбок и чуть ниже, но не дальше стены.
func place_camera(pos: Vector3) -> void:
	if nook != "":
		_head.position = Vector3.UP*nook_eye
		return
	if absf(lean) > 0.001:
		var side := Vector3(lean * lean_offset, -absf(lean) * 0.04, 0.0)
		var q := PhysicsShapeQueryParameters3D.new()
		var sphere := SphereShape3D.new()
		sphere.radius = lean_wall_radius
		q.shape = sphere
		q.transform = Transform3D(Basis(), to_global(pos))
		q.motion = global_basis * side
		q.collision_mask = collision_mask
		q.exclude = [get_rid()]
		var hit := get_world_3d().direct_space_state.cast_motion(q)
		var k := 1.0 if hit.is_empty() else hit[0]
		pos += side * k
	_head.position = pos


## Q / E держат наклон; на ходу, на бегу и когда управление отнято — выпрямляется.
func _update_lean(delta: float) -> void:
	var want := 0.0
	if not locked and move_mode != MoveMode.WALK and move_mode != MoveMode.RUN:
		want = Input.get_action_strength("lean_right") - Input.get_action_strength("lean_left")
		if absf(want) < 0.5:
			want = 0.0
		want = signf(want)
	if want != _lean_want:
		_lean_want = want
		lean_shift.emit()
	# Крен камеры от наклона добавляет тело (hero_body.gd, _run_camera) — там ставится весь поворот камеры
	lean = move_toward(lean, _lean_want, delta / maxf(lean_time, 0.01))


# ─── Закрыть глаза (этап 6) ──────────────────────────────────────────────────

## Глаза закрыты ладонью: открытый глаз ангела не жжёт.
func eyes_shut() -> bool:
	return eye_cover > 0.55


## Ладонь сползает с лица сама (касание ангела): отпускает и до нового нажатия не закрывает.
func drop_cover() -> void:
	_cover_want = false
	eye_cover = 0.0


func _update_cover(delta: float) -> void:
	if not can_cover_eyes:
		return
	var want := Input.is_action_pressed("kneel") and not locked and not GameState.god_mode and nook == ""
	if want and not _cover_want and eye_cover <= 0.0:
		_cover_from_pitch = _head.rotation.x
	_cover_want = want
	var was := eye_cover
	eye_cover = move_toward(eye_cover, 1.0 if want else 0.0, delta / maxf(cover_time, 0.01))
	if (was > 0.0 or eye_cover > 0.0) and not locked:
		_head.rotation.x = lerpf(_cover_from_pitch, deg_to_rad(cover_pitch), smoothstep(0.0, 1.0, eye_cover))


# ─── Для катсцен (scripts/cutscene_player.gd) ────────────────────────────────

## Отобрать / вернуть управление.
func set_locked(on: bool) -> void:
	locked = on


## Камера в глазах героя.
func eye_camera() -> Camera3D:
	return _camera


## Взгляд: (поворот тела вокруг Y, наклон головы), радианы.
func get_look() -> Vector2:
	return Vector2(rotation.y, _head.rotation.x)


func set_look(yaw: float, pitch: float) -> void:
	rotation.y = yaw
	var limit := deg_to_rad(pitch_limit_deg)
	_head.rotation.x = clampf(pitch, -limit, limit)


## Какой взгляд нужен, чтобы смотреть из глаз на точку.
func look_at_angles(point: Vector3) -> Vector2:
	var d := point - _camera.global_position
	var flat := Vector2(d.x, d.z).length()
	return Vector2(atan2(-d.x, -d.z), atan2(d.y, maxf(flat, 0.001)))


func crouch(on: bool) -> void:
	_set_crouched(on)


## Перенести героя (чекпойнт): точка ног, взгляд по горизонтали; тело и камера встают сразу.
func teleport(pos: Vector3, yaw: float, pitch := 0.0) -> void:
	cover = null
	global_position = pos
	velocity = Vector3.ZERO
	set_look(yaw, pitch)
	_set_crouched(false)
	_body.snap()


## Левая рука и шум героя (HeroHands, этап 5).
func hands() -> HeroHands:
	return get_node_or_null("Hands") as HeroHands


## Руки (hero_arms.gd): светильник, предмет в левой, «схватили».
func arms() -> Node3D:
	return _arms


## Тело (hero_body.gd): ноги, корпус, камера.
func body() -> HeroBody:
	return _body


func is_crouched() -> bool:
	return _crouched


func set_lamp(out: bool, instant := false) -> void:
	if _arms.lamp_out != out:
		_arms.set_lamp_out(out, instant)


## Спрятать своё тело целиком (катсцена: камера «из глаз» лежит на мостовой, а тело стоит) / вернуть.
func set_body_visible(on: bool) -> void:
	_body.visible = on


func set_head_visible(on: bool) -> void:
	_body.set_head_visible(on or (_orbit != null and _orbit.current))


func _set_crouched(value: bool) -> void:
	if value == _crouched:
		return
	if not value and not _can_stand():
		return
	_crouched = value
	if not value:
		stood_up_at = Time.get_ticks_msec() / 1000.0
	_set_body_height(crouch_height if _crouched else stand_height)


func _set_body_height(height: float) -> void:
	var capsule := _collision.shape as CapsuleShape3D
	capsule.height = height
	_collision.position.y = height * 0.5


## Шаг через невысокое препятствие: если упёрлись в него, пробуем «поднять ногу» на step_height,
## пройти вперёд и опуститься на то, что под ногами. Камера опускается обратно плавно.
func _try_step(from: Vector3, motion: Vector3) -> void:
	if not is_on_floor() or motion.length_squared() < 1e-8:
		return
	var moved := global_position - from
	moved.y = 0.0
	if moved.length() > motion.length() * 0.6:
		return
	var blocked := false
	for i in get_slide_collision_count():
		if absf(get_slide_collision(i).get_normal().y) < 0.7:
			blocked = true
	if not blocked:
		return
	var xf := global_transform
	# Шагаем вперёд хотя бы на полрадиуса: иначе край ступеньки приходится на бок капсулы, а не под неё
	var rest := motion.normalized() * maxf((motion - moved).length(), collision_radius * 0.5)
	if test_move(xf, Vector3.UP * step_height):
		return
	xf.origin += Vector3.UP * step_height
	if test_move(xf, rest):
		return
	xf.origin += rest
	var params := PhysicsTestMotionParameters3D.new()
	params.from = xf
	params.motion = Vector3.DOWN * (step_height + 0.05)
	var res := PhysicsTestMotionResult3D.new()
	if not PhysicsServer3D.body_test_motion(get_rid(), params, res):
		return
	if res.get_collision_normal().y < 0.7:
		return
	var rise := xf.origin.y + res.get_travel().y - global_position.y
	if rise <= 0.01:
		return
	global_position = xf.origin + res.get_travel()
	_body.add_step(rise)


## Есть ли место над головой, чтобы встать.
func _can_stand() -> bool:
	var probe := CapsuleShape3D.new()
	probe.radius = collision_radius * 0.9
	probe.height = stand_height
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = probe
	query.transform = Transform3D(Basis(), global_position + Vector3.UP * (stand_height * 0.5 + 0.05))
	query.collision_mask = collision_mask
	query.exclude = [get_rid()]
	return get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()
