class_name HeroBody
extends Node3D
## Тело героя от первого лица (CLAUDE.md §8, «как в Dark Messiah»): модель models/hero.glb на скелете Mixamo,
## мокап-анимации (Anims), камера — в голове.
##
## • Тело отдельно от взгляда. Узел Player повёрнут туда, куда смотрит мышь; узел Body (этот) — туда, куда стоит тело.
##   Разница («скрутка») раскладывается по позвоночнику: Spine → Chest → UpperChest, остаток добирают шея и голова,
##   и голова всегда смотрит туда же, куда камера. Стоя тело не крутится за мышью; дальше turn_threshold тело
##   переступает и доворачивается (ноги — hero_legs.gd). На ходу тело за turn_time_moving доворачивается к взгляду,
##   ноги — walk / walk_back / strafe / run относительно тела. Взгляд вниз-вверх — наклон позвоночника и шеи.
## • Камера — всегда в глазах: на кости Head (eye_forward / eye_up в осях головы), со сглаживанием camera_smooth,
##   качается сама, от тела; ход таза доходит до глаз не весь (sway_walk, sway_run). Мышь — сразу, без запаздывания. Тело под камеру не сдвигается. От стен — сфера camera_wall_radius от середины
##   груди к глазам: упёрлась — камера останавливается у стены, тело стоит, где стояло.
## • На бегу камера живее (группа «Камера на бегу»): качается в такт шагам (вверх-вниз и чуть вбок, по фазе ног
##   HeroLegs), кренится в сторону поворота, коротко «кивает» при остановке. Шагом и в приседе — только анимация.
## • Взгляд вниз — в основном шея и голова; позвоночник добирает только остаток (не больше spine_pitch_max на весь
##   корпус, в приседе — доля crouch_spine_pitch). Глядя прямо спина ровная.
## • Голова — отдельный меш, в глазах не рисуется; шея, руки и грудь видны всегда. near_discard (hide_radius) —
##   только страховка от ближней плоскости. Тень — от отдельного целого меша.
## • Стойка: конец walk_stop (ноги на ширине плеч, руки вдоль тела) + дыхание грудью (в библиотеке нет idle_breathing,
##   а idle — боевая стойка). Присед стоя — crouch_idle (глубокий присед), на ходу — crouch_walk (полуприсед),
##   переход между ними — crouch_blend_time.
## • Ноги — слой поверх мокапа hero_legs.gd: опорная ступня стоит на месте. Шаг звучит, когда она встала: foot_down.
## Меш делится по весам костей: тело (BODY_LAYER), руки (VIEW_LAYER, подсветка огнём), голова (видна только
## катсцене с камерой вне глаз), плюс целый меш только для тени. Подол туники — на своих костях (Robe), отстаёт от бёдер.
## Руки и светильник (IK) — hero_arms.gd, поверх. Старое процедурное тело — hero_body_proc.gd (выключено).

## Ступня встала на землю.
signal foot_down

@export_group("Камера")
## Глаза относительно кости Head в позе покоя, м: вперёд и вверх (кость Head модели hero — у основания черепа,
## 1,545 м; макушка 1,75 м). Глаза стоя — ≈1,63 м.
@export var eye_forward := 0.075
@export var eye_up := 0.085
## Сглаживание камеры, 1/с (больше — жёстче за головой).
@export var camera_smooth := 20.0
## Скорость камеры меняется не быстрее, м/с² (мышь это не трогает: только ход головы).
@export var camera_accel := 38.0
## Сфера от груди к глазам: камера не заходит в стену ближе этого, м.
@export var camera_wall_radius := 0.15
## Страховка от ближней плоскости: своё тело не рисуется ближе этого к камере, м (голова скрыта отдельно).
@export var hide_radius := 0.08

@export_group("Камера на бегу")
## Качание в такт шагам: вверх-вниз и вбок (к опорной ноге), м; крен в такт шагам, град.
@export var run_bob_up := 0.04
@export var run_bob_side := 0.022
@export var run_bob_roll := 0.9
## Крен в сторону поворота, град — полный при такой скорости поворота взгляда, град/с.
@export var run_turn_roll := 2.5
@export var run_turn_roll_rate := 140.0
## Остановился с бега: «кивок» вниз, град, и просадка камеры, м (пружина вернёт за ~0,3 с).
@export var run_stop_nod := 3.0
@export var run_stop_dip := 0.035

