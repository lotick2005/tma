extends Node3D
## Руки героя (CLAUDE.md §8) — кости модели hero (скелет Mixamo), поверх мокап-анимации тела (hero_body.gd).
## Двухзвенный IK от плеча до кисти: RightUpperArm → RightLowerArm → RightHand (у левой так же).
## Правая держит светильник снизу: ладонь горизонтально под дном, запястье прямое (пальцы — по направлению
## предплечья), кончики пальцев чуть подогнуты к глине. Локоть согнут ~90–100°.
## Место светильника задаётся от груди (кость Chest, в осях тела): lamp_offset — обычно (перед грудью, чуть
## вправо, на высоте нижних рёбер; глядя прямо огонёк и носик — в правом нижнем углу кадра), lamp_offset_run —
## на бегу (прижат к груди), lamp_offset_wall — стена перед лицом. Светильник догоняет это место пружиной
## (lamp_spring, lamp_damping) в осях мира, а не взгляда: на повороте отстаёт, при остановке уходит вперёд, на каждом
## шаге проседает; держится почти ровно (масло не льётся). Стоя рука дышит, после бега ходит с дыханием, при угрозе
## дрожит, в укрытии замирает у груди (_life).
## Жесты (reach): левая коротко тянется к вещи — взял, открыл, прочёл; игра от жеста не ждёт ничего.
## Последний проход каждого кадра (_finish): кисти не заходят в корпус и стены, суставы не прыгают.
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
## На бегу: ближе к груди, бережёт огонь.
@export var lamp_offset_run := Vector3(0.16, 0.35, -0.43)
## В приседе.
@export var lamp_offset_crouch := Vector3(0.22, 0.08, -0.5)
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

## В укрытии (затаился): прижат.
@export var lamp_offset_hide := Vector3(0.14, 0.08, -0.33)

@export_group("Жизнь рук")
## Общая сила инерции (ползунок «Инерция рук»): 0 — руки едут вместе с грудью, 1 — как задумано.
@export_range(0.0, 2.0) var inertia := 1.0
## Отставание не больше этого, м, и какая доля ускорения тела толкает руку (остановился — рука ушла вперёд).
@export var lag_limit := 0.1
@export var accel_push := 0.4
## Каждый шаг рука проседает: толчок вниз, м/с (бег — в полную силу, шаг — вполовину).
@export var step_dip := 0.3
## Мах рукой в такт шагам, м: вверх и вперёд-назад.
@export var swing_up := 0.01
@export var swing_forward := 0.028
## Наклон светильника от инерции — не больше, град.
@export var lamp_tilt := 7.0
## Стоя рука плывёт: дыхание и усталость, м.
@export var idle_drift := 0.006
## После долгого бега руки ходят с дыханием, м.
@export var tired_heave := 0.02
## Дрожь светильника при высокой угрозе: сила (ползунок «Дрожь светильника») и размах, м.
@export_range(0.0, 2.0) var tremble := 1.0
@export var tremble_size := 0.003
## Суставы рук поворачиваются не быстрее, град/с.
@export var joint_speed := 1020.0
## Жест левой к вещи, с: дотянуться, взять, вернуться.
@export var reach_times := Vector3(0.12, 0.04, 0.17)

## Взгляд ушёл от груди дальше этого, град., — руки тянутся за ним.
@export var look_free := 14.0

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

