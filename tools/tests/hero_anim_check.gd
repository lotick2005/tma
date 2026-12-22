extends SceneTree
## Движение героя (scripts/hero_body.gd, hero_legs.gd, hero_arms.gd):
## <godot> --headless --fixed-fps 60 --path . -s tools/tests/hero_anim_check.gd
## По готовой позе (после всех модификаторов), на площадке святых (saint_stage.gd), со светильником и кувшином:
##   — опорная стопа не уезжает по земле дальше 2 см и не висит над видимой ступенью;
##   — суставы не прыгают: поворот за кадр (1/60 с) и его изменение — до 20°;
##   — светильник не дальше 12° от вертикали; кисти не заходят в корпус, лицо и стены;
##   — камера не дёргается: её скорость относительно героя меняется плавно; взгляд — ровно тот, что задала мышь;
##   — шаг слышен в момент касания стопы, шагов за проход столько же, сколько было до слоя (STEPS).
## Части можно запускать одновременно: PART=walk|run|side|back|crouch|turn|stairs|wall|hands|cost (без него — всё).
const SLIP := 0.02
const HANG := 0.03
const TURN := 20.0
const TILT := 12.0
## Рывок камеры, м за кадр в квадрате: 0,9 см — «кивок» остановки с бега; щелчок на смене клипа виден с 2 см.
const CAM := 0.012
const CLEAR := 0.0
const PARTS := ["walk", "run", "side", "back", "crouch", "turn", "stairs", "wall", "hands", "cost"]
const BONES := ["Hips", "Spine", "Chest", "UpperChest", "Neck", "Head", "LeftUpperArm", "LeftLowerArm", "LeftHand",
	"RightUpperArm", "RightLowerArm", "RightHand", "LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "RightUpperLeg",
	"RightLowerLeg", "RightFoot"]
## Сколько шагов было слышно в тех же проходах до слоя (замер на прошлой версии) — шум для святых не меняется.
const STEPS := {"шагом": 16, "бегом": 18, "боком": 26, "назад": 23, "присед": 13, "поворот на месте": 6, "ступени": 24, "у стены": 6}
## Первый и последний шаг прохода могут попасть за его край.
const STEPS_OFF := 2

var stage
var hero
var body
var skel: Skeleton3D
var part := ""
var bad := 0
var steps := 0
var by_part := {}
var _from := [Vector3.INF, Vector3.INF]
var _down := [0, 0]
var _was := {}
var _turn := {}
var _cam := Vector3.INF
var _cam_v := Vector3.INF
var _worst := {}
var _legs


func _initialize() -> void:
	_run.call_deferred()


func _wait(n: int) -> void:
	for i in n:
		await process_frame


func _begin(at: Vector3, yaw := 0.0, item := "jug_small") -> void:
	seed(11)
	part = ""
	var gs := root.get_node("GameState")
	gs.god_mode = false
	gs.has_lamp = true
	gs.lamp_out = true
	stage = load("res://tools/tests/saint_stage.gd").new()
	root.add_child(stage)
	hero = load("res://scenes/actors/player.tscn").instantiate()
	stage.add_child(hero)
	hero.teleport(at, deg_to_rad(yaw))
	body = hero.get_node("Body")
	skel = body.skeleton
	_legs = body.get("legs")
	if item != "":
		hero.hands().set_held(item, 1)
	hero.footstep.connect(func(_m: int) -> void:
		steps += 1
		by_part[part] = by_part.get(part, 0) + 1)
	# Последний модификатор: руки готовы, поза окончательная
	skel.get_node("ArmIK").modification_processed.connect(_measure)
	_from = [Vector3.INF, Vector3.INF]
	_was.clear()
	_turn.clear()
	_cam = Vector3.INF
	_cam_v = Vector3.INF


func _keep(what: String, v: float) -> void:
	if v > _worst.get(what, [-INF])[0]:
		_worst[what] = [v, part]


