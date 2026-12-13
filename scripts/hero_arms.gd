extends Node3D
## Руки героя (CLAUDE.md §8) — кости модели hero (скелет Mixamo), поверх мокап-анимации тела (hero_body.gd).
## Двухзвенный IK от плеча до кисти: RightUpperArm → RightLowerArm → RightHand (у левой так же).
## Правая держит светильник снизу: ладонь горизонтально под дном, запястье прямое (пальцы — по направлению
## предплечья), кончики пальцев чуть подогнуты к глине. Локоть согнут ~90–100°.
## Место светильника задаётся от груди (кость Chest, в осях тела): lamp_offset — обычно (перед грудью, чуть
## вправо, на высоте нижних рёбер; глядя прямо огонёк и носик — в правом нижнем углу кадра), lamp_offset_run —
## на бегу, lamp_offset_wall — стена перед лицом. Светильник догоняет это место пружиной (lamp_spring,
## lamp_damping) — качается вместе с телом, с инерцией, без рывков руки; держится ровно (масло не льётся).
## F — достать / убрать: рука плавно уходит из позы анимации к светильнику и обратно, пока анимация идёт,
## повторное нажатие игнорируется. Левая свободна — машет так, как в анимации (на бегу локоть согнут сильнее —
## кисть заходит в кадр снизу слева); у стены прижимается к телу.
## Сам IK — модификатор скелета (_ArmIK): он работает после анимации и после позвоночника (hero_body.gd).
## Старые руки — hero_arms_proc.gd.
## Этап 5: левая держит взятый предмет слева внизу в кадре, зеркально светильнику (set_left_holding: камень и
## черепок — в ладони, кувшин — за горло; предмет жёстко сидит в кисти — left_grip), бросает — кости левой руки
## берутся из анимации throw_left (set_arm_anim, время ведёт HeroHands); схватили — обе руки перед лицом
## (set_struggle: поза hold_off + IK к точкам перед камерой с дрожью).

## Светильник достали (true) или убрали (false). Срабатывает в начале анимации.
signal lamp_changed(out: bool)

## Длительность анимации «достать / убрать», с.
@export var lamp_anim_time := 0.45
## Как далеко перед камерой искать стену, м.
@export var wall_check_distance := 0.7
## Стена ближе этого — руки начинают подтягиваться; ближе wall_pull_full — подтянуты полностью.
@export var wall_pull_start := 0.6
@export var wall_pull_full := 0.25
@export var body_path: NodePath = ^"../../../Body"
@export var lamp_path: NodePath = ^"../../../Body/OilLamp"

@export_group("Светильник")
## Где светильник (середина дна) относительно груди, м: x — вправо, y — вверх, z — назад (вперёд — минус).
@export var lamp_offset := Vector3(0.15, 0.23, -0.43)
## На бегу (корпус наклонён вперёд — светильник выше по груди).
@export var lamp_offset_run := Vector3(0.22, 0.4, -0.36)
## В приседе.
@export var lamp_offset_crouch := Vector3(0.24, 0.02, -0.5)
## Взгляд в пол: светильник ближе к телу и ниже — остаётся в кадре целиком (доля — по наклону взгляда,
## от look_down_from до look_down_full, град).
@export var lamp_offset_down := Vector3(0.17, 0.0, -0.3)
@export var look_down_from := 25.0
@export var look_down_full := 65.0
## Стена перед лицом — к груди.
@export var lamp_offset_wall := Vector3(0.1, 0.1, -0.19)
## Носик повёрнут влево от «вперёд», град.
@export var lamp_yaw := 8.0
## Пружина: собственная частота, рад/с (больше — жёстче), и затухание (1 — без перелёта).
@export var lamp_spring := 14.0
@export var lamp_damping := 0.55