## Полуоси корпуса, куда кистям нельзя, м (ширина, толщина), и зазор до стены за кончиками пальцев.
const BODY_HALF := Vector2(0.175, 0.13)
const BODY_SOFT := 1.35
const WALL_GAP := 0.03
## Левая кисть у стены: от груди (кость UpperChest) в осях тела, м.
const LEFT_PRESSED := Vector3(-0.13, -0.33, -0.16)
@export_group("Предмет в левой")
## Левая держит предмет: кисть от груди (в осях груди, как светильник) — зеркально светильнику, чуть ниже.
@export var left_hold_offset := Vector3(-0.23, 0.18, -0.42)
## На бегу, в приседе, глядя в пол, у стены.
@export var left_hold_offset_run := Vector3(-0.2, 0.29, -0.44)
@export var left_hold_offset_crouch := Vector3(-0.24, -0.02, -0.48)
@export var left_hold_offset_down := Vector3(-0.24, -0.04, -0.3)
@export var left_hold_offset_wall := Vector3(-0.16, 0.05, -0.2)
## Кисть догоняет своё место с такой жёсткостью, 1/с (качается с телом без рывков).
@export var left_hold_smooth := 16.0
## Тяжёлое (от heavy_mass, кг — кувшин) тянет руку вниз, м, и качается: частота и затухание пружины.
@export var heavy_mass := 1.0
@export var heavy_sag := Vector3(0.02, -0.035, 0.03)
@export var heavy_spring := 9.0
@export var heavy_damping := 0.32
## Кувшин качается на руке, как на верёвке, до стольких град.
@export var heavy_tilt := 13.0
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
## Светильник от ног героя в осях мира: положение, скорость пружины.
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
var _hold_vel := Vector3.ZERO
var _hold_heavy := 0.0
var _hold_ready := false
## Анимация поверх костей руки: [имя, время, вес, сторона ("Left" / "Right" / "Both")].
var _arm_anim := ["", 0.0, 0.0, "Left"]
var _anim_tracks := {}
var _struggle := 0.0
var _struggle_target := 0.0
var _struggle_t := 0.0
## Жизнь рук: время, усталость после бега, затаился, дрожь.
var _t := 0.0
var _tired := 0.0
var _hide := 0.0
var _shiver := 0.0
var _noise := FastNoiseLite.new()
## Свободные руки: отставание от поворота и качание от разгона, рад (x — вперёд-назад, y — вокруг вертикали).
var _loose := Vector2.ZERO
var _loose_v := Vector2.ZERO
var _chest_yaw := INF
var _chest_mean := Vector3.INF
## Жест левой: {at, t, node (картинка вещи), from (где лежала), lamp}.
var _reach := {}
## Катсцена из глаз героя (прорыв): кисти ведёт сценарий, поверх всего остального. "Left" / "Right" →
## {at — запястье, dir — куда пальцы, palm — куда ладонь (всё в мире), w — вес 0…1, curl — сгиб пальцев, °}.
var script_hands := {}
var _rung := Vector3.INF
var _rung_w := 0.0
## Повороты костей рук прошлого кадра (в осях скелета) — для _finish.
var _was := {}
## Время модификатора, мкс (замер — tools/tests/hero_anim_check.gd).
var cost_usec := 0

@onready var _camera: Camera3D = get_parent()
@onready var _body: HeroBody = get_node(body_path)
@onready var _lamp: Node3D = get_node(lamp_path)
@onready var _player: Player = owner as Player


## Модификатор скелета: вызывает руки после того, как анимация и позвоночник поставили позу.
class _ArmIK:
	extends SkeletonModifier3D
	var arms: Node

	func _process_modification_with_delta(delta: float) -> void:
		var t := Time.get_ticks_usec()
		arms._apply(delta)
		arms.cost_usec += Time.get_ticks_usec() - t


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
	_noise.frequency = 0.35
	_body.legs.planted.connect(func(_f: int, force: float) -> void:
		_lamp_vel.y -= step_dip * force
		_hold_vel.y -= step_dip * force)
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
## вокруг вертикали, °: куда смотрит ручка; mass — кг: тяжёлое тянет руку вниз.
func set_left_holding(on: bool, grip := "palm", thickness := 0.05, neck := Vector2(0.3, 0.05), yaw := 0.0, mass := 0.2) -> void:
	_hold_target = 1.0 if on else 0.0
	_hold_heavy = 1.0 if on and mass >= heavy_mass else 0.0
	if on:
		_hold_grip = grip
		_hold_h = thickness
		_hold_neck = neck
		_hold_yaw = deg_to_rad(yaw)


