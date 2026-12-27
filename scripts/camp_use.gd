class_name CampUse
extends Node3D
## Что можно сделать в лагере по ПКМ (уровень 2): спрятаться (под помост, под койку, в сено), взять рог и протрубить сбор.
## Здесь же занавески-укрытия (hide_screen, как на уровне 1) и лупанар, куда святые не заходят. Числа — data/level_2_camp.gd.

const D := preload("res://data/level_2_camp.gd")
const REACH := 2.3

signal horn_done

var blowing := false

var _level: Level2Camp
var _player: Player
var _prompt: Label
var _msg := ""
var _msg_t := 0.0
var _screens: Array[Node3D] = []
var _horn: MeshInstance3D
var _horn_home := Transform3D()
var _horn_k := 0.0
var _exit := Transform3D()
var _pitch := 0.0
var _said := {}


func setup(level: Level2Camp, player: Player, placer: PropPlacer) -> void:
	_level = level
	_player = player
	process_physics_priority = -5
	var layer := CanvasLayer.new()
	layer.layer = 6
	add_child(layer)
	_prompt = Label.new()
	_prompt.add_theme_font_size_override("font_size", UIFonts.TEXT)
	_prompt.add_theme_color_override("font_color", Color(0.85, 0.8, 0.7))
	_prompt.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	_prompt.add_theme_constant_override("outline_size", 2)
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.position = Vector2(0.0, 198.0)
	_prompt.size = Vector2(320.0, 16.0)
	_prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_prompt)
	for e: Array in placer.placed:
		if e[0] == "hide_screen":
			var at := Node3D.new()
			add_child(at)
			at.global_transform = e[1]
			_screens.append(at)
	# Рог висит на козлах помоста
	var h: Vector3 = D.MUSTER.horn
	_horn = placer.place_node("cornu", Vector3(h.x, h.y + 0.4, h.z), 0.0, self, {"on": "over", "solo": true})
	if _horn:
		_horn.global_position = Vector3(h.x, h.y + 0.09, h.z - 0.02)
		_horn_home = _horn.global_transform


## Короткая мысль героя внизу экрана.
func say(id: String, text: String, sec: float) -> void:
	if _said.has(id):
		return
	_said[id] = true
	_msg = text
	_msg_t = sec


func _hidden() -> bool:
	return get_tree().paused or Awaken.busy or _player == null or _player.locked or Cutscenes.playing or blowing


func _process(delta: float) -> void:
	_msg_t -= delta
	var t := [] if _hidden() else _target()
	if not t.is_empty() and t[0] == "nook" and _can_read():
		t = []
	_prompt.text = "" if _hidden() else (_msg if _msg_t > 0.0 and t.is_empty() else ("" if t.is_empty() else String(t[1])))
	if _hidden():
		return
	var at := _player.global_position
	var people := _level.people
	if not people.mustered and at.z > -9.5 and absf(at.x - 37.0) < 6.0:
		say("crowd", "Не пройти. Увести бы их отсюда…", 3.6)


func _physics_process(_delta: float) -> void:
	if _player == null:
		return
	var p := _player.global_position
	_player.cover = null
	for s in _screens:
		var l := s.to_local(p)
		if absf(l.x) < 0.61 and absf(l.z) < 0.47 and absf(l.y) < 0.45:
			_player.cover = s
			break
	var q: Array = D.SANCTUARY
	_player.sanctuary = p.x > q[0] and p.x < q[2] and p.z > q[1] and p.z < q[3] and p.y < 2.0


# ─── На что смотрит ──────────────────────────────────────────────────────────

## [что, подпись, …] — или пусто.
func _target() -> Array:
	if _player.nook != "":
		return ["exit", "ПКМ — вылезти"]
	var cam := _player.eye_camera()
	var eye := cam.global_position
	var look := -cam.global_basis.z
	if _horn and (not _level.people.mustered or _level.people.leaving) and _aim(eye, look, _horn_home.origin + Vector3.UP * 0.7, 30.0):
		return ["horn", "ПКМ — трубить сбор"]
	for i in D.NOOKS.size():
		if _aim(eye, look, D.NOOKS[i][2], 21.0):
			return ["nook", D.NOOKS[i][1], i]
	return []