@export_group("Кисть")
## Ладонь под светильником: середина дна — на столько вперёд по пальцам от запястья и над осью кисти, м.
@export var palm_forward := 0.065
@export var palm_up := 0.016
## Пальцы — по предплечью (запястье прямое) плюс столько влево, град.
@export var fingers_yaw := 0.0
## Сгиб пальцев («варежка» — указательный палец модели), град: кончики подогнуты к глине снизу.
@export var finger_curl := 19.0
## Свободная кисть (светильник убран, в левой пусто): пальцы чуть согнуты, град.
@export var free_curl := 14.0
## На бегу левый локоть сгибается сильнее, град, а кисть выше и впереди, чем в анимации, м (в осях тела):
## рука работает, как у бегущего, и на махе вперёд заходит в кадр снизу слева.
@export var left_run_flex := 30.0
@export var left_run_lift := Vector3(0.0, 0.1, -0.08)

## Левая кисть у стены: от груди (кость UpperChest) в осях тела, м.
const LEFT_PRESSED := Vector3(-0.13, -0.33, -0.16)
@export_group("Предмет в левой")
## Левая держит предмет: кисть от груди (в осях груди, как светильник) — зеркально светильнику, чуть ниже.
@export var left_hold_offset := Vector3(-0.23, 0.18, -0.42)
## На бегу, в приседе, глядя в пол, у стены.
@export var left_hold_offset_run := Vector3(-0.24, 0.34, -0.36)
@export var left_hold_offset_crouch := Vector3(-0.24, -0.02, -0.48)
@export var left_hold_offset_down := Vector3(-0.24, -0.04, -0.3)
@export var left_hold_offset_wall := Vector3(-0.16, 0.05, -0.2)
## Кисть догоняет своё место с такой жёсткостью, 1/с (качается с телом без рывков).
@export var left_hold_smooth := 16.0
## Сгиб пальцев, град: в ладони (камень, черепок) и вокруг горла кувшина.
@export var left_curl_palm := 20.0
@export var left_curl_neck := 70.0

@export_group("")
## Схватили: кисти перед камерой (в осях камеры), м.
@export var struggle_left := Vector3(-0.13, -0.1, -0.32)
@export var struggle_right := Vector3(0.13, -0.12, -0.3)
@export var struggle_shake := 0.035

## В руке ли светильник. Сохранять — через GameState.lamp_out (это делает Player).
var lamp_out := true
## Насколько поднят светильник: 0 — убран, 1 — в руке.
var raise := 1.0

var _tween: Tween
var _pull := 0.0
var _run := 0.0
var _hand_geo: Basis
var _probe := SphereShape3D.new()
var _ik: _ArmIK
var _bones := {}
var _chest_rest: Basis
## Светильник в осях Player: положение, скорость пружины.
var _lamp_pos := Vector3.ZERO
var _lamp_vel := Vector3.ZERO
var _lamp_ready := false
## Направление предплечья правой руки (в осях Player, по горизонтали) — пальцы по нему.
var _forearm := Vector3.FORWARD
var _hold := 0.0
var _hold_target := 0.0
## Как держит: "palm" — в ладони, "neck" — за горло (тогда _hold_neck = [высота горла, радиус], _hold_h — толщина предмета).
var _hold_grip := "palm"
var _hold_neck := Vector2(0.3, 0.05)
## Поворот предмета в руке вокруг вертикали (рад) и как он стоит в мире, пока его просто держат (не бросают):
## ровно, горлом вверх — даже если рука чуть не дотянулась до цели IK.
var _hold_yaw := 0.0
var _hold_level := Basis()
var _hold_level_w := 0.0
var _hold_h := 0.05
var _left_geo: Basis
## Предмет относительно кости левой кисти (жёстко в кисти — и в замахе, и в броске).
var _left_item := Transform3D()
var _left_grip := Transform3D()
var _left_nodes: Array = []
var _hold_pos := Vector3.ZERO
var _hold_ready := false
## Анимация поверх костей руки: [имя, время, вес, сторона ("Left" / "Right" / "Both")].
var _arm_anim := ["", 0.0, 0.0, "Left"]
var _anim_tracks := {}
var _struggle := 0.0
var _struggle_target := 0.0
var _struggle_t := 0.0

