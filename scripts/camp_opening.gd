class_name CampOpening
extends Node3D
## Начало уровня 2 (этап 8, часть 2): чернота, звон и молоток, герой приходит в себя за гребнем холма, подползает к краю,
## катсцена data/cutscenes/crucifixion.gd, потом — сотник на кресте: подошёл, ПКМ, один вопрос из трёх, последние слова.
## Числа — OPENING в data/level_2_camp.gd. Крест и сотник — Crucified, святые у креста — CampSaint (потом ходят по лагерю).

const D := preload("res://data/level_2_camp.gd")
const CUTSCENE := "res://data/cutscenes/crucifixion.gd"
const MUFFLE := ["SFX", "Voices", "Ambience", "Angel"]

## Герой встал на холме, управление у игрока.
signal opened
## Спросил, сотник умер.
signal asked

var man: Crucified
var hammerer: CampSaint
var holder: CampSaint
## Герой ещё лежит за гребнем (уровень держит дальний туман).
var active := false
var done := false
var was_asked := false
var asking := false
## Какой удар по счёту (тест).
var strikes := 0

var _level: Level2Camp
var _player: Player
var _double: HeroProne
var _dim: OmniLight3D
var _hammer: Node3D
var _hammering := false
var _strike_t := 0.0
var _struck := false
var _rush := false
var _scream: SoundEmitter
var _groan_t := 3.0
var _list: MenuList
var _o: Dictionary = D.OPENING


func setup(level: Level2Camp, player: Player) -> void:
	_level = level
	_player = player
	man = Crucified.new()
	man.name = "Crucified"
	man.position = level.on_ground(_o.cross)
	man.rotation.y = deg_to_rad(_o.cross_yaw)
	add_child(man)
	var front := -man.global_basis.z
	var right := man.global_basis.x
	hammerer = level.spawn_saint(0, _around(_o.hammer, front, right), man.rotation.y + deg_to_rad(_o.hammer[2]), [], Saint.State.SCENE)
	holder = level.spawn_saint(1, _around(_o.hold, front, right), man.rotation.y + deg_to_rad(_o.hold[2]), [], Saint.State.SCENE)
	hammerer.hold_clip("hammer_feet", "silent")
	holder.hold_clip("hold_feet", "normal")
	_take_hammer()


func _around(e: Array, front: Vector3, right: Vector3) -> Vector3:
	return man.position + front * float(e[0]) + right * float(e[1])


## Молоток в правой кисти: рукоять вдоль ладони (договор с клипом hammer_feet).
func _take_hammer() -> void:
	var grip := BoneAttachment3D.new()
	grip.name = "HammerGrip"
	hammerer.character.skeleton.add_child(grip)
	grip.bone_name = "RightHand"
	_hammer = MeshInstance3D.new()
	(_hammer as MeshInstance3D).mesh = PropLibrary.mesh("hammer")
	(_hammer as MeshInstance3D).material_override = PropLibrary.material_for("hammer")
	_hammer.set_meta("placed_by", "held")
	grip.add_child(_hammer)
	_hammer.basis = Basis(Vector3.BACK, Vector3.LEFT, Vector3.DOWN).inverse()
	_hammer.position = _hammer.basis * Vector3(0.0, -0.113, 0.0)


# ─── Начало ──────────────────────────────────────────────────────────────────

func run() -> void:
	active = true
	_player.set_locked(true)
	_player.nook = "hill"
	_player.nook_eye = _o.eye_low
	_player.set_body_visible(false)
	_player.set_lamp(false, true)
	_build_double()
	for b: String in MUFFLE:
		AudioManager.set_bus_muffled(b, true, 380.0)
	_start_hammer()
	Cutscenes.skipped.connect(_on_skipped, CONNECT_ONE_SHOT)
	# Загрузка кончилась: первые кадры прошли — теперь звук
	for i in 4:
		await get_tree().process_frame
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Master"), false)
	await Cutscenes.play_file(CUTSCENE, {"target": self, "level": _level,
		"actors": {"man": man, "hammerer": hammerer, "holder": holder},
		"points": {
			"eye": func() -> Vector3: return _player.global_position + Vector3.UP * _player.nook_eye,
			"cross": man.global_position + Vector3.UP * 1.5,
			"feet": man.feet_point(),
			# Вставка: сбоку от столба, между рукой с молотком и шляпкой гвоздя
			"insert": man.to_global(Vector3(-0.92, 0.98, -0.62)),
			"nail": man.to_global(Vector3(0.0, 0.93, -0.42)),
			"hammer": func() -> Vector3: return _hammer.global_position,
			"fire": man.global_position + Vector3(-2.4, 0.6, 0.4),
		}})
	if Cutscenes.skipped.is_connected(_on_skipped):
		Cutscenes.skipped.disconnect(_on_skipped)
	_finish()


func _on_skipped() -> void:
	_rush = true