## Общая сила качания камеры (ползунок «Качание камеры»): 0 — стоит ровно, 1 — как задумано.
@export_range(0.0, 2.0) var camera_sway := 1.0
## Толчок камеры сценарием (прорыв, scripts/breakout.gd): наклон, поворот и крен поверх взгляда, рад.
var camera_kick := Vector3.ZERO
## Какая доля хода таза доходит до глаз: шагом и в приседе, на бегу; при броске гасится почти вся.
@export var sway_walk := 0.3
@export var sway_run := 0.75

@export_group("Вес тела")
## Разгон и остановка: таз отстаёт от капсулы, м, и корпус наклоняется, град (при полном разгоне).
@export var start_lag := 0.03
@export var start_lean := 3.5
## Стоя вес переходит с ноги на ногу: сдвиг таза, м.
@export var idle_sway := 0.012
## Высота переноса стопы, м.
@export var step_height := 0.055
## Бросок: корпус отводит левое плечо назад на замахе и посылает вперёд при вылете, град.
@export var throw_wind := 16.0
@export var throw_follow := 14.0

@export_group("Осанка")
## Взгляд вниз до этого угла — только шея и голова, град; дальше добавляется позвоночник.
@export var spine_pitch_from := 40.0
## Позвоночник (весь корпус) наклоняется не больше этого, град.
@export var spine_pitch_max := 20.0
## В приседе — такая доля наклона корпуса (crouch_walk и так сутулая).
@export var crouch_spine_pitch := 0.15
## На бегу корпус выпрямляется на столько, град (у run из Mixamo сильный наклон вперёд, голова низко).
@export var run_upright := 10.0
## В приседе корпус выпрямляется на столько, град: стоя (crouch_idle — голова далеко над коленями) и на ходу.
@export var crouch_idle_upright := 65.0
@export var crouch_walk_upright := 8.0

@export_group("Поворот тела")
## Стоя: тело доворачивается, когда взгляд ушёл дальше этого угла, град.
@export var turn_threshold := 90.0
## …и останавливается, когда до взгляда осталось столько, град.
@export var turn_stop := 6.0
## Скорость поворота на месте, град/с.
@export var turn_rate := 260.0
## На ходу тело доворачивается к взгляду примерно за столько секунд.
@export var turn_time_moving := 0.25
## Больше этого тело от взгляда не отстаёт никогда (рывок мышью), град.
@export var max_twist := 120.0

@export_group("Прочее")
## Дыхание стоя: наклон груди, град, и период, с.
@export var breath_deg := 1.3
@export var breath_period := 4.2
## Насколько огонь светильника подсвечивает руки (0..1). Свой светильник светит на руки
## не напрямую (вплотную кисть пересвечена), а этой ровной тёплой подсветкой.
@export_range(0.0, 1.0) var lamp_glow := 0.9
## Смешивание анимаций: за сколько секунд веса доходят до нужных.
@export var blend_time := 0.18
## Присел / встал, присед стоя ↔ на ходу (глубокий присед ↔ полуприсед), с.
@export var crouch_blend_time := 0.35

## Анимации движения. stand — поза (библиотека "hero", собирается из кадра при старте).
const CLIPS := ["stand", "walk", "walk_back", "strafe_left", "strafe_right", "run", "run_back", "crouch_walk",
	"crouch_idle"]
const CROUCH_CLIPS := ["crouch_walk", "crouch_idle"]
## Стойка — последний кадр walk_stop.
const STAND_FROM := ["walk_stop", 3.0]
## Доли скрутки и наклона по позвоночнику (Spine, Chest, UpperChest); остальное — шея и голова.
const TWIST_SPINE := [0.15, 0.15, 0.2]
## Доли наклона корпуса вниз (сумма 1 — весь наклон spine_pitch_max) и вверх (доля взгляда).
const PITCH_DOWN_SPINE := [0.3, 0.35, 0.35]
const PITCH_UP_SPINE := [0.03, 0.04, 0.08]
## Доля оставшегося поворота головы, которую берёт шея.
const NECK_SHARE := 0.4
## Больше этого шея с головой не поворачиваются относительно груди, град.
const HEAD_LIMIT := 95.0
## Поворот на месте слышен раз в столько градусов — как до переступаний (шум для святых прежний, хотя шагов больше).
const TURN_STEP := 200.0

var model: CharacterModel
var skeleton: Skeleton3D
## Скрутка: насколько взгляд левее тела, рад (плюс — влево).
var twist := 0.0
## Тело переступает на месте.
var turning := false
## Ноги и таз поверх клипа (scripts/hero_legs.gd).
var legs := HeroLegs.new()
## Время обоих модификаторов тела, мкс — для замера (tools/tests/hero_anim_check.gd).
var cost_usec := 0
## Замах броска −1…1: ставит HeroHands (минус — замах, плюс — проводка).
var throw_swing := 0.0
## Доля стойки на месте (0 — идёт) — для дыхания и рук.
var still := 1.0