## Кости руки side ("Left", "Right", "Both") — из анимации anim_name в момент time с весом weight (0 — выкл).
func set_arm_anim(anim_name: String, time: float, weight: float, side := "Left") -> void:
	_arm_anim = [anim_name, time, weight, side]


## Жест: левая тянется к точке at (мир) и возвращается, всего reach_times. node — картинка вещи: лежит, где лежала,
## пока рука не дошла, потом едет в кисти и исчезает; held — вещь остаётся в левой (from — где лежала); lamp — это
## светильник: левая подаёт его правой; touching — рука уже там (игра стояла на паузе — записка).
func reach(at: Vector3, node: Node3D = null, held := false, from := Transform3D(), lamp := false, touching := false) -> void:
	_drop_reach()
	_reach = {"at": at, "t": reach_times.x if touching else 0.0, "node": node, "held": held, "lamp": lamp,
		"from": node.global_transform if node else from}


func is_reaching() -> bool:
	return not _reach.is_empty()


func _drop_reach() -> void:
	if _reach.get("node") and is_instance_valid(_reach.node):
		_reach.node.queue_free()
	_reach = {}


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
	_hold = move_toward(_hold, _hold_target, delta / 0.25)
	_struggle = move_toward(_struggle, _struggle_target, delta / 0.2)
	_struggle_t += delta
	_pull = lerpf(_pull, _wall_pull() if script_hands.is_empty() else 0.0, 1.0 - exp(-10.0 * delta))
	var running := _player != null and _player.move_mode == Player.MoveMode.RUN
	_run = lerpf(_run, 1.0 if running else 0.0, 1.0 - exp(-5.0 * delta))
	var given: bool = _reach.get("lamp", false)
	_lamp.visible = raise > 0.02 or given
	_lamp.intensity = maxf(raise, 0.7) if given else raise
	_live(delta)


## Состояние героя по рукам: устал, прячется, боится.
func _live(delta: float) -> void:
	_t += delta
	var threat := ThreatDirector.threat
	var spent := 1.0 - _player.stamina / maxf(_player.stamina_max, 0.1)
	_tired = lerpf(_tired, smoothstep(0.35, 0.9, spent) * (1.0 - _run), 1.0 - exp(-2.5 * delta))
	var hidden := _player.cover != null or _player.nook != "" or (_player.is_crouched() and _body.still > 0.9 and threat > 0.3)
	_hide = lerpf(_hide, 1.0 if hidden else 0.0, 1.0 - exp(-7.0 * delta))
	_shiver = lerpf(_shiver, smoothstep(0.45, 0.95, threat) * tremble, 1.0 - exp(-4.0 * delta))


## Сдвиг руки в осях груди (x — вправо, y — вверх, z — назад): мах в такт шагам, дыхание, усталость. side: 1 — правая.
func _life(side: float) -> Vector3:
	var move := clampf(_body.legs.vel.length() / 2.0, 0.0, 1.0) * (1.0 - _body.still)
	var a := TAU * _body.legs.phase
	# Правая идёт вперёд с левой ногой
	var out := Vector3(0.0, -cos(2.0 * a) * swing_up, -cos(a) * side * swing_forward) * move * inertia
	var calm := _body.still * (1.0 - 0.9 * _hide)
	out.y += sin(_t * TAU / maxf(_body.breath_period, 0.5)) * idle_drift * 0.7 * calm
	out += Vector3(_noise.get_noise_2d(_t, side * 10.0), _noise.get_noise_2d(_t, side * 20.0) - 0.15,
		_noise.get_noise_2d(_t, side * 30.0)) * idle_drift * 1.8 * calm
	var gasp := sin(_t * TAU * 1.15)
	out += Vector3(0.0, gasp, 0.35 * gasp) * tired_heave * _tired * (1.0 - 0.6 * _hide)
	return out


