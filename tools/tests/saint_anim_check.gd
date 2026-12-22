extends SceneTree
## Движение святых (scripts/saint_body.gd): <godot> --headless --fixed-fps 60 --path . -s tools/tests/saint_anim_check.gd
## По готовой позе (после всех модификаторов) на каждой модели и в каждом состоянии:
##   — ступня, пока она в опоре, уезжает по земле не дальше 2 см и не висит над ней (и не тонет);
##   — суставы не прыгают: поворот кости за кадр меняется плавно, корень не телепортируется.
enum { PRAY, WANDER, ALERT, INVESTIGATE, SEARCH, CHASE, CATCH, SCENE }

const SLIP := 0.02
const HANG := 0.03
## Поворот сустава за кадр (1/60 с), град, и насколько он может измениться от кадра к кадру.
## Чистый отрыв и удар стопы о землю дают 14–19°, щелчок виден с 25–30°; до слоя смена клипа давала до 140°.
const TURN := 20.0
const JOLT := 20.0
const BONES := ["Hips", "Spine", "Chest", "UpperChest", "Neck", "Head", "LeftUpperArm", "LeftLowerArm", "RightUpperArm",
	"RightLowerArm", "LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "RightUpperLeg", "RightLowerLeg", "RightFoot"]

var stage
var s
var skel: Skeleton3D
var part := ""
var bad := 0
var _from := [Vector3.INF, Vector3.INF]
var _down := [0, 0]
var _was := {}
var _turn := {}
var _root := Vector3.INF
var _worst := {}


func _initialize() -> void:
	_run.call_deferred()


func _wait(n: int) -> void:
	for i in n:
		await process_frame


func _start(model: String, at: Vector3, yaw := 0.0) -> void:
	seed(11)
	stage = load("res://tools/tests/saint_stage.gd").new()
	root.add_child(stage)
	var cam := Camera3D.new()
	stage.add_child(cam)
	cam.position = at + Vector3(2, 1.5, -2)
	cam.current = true
	s = stage.saint(at, yaw, model)
	skel = s.character.skeleton
	s.body.modification_processed.connect(func() -> void: cam.position = s.global_position + Vector3(2, 1.5, -2); _measure())
	_from = [Vector3.INF, Vector3.INF]
	_was.clear()
	_turn.clear()
	_root = Vector3.INF


func _keep(what: String, v: float, where := "") -> void:
	if v > _worst.get(what, [-1.0])[0]:
		_worst[what] = [v, where]


func _measure() -> void:
	if part == "":
		return
	var to := skel.global_transform
	var space: PhysicsDirectSpaceState3D = stage.get_world_3d().direct_space_state
	for f in 2:
		if s.body.foot_state[f] != 0 or not s.body._steps.standing or s.body._legs_w < 1.0:
			_from[f] = Vector3.INF
			_down[f] = 0
			continue
		var bone := skel.find_bone(["LeftToes", "RightToes"][f])
		var p: Vector3 = to * skel.get_bone_global_pose(bone).origin
		if _from[f] == Vector3.INF:
			_from[f] = p
		_keep("slip", Vector2(p.x - _from[f].x, p.z - _from[f].z).length(), part)
		var g: float = load("res://scripts/foot_ground.gd").height(space, p, s.global_position.y, [s.get_rid()] as Array[RID])
		# Первые 0,07 с ступня ещё мягко садится на землю
		_down[f] += 1
		if _down[f] < 5:
			continue
		_keep("hang", absf(p.y - g - skel.get_bone_global_rest(bone).origin.y), part)
	for b: String in BONES:
		var i := skel.find_bone(b)
		var q := (to.basis.orthonormalized() * skel.get_bone_global_pose(i).basis.orthonormalized()).get_rotation_quaternion()
		if _was.has(b):
			var d: Quaternion = q * (_was[b] as Quaternion).inverse()
			if d.w < 0.0:
				d = -d
			var step := d.get_axis() * rad_to_deg(d.get_angle()) if d.get_angle() > 1e-5 else Vector3.ZERO
			_keep("turn", step.length(), part + " " + b)
			if _turn.has(b):
				_keep("jolt", step.distance_to(_turn[b]), part + " " + b)
			_turn[b] = step
		_was[b] = q
	var r := to * skel.get_bone_global_pose(1).origin
	if _root != Vector3.INF:
		_keep("root", r.distance_to(_root), part)
	_root = r


func _end(model: String) -> void:
	part = ""
	var line := model
	for e: Array in [["slip", SLIP, 100.0, "см"], ["hang", HANG, 100.0, "см"], ["turn", TURN, 1.0, "°/кадр"], ["jolt", JOLT, 1.0, "°"],
			["root", 0.13, 100.0, "см/кадр"]]:
		var w: Array = _worst.get(e[0], [0.0, ""])
		var ok: bool = w[0] <= e[1]
		if not ok:
			bad += 1
		line += "\n   %s %-5s %.2f %s (%s)" % ["ok " if ok else "BAD", e[0], w[0] * e[2], e[3], w[1]]
	print(line)
	_worst.clear()
	stage.free()


func _go(to: Vector3) -> void:
	s.patrol.assign([to])
	s._enter(WANDER)
	s._timer = 0.0


## Можно по частям, параллельно: PART=walk|turn_part|chase|stairs|grab, MODEL=saint_a|saint_b|saint_c (без них — всё).
func _run() -> void:
	await process_frame
	for model: String in ["saint_a", "saint_b", "saint_c"]:
		if OS.get_environment("MODEL") not in ["", model]:
			continue
		for n: String in ["walk", "turn_part", "chase", "stairs", "grab"]:
			if OS.get_environment("PART") in ["", n]:
				await call("_" + n, model)
	print("saint_anim_check: %s" % ("OK" if bad == 0 else "нарушений %d" % bad))
	quit(0 if bad == 0 else 1)


func _walk(model: String) -> void:
	for gait in 2:
		_start(model, Vector3(0, 0.02, 10))
		s.body.set_gait(gait)
		await _wait(30)
		part = "старт и шаг"
		_go(Vector3(0, 0, 4))
		await _wait(420)
		part = "остановка"
		s._timer = 99.0
		await _wait(90)
		part = "шаг"
		_go(Vector3(5, 0, 4))
		await _wait(130)
		part = "услышал на ходу"
		s.hear(s.global_position + Vector3(1.0, 0, 7))
		await _wait(200)
		part = "идёт на шум"
		await _wait(240)
		part = "ищет"
		await _wait(240)
		_end("%s, походка %d" % [model, gait])


func _turn_part(model: String) -> void:
	_start(model, Vector3(0, 0.02, 4))
	await _wait(60)
	part = "поворот на месте"
	s.home_yaw = deg_to_rad(150)
	await _wait(200)
	s.home_yaw = deg_to_rad(-60)
	await _wait(200)
	_end(model + ", поворот")


func _chase(model: String) -> void:
	_start(model, Vector3(-6, 0.02, 20))
	await _wait(30)
	part = "погоня"
	s._target = Vector3(-6, 0, -14)
	s._enter(CHASE)
	s._lose = 6.0
	await _wait(330)
	part = "погоня в поворот"
	s._target = Vector3(-14, 0, 6)
	s._lose = 3.0
	await _wait(150)
	_end(model + ", погоня")


func _stairs(model: String) -> void:
	_start(model, Vector3(0, 0.02, -1.5))
	await _wait(30)
	part = "вверх"
	_go(Vector3(0, 1.6, -9))
	await _wait(780)
	part = "вниз"
	_go(Vector3(0, 0, 1))
	await _wait(840)
	_end(model + ", ступени")


func _grab(model: String) -> void:
	_start(model, Vector3(-6, 0.02, 6))
	var p: Node3D = load("res://scenes/actors/player.tscn").instantiate()
	stage.add_child(p)
	p.global_position = Vector3(-6, 0.02, 2)
	p.locked = true
	s._player = p
	await _wait(30)
	part = "хват"
	s._target = p.global_position
	s._enter(CHASE)
	while s.global_position.distance_to(p.global_position) > 0.85:
		await process_frame
	s._enter(CATCH)
	await _wait(45)
	var neck := p.global_position + Vector3.UP * 1.42
	for h: String in ["LeftHand", "RightHand"]:
		# Основание пальцев: запястье остаётся перед грудью, иначе ладонь прошла бы насквозь
		var at: Vector3 = s.body._frame * s.body._at[skel.get_bone_children(skel.find_bone(h))[0]]
		var d := Vector2(at.x - neck.x, at.z - neck.z).length() + maxf(neck.y - 0.3 - at.y, 0.0)
		var ok := d < 0.2
		bad += 0 if ok else 1
		print("   %s кисть до груди или шеи героя %.2f м" % ["ok " if ok else "BAD", d])
	_end(model + ", хват")