var _player: Player
var _body_yaw := 0.0
var _yaw_ready := false
var _world_vel := Vector3.ZERO
var _crouched := false
var _walk_speed := 2.2
var _run_speed := 4.6
var _tree: AnimationTree
var _weights := {}
var _head_mesh: MeshInstance3D
var _body_mats: Array[ShaderMaterial] = []
var _arms_mat: ShaderMaterial
var _head_visible := false
var _bones := {}
var _head_fwd_l := Vector3.FORWARD
var _head_up_l := Vector3.UP
var _head_rest: Transform3D
var _step_offset := 0.0
var _cam_pos := Vector3.ZERO
var _cam_ready := false
var _time := 0.0
var _yaw_vel := 0.0
var _turned := 0.0
var _swing := 0.0
var _lean := Vector2.ZERO
var _lean_v := Vector2.ZERO
var _robe := Robe.new()
var _robe_was := Vector3.INF
## Камера на бегу: доля бега, крен поворота, пружина кивка.
var _bob_w := 0.0
var _nod_push := 0.0
## Прошлый шаг был беззвучным; хоть один шаг после остановки уже был.
var _muted := false
var _stepped := false
var _clamp := 1.0
var _clamp_v := 0.0
var _cam_vel := Vector3.ZERO
## Куда смотрел в прошлом кадре; 1 — взгляд только что двигала мышь.
var _gaze := Vector3.FORWARD
var _gaze_free := 0.0
var _turn_roll := 0.0
var _prev_yaw := 0.0
var _prev_speed := 0.0
var _nod := 0.0
var _nod_vel := 0.0
var _delta := 0.016

@onready var _lamp: Node3D = $OilLamp


## Модификатор скелета: позвоночник, голова и камера — после анимации, каждый кадр (руки — после него).
class _BodyMod:
	extends SkeletonModifier3D
	var body: Node

	func _process_modification_with_delta(delta: float) -> void:
		var t := Time.get_ticks_usec()
		body._apply(delta)
		body.cost_usec += Time.get_ticks_usec() - t


func _ready() -> void:
	_player = get_parent() as Player
	model = CharacterModel.new()
	model.name = "Model"
	model.model = "hero"
	add_child(model)
	model.build()
	skeleton = model.skeleton
	for b in ["Hips", "Spine", "Chest", "UpperChest", "Neck", "Head", "LeftFoot", "RightFoot"]:
		_bones[b] = skeleton.find_bone(b)
	# Лицо модели — +Z скелета (модель повёрнута на 180°)
	_head_rest = skeleton.get_bone_global_rest(_bones["Head"])
	_head_fwd_l = (_head_rest.basis.inverse() * Vector3.BACK).normalized()
	_head_up_l = (_head_rest.basis.inverse() * Vector3.UP).normalized()
	_build_meshes()
	_build_tree()
	legs.setup(skeleton, _player, _tree.get_animation("hero/stand"))
	legs.planted.connect(_on_planted)
	var mod := _BodyMod.new()
	mod.name = "BodyMod"
	mod.body = self
	skeleton.add_child(mod)