@onready var _camera: Camera3D = get_parent()
@onready var _body: HeroBody = get_node(body_path)
@onready var _lamp: Node3D = get_node(lamp_path)
@onready var _player: Player = owner as Player


## Модификатор скелета: вызывает руки после того, как анимация и позвоночник поставили позу.
class _ArmIK:
	extends SkeletonModifier3D
	var arms: Node

	func _process_modification_with_delta(delta: float) -> void:
		arms._apply(delta)


func _ready() -> void:
	_probe.radius = 0.12
	var skel := _body.skeleton
	for side in ["Left", "Right"]:
		for b in ["UpperArm", "LowerArm", "Hand", "IndexProximal", "IndexIntermediate", "IndexDistal"]:
			_bones[side + b] = skel.find_bone(side + b)
	for side in ["Left", "Right"]:
		_bones[side + "Shoulder"] = skel.find_bone(side + "Shoulder")
	for b in ["Chest", "UpperChest"]:
		_bones[b] = skel.find_bone(b)
	_chest_rest = skel.get_bone_global_rest(_bones["Chest"]).basis.orthonormalized()
	# Оси кисти по геометрии модели (оси костей после ретаргета — от Т-позы, а модель в A-позе):
	# пальцы — к указательному пальцу, ладонь в позе покоя смотрит к бедру (+X у правой руки).
	var hand := _bones["RightHand"] as int
	var fingers_l := skel.get_bone_rest(_bones["RightIndexProximal"]).origin.normalized()
	var palm_l := skel.get_bone_global_rest(hand).basis.inverse() * Vector3.RIGHT
	_hand_geo = _frame(fingers_l, palm_l)
	# Левая — зеркально: ладонь в позе покоя смотрит к бедру (−X)
	var lhand := _bones["LeftHand"] as int
	_left_geo = _frame(skel.get_bone_rest(_bones["LeftIndexProximal"]).origin.normalized(),
		skel.get_bone_global_rest(lhand).basis.inverse() * Vector3.LEFT)
	_ik = _ArmIK.new()
	_ik.name = "ArmIK"
	_ik.arms = self
	skel.add_child(_ik)


func is_busy() -> bool:
	return _tween != null and _tween.is_running()


## Достать / убрать. Возвращает false, если анимация ещё идёт.
func toggle_lamp() -> bool:
	if is_busy():
		return false
	set_lamp_out(not lamp_out)
	return true


func set_lamp_out(out: bool, instant: bool = false) -> void:
	lamp_out = out
	var target := 1.0 if out else 0.0
	if instant:
		raise = target
	else:
		_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_tween.tween_property(self, "raise", target, lamp_anim_time)
	lamp_changed.emit(out)


## Левая держит предмет (HeroHands; как — data/props.gd: hold). grip: "palm" — лежит в ладони (thickness — его
## толщина, м), "neck" — кувшин за горло (neck — [высота горла над дном, радиус горла], м); yaw — поворот предмета
## вокруг вертикали, °: куда смотрит ручка.
func set_left_holding(on: bool, grip := "palm", thickness := 0.05, neck := Vector2(0.3, 0.05), yaw := 0.0) -> void:
	_hold_target = 1.0 if on else 0.0
	if on:
		_hold_grip = grip
		_hold_h = thickness
		_hold_neck = neck
		_hold_yaw = deg_to_rad(yaw)


## Кости руки side ("Left", "Right", "Both") — из анимации anim_name в момент time с весом weight (0 — выкл).
func set_arm_anim(anim_name: String, time: float, weight: float, side := "Left") -> void:
	_arm_anim = [anim_name, time, weight, side]


## Схватили: обе руки перед лицом, отталкивают (true) / отпустили (false).
func set_struggle(on: bool) -> void:
	_struggle_target = 1.0 if on else 0.0