## Из черноты: звон и глухой молоток, потом веки.
func open_black() -> void:
	AudioManager.play_2d("ring_ears")
	await _wait(_o.black)
	if _rush or done:
		return
	TravelBlack.uncover(get_tree(), 0.3)
	AudioManager.set_layer("bg", "ambient_drone", 8.0)
	AudioManager.set_layer("wind", "wind_drone", 6.0)
	Awaken.open_eyes()


## Подползает к гребню на руках: вынес ладонь — подтянулся.
func crawl() -> void:
	var t := 0.0
	var time: float = _o.crawl
	var pulls: int = _o.pulls
	var pull := -1
	while t < time and not _rush:
		await get_tree().process_frame
		if get_tree().paused:
			continue
		t += get_process_delta_time()
		var step := clampf(t / time, 0.0, 1.0) * pulls
		var i := mini(int(step), pulls - 1)
		var f := step - i
		if i != pull:
			pull = i
			AudioManager.play_2d("cloth_rustle", {"db": 4.0})
			if pull % 2 == 1:
				AudioManager.play_2d("wake_groan", {"db": -4.0})
			_place(float(i) / pulls, i % 2, 0.0)
		_place((i + smoothstep(0.34, 0.95, f)) / pulls, i % 2 if f < 0.4 else -1, f / 0.4)
	_place(1.0)


## Герой на пути к гребню: 0 — где очнулся, 1 — у края. hand — какую ладонь выносит (−1 — обе стоят), f — вынос 0…1.
func _place(k: float, hand := -1, f := 0.0) -> void:
	var from := _level.on_ground(_o.wake)
	var to := _level.on_ground(_o.lookout)
	var p: Vector3 = _level.on_ground((_o.wake as Vector2).lerp(_o.lookout, k))
	var sway := sin(k * _o.pulls * PI)
	_player.global_position = p
	_player.nook_eye = lerpf(_o.eye_low, _o.eye_peek, smoothstep(0.72, 1.0, k)) + 0.03 * absf(sway) * (1.0 - k)
	var fwd := Vector3(to.x - from.x, 0.0, to.z - from.z).normalized()
	var eye := p + Vector3.UP * _player.nook_eye
	var d := man.global_position + Vector3.UP * 1.4 - eye
	var yaw := lerp_angle(atan2(-fwd.x, -fwd.z) + 0.05 * sway, atan2(-d.x, -d.z), smoothstep(0.55, 1.0, k))
	var pitch := lerpf(lerpf(-0.5, -0.3, smoothstep(0.0, 0.5, k)), atan2(d.y, Vector2(d.x, d.z).length()), smoothstep(0.6, 1.0, k))
	_player.set_look(yaw, pitch + 0.03 * absf(sway) * (1.0 - k))
	if _double:
		_double.pose(eye, fwd, hand, clampf(f, 0.0, 1.0))
		_dim.global_position = eye + Vector3.UP * 0.5 - fwd * 0.1


## Руки героя в кадре и слабый холодный отсвет неба на них: без светильника лёжа не видно ничего.
func _build_double() -> void:
	_double = HeroProne.new()
	_double.name = "HeroProne"
	add_child(_double)
	var from := _level.on_ground(_o.wake)
	var to := _level.on_ground(_o.lookout)
	_double.setup(from + Vector3.UP * _o.eye_low, Vector3(to.x - from.x, 0.0, to.z - from.z).normalized(), _level.on_ground)
	_dim = OmniLight3D.new()
	_dim.light_color = Color(0.55, 0.66, 0.9)
	_dim.light_energy = 0.32
	_dim.omni_range = 2.2
	_dim.shadow_enabled = false
	add_child(_dim)
	_place(0.0)


func _finish() -> void:
	active = false
	done = true
	_hammering = false
	if _double:
		_double.queue_free()
		_double = null
		_dim.queue_free()
	Awaken.clear_blur()
	TravelBlack.uncover(get_tree())
	for b: String in MUFFLE:
		AudioManager.set_bus_muffled(b, false)
	AudioManager.set_layer("bg", "ambient_drone", 3.0)
	AudioManager.set_layer("wind", "wind_drone", 3.0)
	_player.nook = ""
	_player.set_body_visible(true)
	var look := _player.get_look()
	_player.teleport(_level.on_ground(_o.lookout) + Vector3.UP * 0.05, look.x, look.y)
	_player.crouch(true)
	_player.set_locked(false)
	opened.emit()


# ─── Молоток ─────────────────────────────────────────────────────────────────

func _start_hammer() -> void:
	_hammering = true
	_strike_t = 0.0
	_struck = false


func stop_hammer() -> void:
	_hammering = false
	hammerer.freeze_clip()
	hammerer.hush()
	holder.hush()


## Поднимает слепое лицо к холму.
func look_up() -> void:
	hammerer.scene_look(_level.on_ground(_o.lookout) + Vector3.UP * 0.6)