func _aim(eye: Vector3, look: Vector3, p: Vector3, angle: float) -> bool:
	var ray := p - eye
	if ray.length() > REACH or rad_to_deg(look.angle_to(ray)) > angle:
		return false
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(eye, p, 1, [_player.get_rid()]))
	return hit.is_empty() or (hit.position as Vector3).distance_to(p) < 0.62


## ПКМ (HeroHands.interact_hook). Записка в прицеле важнее, чем залезть под стол, на котором она лежит.
func try_use() -> bool:
	if _hidden():
		return false
	var t := _target()
	if t.is_empty():
		return false
	match t[0]:
		"exit":
			AudioManager.play_3d("hide_out", _player.global_position + Vector3.UP * 0.5, {"occlude": false})
			leave()
		"horn":
			blow()
		"nook":
			if _can_read():
				return false
			_enter(t[2])
	return true


func _can_read() -> bool:
	var hands := _player.hands()
	var cam := _player.eye_camera()
	return hands.notes != null and not hands.notes.readable(cam.global_position, -cam.global_basis.z, [_player.get_rid()]).is_empty()


# ─── Спрятаться ──────────────────────────────────────────────────────────────

func _enter(i: int) -> void:
	if _player.hands().held_count > 0:
		_msg = "Сначала освободи руки"
		_msg_t = 1.6
		return
	if GameState.lamp_out:
		_player.set_lamp(false)
	var n: Array = D.NOOKS[i]
	_exit = _player.global_transform
	_pitch = _player.get_look().y
	var eye: Vector3 = n[3]
	_player.nook = n[0]
	_player.nook_eye = eye.y
	_player.global_position = Vector3(eye.x, 0.0, eye.z)
	_player.set_body_visible(false)
	_player.set_look(deg_to_rad(n[4]), 0.0)
	_msg_t = 0.0
	AudioManager.play_3d("hide_in", eye, {"occlude": false})


func leave() -> void:
	if _player == null or _player.nook == "":
		return
	_player.nook = ""
	_player.set_body_visible(true)
	_player.teleport(_exit.origin, _exit.basis.get_euler().y, _pitch)


# ─── Рог ─────────────────────────────────────────────────────────────────────

## Снимает рог, поворачивается к плацу и трубит: два долгих звука. На первом — обрывается всё пение.
func blow() -> void:
	blowing = true
	_player.hands().drop_all()
	_player.set_locked(true)
	_player.set_lamp(false)
	_player.crouch(false)
	Cutscenes.free_eyes = true
	_blow_scene()
	await Cutscenes.play([{"until": "horn_over"}], {"target": self, "level": _level, "skippable": false})
	_player.set_locked(false)
	_level.set_checkpoint("camp_muster", _player.global_position, _player.rotation.y)
	horn_done.emit()


func horn_over() -> bool:
	return not blowing


func _blow_scene() -> void:
	var h: Vector3 = D.MUSTER.horn
	var stand := Vector3(h.x + 0.05, _player.global_position.y, h.z + 1.05)
	# Подошёл, взялся обеими руками
	await _turn(_horn_home.origin + Vector3.UP * 0.45, 0.45, stand)
	_grip(true)
	await _wait(0.35)
	AudioManager.play_3d("wood_clack", _horn_home.origin + Vector3.UP * 0.5, {"db": -4.0, "occlude": false})
	# К губам — и лицом к строю
	var tw := create_tween()
	tw.tween_method(_lift_horn, 0.0, 1.0, 0.7).set_trans(Tween.TRANS_SINE)
	await _turn(Vector3(h.x, 1.7, h.z + 14.0), 0.85, stand)
	AudioManager.play_2d("breath_struggle", {"db": -9.0})
	await _wait(0.35)
	AudioManager.play_3d("cornu_call", _player.global_position + Vector3.UP * 1.7, {"occlude": false})
	_level.people.muster()
	var t := 0.0
	while t < 5.6:
		await get_tree().process_frame
		if get_tree().paused:
			continue
		var dt := get_process_delta_time()
		t += dt
		if t > 2.7:
			_level.flare()
		# Два звука: корпус подаётся вперёд, взгляд дрожит
		var on := smoothstep(0.0, 0.2, t) * (1.0 - smoothstep(2.0, 2.4, t)) + smoothstep(2.7, 2.9, t) * (1.0 - smoothstep(5.0, 5.5, t))
		_player.body().camera_kick = Vector3(0.05 * on + sin(t * 47.0) * 0.004 * on, sin(t * 39.0) * 0.004 * on, 0.0)
	_player.body().camera_kick = Vector3.ZERO
	# Опустил, повесил. Тихо
	var tw2 := create_tween()
	tw2.tween_method(_lift_horn, 1.0, 0.0, 0.8).set_trans(Tween.TRANS_SINE)
	await _wait(0.45)
	_grip(false)
	await _wait(0.9)
	blowing = false