func _build_meshes() -> void:
	var src := model.mesh_instance
	var sk := skeleton
	# Подол туники — на своих костях, как у святых: отстаёт, качается, колени выталкивают его наружу
	_robe.setup(sk, src, "hero")
	var mesh := src.mesh
	# Скрыта только голова: шея остаётся в теле, иначе глядя в пол виден ворот изнутри
	var head_bones := [sk.find_bone("Head"), sk.find_bone("mixamorig_HeadTop_End")]
	var arm_bones := []
	for side in ["Left", "Right"]:
		for b in ["UpperArm", "LowerArm", "Hand", "IndexProximal", "IndexIntermediate", "IndexDistal"]:
			arm_bones.append(sk.find_bone(side + b))
		arm_bones.append(sk.find_bone("mixamorig_%sHandIndex4" % side))
	# 0 — тело (с шеей), 1 — руки, 2 — голова
	var classify := func(w: Dictionary) -> int:
		var head := 0.0
		var arm := 0.0
		for b in w:
			if b in head_bones:
				head += w[b]
			elif b in arm_bones:
				arm += w[b]
		if head > 0.5:
			return 2
		return 1 if arm > 0.5 else 0
	var parts := CharacterModel.split_mesh(mesh, 3, classify)
	var body_layer := 1 << (Player.BODY_LAYER - 1)

	# Тень — целый меш (с головой), сам не рисуется; лежит на слое HEAD_LAYER, который камера героя не видит
	var shadow := _skinned("Shadow", mesh, CharacterModel.material("hero"), 1 << (Player.HEAD_LAYER - 1))
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY

	# Видимое тело: без тени, ближе hide_radius к камере не рисуется
	var body_mat: ShaderMaterial = CharacterModel.material("hero").duplicate()
	_body_mats.append(body_mat)
	src.mesh = parts[0]
	src.layers = body_layer
	src.material_override = body_mat
	src.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	_arms_mat = CharacterModel.material("hero").duplicate()
	_arms_mat.set_shader_parameter("self_illum_shade", 0.0)
	_arms_mat.set_shader_parameter("self_illum_color", _lamp.light_color)
	_body_mats.append(_arms_mat)
	_skinned("Arms", parts[1], _arms_mat, 1 << (Player.VIEW_LAYER - 1))

	# Голова — только для камеры вне глаз (катсцена, клавиша 6)
	var head_mat: ShaderMaterial = CharacterModel.material("hero").duplicate()
	_body_mats.append(head_mat)
	_head_mesh = _skinned("Head", parts[2], head_mat, body_layer)
	_head_mesh.visible = false
	_update_discard()


func _skinned(node_name: String, mesh: Mesh, mat: Material, layers: int) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.skin = model.mesh_instance.skin
	mi.skeleton = ^".."
	mi.layers = layers
	mi.extra_cull_margin = 1.5
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	skeleton.add_child(mi)
	return mi


## Дерево: каждая анимация → (перемотка) → своя скорость (TimeScale) → цепочка Blend2 с весами из _update_blend.
func _build_tree() -> void:
	var lib := AnimationLibrary.new()
	lib.add_animation("stand", Anims.pose_from(STAND_FROM[0], STAND_FROM[1]))
	var bt := AnimationNodeBlendTree.new()
	var prev := ""
	for i in CLIPS.size():
		var c: String = CLIPS[i]
		var a := AnimationNodeAnimation.new()
		a.animation = ("hero/" + c) if c == "stand" else c
		bt.add_node("a_" + c, a, Vector2(0, i * 120))
		var src := "a_" + c
		if HeroLegs.GAITS.has(c):
			# Время циклов ставит общая фаза шага (HeroLegs)
			bt.add_node("seek_" + c, AnimationNodeTimeSeek.new(), Vector2(100, i * 120))
			bt.connect_node("seek_" + c, 0, src)
			src = "seek_" + c
		bt.add_node("s_" + c, AnimationNodeTimeScale.new(), Vector2(200, i * 120))
		bt.connect_node("s_" + c, 0, src)
		if i == 0:
			prev = "s_" + c
		else:
			var b := AnimationNodeBlend2.new()
			bt.add_node("b_" + c, b, Vector2(400 + i * 100, i * 120))
			bt.connect_node("b_" + c, 0, prev)
			bt.connect_node("b_" + c, 1, "s_" + c)
			prev = "b_" + c
		_weights[c] = 1.0 if c == "stand" else 0.0
	bt.connect_node("output", 0, prev)
	_tree = AnimationTree.new()
	_tree.name = "AnimTree"
	model.anim.get_parent().add_child(_tree)
	_tree.root_node = ^".."
	_tree.add_animation_library("", Anims.library())
	_tree.add_animation_library("hero", lib)
	_tree.tree_root = bt
	_tree.root_motion_track = Anims.ROOT_TRACK
	# Плеер модели больше не нужен: двигает дерево
	model.anim.active = false
	_tree.active = true


## Текущий вес анимации движения (0..1) — для рук.
func weight(clip: String) -> float:
	return float(_weights.get(clip, 0.0))


## Голову обычно не видно (камера в ней). Катсцена с камерой вне глаз и клавиша 6 показывают её.
func set_head_visible(on: bool) -> void:
	_head_visible = on
	if _head_mesh:
		_head_mesh.visible = on
	_update_discard()


func _update_discard() -> void:
	for m in _body_mats:
		m.set_shader_parameter("near_discard", 0.0 if _head_visible else hide_radius)


## Скорость (мировая) и присед — для выбора анимаций и поворота тела.
func set_motion(world_velocity: Vector3, crouched: bool, walk_speed: float, run_speed: float) -> void:
	_world_vel = Vector3(world_velocity.x, 0.0, world_velocity.z)
	_crouched = crouched
	_walk_speed = walk_speed
	_run_speed = run_speed