## Где предмет в левой кисти (в мире): жёстко в кисти, как его взяли (ладонь снизу или кулак на горле).
## Считается в проходе IK (_apply): вне его кости стоят в позе анимации, без IK.
func left_grip() -> Transform3D:
	return _left_grip


## Картинки предмета в левой руке (HeroHands): ставятся в кисть в том же проходе IK, без отставания на кадр.
## Несколько (черепки) — стопкой.
func set_left_items(nodes: Array) -> void:
	_left_nodes = nodes


func _process(delta: float) -> void:
	_hold = move_toward(_hold, _hold_target, delta / 0.3)
	_struggle = move_toward(_struggle, _struggle_target, delta / 0.2)
	_struggle_t += delta
	_pull = lerpf(_pull, _wall_pull(), 1.0 - exp(-10.0 * delta))
	var running := _player != null and _player.move_mode == Player.MoveMode.RUN
	_run = lerpf(_run, 1.0 if running else 0.0, 1.0 - exp(-5.0 * delta))
	_lamp.visible = raise > 0.02
	_lamp.intensity = raise


## Кисть относительно светильника: ладонь горизонтально под дном, пальцы — на fingers_rel (рад) левее носика.
func _hand_from_lamp(fingers_rel := 0.0) -> Transform3D:
	var fingers := Basis(Vector3.UP, fingers_rel) * Vector3.FORWARD
	var palm := Vector3.UP
	var hand_basis := _frame(fingers, palm) * _hand_geo.inverse()
	var wrist := -fingers * palm_forward - palm * palm_up + fingers.cross(palm) * 0.012
	return Transform3D(hand_basis, wrist)