## 0 — на козлах, 1 — у губ: мундштук внизу посередине, кольцо — справа, раструб над плечом вперёд.
const HELD_AT := Vector3(0.27, -0.21, -0.54)
const HELD_TURN := Vector2(-52.0, -95.0)


func _lift_horn(k: float) -> void:
	_horn_k = k
	var b := Basis(Vector3.UP, deg_to_rad(HELD_TURN.x)) * Basis(Vector3.BACK, deg_to_rad(HELD_TURN.y))
	var held := _player.eye_camera().global_transform * Transform3D(b, HELD_AT - b * Vector3(0.0, 0.5, 0.0))
	_horn.global_transform = _horn_home.interpolate_with(held, k)


func _grip(on: bool) -> void:
	var arms := _player.arms()
	if not on:
		arms.script_hands.clear()
		set_process_internal(false)
		return
	_hold_loop()


func _hold_loop() -> void:
	var arms := _player.arms()
	var w := 0.0
	while blowing:
		w = move_toward(w, 1.0 if _horn_k > 0.02 or w < 1.0 else 0.0, get_process_delta_time() * 5.0)
		var xf := _horn.global_transform
		# Правая — за перекладину, левая — за трубу у мундштука; пока рог на козлах — за кольцо с двух сторон
		for e: Array in [["Left", Vector3(-0.42, 0.55, 0.0).lerp(Vector3(0.24, 0.13, 0.0), _horn_k)], ["Right", Vector3(0.42, 0.55, 0.0).lerp(Vector3(-0.1, 0.47, 0.0), _horn_k)]]:
			var at: Vector3 = xf * (e[1] as Vector3)
			var mir := -1.0 if e[0] == "Left" else 1.0
			var shoulder := _player.eye_camera().global_position + _player.global_basis * Vector3(0.2 * mir, -0.25, 0.02)
			var dir := (at - shoulder).normalized()
			arms.script_hands[e[0]] = {"at": at - dir * 0.08, "dir": dir, "palm": (_player.global_basis * Vector3(-0.7 * mir, -0.5, 0.0)).normalized(),
				"w": w, "curl": 64.0}
		await get_tree().process_frame
	arms.script_hands.clear()


## Повернуться к точке (и перейти на место at) за time.
func _turn(point: Vector3, time: float, at: Vector3) -> void:
	var from := _player.get_look()
	var pos := _player.global_position
	var t := 0.0
	while t < time:
		await get_tree().process_frame
		if get_tree().paused:
			continue
		t += get_process_delta_time()
		var k := smoothstep(0.0, 1.0, t / time)
		var to := _player.look_at_angles(point)
		_player.set_look(lerp_angle(from.x, to.x, k), lerpf(from.y, to.y, k))
		var p := pos.lerp(at, k)
		_player.global_position = Vector3(p.x, _player.global_position.y, p.z)
		if _horn_k > 0.0:
			_lift_horn(_horn_k)


func _wait(t: float) -> void:
	var left := t
	while left > 0.0:
		await get_tree().process_frame
		if not get_tree().paused:
			left -= get_process_delta_time()