## Встают и уходят в лагерь.
func leave() -> void:
	_drop_hammer()
	var a := _points(_o.patrol_hammer)
	var b := _points(_o.patrol_hold)
	if _rush:
		hammerer.skip_to_work(a)
		holder.skip_to_work(b)
		return
	hammerer.go_to_work(a)
	await _wait(0.7)
	if holder.state == Saint.State.SCENE:
		holder.go_to_work(b)


func _drop_hammer() -> void:
	if _hammer == null:
		return
	_hammer.queue_free()
	_hammer = null
	var at := hammerer.global_position + hammerer.global_basis.x * 0.35
	_level.drop_prop("hammer", at)
	AudioManager.play_3d("wood_clack", at, {"db": -4.0})


func _points(list: Array) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for p: Vector2 in list:
		out.append(_level.on_ground(p))
	return out


func _process(delta: float) -> void:
	if _hammering:
		_strike_t += delta
		if SceneClips.has("hammer_feet"):
			var t := hammerer.clip_time()
			if t < float(_o.hit) - 0.2:
				_struck = false
			elif t >= float(_o.hit) and not _struck:
				_strike()
		elif _strike_t >= float(_o.period):
			_strike_t = 0.0
			_strike()
	elif not man.dead and done and not asking:
		# Ещё жив: стонет, пока герой не спросил
		_groan_t -= delta
		if _groan_t <= 0.0:
			_groan_t = randf_range(_o.groan_every.x, _o.groan_every.y)
			AudioManager.play_3d("groan_pain", man.head_point(), {"db": -4.0})


func _strike() -> void:
	_struck = true
	strikes += 1
	AudioManager.play_3d("hammer_nail", man.feet_point())
	man.scream()
	if is_instance_valid(_scream):
		var old := _scream
		var tw := create_tween()
		tw.tween_property(old, "volume_db", -40.0, 0.12)
		tw.tween_callback(func() -> void:
			if is_instance_valid(old):
				old.queue_free())
	get_tree().create_timer(0.12, false).timeout.connect(func() -> void:
		if _hammering:
			_scream = AudioManager.play_3d("scream_pain", man.head_point(), {"db": -3.0}))


# ─── Сотник: один вопрос ─────────────────────────────────────────────────────

## Герой рядом и смотрит на него — можно спросить (загорается подсказка). slack — запас, м.
func can_ask(slack := 0.0) -> bool:
	if not done or was_asked or asking or _player.locked or Awaken.busy:
		return false
	var cam := _player.eye_camera()
	var to := man.head_point() - cam.global_position
	return Vector2(to.x, to.z).length() < float(_o.ask_range) + slack \
		and (-cam.global_basis.z).angle_to(to.normalized()) < 0.75 + slack * 0.3


## ПКМ (HeroHands.interact_hook). Нажатие берёт дальше подсказки: герой встаёт, как только она загорелась,
## камера откатывается с шага назад — и на самой границе ПКМ молчал бы.
func try_ask() -> bool:
	if not can_ask(0.6):
		return false
	_ask()
	return true


func _ask() -> void:
	asking = true
	# Уже спросил: недоигравшая подсказка не должна всплыть у мёртвого
	GameState.hints_shown.ask = true
	_player.set_locked(true)
	var from := _player.get_look()
	var to := _player.look_at_angles(man.head_point())
	var tw := create_tween()
	tw.tween_method(func(k: float) -> void:
		_player.set_look(lerp_angle(from.x, to.x, k), lerpf(from.y, to.y, k)), 0.0, 1.0, 0.7).set_trans(Tween.TRANS_SINE)
	man.speak(true)
	await tw.finished
	var layer := CanvasLayer.new()
	layer.layer = 7
	add_child(layer)
	_list = MenuList.new()
	_list.mouse = false
	layer.add_child(_list)
	_list.setup(D.QUESTIONS.map(func(q: Array) -> String: return q[0]), 184.0, 14.0, UIFonts.TEXT)
	var i: int = await _list.activated
	_list = null
	layer.queue_free()
	was_asked = true
	var q: Array = D.QUESTIONS[i]
	await Cutscenes.play([
		{"say": q[0], "time": 1.5},
		{"pause": 1.1},
		{"parallel": [
			{"camera": "look", "at": "man", "time": 1.0},
			{"say": q[1], "time": 3.2},
		]},
		{"pause": 1.4},
		{"say": D.LAST_WORDS, "who": "man", "sound": "centurion_last_words", "time": 4.8},
		{"call": "die"},
		{"pause": 3.6},
	], {"target": self, "level": _level, "actors": {"man": man}, "skippable": false})
	asking = false
	asked.emit()


func die() -> void:
	man.die()
	AudioManager.play_3d("groan_pain", man.head_point(), {"db": -8.0, "pitch": 0.86})


func _wait(t: float) -> void:
	var left := t
	while left > 0.0 and not _rush:
		await get_tree().process_frame
		if not get_tree().paused:
			left -= get_process_delta_time()