## Герой шагнул вверх на rise (порог, ступень): тело и камера догоняют плавно.
func add_step(rise: float) -> void:
	_step_offset -= rise


## Сразу поставить тело по взгляду и камеру в глаза (после телепорта, set_look катсцены не нужен).
func snap() -> void:
	_yaw_ready = false
	_cam_ready = false
	_yaw_vel = 0.0
	legs.reset()
	_robe.reset()


func _process(delta: float) -> void:
	_delta = delta
	_time += delta
	_arms_mat.set_shader_parameter("self_illum", _lamp.glow * lamp_glow)
	_update_discard()
	_update_turn(delta)
	_update_blend(delta)
	_step_offset *= exp(-10.0 * delta)
	model.position = Vector3(0.0, _step_offset, 0.0)


## Тело и взгляд: стоя — тело стоит, пока взгляд не ушёл дальше turn_threshold; на ходу — догоняет взгляд.
func _update_turn(delta: float) -> void:
	if _player == null:
		return
	var look := _player.global_rotation.y
	if not _yaw_ready:
		_body_yaw = look
		_yaw_ready = true
	var tw := wrapf(look - _body_yaw, -PI, PI)
	var moving := _world_vel.length() > 0.3
	# Тело разворачивается с разгоном и торможением (пружина без перелёта)
	var omega := 0.0
	if moving:
		turning = false
		omega = 3.0 / maxf(turn_time_moving, 0.01)
	else:
		if not turning and absf(tw) > deg_to_rad(turn_threshold):
			turning = true
		if turning:
			omega = 11.0
	if omega > 0.0:
		var sp := SaintBody._spring(0.0, _yaw_vel, tw, omega, 1.0, delta)
		var most := deg_to_rad(turn_rate) * (2.0 if moving else 1.0)
		_yaw_vel = clampf(sp[1], -most, most)
	else:
		_yaw_vel *= exp(-14.0 * delta)
	_body_yaw += _yaw_vel * delta
	if turning:
		_turned += absf(_yaw_vel) * delta
		if absf(tw) < deg_to_rad(turn_stop):
			turning = false
	tw = wrapf(look - _body_yaw, -PI, PI)
	var lim := deg_to_rad(max_twist)
	if absf(tw) > lim:
		# …но и рывком мыши тело не крутится быстрее 15° за кадр
		var over := minf(absf(tw) - lim, deg_to_rad(900.0) * delta)
		_turned += over
		_body_yaw += signf(tw) * over
		tw -= signf(tw) * over
	_body_yaw = wrapf(_body_yaw, -PI, PI)
	twist = tw
	rotation.y = -tw


func _update_blend(delta: float) -> void:
	# Скорость в осях тела: x — вправо, y — вперёд
	var lv := global_basis.inverse() * _world_vel
	var v := Vector2(lv.x, -lv.z)
	var speed := v.length()
	var move := smoothstep(0.05, 0.6, speed)
	var target := {}
	for c in CLIPS:
		target[c] = 0.0
	if _crouched:
		target["crouch_idle"] = 1.0 - move
		target["crouch_walk"] = move
	else:
		target["stand"] = 1.0 - move
		if move > 0.0:
			var d := v / maxf(speed, 0.001)
			var f := maxf(d.y, 0.0)
			var b := maxf(-d.y, 0.0)
			var l := maxf(-d.x, 0.0)
			var r := maxf(d.x, 0.0)
			var sum := f + b + l + r
			var run := smoothstep(_walk_speed * 1.05, _run_speed * 0.95, speed)
			target["walk"] = move * f / sum * (1.0 - run)
			target["run"] = move * f / sum * run
			target["walk_back"] = move * b / sum * (1.0 - run)
			target["run_back"] = move * b / sum * run
			target["strafe_left"] = move * l / sum
			target["strafe_right"] = move * r / sum
	# Присед — медленнее: тело опускается на 0,8 м, камера едет вместе с головой без рывка
	var crouching := _crouched
	for c: String in CROUCH_CLIPS:
		crouching = crouching or _weights[c] > 0.02
	var bt := crouch_blend_time if crouching else blend_time
	var k := 1.0 - exp(-delta / maxf(bt, 0.01) * 3.0)
	var acc := 0.0
	for c: String in CLIPS:
		_weights[c] = lerpf(_weights[c], target[c], k)
		acc += _weights[c]
		if c != "stand":
			_tree.set("parameters/b_%s/blend_amount" % c, _weights[c] / acc if acc > 1e-4 else 0.0)
	# Все циклы — в одной фазе шага: нога встаёт там же, где в клипе; назад в приседе — ходьба задом наперёд
	legs.sway = idle_sway
	legs.lag = start_lag
	legs.step_height = step_height
	legs.advance(delta, _weights)
	for c: String in HeroLegs.GAITS:
		_tree.set("parameters/s_%s/scale" % c, 0.0)
		if _weights[c] > 0.001:
			_tree.set("parameters/seek_%s/seek_request" % c, legs.clip_time(c, c == "crouch_walk" and v.y < -0.1))
	still = clampf(_weights["stand"] + _weights["crouch_idle"], 0.0, 1.0)