## Мелкая дрожь, м.
func _shake() -> Vector3:
	return Vector3(sin(_t * 57.0) + 0.6 * sin(_t * 83.0 + 1.0), sin(_t * 71.0 + 2.0) + 0.5 * sin(_t * 49.0),
		0.6 * sin(_t * 63.0 + 4.0)) * tremble_size * 0.6 * _shiver * (1.0 - 0.75 * _hide)


## Пружина руки: место от ног героя в осях мира. Отставание — до lag_limit, сила — inertia. Возвращает [место, скорость,
## что показать].
func _hang(pos: Vector3, vel: Vector3, to: Vector3, omega: float, damp: float, delta: float) -> Array:
	var steps := ceili(delta * 120.0)
	var dt := delta / maxf(steps, 1)
	var push := -_body.legs.accel * accel_push
	for i in steps:
		vel += ((to - pos) * omega * omega - vel * 2.0 * damp * omega + push) * dt
		pos += vel * dt
	var lag := pos - to
	if lag.length() > lag_limit * 2.0:
		lag = lag.limit_length(lag_limit * 2.0)
		pos = to + lag
	var l := lag.length()
	var shown := lag * (lag_limit * tanh(l * inertia / lag_limit) / l) if l > 1e-5 else Vector3.ZERO
	return [pos, vel, shown]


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
	# Грудь на бегу ходит вперёд-назад — светильник держится за её среднее место
	_chest_mean = chest.origin if _chest_mean == Vector3.INF else _chest_mean.lerp(chest.origin, 1.0 - exp(-delta * 3.5))
	var root := chest.origin.lerp(_chest_mean, 0.75 * _run)
	if _run > 0.001:
		# На бегу грудь крутится сильно — светильник от этого почти не ходит, остаётся перед грудью и в кадре
		var flat := Basis((body_basis * Vector3.UP).normalized(), _body.twist * 0.5) * body_basis
		frame = Basis(frame.get_rotation_quaternion().slerp(flat.get_rotation_quaternion(), 0.8 * _run))
	# Обернулся далеко — руки тянутся за взглядом: корпус ещё догоняет, а светильник уже светит туда
	var ff := frame * Vector3.FORWARD
	var bf := body_basis * Vector3.FORWARD
	var up_b := (body_basis * Vector3.UP).normalized()
	var off := wrapf(_body.twist - (bf - up_b * bf.dot(up_b)).signed_angle_to(ff - up_b * ff.dot(up_b), up_b), -PI, PI)
	var after := signf(off) * minf(maxf(absf(off) - deg_to_rad(look_free), 0.0) * 0.85, deg_to_rad(55.0)) * (1.0 - _run)
	frame = Basis(up_b, after) * frame
	_swing_free(delta, body_basis)
	# Взгляд в пол: светильник и предмет в левой — ближе к телу и ниже, чтобы оставались в кадре
	var down := smoothstep(deg_to_rad(look_down_from), deg_to_rad(look_down_full), -_player.get_pitch())
	var offset := lamp_offset.lerp(lamp_offset_run, _run).lerp(lamp_offset_crouch, crouch_w) \
		.lerp(lamp_offset_hide, _hide * 0.8).lerp(lamp_offset_down, down).lerp(lamp_offset_wall, _pull)
	var feet := _player.global_position
	var target := skel.global_transform * (root + frame * (offset + _life(1.0))) - feet
	if not _lamp_ready or _lamp_pos.distance_to(target) > 1.0:
		_lamp_pos = target
		_lamp_vel = Vector3.ZERO
		_lamp_ready = true
		_hold_ready = false
	var h := _hang(_lamp_pos, _lamp_vel, target, lamp_spring, lamp_damping, delta)
	_lamp_pos = h[0]
	_lamp_vel = h[1]
	var lag: Vector3 = h[2]
	var shake := _shake()
	# Держится почти ровно: поворот — куда смотрит грудь, носик чуть влево; от инерции чуть клонится
	var fwd := skel.global_transform.basis * (frame * Vector3.FORWARD)
	var yaw := atan2(-fwd.x, -fwd.z) + deg_to_rad(lamp_yaw)
	var tilt := Vector3(lag.x, 0.0, lag.z) / maxf(lag_limit, 0.001) * deg_to_rad(lamp_tilt) + shake * 3.0
	tilt.y = 0.0
	var lean := Basis(Vector3.UP.cross(tilt).normalized(), tilt.length()) if tilt.length() > 1e-4 else Basis()
	var lamp_xf := Transform3D(lean * Basis(Vector3.UP, yaw), feet + target + lag + shake)
	# Огонёк отклоняется против движения
	_lamp.wind = _player.velocity + _lamp_vel
	# Запястье прямое: пальцы по предплечью (с прошлого кадра), относительно носика
	var fa_world := _player.global_basis * _forearm
	var fingers_rel := wrapf(atan2(-fa_world.x, -fa_world.z) - yaw + deg_to_rad(fingers_yaw), -PI, PI)
	fingers_rel = clampf(fingers_rel, deg_to_rad(-60.0), deg_to_rad(60.0))
	var hand_from_lamp := _hand_from_lamp(fingers_rel)

	# Правая: от позы анимации к светильнику (ладонь поднимается раньше руки — светильник на ней ровно)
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
		_flex("Left", left_run_flex * w, 115.0)
		var lh := skel.get_bone_global_pose(_bones["LeftHand"])
		# Вперёд-вверх сильнее на махе вперёд: насколько кисть уже впереди плеча
		var sh := skel.get_bone_global_pose(_bones["LeftUpperArm"]).origin
		var ahead := clampf(-(body_basis.inverse() * (lh.origin - sh)).z / 0.25 + 0.5, 0.0, 1.0)
		var lift := body_basis * (left_run_lift * (0.4 + 0.6 * ahead))
		var el := skel.get_bone_global_pose(_bones["LeftLowerArm"]).origin
		_solve_arm("Left", Transform3D(lh.basis, lh.origin + lift), (el - (sh + lh.origin) * 0.5).normalized() + body_basis * Vector3(-0.1, -0.2, 0.1), true, w)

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
		ho += heavy_sag * _hold_heavy * (1.0 - _pull)
		var to := skel.global_transform * (root + frame * (ho + _life(-1.0) * (1.0 + 0.6 * _hold_heavy))) - feet
		if not _hold_ready:
			_hold_pos = to
			_hold_vel = Vector3.ZERO
			_hold_ready = true
		var hh := _hang(_hold_pos, _hold_vel, to, lerpf(left_hold_smooth, heavy_spring, _hold_heavy),
			lerpf(0.65, heavy_damping, _hold_heavy), delta)
		_hold_pos = hh[0]
		_hold_vel = hh[1]
		var hold_lag: Vector3 = hh[2]
		var hp := to_skel * (feet + to + hold_lag + shake * 0.7)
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
		if _hold_grip == "neck":
			# Кувшин висит: дно отстаёт от руки
			var sw := Vector3(hold_lag.x, 0.0, hold_lag.z) / maxf(lag_limit, 0.001) * deg_to_rad(heavy_tilt) * (0.4 + 0.6 * _hold_heavy)
			if sw.length() > 1e-4:
				_hold_level = Basis(Vector3.UP.cross(sw).normalized(), -sw.length()) * _hold_level
		_hold_level_w = hold_w
		if hold_w > 0.001:
			_solve_arm("Left", Transform3D(hand_b, hp), body_basis * Vector3(-0.8, -1.0, 0.35), false, hold_w)
	else:
		_hold_ready = false
		_hold_level_w = 0.0

	_climb_hand(delta, to_skel, body_basis)
	_reach_hand(delta, to_skel, body_basis)

	# Пальцы — своя поза, не из анимации (в ходьбе и беге не шевелятся): правая — у светильника, левая — у предмета
	_curl("Right", lerpf(free_curl, finger_curl, raise))
	_curl("Left", lerpf(free_curl, left_curl_neck if _hold_grip == "neck" else left_curl_palm, _hold))
	for side: String in script_hands:
		_script_hand(side, script_hands[side], to_skel, body_basis)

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

	_finish(delta, to_skel, chest, chest_rot)

	# Предмет — в настоящей левой кисти (и в замахе, и в броске)
	_left_grip = skel.global_transform * skel.get_bone_global_pose(_bones["LeftHand"]) * _left_item
	if _hold_level_w > 0.001:
		# Просто держит — предмет стоит ровно (кувшин горлом вверх), точка хвата остаётся в кисти
		var grip := _left_grip * Vector3(0.0, _hold_neck.x if _hold_grip == "neck" else 0.0, 0.0)
		var b := _left_grip.basis.orthonormalized().slerp(_hold_level, _hold_level_w)
		_left_grip = Transform3D(b, grip - b * Vector3(0.0, _hold_neck.x if _hold_grip == "neck" else 0.0, 0.0))
	# Только что взятое: лежит, где лежало, пока рука не дошла, потом — в кисти
	var taken := 1.0
	if not _reach.is_empty():
		taken = smoothstep(reach_times.x - 0.02, reach_times.x + reach_times.y + 0.05, _reach.t)
	for i in _left_nodes.size():
		var n: Node3D = _left_nodes[i]
		if is_instance_valid(n):
			var at := _left_grip * Transform3D(Basis(Vector3.UP, i * 0.9), Vector3(0.0, i * 0.02, 0.0))
			if taken < 1.0 and _reach.held and i == _left_nodes.size() - 1:
				at = (_reach.from as Transform3D).orthonormalized().interpolate_with(at, taken)
			n.global_transform = at
	var palm := skel.global_transform * skel.get_bone_global_pose(_bones["LeftHand"]) * (_left_geo * Vector3(palm_forward, 0.03, 0.0))
	if _reach.get("node") and is_instance_valid(_reach.node):
		var from: Transform3D = _reach.from
		_reach.node.global_transform = Transform3D(from.basis, from.origin.lerp(palm, taken))
	# Светильник лежит в настоящей кисти, даже если рука не дотянулась, и стоит ровно
	var hand := skel.global_transform * skel.get_bone_global_pose(_bones["RightHand"])
	var in_hand := hand * hand_from_lamp.affine_inverse()
	in_hand = Transform3D(lamp_xf.basis, hand * (_hand_geo * Vector3(palm_forward, palm_up, 0.0)))
	if _reach.get("lamp", false):
		# Левая подняла и подаёт правой
		var total := reach_times.x + reach_times.y + reach_times.z
		var over := smoothstep(reach_times.x + reach_times.y, total, _reach.t)
		var src: Transform3D = _reach.from
		in_hand = Transform3D(src.basis.orthonormalized().slerp(lamp_xf.basis, taken),
			src.origin.lerp(palm.lerp(in_hand.origin, over), taken))
	_lamp.global_transform = in_hand
	if not _reach.is_empty() and _reach.t >= reach_times.x + reach_times.y + reach_times.z:
		_drop_reach()