func _measure() -> void:
	if part == "":
		return
	var to := skel.global_transform
	var space: PhysicsDirectSpaceState3D = stage.get_world_3d().direct_space_state
	for f in 2:
		var bone := skel.find_bone(["LeftToes", "RightToes"][f])
		var p: Vector3 = to * skel.get_bone_global_pose(bone).origin
		var rest := skel.get_bone_global_rest(bone).origin.y
		var g: float = load("res://scripts/foot_ground.gd").height(space, p, hero.global_position.y, [hero.get_rid()] as Array[RID])
		# До слоя состояния ступни нет — опора по высоте носка
		var on: bool = _legs.foot_state[f] == 0 and _legs.weight >= 1.0 if _legs else p.y - g < 0.055
		if not on:
			_from[f] = Vector3.INF
			_down[f] = 0
			continue
		if _from[f] == Vector3.INF:
			_from[f] = p
		_keep("slip", Vector2(p.x - _from[f].x, p.z - _from[f].z).length())
		# Первые 0,07 с ступня ещё мягко садится на землю
		_down[f] += 1
		if _down[f] >= 5:
			_keep("hang", absf(p.y - g - rest))
	var look: Basis = hero.global_basis.orthonormalized().inverse()
	for b: String in BONES:
		var i := skel.find_bone(b)
		# Таз — в мире; остальное — в осях тела (само тело за мышью крутится как целое), шея и голова — в осях взгляда
		var q := skel.get_bone_global_pose(i).basis.orthonormalized().get_rotation_quaternion()
		if b == "Hips" or b in ["Neck", "Head"]:
			q = to.basis.orthonormalized().get_rotation_quaternion() * q
		if b in ["Neck", "Head"]:
			q = look.get_rotation_quaternion() * q
		if _was.has(b):
			var d: Quaternion = q * (_was[b] as Quaternion).inverse()
			if d.w < 0.0:
				d = -d
			var step := d.get_axis() * rad_to_deg(d.get_angle()) if d.get_angle() > 1e-5 else Vector3.ZERO
			_keep("turn " + b, step.length())
			if step.length() > TURN and OS.get_environment("VERBOSE") != "":
				print("   %s %s %.0f° фаза %.2f ступни %s тело %s" % [part, b, step.length(), _legs.phase if _legs else 0.0,
					_legs.foot_state if _legs else [], hero.velocity])
			if _turn.has(b):
				_keep("jolt " + b, step.distance_to(_turn[b]))
			_turn[b] = step
		_was[b] = q
	# Светильник
	var lamp: Node3D = body.get_node("OilLamp")
	if lamp.visible:
		_keep("tilt", rad_to_deg(lamp.global_basis.y.normalized().angle_to(Vector3.UP)))
	# Кисти: корпус — от таза до шеи, эллипс 0,15 × 0,11 м в осях груди; лицо — шар 0,1 м; стены — шар 0,04 м
	var chest := to * skel.get_bone_global_pose(skel.find_bone("Chest"))
	var cb := chest.basis.orthonormalized() * skel.get_bone_global_rest(skel.find_bone("Chest")).basis.orthonormalized().inverse()
	var head := to * skel.get_bone_global_pose(skel.find_bone("Head")).origin + cb * Vector3(0, 0.1, 0.02)
	for side: String in ["Left", "Right"]:
		var wrist := to * skel.get_bone_global_pose(skel.find_bone(side + "Hand")).origin
		var tip := to * skel.get_bone_global_pose(skel.find_bone(side + "IndexIntermediate")).origin
		for p: Vector3 in [wrist, tip]:
			var l := cb.inverse() * (p - chest.origin)
			if l.y > -0.2 and l.y < 0.27:
				_keep("body", 1.0 - Vector2(l.x / 0.15, l.z / 0.11).length())
				if Vector2(l.x / 0.15, l.z / 0.11).length() < 0.98 and OS.get_environment("VERBOSE") != "":
					print("   %s %s тело %s ступни" % [part, side, l])
			_keep("face", 0.1 - p.distance_to(head))
		var q := PhysicsRayQueryParameters3D.create(hero.eye_camera().global_position, tip, 1, [hero.get_rid()])
		var hit := space.intersect_ray(q)
		if not hit.is_empty():
			_keep("wall", (hit.position as Vector3).distance_to(tip))
	# Камера: место относительно героя без его собственного хода (капсула двигается рывками физики)
	var c: Vector3 = hero.eye_camera().position + hero.get_node("Head").position
	# Выглядывание (Q / E) — ход камеры по кнопке, а не рывок
	c.x -= hero.lean * hero.lean_offset
	if _cam != Vector3.INF:
		var v := c - _cam
		if _cam_v != Vector3.INF:
			_keep("cam", v.distance_to(_cam_v))
			if v.distance_to(_cam_v) > CAM and OS.get_environment("VERBOSE") != "":
				print("   %s камера %s было %s ступни, взгляд %.0f" % [part, v, _cam_v, rad_to_deg(hero.global_rotation.y)])
		_cam_v = v
	_cam = c