# ─── После анимации (модификатор скелета) ────────────────────────────────────

func _apply(delta: float) -> void:
	if _player == null:
		return
	var skel := skeleton
	var grounded := _player.nook == "" and not GameState.god_mode and (_player.is_on_floor() or not _player.climbing.is_empty()) and is_visible_in_tree()
	# Стоя тело повернётся вслед за взглядом: ступни ставятся сразу под этот поворот
	var ahead := clampf(twist, -1.1, 1.1) if turning else 0.0
	legs.apply(delta, _weights, ahead, turning, grounded, _player.climbing)
	_dress(delta)
	var to_skel := skel.global_transform.affine_inverse()
	var up := (to_skel.basis * Vector3.UP).normalized()
	var right := (to_skel.basis * global_basis.x).normalized()
	var pitch := _player.get_pitch()
	# Наклон корпуса: вниз — только то, что шея с головой не взяли (после spine_pitch_from), и не больше
	# spine_pitch_max; в приседе почти ноль. На бегу корпус выпрямляется (минус — назад).
	var crouch_w := clampf(_weights["crouch_walk"] + _weights["crouch_idle"], 0.0, 1.0)
	var run_w := clampf(_weights["run"], 0.0, 1.0)
	var body_pitch := 0.0
	if pitch < 0.0:
		var down := clampf(-pitch - deg_to_rad(spine_pitch_from), 0.0, deg_to_rad(spine_pitch_max))
		body_pitch = -down * lerpf(1.0, crouch_spine_pitch, crouch_w)
	body_pitch += deg_to_rad(run_upright) * run_w
	body_pitch += deg_to_rad(crouch_idle_upright) * _weights["crouch_idle"]
	body_pitch += deg_to_rad(crouch_walk_upright) * _weights["crouch_walk"]

	# Разгон и остановка: корпус отстаёт и догоняет (оси тела: x — вправо, y — вперёд)
	var acc := global_basis.inverse() * legs.accel / 14.0
	var ls := SaintBody._spring(_lean, _lean_v, Vector2(acc.x, -acc.z).limit_length(1.0) * deg_to_rad(start_lean) * legs.weight, 10.0, 0.6, delta)
	_lean = ls[0]
	_lean_v = ls[1]
	body_pitch -= _lean.y
	_swing = lerpf(_swing, throw_swing, 1.0 - exp(-delta * 16.0))
	var throw_yaw := deg_to_rad(throw_wind if _swing < 0.0 else throw_follow) * -_swing

	# Позвоночник: доля скрутки и наклона на каждую кость; грудь дышит
	var breath := sin(_time * TAU / maxf(breath_period, 0.5)) * deg_to_rad(breath_deg) * still
	var yaw_acc := 0.0
	var spine := ["Spine", "Chest", "UpperChest"]
	for i in 3:
		var tw: float = twist * TWIST_SPINE[i] + throw_yaw / 3.0
		var pt: float = body_pitch * PITCH_DOWN_SPINE[i] + (pitch * PITCH_UP_SPINE[i] if pitch > 0.0 else 0.0)
		if i == 1:
			pt -= breath
		elif i == 2:
			pt += breath * 0.6
		yaw_acc += tw
		var r := Basis(up, yaw_acc) * right
		_rotate_global(_bones[spine[i]], Basis(r, pt) * Basis(up, tw) * Basis(up.cross(right), _lean.x / 3.0))

	# Шея и голова: голова смотрит туда же, куда камера
	var look := to_skel.basis * _player.eye_basis()
	var target := _frame(-look.z, look.y)
	for i in 2:
		var bone: int = _bones["Neck" if i == 0 else "Head"]
		var hb := skel.get_bone_global_pose(_bones["Head"]).basis.orthonormalized()
		var cur := _frame(hb * _head_fwd_l, hb * _head_up_l)
		var q := (target * cur.inverse()).get_rotation_quaternion()
		var ang := q.get_angle()
		var share := NECK_SHARE if i == 0 else 1.0
		var lim := deg_to_rad(HEAD_LIMIT) * (NECK_SHARE if i == 0 else 1.0)
		var w := minf(share, lim / ang) if ang > 0.0001 else 0.0
		_rotate_global(bone, Basis(Quaternion().slerp(q, w)))

	_place_camera(delta)