## Поза рук поверх анимации (из модификатора скелета).
func _apply(delta: float) -> void:
	var skel := _body.skeleton
	var to_skel := skel.global_transform.affine_inverse()
	var body_basis := to_skel.basis * _body.global_basis

	# Место светильника: от груди, в осях тела, повёрнутых так же, как грудь (анимация + скрутка + наклон):
	# рука растёт из груди — наклонился, и светильник ушёл вперёд и вниз.
	var chest := skel.get_bone_global_pose(_bones["Chest"])
	var chest_rot := chest.basis.orthonormalized() * _chest_rest.inverse()
	var frame := chest_rot * body_basis
	var crouch_w := clampf(_body.weight("crouch_walk") + _body.weight("crouch_idle"), 0.0, 1.0)
	if crouch_w > 0.0:
		# В приседе грудь в анимациях сильно наклонена и повёрнута (crouch_walk — почти на 50° вправо),
		# а светильник держат перед собой ровно: оси тела + доля скрутки взгляда, что ушла в позвоночник
		var up := (body_basis * Vector3.UP).normalized()
		var spine_twist := 0.0
		for t: float in HeroBody.TWIST_SPINE:
			spine_twist += t
		var level := Basis(up, _body.twist * spine_twist) * body_basis
		frame = Basis(frame.get_rotation_quaternion().slerp(level.get_rotation_quaternion(), crouch_w))
	# Взгляд в пол: светильник и предмет в левой — ближе к телу и ниже, чтобы оставались в кадре
	var down := smoothstep(deg_to_rad(look_down_from), deg_to_rad(look_down_full), -_player.get_pitch())
	var offset := lamp_offset.lerp(lamp_offset_run, _run).lerp(lamp_offset_crouch, crouch_w) \
		.lerp(lamp_offset_down, down).lerp(lamp_offset_wall, _pull)
	var target_world := skel.global_transform * (chest.origin + frame * offset)
	var target := _player.to_local(target_world)
	if not _lamp_ready:
		_lamp_pos = target
		_lamp_vel = Vector3.ZERO
		_lamp_ready = true
	# Пружина (полунеявный Эйлер, шагами не длиннее 1/120 с)
	var steps := ceili(delta * 120.0)
	var dt := delta / maxf(steps, 1)
	for i in steps:
		var acc := (target - _lamp_pos) * lamp_spring * lamp_spring - _lamp_vel * 2.0 * lamp_damping * lamp_spring
		_lamp_vel += acc * dt
		_lamp_pos += _lamp_vel * dt
	# Держится ровно: только поворот вокруг вертикали — куда смотрит грудь, носик чуть влево
	var fwd := skel.global_transform.basis * (frame * Vector3.FORWARD)
	var yaw := atan2(-fwd.x, -fwd.z) + deg_to_rad(lamp_yaw)
	var lamp_xf := Transform3D(Basis(Vector3.UP, yaw), _player.to_global(_lamp_pos))
	# Запястье прямое: пальцы по предплечью (с прошлого кадра), относительно носика
	var fa_world := _player.global_basis * _forearm
	var fingers_rel := wrapf(atan2(-fa_world.x, -fa_world.z) - yaw + deg_to_rad(fingers_yaw), -PI, PI)
	fingers_rel = clampf(fingers_rel, deg_to_rad(-60.0), deg_to_rad(60.0))
	var hand_from_lamp := _hand_from_lamp(fingers_rel)

	# Правая: от позы анимации к светильнику
	if raise > 0.001:
		var held := to_skel * lamp_xf * hand_from_lamp
		var pole := body_basis * Vector3(0.8, -1.0, 0.35)
		_solve_arm("Right", held, pole, false, raise)
		var fa := skel.get_bone_global_pose(_bones["RightHand"]).origin - skel.get_bone_global_pose(_bones["RightLowerArm"]).origin
		var fa_p := _player.global_basis.inverse() * (skel.global_basis * fa)
		fa_p.y = 0.0
		if fa_p.length() > 0.02:
			_forearm = _forearm.slerp(fa_p.normalized(), 1.0 - exp(-12.0 * delta))

	# Левая на бегу: локоть согнут сильнее
	var run_w := _body.weight("run") + _body.weight("run_back") * 0.5
	if run_w > 0.01 and _pull < 0.99:
		var w := run_w * (1.0 - _pull)
		_flex("Left", left_run_flex * w)
		var lh := skel.get_bone_global_pose(_bones["LeftHand"])
		# Вперёд-вверх сильнее на махе вперёд: насколько кисть уже впереди плеча
		var sh := skel.get_bone_global_pose(_bones["LeftUpperArm"]).origin
		var ahead := clampf(-(body_basis.inverse() * (lh.origin - sh)).z / 0.25 + 0.5, 0.0, 1.0)
		var lift := body_basis * (left_run_lift * (0.4 + 0.6 * ahead))
		_solve_arm("Left", Transform3D(lh.basis, lh.origin + lift), body_basis * Vector3(-0.6, -1.0, 0.4), true, w)

	# Левая: у стены прижимается к телу
	if _pull > 0.001:
		var uc := skel.get_bone_global_pose(_bones["UpperChest"]).origin
		var left := Transform3D(Basis(), uc + body_basis * LEFT_PRESSED)
		_solve_arm("Left", left, body_basis * Vector3(-0.6, -1.0, 0.4), true, _pull)

	# Левая держит предмет: слева внизу в кадре, зеркально светильнику (от груди, в тех же осях)
	var throw_w: float = _arm_anim[2] if _arm_anim[0] != "" else 0.0
	var hold_w := _hold * (1.0 - throw_w) * (1.0 - _struggle)
	if _hold > 0.001:
		var ho := left_hold_offset.lerp(left_hold_offset_run, _run).lerp(left_hold_offset_crouch, crouch_w) \
			.lerp(left_hold_offset_down, down).lerp(left_hold_offset_wall, _pull)
		var hp_local := _player.to_local(skel.global_transform * (chest.origin + frame * ho))
		if not _hold_ready:
			_hold_pos = hp_local
			_hold_ready = true
		_hold_pos = _hold_pos.lerp(hp_local, 1.0 - exp(-left_hold_smooth * delta))
		var hp := to_skel * _player.to_global(_hold_pos)
		# Оси «ровно»: вверх — мировой верх, вперёд — куда смотрит грудь (по горизонтали)
		var up_s := (to_skel.basis * Vector3.UP).normalized()
		var fwd_s := frame * Vector3.FORWARD
		fwd_s = (fwd_s - up_s * fwd_s.dot(up_s)).normalized()
		var right_s := fwd_s.cross(up_s)
		var level := Basis(right_s, up_s, -fwd_s)
		var fingers: Vector3
		var palm: Vector3
		var item: Vector3
		if _hold_grip == "neck":
			# Кулак на горле: ладонь смотрит внутрь (вправо), пальцы — вперёд и чуть вверх, кувшин висит ровно
			fingers = (fwd_s + right_s * 0.25 + up_s * 0.3).normalized()
			palm = (right_s - fwd_s * 0.2 + up_s * 0.1).normalized()
			item = hp + fingers * palm_forward * 0.9 + palm * (_hold_neck.y + 0.012) - up_s * _hold_neck.x
		else:
			# В ладони: ладонь вверх, пальцы вперёд и чуть внутрь; низ предмета (меш «посажен» низом на 0) — на ладони
			fingers = (fwd_s + right_s * 0.35).normalized()
			palm = up_s
			item = hp + fingers * palm_forward + palm * palm_up
		var hand_b := _frame(fingers, palm) * _left_geo.inverse()
		var item_b := level * Basis(Vector3.UP, _hold_yaw)
		_left_item = Transform3D(hand_b, hp).affine_inverse() * Transform3D(item_b, item)
		_hold_level = (skel.global_transform.basis * item_b).orthonormalized()
		_hold_level_w = hold_w
		if hold_w > 0.001:
			_solve_arm("Left", Transform3D(hand_b, hp), body_basis * Vector3(-0.8, -1.0, 0.35), false, hold_w)
	else:
		_hold_ready = false
		_hold_level_w = 0.0

	# Пальцы — своя поза, не из анимации (в ходьбе и беге не шевелятся): правая — у светильника, левая — у предмета
	_curl("Right", lerpf(free_curl, finger_curl, raise))
	_curl("Left", lerpf(free_curl, left_curl_neck if _hold_grip == "neck" else left_curl_palm, _hold))

	# Бросок: кости руки — из анимации (кадр ведёт HeroHands)
	if throw_w > 0.001:
		_apply_arm_anim(_arm_anim[0], _arm_anim[1], throw_w, _arm_anim[3])

	# Схватили: руки перед лицом (поза hold_off), кисти — к точкам перед камерой, дрожат
	if _struggle > 0.001:
		_apply_arm_anim("hold_off", fmod(_struggle_t, 4.7), _struggle, "Both")
		var cam_xf := to_skel * _camera.global_transform
		var j := Vector3(sin(_struggle_t * 23.0), sin(_struggle_t * 31.0 + 1.0), sin(_struggle_t * 17.0)) * struggle_shake
		var lt := cam_xf * (struggle_left + j)
		var rt := cam_xf * (struggle_right - j)
		var lhb := skel.get_bone_global_pose(_bones["LeftHand"]).basis
		var rhb := skel.get_bone_global_pose(_bones["RightHand"]).basis
		_solve_arm("Left", Transform3D(lhb, lt), body_basis * Vector3(-0.8, -1.0, 0.2), true, _struggle)
		_solve_arm("Right", Transform3D(rhb, rt), body_basis * Vector3(0.8, -1.0, 0.2), true, _struggle)

	# Предмет — в настоящей левой кисти (и в замахе, и в броске)
	_left_grip = skel.global_transform * skel.get_bone_global_pose(_bones["LeftHand"]) * _left_item
	if _hold_level_w > 0.001:
		# Просто держит — предмет стоит ровно (кувшин горлом вверх), точка хвата остаётся в кисти
		var grip := _left_grip * Vector3(0.0, _hold_neck.x if _hold_grip == "neck" else 0.0, 0.0)
		var b := _left_grip.basis.orthonormalized().slerp(_hold_level, _hold_level_w)
		_left_grip = Transform3D(b, grip - b * Vector3(0.0, _hold_neck.x if _hold_grip == "neck" else 0.0, 0.0))
	for i in _left_nodes.size():
		var n: Node3D = _left_nodes[i]
		if is_instance_valid(n):
			n.global_transform = _left_grip * Transform3D(Basis(Vector3.UP, i * 0.9), Vector3(0.0, i * 0.02, 0.0))

	# Светильник лежит в настоящей кисти, даже если рука не дотянулась
	var hand := skel.get_bone_global_pose(_bones["RightHand"])
	_lamp.global_transform = skel.global_transform * hand * hand_from_lamp.affine_inverse()