func _end(label: String) -> void:
	part = ""
	var line := "%s: шагов %d" % [label, steps]
	if STEPS.has(label) and absi(STEPS[label] - steps) > STEPS_OFF:
		bad += 1
		line += " BAD (было %d)" % STEPS[label]
	if OS.get_environment("VERBOSE") != "":
		line += " %s" % by_part
	by_part.clear()
	steps = 0
	var joints := {"turn": [0.0, ""], "jolt": [0.0, ""]}
	for k: String in _worst:
		var what := k.get_slice(" ", 0)
		if joints.has(what) and _worst[k][0] > joints[what][0]:
			joints[what] = [_worst[k][0], _worst[k][1] + " " + k.get_slice(" ", 1)]
	_worst.merge(joints, true)
	for e: Array in [["slip", SLIP, 100.0, "см"], ["hang", HANG, 100.0, "см"], ["turn", TURN, 1.0, "°/кадр"], ["jolt", TURN, 1.0, "°"],
			["tilt", TILT, 1.0, "°"], ["body", CLEAR, 100.0, "%"], ["face", CLEAR, 100.0, "см"], ["wall", 0.01, 100.0, "см"],
			["cam", CAM, 100.0, "см"]]:
		if not _worst.has(e[0]):
			continue
		var w: Array = _worst[e[0]]
		var ok: bool = w[0] <= e[1]
		if not ok:
			bad += 1
		line += "\n   %s %-5s %.2f %s (%s)" % ["ok " if ok else "BAD", e[0], w[0] * e[2], e[3], w[1]]
	print(line)
	_worst.clear()
	for a in ["move_forward", "move_back", "move_left", "move_right", "run"]:
		Input.action_release(a)
	root.get_node("ThreatDirector").manual_threat = 0.0
	stage.free()


func _run() -> void:
	await process_frame
	for n: String in PARTS:
		if OS.get_environment("PART") in ["", n]:
			await call("_" + n + "_part")
	print("hero_anim_check: %s" % ("OK" if bad == 0 else "нарушений %d" % bad))
	quit(0 if bad == 0 else 1)


func _hold(actions: Array, frames: int, name: String) -> void:
	part = name
	for a: String in actions:
		Input.action_press(a)
	await _wait(frames)
	for a: String in actions:
		Input.action_release(a)


func _walk_part() -> void:
	for item: String in (["jug_small", ""] if OS.get_environment("VERBOSE") == "" else [""]):
		_begin(Vector3(6, 0.02, 14), 0.0, item)
		await _wait(60)
		await _hold(["move_forward"], 300, "шаг")
		await _hold([], 60, "остановка")
		for i in 4:
			await _hold(["move_forward"], 12 + i * 9, "короткий шаг")
			await _hold([], 25, "короткая остановка")
		_end("шагом" + ("" if item == "" else " с кувшином"))


func _run_part() -> void:
	for item: String in (["jug_small", ""] if OS.get_environment("VERBOSE") == "" else [""]):
		_begin(Vector3(6, 0.02, 26), 0.0, item)
		await _wait(60)
		await _hold(["move_forward", "run"], 200, "бег")
		await _hold([], 60, "остановка с бега")
		await _hold(["move_forward"], 60, "шаг перед бегом")
		await _hold(["move_forward", "run"], 80, "с шага на бег")
		await _hold(["move_forward"], 60, "с бега на шаг")
		part = "бег с поворотом, мышь"
		Input.action_press("move_forward")
		Input.action_press("run")
		for i in 90:
			hero.rotate_y(deg_to_rad(2.5 if i < 45 else -2.5))
			await _wait(1)
		_end("бегом" + ("" if item == "" else " с кувшином"))


func _side_part() -> void:
	_begin(Vector3(6, 0.02, 14))
	await _wait(60)
	await _hold(["move_left"], 150, "влево")
	await _hold(["move_right"], 150, "вправо")
	await _hold(["move_right", "move_forward"], 100, "вперёд-вправо")
	await _hold(["move_left", "move_forward"], 100, "вперёд-влево")
	await _hold(["move_left", "move_back"], 100, "назад-влево")
	await _hold([], 40, "остановка")
	_end("боком")


func _back_part() -> void:
	_begin(Vector3(6, 0.02, 4))
	await _wait(60)
	await _hold(["move_back"], 200, "назад")
	await _hold(["move_forward"], 90, "с назад на вперёд")
	await _hold(["move_back", "run"], 120, "назад бегом")
	await _hold([], 40, "остановка")
	_end("назад")