## Свободная рука не приклеена к груди: на повороте отстаёт, при разгоне остаётся сзади, при остановке уходит вперёд.
func _swing_free(delta: float, body_basis: Basis) -> void:
	var skel := _body.skeleton
	var chest := skel.global_basis * skel.get_bone_global_pose(_bones["Chest"]).basis.orthonormalized() * _chest_rest.inverse()
	var yaw := atan2(chest.z.x, chest.z.z)
	var turn := wrapf(yaw - _chest_yaw, -PI, PI) / maxf(delta, 1e-3) if _chest_yaw != INF else 0.0
	_chest_yaw = yaw
	var acc := (_body.global_basis.inverse() * _body.legs.accel).z
	var s := SaintBody._spring(_loose, _loose_v, Vector2(acc * 0.013, clampf(-turn * 0.05, -0.4, 0.4)), 9.0, 0.42, delta)
	_loose = (s[0] as Vector2).clamp(Vector2(-0.35, -0.45), Vector2(0.35, 0.45))
	_loose_v = s[1]
	var up := (body_basis * Vector3.UP).normalized()
	var right := (body_basis * Vector3.RIGHT).normalized()
	var rot := Basis(up, _loose.y * inertia) * Basis(right, -_loose.x * inertia)
	for side: String in ["Left", "Right"]:
		_body._rotate_global(_bones[side + "UpperArm"], rot)


