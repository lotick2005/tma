extends SceneTree
## Движение героя: на лист — 6 моментов подряд (слева направо), строки: со светильником, без него, с кувшином в левой;
## у каждой сверху — из глаз, снизу — со стороны (как камера клавиши 6).
## PART=stand|start|walk|run|stop|turn|strafe|back|crouch|sneak|stairs|down|ladder|look TAG=after
## xvfb-run -a <godot> --fixed-fps 60 --path . -s tools/tests/qa_hero_anim.gd → docs/qa/hero_anim/<часть>_<TAG>.jpg
## Без PART — все (части можно запускать одновременно). Ещё части для новых жестов: throw, pick, tremble. OUT — другая папка.
const W := 320
const H := 240
const ALL := ["stand", "start", "walk", "run", "stop", "turn", "strafe", "back", "crouch", "sneak", "stairs", "down",
	"ladder", "look", "throw", "pick", "tremble"]

var _out := _env("OUT", "docs/qa/hero_anim")
var stage
var hero
var side: Camera3D
## Откуда смотрит камера сбоку, в осях героя; и сдвиг цели.
var from := Vector3(-2.1, 0.35, -1.3)
var _shots: Array[Image] = []


static func _env(k: String, def: String) -> String:
	return OS.get_environment(k) if OS.get_environment(k) != "" else def


func _initialize() -> void:
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(_out)
	await process_frame
	var gs := root.get_node("GameState")
	gs.god_mode = false
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(W, H)
	for n: String in ALL:
		if _env("PART", n) != n:
			continue
		_shots.clear()
		for variant in ["lamp", "none", "item"]:
			seed(7)
			gs.has_lamp = true
			gs.lamp_out = variant != "none"
			stage = load("res://tools/tests/saint_stage.gd").new()
			root.add_child(stage)
			hero = load("res://scenes/actors/player.tscn").instantiate()
			stage.add_child(hero)
			hero.global_position = Vector3(0, 0.02, 8)
			side = Camera3D.new()
			side.fov = 42.0
			stage.add_child(side)
			if variant == "item":
				hero.hands().set_held("jug_small", 1)
			from = Vector3(-2.1, 0.35, -1.3)
			await _frames(30)
			# Первый кадр новой камеры пустой
			_snap()
			_shots.resize(_shots.size() - 2)
			await call("_" + n + ("_" if n in ["run", "look"] else ""))
			for a in ["move_forward", "move_back", "move_left", "move_right", "run"]:
				Input.action_release(a)
			stage.free()
		_sheet(n)
	quit()


## Кадр из глаз и кадр со стороны в один и тот же момент (мир между ними не двигается).
func _snap() -> void:
	RenderingServer.force_draw(false)
	var eye := root.get_texture().get_image()
	var c: Vector3 = hero.global_position + Vector3.UP * 0.85
	hero.set_head_visible(true)
	hero.get_node("Body")._head_visible = true
	hero.get_node("Body")._update_discard()
	side.global_position = c + hero.global_basis * from
	side.look_at(c)
	side.force_update_transform()
	side.current = true
	RenderingServer.force_draw(false)
	var far := root.get_texture().get_image()
	hero.eye_camera().current = true
	hero.get_node("Body").set_head_visible(false)
	for im: Image in [eye, far]:
		im.convert(Image.FORMAT_RGB8)
		_shots.append(im)


func _series(gap: int) -> void:
	for i in 6:
		await _frames(gap)
		_snap()


func _sheet(label: String) -> void:
	var sheet := Image.create(W * 6, H * 6, false, Image.FORMAT_RGB8)
	for i in _shots.size():
		@warning_ignore("integer_division")
		var v := i / 12
		var k := i % 12
		@warning_ignore("integer_division")
		sheet.blit_rect(_shots[i], Rect2i(0, 0, W, H), Vector2i(k / 2 * W, (v * 2 + k % 2) * H))
	sheet.save_jpg("%s/%s_%s.jpg" % [_out, label, _env("TAG", "after")], 0.82)
	print("снято ", label)


func _look(yaw: float, pitch: float) -> void:
	hero.set_look(deg_to_rad(yaw), deg_to_rad(pitch))


# ─── Движения ────────────────────────────────────────────────────────────────

func _stand() -> void:
	_look(0, -8)
	await _series(50)


func _start() -> void:
	_look(0, -30)
	Input.action_press("move_forward")
	await _series(5)


func _walk() -> void:
	_look(0, -8)
	Input.action_press("move_forward")
	await _frames(60)
	await _series(8)


func _run_() -> void:
	_look(0, -8)
	Input.action_press("move_forward")
	Input.action_press("run")
	await _frames(60)
	await _series(6)


func _stop() -> void:
	_look(0, -8)
	Input.action_press("move_forward")
	Input.action_press("run")
	await _frames(70)
	Input.action_release("move_forward")
	await _series(5)


func _turn() -> void:
	from = Vector3(0, 0.6, -2.5)
	for i in 6:
		for k in 10:
			hero.rotate_y(deg_to_rad(3.0))
			hero.get_node("Head").rotation.x = deg_to_rad(-45)
			await _frames(1)
		_snap()


func _strafe() -> void:
	from = Vector3(0, 0.4, -2.5)
	_look(0, -40)
	Input.action_press("move_left")
	await _frames(50)
	await _series(8)


func _back() -> void:
	_look(0, -40)
	Input.action_press("move_back")
	await _frames(50)
	await _series(8)


func _crouch() -> void:
	_look(0, -12)
	hero.crouch(true)
	await _series(8)


func _sneak() -> void:
	_look(0, -40)
	hero.crouch(true)
	await _frames(30)
	Input.action_press("move_forward")
	await _frames(50)
	await _series(12)


func _stairs() -> void:
	hero.global_position = Vector3(0, 0.02, -1.5)
	_look(0, -40)
	Input.action_press("move_forward")
	await _frames(55)
	await _series(9)


func _down() -> void:
	hero.global_position = Vector3(0, 1.65, -8.3)
	_look(180, -45)
	await _frames(20)
	Input.action_press("move_forward")
	await _frames(55)
	await _series(9)


func _ladder() -> void:
	hero.ladders = [{"foot": Vector3(0, 0, 6), "n": Vector3(0, 0, 1), "top": 6.0}]
	hero.global_position = Vector3(0, 0.02, 7.2)
	_look(0, -10)
	Input.action_press("move_forward")
	await _frames(40)
	await _series(9)


func _look_() -> void:
	_look(0, -70)
	Input.action_press("move_forward")
	await _frames(50)
	await _series(8)


# ─── Жесты (нового слоя) ─────────────────────────────────────────────────────

func _throw() -> void:
	hero.hands().set_held("stone_throw", 1)
	_look(0, -5)
	await _frames(30)
	hero.hands().start_throw()
	await _frames(40)
	_snap()
	hero.hands().release_throw()
	for i in 5:
		await _frames(5)
		_snap()


func _pick() -> void:
	_look(0, -35)
	hero.hands().drop_all()
	await _frames(30)
	if hero.hands().has_method("reach_for"):
		var m := MeshInstance3D.new()
		m.mesh = load("res://scripts/prop_library.gd").mesh("key")
		stage.add_child(m)
		m.global_position = hero.global_position + Vector3(-0.15, 0.7, -0.9)
		hero.hands().reach_for(m.global_position, m)
		m.free()
	await _series(4)


func _tremble() -> void:
	_look(0, -8)
	root.get_node("ThreatDirector").manual_threat = 1.0
	await _frames(100)
	await _series(3)
	root.get_node("ThreatDirector").manual_threat = 0.0