func _crouch_part() -> void:
	_begin(Vector3(6, 0.02, 14))
	await _wait(60)
	part = "присел"
	hero.crouch(true)
	await _wait(60)
	await _hold(["move_forward"], 240, "крадётся")
	await _hold([], 60, "замер в приседе")
	await _hold(["move_left"], 150, "крадётся вбок")
	await _hold(["move_back"], 150, "крадётся назад")
	part = "встал"
	hero.crouch(false)
	await _wait(60)
	part = "присел на ходу"
	Input.action_press("move_forward")
	await _wait(40)
	hero.crouch(true)
	await _wait(60)
	part = "встал на ходу"
	hero.crouch(false)
	await _wait(60)
	_end("присед")


func _turn_part() -> void:
	_begin(Vector3(6, 0.02, 14))
	await _wait(60)
	for e: Array in [["медленно, мышь", 1.5, 240], ["обратно, мышь", -3.0, 120], ["быстро, мышь", 7.0, 60]]:
		part = "поворот " + e[0]
		for i in int(e[2]):
			hero.rotate_y(deg_to_rad(e[1]))
			await _wait(1)
		await _wait(50)
	part = "рывок, мышь"
	for i in 6:
		hero.rotate_y(deg_to_rad(28.0))
		await _wait(1)
	await _wait(60)
	_end("поворот на месте")


func _stairs_part() -> void:
	_begin(Vector3(0, 0.02, -1.0))
	await _wait(60)
	await _hold(["move_forward"], 230, "вверх")
	hero.rotate_y(PI)
	body.snap()
	part = ""
	await _wait(60)
	_from = [Vector3.INF, Vector3.INF]
	_was.clear()
	_turn.clear()
	_cam = Vector3.INF
	_cam_v = Vector3.INF
	await _hold(["move_forward"], 230, "вниз")
	hero.crouch(true)
	await _wait(50)
	await _hold(["move_back"], 330, "вверх крадучись спиной")
	_end("ступени")


func _wall_part() -> void:
	_begin(Vector3(6, 0.02, 12))
	stage._box(Vector3(8, 3, 0.3), Vector3(6, 1.5, 10), true)
	stage._box(Vector3(0.3, 3, 8), Vector3(7.6, 1.5, 12), true)
	await _wait(60)
	await _hold(["move_forward"], 90, "в стену")
	await _hold(["move_right", "move_forward"], 120, "вдоль стены в угол")
	part = "разворот в углу, мышь"
	for i in 180:
		hero.rotate_y(deg_to_rad(2.0))
		await _wait(1)
	hero.crouch(true)
	await _wait(60)
	await _hold(["move_forward"], 60, "присел у стены")
	_end("у стены")


func _hands_part() -> void:
	for item: String in ["jug_small", "stone_throw"]:
		_begin(Vector3(6, 0.02, 14), 0.0, item)
		await _wait(60)
		part = "бросок"
		hero.hands().start_throw()
		await _wait(50)
		hero.hands().release_throw()
		await _wait(80)
		part = "бросок на ходу"
		hero.hands().set_held(item, 1)
		await _wait(30)
		Input.action_press("move_forward")
		hero.hands().start_throw()
		await _wait(30)
		hero.hands().release_throw()
		await _wait(80)
		Input.action_release("move_forward")
		if hero.hands().has_method("reach_for"):
			for p: Vector3 in [Vector3(-0.3, 0.1, -0.8), Vector3(0.2, 1.3, -0.7), Vector3(0.0, 0.4, -1.6)]:
				part = "жест %s" % p
				hero.hands().reach_for(hero.to_global(p))
				await _wait(45)
		part = "угроза"
		root.get_node("ThreatDirector").manual_threat = 1.0
		await _wait(150)
		part = "достать и убрать"
		hero.arms().toggle_lamp()
		await _wait(40)
		hero.arms().toggle_lamp()
		await _wait(40)
		part = "выглянул"
		await _hold(["lean_left"], 30, "выглянул")
		await _wait(30)
		_end("руки, " + item)


## Цена на кадр: время модификаторов скелета (тело, ноги, руки) на ходу.
func _cost_part() -> void:
	_begin(Vector3(6, 0.02, 26))
	await _wait(60)
	Input.action_press("move_forward")
	await _wait(30)
	if body.get("cost_usec") != null:
		body.cost_usec = 0
		hero.arms().cost_usec = 0
		await _wait(300)
		print("слой на кадр: тело и ноги %.3f мс, руки %.3f мс" % [body.cost_usec / 300000.0, hero.arms().cost_usec / 300000.0])
	_end("цена")