## 1 — стена вплотную перед камерой, 0 — далеко.
func _wall_pull() -> float:
	var player := owner as CollisionObject3D
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _probe
	q.transform = Transform3D(Basis(), _camera.global_position)
	q.motion = -_camera.global_basis.z * wall_check_distance
	q.collision_mask = player.collision_mask
	q.exclude = [player.get_rid()]
	var hit := get_world_3d().direct_space_state.cast_motion(q)
	var dist := hit[0] * wall_check_distance
	return 1.0 - smoothstep(wall_pull_full, wall_pull_start, dist)


## Двухзвенный IK в пространстве скелета: плечо → локоть → запястье. pole — куда смотрит локоть.
## Кости поворачиваются по кратчайшей дуге от позы анимации (без лишнего скручивания).
## hand_follows — кисть едет вместе с предплечьем, иначе берёт поворот из target.
## weight — доля IK поверх позы анимации (0 — анимация, 1 — IK).
func _solve_arm(side: String, target: Transform3D, pole: Vector3, hand_follows: bool, weight: float) -> void:
	var skel := _body.skeleton
	var ua: int = _bones[side + "UpperArm"]
	var fa: int = _bones[side + "LowerArm"]
	var hb: int = _bones[side + "Hand"]
	var a := skel.get_bone_rest(fa).origin.length()
	var b := skel.get_bone_rest(hb).origin.length()
	var parent_g := skel.get_bone_global_pose(skel.get_bone_parent(ua))
	var ua_g := skel.get_bone_global_pose(ua)
	var fa_g := skel.get_bone_global_pose(fa)
	var hb_g := skel.get_bone_global_pose(hb)
	var shoulder := ua_g.origin
	var to_target := target.origin - shoulder
	var d := clampf(to_target.length(), 0.05, (a + b) * 0.999)
	var dir := to_target.normalized()
	var cos_a := clampf((a * a + d * d - b * b) / (2.0 * a * d), -1.0, 1.0)
	var out := (pole - dir * pole.dot(dir)).normalized()
	var elbow := shoulder + dir * a * cos_a + out * a * sqrt(1.0 - cos_a * cos_a)
	var wrist := shoulder + dir * d
	var ua_new := _turn(fa_g.origin - ua_g.origin, elbow - shoulder) * ua_g.basis.orthonormalized()
	var fa_cur := ua_new * ua_g.basis.orthonormalized().inverse() * fa_g.basis.orthonormalized()
	var fa_new := _turn(fa_cur * skel.get_bone_rest(hb).origin, wrist - elbow) * fa_cur
	var hb_new: Basis
	if hand_follows:
		hb_new = fa_new * fa_g.basis.orthonormalized().inverse() * hb_g.basis.orthonormalized()
	else:
		hb_new = target.basis.orthonormalized()
	# Смешать с анимацией и записать локальные повороты по цепочке
	ua_new = ua_g.basis.orthonormalized().slerp(ua_new, weight)
	fa_new = fa_g.basis.orthonormalized().slerp(fa_new, weight)
	hb_new = hb_g.basis.orthonormalized().slerp(hb_new, weight)
	skel.set_bone_pose_rotation(ua, (parent_g.basis.orthonormalized().inverse() * ua_new).get_rotation_quaternion())
	skel.set_bone_pose_rotation(fa, (ua_new.inverse() * fa_new).get_rotation_quaternion())
	skel.set_bone_pose_rotation(hb, (fa_new.inverse() * hb_new).get_rotation_quaternion())