## На приставной лестнице свободная левая перехватывает перекладины.
func _climb_hand(delta: float, to_skel: Transform3D, body_basis: Basis) -> void:
	var lad := _player.climbing
	var on := not lad.is_empty() and _hold < 0.01 and _reach.is_empty()
	_rung_w = move_toward(_rung_w, 1.0 if on else 0.0, delta / 0.15)
	if on:
		var foot: Vector3 = lad.foot
		var n: Vector3 = lad.n
		var y := roundf((_player.global_position.y - foot.y + 1.25) / 0.6) * 0.6
		var d := Player.LADDER_FOOT * (1.0 - clampf(y / Player.LADDER_RISE, 0.0, 1.0)) + 0.05
		var at := foot + n * d - Vector3(-n.z, 0.0, n.x) * 0.16 + Vector3.UP * minf(y, float(lad.top) - foot.y + 0.3)
		_rung = at if _rung == Vector3.INF else _rung.lerp(at, 1.0 - exp(-13.0 * delta))
	elif _rung_w <= 0.0:
		_rung = Vector3.INF
		return
	if _rung != Vector3.INF:
		_solve_arm("Left", Transform3D(Basis(), to_skel * _rung), body_basis * Vector3(-0.8, -1.0, 0.35), true, _rung_w)