## Подол туники: висит от таза, ноги — внутри. В приседе лежит на бёдрах.
func _dress(delta: float) -> void:
	var skel := skeleton
	var rest := skel.get_bone_global_rest(_bones["Hips"])
	var g := skel.get_bone_global_pose(_bones["Hips"])
	var hip := Transform3D(g.basis.orthonormalized() * rest.basis.orthonormalized().inverse(), g.origin)
	hip.origin -= hip.basis * rest.origin
	var crouch := clampf(_weights["crouch_walk"] + _weights["crouch_idle"], 0.0, 1.0)
	var out := _robe.update(delta, skel.global_transform, legs.vel, hip, legs.points, legs.thigh, 0.8 * crouch,
		-1.0, false)
	var inv := g.affine_inverse()
	for row in 2:
		for c in Robe.COLUMNS:
			var t: Transform3D = inv * (out[row][c] as Transform3D)
			skel.set_bone_pose_position(_robe.bones[row][c], t.origin)
			skel.set_bone_pose_rotation(_robe.bones[row][c], t.basis.get_rotation_quaternion())


## Глаза — на кости Head; камера догоняет их сглаженно. Стена — сфера от груди к глазам.
func _place_camera(delta: float) -> void:
	var skel := skeleton
	var eye_rest := _head_rest.origin + Vector3(0.0, eye_up, eye_forward)
	var eye_skel := skel.get_bone_global_pose(_bones["Head"]) * (_head_rest.affine_inverse() * eye_rest)
	# Ход таза (шаг, просадка, вес с ноги на ногу) доходит до глаз не весь; целится — почти стоит
	var run_k := clampf(_weights["run"] + _weights["run_back"], 0.0, 1.0)
	var k := lerpf(sway_walk, sway_run, run_k) * camera_sway * (1.0 - 0.8 * minf(absf(_swing) * 2.0, 1.0))
	eye_skel -= legs.hip_shift * (1.0 - k)
	var eye := _player.to_local(skel.global_transform * eye_skel)
	if not _cam_ready:
		_cam_pos = eye
		_cam_vel = Vector3.ZERO
		_cam_ready = true
	# Скорость камеры меняется не рывком (camera_accel): встал, остановился, сменилась анимация — без толчка
	var want := (eye - _cam_pos) * (1.0 - exp(-camera_smooth * delta)) / maxf(delta, 1e-4)
	# Голову повернула мышь — глаза сразу на новом месте, без ограничения: взгляд не запаздывает
	var gaze := -_player.global_basis.z.rotated(_player.global_basis.x.normalized(), _player.get_pitch())
	_gaze_free = maxf(_gaze_free - delta * 8.0, clampf((_gaze.angle_to(gaze) / maxf(delta, 1e-4) - 5.0) / 4.0, 0.0, 1.0))
	_gaze = gaze
	_cam_vel += (want - _cam_vel).limit_length(lerpf(camera_accel * delta, want.distance_to(_cam_vel), _gaze_free))
	_cam_pos += _cam_vel * delta
	_player.place_camera(_wall_clamp(_cam_pos + _run_camera(delta)))