## Поворот по кратчайшей дуге от направления from к to.
func _turn(from: Vector3, to: Vector3) -> Basis:
	var f := from.normalized()
	var t := to.normalized()
	if f.dot(t) > 0.99999:
		return Basis()
	if f.dot(t) < -0.9999:
		return Basis(f.cross(Vector3.UP).normalized(), PI)
	return Basis(Quaternion(f, t))


## Базис по двум направлениям: X — a, Y — h (без составляющей вдоль a).
func _frame(a: Vector3, h: Vector3) -> Basis:
	var x := a.normalized()
	var y := (h - x * h.dot(x)).normalized()
	return Basis(x, y, x.cross(y))


## Согнуть локоть сильнее на deg (в плоскости плечо — локоть — кисть).
func _flex(side: String, deg: float) -> void:
	var skel := _body.skeleton
	var ua := skel.get_bone_global_pose(_bones[side + "UpperArm"])
	var fa := skel.get_bone_global_pose(_bones[side + "LowerArm"])
	var hand := skel.get_bone_global_pose(_bones[side + "Hand"]).origin
	var upper := fa.origin - ua.origin
	var lower := hand - fa.origin
	var axis := upper.cross(lower)
	if axis.length() < 1e-4:
		return
	# Сгиб — поворот предплечья к плечу: от lower к -upper
	var rot := Basis(axis.normalized(), deg_to_rad(deg))
	var fa_new := rot * fa.basis.orthonormalized()
	skel.set_bone_pose_rotation(_bones[side + "LowerArm"], (ua.basis.orthonormalized().inverse() * fa_new).get_rotation_quaternion())