## Жест левой к вещи.
func _reach_hand(delta: float, to_skel: Transform3D, body_basis: Basis) -> void:
	if _reach.is_empty():
		return
	_reach.t += delta
	var back: float = reach_times.x + reach_times.y
	var w := smoothstep(0.0, reach_times.x, _reach.t) * (1.0 - smoothstep(back, back + reach_times.z, _reach.t))
	var skel := _body.skeleton
	var sh := skel.get_bone_global_pose(_bones["LeftUpperArm"]).origin
	var arm := skel.get_bone_rest(_bones["LeftLowerArm"]).origin.length() + skel.get_bone_rest(_bones["LeftHand"]).origin.length()
	var to := to_skel * (_reach.at as Vector3) - sh
	var dir := to.normalized()
	# Запястье не доходит до вещи на длину пальцев; далеко — просто протянул руку
	var wrist := sh + dir * clampf(to.length() - 0.1, 0.2, arm * 0.97)
	var palm := (body_basis * Vector3(0.6, -0.8, 0.0) + Vector3.UP * 0.2).normalized()
	_solve_arm("Left", Transform3D(_frame(dir, palm) * _left_geo.inverse(), wrist), body_basis * Vector3(-0.8, -1.0, 0.35), false, w)


## Кисть по сценарию катсцены.
func _script_hand(side: String, h: Dictionary, to_skel: Transform3D, body_basis: Basis) -> void:
	var w: float = h.w
	if w <= 0.001:
		return
	var geo := _left_geo if side == "Left" else _hand_geo
	var basis_to := _frame(to_skel.basis * (h.dir as Vector3), to_skel.basis * (h.palm as Vector3)) * geo.inverse()
	var pole := body_basis * Vector3(-0.8 if side == "Left" else 0.8, -0.9, 0.35)
	_solve_arm(side, Transform3D(basis_to, to_skel * (h.at as Vector3)), pole, false, w)
	_curl(side, lerpf(free_curl, h.get("curl", 45.0), w))