## Камера на бегу: сдвиг камеры (в осях Player) — качание в такт шагам и просадка при остановке;
## крен и кивок — поворотом самой камеры (в катсцене её поворот ведёт проигрыватель: дрожь, завал).
func _run_camera(delta: float) -> Vector3:
	var run_w := clampf(_weights["run"] + _weights["run_back"], 0.0, 1.0)
	_bob_w = lerpf(_bob_w, run_w, 1.0 - exp(-8.0 * delta))
	# Шаг (фаза ног): в касании камера внизу, между шагами — вверху; вбок — к опорной ноге и обратно
	var sway := -sin(TAU * legs.phase) * _bob_w * camera_sway
	var off := Vector3(sway * run_bob_side, -cos(2.0 * TAU * legs.phase) * 0.5 * run_bob_up * _bob_w * camera_sway, 0.0)
	# Крен в сторону поворота
	var yaw := _player.global_rotation.y
	var rate := wrapf(yaw - _prev_yaw, -PI, PI) / maxf(delta, 1e-4)
	_prev_yaw = yaw
	var lean := clampf(rate / deg_to_rad(maxf(run_turn_roll_rate, 1.0)), -1.0, 1.0) * deg_to_rad(run_turn_roll) * run_w
	_turn_roll = lerpf(_turn_roll, lean, 1.0 - exp(-6.0 * delta))
	# Остановился с бега — кивок (затухающая пружина)
	var speed := _world_vel.length()
	if _prev_speed > (_walk_speed + _run_speed) * 0.5 and speed < 0.1:
		_nod_push = deg_to_rad(run_stop_nod) * 16.0 / 0.52 * 1.15
	_prev_speed = speed
	var steps := ceili(delta * 120.0)
	var dt := delta / maxf(steps, 1)
	for i in steps:
		# Толчок — не в один кадр
		var part := _nod_push * minf(dt * 18.0, 1.0)
		_nod_push -= part
		_nod_vel += part + (-256.0 * _nod - 17.6 * _nod_vel) * dt
		_nod += _nod_vel * dt
	var nod_k := _nod / deg_to_rad(maxf(run_stop_nod, 0.01))
	off.y -= run_stop_dip * nod_k
	if not Cutscenes.playing or Cutscenes.free_eyes:
		# Плюс наклон выглядывания (Q / E, Player.lean)
		_player.eye_camera().rotation = Vector3(-_nod, 0.0, _turn_roll - sway * deg_to_rad(run_bob_roll)
			- _player.lean * deg_to_rad(_player.lean_roll)) + camera_kick
	return off


## Камера (в осях Player) не дальше стены: сфера от середины груди к глазам.
func _wall_clamp(eye: Vector3) -> Vector3:
	var chest := _player.to_local(skeleton.global_transform * skeleton.get_bone_global_pose(_bones["Chest"]).origin)
	var motion := eye - chest
	if motion.length_squared() < 1e-6:
		return eye
	var q := PhysicsShapeQueryParameters3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = camera_wall_radius
	q.shape = sphere
	q.transform = Transform3D(Basis(), _player.to_global(chest))
	q.motion = _player.global_basis * motion
	q.collision_mask = _player.collision_mask
	q.exclude = [_player.get_rid()]
	var hit := get_world_3d().direct_space_state.cast_motion(q)
	# Прижимается и отпускает плавно (запас — радиус сферы)
	var free: float = 1.0 if hit.is_empty() else hit[0]
	var s := SaintBody._spring(_clamp, _clamp_v, free, 26.0, 1.0, _delta)
	_clamp = clampf(s[0], 0.0, 1.0)
	_clamp_v = s[1]
	return chest + motion * _clamp


## Ступня встала. Слышно (и шумит для святых) — как раньше: шагом каждый шаг, на бегу прямо и в приседе — через один;
## при повороте на месте — раз в TURN_STEP градусов; подшаг после остановки — тихий.
func _on_planted(_foot: int, _force: float) -> void:
	if _world_vel.length() > 0.2:
		_turned = 0.0
		# На бегу вперёд и в приседе всегда звучал один шаг из двух (вторая нога клипа не доходила до порога), а назад
		# и на крутом повороте — оба. Так и оставлено: шум для святых прежний
		var half: bool = _crouched or (_weights["run"] > 0.5 and absf(_yaw_vel) < deg_to_rad(90.0))
		_muted = half and not _muted and _stepped
		_stepped = true
		if _muted:
			return
	elif _turned > deg_to_rad(TURN_STEP):
		_turned -= deg_to_rad(TURN_STEP)
	else:
		_stepped = false
		return
	foot_down.emit()


## Повернуть кость в пространстве скелета (вокруг её начала), дети едут вместе с ней.
func _rotate_global(bone: int, rot: Basis) -> void:
	var g := skeleton.get_bone_global_pose(bone).basis.orthonormalized()
	var parent := skeleton.get_bone_parent(bone)
	var pb := skeleton.get_bone_global_pose(parent).basis.orthonormalized() if parent >= 0 else Basis()
	skeleton.set_bone_pose_rotation(bone, (pb.inverse() * rot.orthonormalized() * g).get_rotation_quaternion())


## Базис по направлению «вперёд» f и «вверх» u.
func _frame(f: Vector3, u: Vector3) -> Basis:
	var z := -f.normalized()
	var x := u.cross(z).normalized()
	return Basis(x, z.cross(x), z)