## Указательный палец («варежка» — вся кисть одним блоком) сгибается к ладони вокруг своей +X. Поза — от позы покоя
## модели, а не от кадра анимации: в мокапе ходьбы и бега пальцы шевелятся, а кисть со светильником или предметом
## должна держать хват (раньше сгиб добавлялся к кадру анимации — пальцы дёргались и заходили в глину).
func _curl(side: String, deg: float) -> void:
	var skel := _body.skeleton
	for b in ["IndexProximal", "IndexIntermediate", "IndexDistal"]:
		var i: int = _bones[side + b]
		var rest := skel.get_bone_rest(i).basis.get_rotation_quaternion()
		skel.set_bone_pose_rotation(i, rest * Quaternion(Vector3.RIGHT, deg_to_rad(deg / 3.0)))


## Повороты костей руки из анимации поверх текущей позы (с весом). side — "Left", "Right" или "Both".
func _apply_arm_anim(anim_name: String, time: float, weight: float, side: String) -> void:
	var skel := _body.skeleton
	var tracks: Dictionary = _anim_tracks.get(anim_name, {})
	if tracks.is_empty():
		var a := Anims.library().get_animation(anim_name)
		if a == null:
			return
		for i in a.get_track_count():
			if a.track_get_type(i) != Animation.TYPE_ROTATION_3D:
				continue
			var bone := skel.find_bone(String(a.track_get_path(i)).get_slice(":", 1))
			if bone >= 0:
				tracks[bone] = i
		_anim_tracks[anim_name] = tracks
	var a := Anims.library().get_animation(anim_name)
	var sides := ["Left", "Right"] if side == "Both" else [side]
	for sd in sides:
		for b in ["Shoulder", "UpperArm", "LowerArm", "Hand"]:
			var bone: int = _bones.get(sd + b, -1)
			if bone < 0 or not tracks.has(bone):
				continue
			var q := a.rotation_track_interpolate(tracks[bone], clampf(time, 0.0, a.length))
			skel.set_bone_pose_rotation(bone, skel.get_bone_pose_rotation(bone).slerp(q, weight))