## Последний проход: кисти — снаружи корпуса и не в стене, суставы не прыгают за кадр.
func _finish(delta: float, to_skel: Transform3D, chest: Transform3D, chest_rot: Basis) -> void:
	var skel := _body.skeleton
	var space := get_world_3d().direct_space_state
	for side: String in ["Left", "Right"]:
		var hand: int = _bones[side + "Hand"]
		var tip_b: int = _bones[side + "IndexIntermediate"]
		for pass_i in 2:
			var g := skel.get_bone_global_pose(hand)
			var tip := skel.get_bone_global_pose(tip_b).origin
			var move := Vector3.ZERO
			if pass_i == 0:
				# Корпус — эллипс вокруг груди
				for p: Vector3 in [g.origin, tip]:
					var l := chest_rot.inverse() * (p - chest.origin)
					var tall := smoothstep(-0.36, -0.24, l.y) * (1.0 - smoothstep(0.27, 0.36, l.y))
					var e := Vector2(l.x / BODY_HALF.x, l.z / BODY_HALF.y)
					if tall > 0.0 and e.length() < BODY_SOFT:
						# Наружу — в свою сторону, в обход корпуса
						var o := (e + Vector2(-0.8 if side == "Right" else 0.8, 0.0)).normalized()
						o = o * lerpf(1.0, BODY_SOFT, e.length() / BODY_SOFT) - e
						var push := chest_rot * Vector3(o.x * BODY_HALF.x, 0.0, o.y * BODY_HALF.y) * tall
						if push.length() > move.length():
							move = push
			else:
				var from := skel.global_transform * chest.origin
				var far := skel.global_transform * tip
				var dir := (far - from).normalized()
				var q := PhysicsRayQueryParameters3D.create(from, far + dir * WALL_GAP, 1, [_player.get_rid()])
				var hit := space.intersect_ray(q)
				if not hit.is_empty():
					move = to_skel.basis * ((hit.position as Vector3) - far - dir * WALL_GAP)
			if move.length() > 1e-4:
				_solve_arm(side, Transform3D(g.basis, g.origin + move), skel.get_bone_global_pose(_bones[side + "LowerArm"]).origin
					- (skel.get_bone_global_pose(_bones[side + "UpperArm"]).origin + g.origin) * 0.5 + Vector3.DOWN * 0.05, false, 1.0)
		# Поворот каждой кости за кадр — не больше joint_speed
		var parent := skel.get_bone_global_pose(skel.get_bone_parent(_bones[side + "UpperArm"])).basis.get_rotation_quaternion()
		for b: String in ["UpperArm", "LowerArm", "Hand"]:
			var i: int = _bones[side + b]
			var g := (parent * skel.get_bone_pose_rotation(i)).normalized()
			if _was.has(i):
				var e := HeroLegs.ease_turn(_was[i][0], g, _was[i][1], deg_to_rad(joint_speed), delta)
				g = e[0]
				_was[i] = e
				skel.set_bone_pose_rotation(i, (parent.inverse() * g).normalized())
			else:
				_was[i] = [g, Vector3.ZERO]
			parent = g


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


## Согнуть локоть сильнее на deg, но не дальше most (в плоскости плечо — локоть — кисть).
func _flex(side: String, deg: float, most := 180.0) -> void:
	var skel := _body.skeleton
	var ua := skel.get_bone_global_pose(_bones[side + "UpperArm"])
	var fa := skel.get_bone_global_pose(_bones[side + "LowerArm"])
	var hand := skel.get_bone_global_pose(_bones[side + "Hand"]).origin
	var upper := fa.origin - ua.origin
	var lower := hand - fa.origin
	var axis := upper.cross(lower)
	if axis.length() < 1e-4:
		return
	# Согнут не сильнее most
	deg = minf(deg, maxf(most - rad_to_deg(upper.angle_to(lower)), 0.0))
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
