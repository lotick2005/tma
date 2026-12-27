class_name Breakout
extends Node3D
## Прорыв — концовка уровня 1 в полной игре (этап 8; CLAUDE.md §3 «Концовка уровня 1»): катсцена из глаз героя.
## Игрок ничего не делает — всё ведёт сценарий, поймать не могут. После креста над скалой (scripts/demo_end.gd):
##  1. TURN    — сзади шаги; обернулся: в решётке, которую он сам открыл, стоят трое и молчат;
##  2. GAP     — бежит к завалу в щели (набор gap_barricade) и разбирает его руками: щиты, ящик, брусья, телега; на
##               грохот трое срываются с места;
##  3. SQUEEZE — протискивается, хватают за плечо, вырывается;
##  4. TRAIL   — тропа (scripts/breakout_trail.gd): толчок, руки из расселины, святой сверху, мостки, обвал;
##  5. END     — удар в спину, падение, чернота; в тишине грузится уровень 2.
## Герой — кукла: _walk_to / _pace (идёт сам, ноги и камера — обычные), _look_to (взгляд пружиной), _hand (кисти к вещам).
## Святых ведёт линия «улица — щель — тропа»: у каждого своё место за героем, друг к другу ближе apart м не подходят.
## Пропуск — зажать E (Cutscenes). В сборке itch прорыва нет (tma/demo/end_at_gate): остаётся конец демо у ворот.

const D := preload("res://data/level_1_western_street.gd")
enum Phase { IDLE, TURN, GAP, SQUEEZE, TRAIL, END }

## Тест: 1 — прорыв есть, 0 — нет, −1 — по настройке проекта.
static var force := -1

signal finished
signal phase_changed(phase: Phase)

var phase := Phase.IDLE
var trail: BreakoutTrail
## Где герой, м: по тропе — плюс, до её начала — минус (сколько осталось); так же — святые.
var hero_s := 0.0
var chasers: Array[BreakoutSaint] = []
var chaser_s := [0.0, 0.0, 0.0]
var events := {}
## Для проверки: ближе всего двое святых друг к другу за сцену, м; сколько раз герой упёрся.
var closest := INF
var stuck := 0

var _spec: Dictionary = D.BREAKOUT
var _lvl: Node3D
var _player: Player
var _mats: Dictionary
var _gap := Vector3.ZERO
var _block: StaticBody3D
var _pieces: Node3D
var _home := {}
var _solids := {}
var _debris: BreakoutDebris
var _stage: OmniLight3D
var _fill: OmniLight3D
var _faller: BreakoutSaint
var _faller_t := -1.0
var _faller_s := 0.0
var _hands: Array[CutsceneActor] = []
var _boards: Array[MeshInstance3D] = []
var _board_home: Array[Transform3D] = []
var _board_v: Array = []
var _bridge_body: StaticBody3D
var _broken := false
var _fallen_v := 0.0
var _creak := 0.0
var _front := 0.0
var _rock_t := 0.0
var _rumble_t := 0.0
var _tweens: Array[Tween] = []
var _rng := RandomNumberGenerator.new()
## Туман: 0 — обычный, 1 — отступил; обычные начало и конец.
var _clear := 0.0
var _clear_goal := 0.0
var _fog_was := Vector2.ZERO
## Номер захода: пропустили или начали заново — ждущие шаги прошлого по нему узнают, что опоздали.
var _run := 0
var _over := false

# Святые
var _street: Line
var _speed := [0.0, 0.0, 0.0]
var _running := false
## Через сколько секунд первый должен быть у плеча героя; сколько первый ещё держится за него.
var _due := 0.0
var _lead_hold := 0.0
var _gone := [0.0, 0.0, 0.0]

# Герой
var _goal := Vector3.INF
## Точки пути до цели (обойти сундук, жаровню) — по навмешу.
var _way := PackedVector3Array()
var _pace := 0.0
var _pace_now := 0.0
var _gaze: Variant = null
var _gaze_k := 70.0
var _gaze_v := Vector2.ZERO
var _grips := {}
var _still_t := 0.0
var _still_at := Vector3.ZERO
var _glance := 0
var _shake := 0.0
var _shake_t := 0.0
var _kick := Vector3.ZERO
var _kick_v := Vector3.ZERO
var _roll := 0.0
var _roll_goal := 0.0


## Ломаная с отсчётом от конца: d — сколько метров до него осталось.
class Line:
	var pts: PackedVector3Array
	var left := PackedFloat32Array()

	func _init(points: PackedVector3Array) -> void:
		pts = points
		left.resize(pts.size())
		for i in range(pts.size() - 2, -1, -1):
			left[i] = left[i + 1] + _flat(pts[i + 1] - pts[i]).length()

	static func _flat(v: Vector3) -> Vector3:
		return Vector3(v.x, 0.0, v.z)

	func _find(d: float) -> Array:
		for i in pts.size() - 1:
			if d >= left[i + 1]:
				return [i, clampf((left[i] - d) / maxf(left[i] - left[i + 1], 1e-4), 0.0, 1.0)]
		return [pts.size() - 2, 1.0]

	func at(d: float) -> Vector3:
		var f := _find(d)
		return pts[f[0]].lerp(pts[f[0] + 1], f[1])

	## Направление — по отрезку в полметра: на изломах поворачивает плавно.
	func dir(d: float) -> Vector3:
		return _flat(at(maxf(d - 0.3, 0.0)) - at(d + 0.3)).normalized()

	func nearest(p: Vector3) -> float:
		var best := INF
		var out := 0.0
		for i in pts.size() - 1:
			var a := _flat(pts[i])
			var ab := _flat(pts[i + 1]) - a
			var k := clampf((_flat(p) - a).dot(ab) / maxf(ab.length_squared(), 1e-6), 0.0, 1.0)
			var d := _flat(p).distance_to(a + ab * k)
			if d < best:
				best = d
				out = lerpf(left[i], left[i + 1], k)
		return out


static func enabled() -> bool:
	if force >= 0:
		return force == 1
	return not ProjectSettings.get_setting_with_override("tma/demo/end_at_gate")


# ─── Сборка (вместе с уровнем) ───────────────────────────────────────────────

func build(lvl: Node3D, placer: PropPlacer, mats: Dictionary, trail_at: BreakoutTrail, gap: Vector3, pieces: Node3D,
		block: StaticBody3D) -> void:
	name = "Breakout"
	_lvl = lvl
	_mats = mats
	trail = trail_at
	_gap = gap
	_pieces = pieces
	_block = block
	_rng.seed = 5
	for n: Node3D in _pieces.get_children():
		_home[n] = n.transform
		if n.has_node("Solid"):
			_solids[n] = n.get_node("Solid")
	for e: Array in _spec.fires + _spec.props:
		var ab: AABB = PropLibrary.mesh(e[0]).get_aabb()
		var s := trail.flat_s(e[1], Vector2(ab.size.x, ab.size.z).length() * 0.42)
		var lit := placer.fires.size()
		placer.place(e[0], trail.point(s, e[2]), _yaw(trail.forward(s)) + deg_to_rad(e[3]), {"tag": "тропа"})
		for i in range(lit, placer.fires.size()):
			placer.fires[i].energy = float(placer.fires[i].energy) * (float(e[4]) if e.size() > 4 else 1.6)
	_build_bridge()


func _solid(parent: Node3D, size: Vector3, offset: Vector3) -> StaticBody3D:
	var b := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	cs.position = offset
	b.add_child(cs)
	parent.add_child(b)
	return b


func _set_solid(b: StaticBody3D, on: bool) -> void:
	b.collision_layer = 1 if on else 0


static func _yaw(dir: Vector3) -> float:
	return atan2(-dir.x, -dir.z)


## Мостки над провалом: две жерди и доски поперёк, каждая доска — свой узел.
func _build_bridge() -> void:
	var s0: float = _spec.bridge[0]
	var s1: float = _spec.bridge[1]
	var w: float = trail.half((s0 + s1) * 0.5) * 2.0 - 0.12
	var plank := PsxMesh.box(Vector3(w, 0.06, 0.36), 1.0, 1.0)
	var n := int((s1 - s0 + 0.5) / 0.41)
	for i in n:
		var s := s0 - 0.2 + (s1 - s0 + 0.4) * (i + 0.5) / n
		var mi := MeshInstance3D.new()
		mi.name = "Board%d" % i
		mi.mesh = plank
		mi.material_override = _mats.wood
		add_child(mi)
		mi.global_transform = Transform3D(Basis(Vector3.UP, _yaw(trail.forward(s)) + _rng.randf_range(-0.05, 0.05)) \
			* Basis(Vector3.BACK, _rng.randf_range(-0.012, 0.012)), trail.point(s, _rng.randf_range(-0.04, 0.04)) + Vector3.UP * 0.02)
		_boards.append(mi)
	var beam := PsxMesh.box(Vector3(0.14, 0.14, s1 - s0 + 0.8), 1.0, 1.0)
	var mid := (s0 + s1) * 0.5
	for side: float in [-0.55, 0.55]:
		var mi := MeshInstance3D.new()
		mi.mesh = beam
		mi.material_override = _mats.wood
		add_child(mi)
		mi.global_transform = Transform3D(Basis(Vector3.UP, _yaw(trail.point(s1) - trail.point(s0))), trail.point(mid, side) - Vector3.UP * 0.1)
		_boards.append(mi)
	for b in _boards:
		_board_home.append(b.global_transform)
		_board_v.append(Vector3.ZERO)
	_bridge_body = _solid(self, Vector3(w + 0.4, 0.3, s1 - s0 + 0.6), Vector3.DOWN * 0.15)
	_bridge_body.global_transform = Transform3D(Basis.looking_at(trail.point(s1) - trail.point(s0), Vector3.UP), trail.point(mid) + Vector3.UP * 0.03)


## Святые, обломки, клипы — один раз, когда игра уже во тьме (вместе с остальными святыми уровня).
func start(player: Player) -> void:
	_player = player
	for i in _spec.chasers.size():
		chasers.append(_saint(_spec.chasers[i][0], "Chaser%d" % i))
	_faller = _saint(1, "Faller")
	for i in 2:
		var a := CutsceneActor.new()
		a.model = ["saint_a", "saint_c"][i]
		a.anim = "idle_old"
		a.saint_body = true
		a.name = "Hands%d" % i
		add_child(a)
		var hs: float = _spec.hands[0]
		var side: float = _spec.hands[1]
		a.global_position = trail.point(hs + [-0.12, 0.16][i], side * (trail.half(hs) + [0.62, 0.95][i])) - Vector3.UP * [0.0, 0.25][i]
		a.rotation.y = _yaw(-trail.right(hs) * side)
		a.visible = false
		a.process_mode = Node.PROCESS_MODE_DISABLED
		_hands.append(a)
	_debris = BreakoutDebris.new()
	_debris.name = "Debris"
	add_child(_debris)
	_debris.setup(_mats.rock, 60, Glows.puff_texture())
	# Свет сцены: на троих в решётке и слабый — у глаз героя (светильник он убирает: нужны обе руки)
	_stage = _light(Color(0.75, 0.8, 1.0), 7.5)
	_stage.global_position = _lvl.cell_point(D.KEY_CHAIN.gate.from + 1, _spec.stand_row) + Vector3(0.6, 2.9, -2.6)
	_fill = _light(Color(1.0, 0.8, 0.62), 3.4)
	# Разбор клипов — заранее: первый кадр с новым клипом иначе дёргается
	for sn: BreakoutSaint in chasers + [_faller]:
		for clip in ["run", "idle_old", "fall_flat", SceneClips.pick("saint_run"), SceneClips.pick("edge_stand"), SceneClips.pick("bridge_fall"),
				SceneClips.pick("drop_and_rise")]:
			ClipSteps.of(sn.character.skeleton, sn.character.model, clip)


func _light(color: Color, reach: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = color
	l.light_energy = 0.0
	l.omni_range = reach
	l.shadow_enabled = false
	l.visible = false
	add_child(l)
	return l


func _saint(variant: int, title: String) -> BreakoutSaint:
	var v: Array = D.SAINT_VARIANTS[variant]
	var sn := preload("res://scenes/actors/saint.tscn").instantiate()
	sn.set_script(preload("res://scripts/breakout_saint.gd"))
	sn.model = v[0]
	sn.height_scale = v[1]
	sn.blood = v[2]
	sn.chant = v[3]
	sn.state = Saint.State.SCENE
	sn.name = title
	add_child(sn)
	sn.collision_layer = 0
	sn.rest()
	return sn


## Показать всё, чего ещё не было в кадре, на несколько кадров за закрытыми воротами: браузер соберёт шейдеры и
## загрузит текстуры сейчас, а не в погоне. Зовёт DemoEnd, пока герой дёргает створку.
func prewarm() -> void:
	var cam := _player.eye_camera()
	var ahead := cam.global_position - cam.global_basis.z * 9.0
	for i in chasers.size():
		chasers[i].wake_at(ahead + Vector3(i - 1.0, -1.5, 0.0), 0.0, false)
	_faller.wake_at(ahead + Vector3(2.0, -1.5, 0.0), 0.0, false)
	_debris.drop(ahead, 0.3, 0.2, 0.0, Vector3.ZERO, false)
	_debris.puff(ahead, 0.3)
	for i in 8:
		await get_tree().process_frame
	if phase == Phase.IDLE:
		_rest_all()


func _rest_all() -> void:
	for sn in chasers:
		sn.rest()
	_faller.rest()
	_faller_t = -1.0
	for a in _hands:
		a.visible = false
		a.process_mode = Node.PROCESS_MODE_DISABLED
	_debris.clear()


# ─── Запуск ──────────────────────────────────────────────────────────────────

## После креста: пение оборвалось, силуэт ещё над скалой.
func begin() -> void:
	_run += 1
	_over = false
	events = {}
	closest = INF
	stuck = 0
	# Остальные святые уровня своё отыграли: в погоне их нет
	for sn in _lvl.saints():
		sn.visible = false
		sn.process_mode = Node.PROCESS_MODE_DISABLED
	if _player.hands():
		_player.hands().drop_all()
	_player.crouch(false)
	AudioManager.false_alarms_enabled = false
	_lvl.fire_shadows = false
	_street = _make_street()
	_set_solid(_block, false)
	for n in _solids:
		_set_solid(_solids[n], false)
	Cutscenes.skipped.connect(_on_skipped, CONNECT_ONE_SHOT)
	Cutscenes.free_eyes = true
	_scene(_run)
	await Cutscenes.play([{"until": "scene_over"}], {"target": self, "level": _lvl})
	Cutscenes.free_eyes = false
	if Cutscenes.skipped.is_connected(_on_skipped):
		Cutscenes.skipped.disconnect(_on_skipped)
	if not _over:
		return
	_player.set_locked(true)
	finished.emit()
	GameState.to_camp()


func scene_over() -> bool:
	return _over


## Пропустили: сразу чернота — и уровень 2.
func _on_skipped() -> void:
	_run += 1
	_stop_tweens()
	_fog(0.0)
	TravelBlack.cover(get_tree())
	_set_phase(Phase.END)
	_over = true


func _stop_tweens() -> void:
	for tw in _tweens:
		if tw and tw.is_valid():
			tw.kill()
	_tweens.clear()


## Путь троих: от решётки по навмешу к щели, сквозь неё — к началу тропы; углы сглажены.
func _make_street() -> Line:
	var from := _stand_spot(0.0)
	var mouth := _gap + Vector3(0.36, 0.0, 1.7)
	var way := NavigationServer3D.map_get_path(get_world_3d().navigation_map, from, mouth, true)
	if way.size() < 2:
		way = PackedVector3Array([from, mouth])
	for pass_i in 3:
		var soft := PackedVector3Array([way[0]])
		for i in way.size() - 1:
			soft.append(way[i].lerp(way[i + 1], 0.25))
			soft.append(way[i].lerp(way[i + 1], 0.75))
		soft.append(way[-1])
		way = soft
	way.append(Vector3(_gap.x + 0.42, _gap.y, _gap.z))
	way.append(Vector3(_gap.x + 0.44, _gap.y, trail.start.z + 0.5))
	way.append(trail.point(0.0, 0.42))
	return Line.new(way)


func _stand_spot(side: float) -> Vector3:
	return _lvl.cell_point(D.KEY_CHAIN.gate.from + 1, _spec.stand_row) + Vector3(side, 0.0, 0.0)


# ─── Сценарий ────────────────────────────────────────────────────────────────

func _scene(id: int) -> void:
	_set_phase(Phase.TURN)
	# 1. За спиной босые шаги. Подошли — и встали
	for i in 5:
		_later(id, 0.3 * i, func() -> void: _far_step(i))
	if not await _beat(id, 1.75):
		return
	_place_chasers()
	_clear_goal = 1.0
	_glow(_stage, 1.5, 0.9)
	AudioManager.play_2d("breath_struggle", {"db": -10.0})
	# Оборачивается сам, медленно: в открытой решётке — трое. Не идут, не поют
	var stand := _stand_spot(0.0) + Vector3.UP * 1.45
	_look_to(stand, 30.0)
	if not await _beat(id, 1.0):
		return
	# Вглядывается
	_lens(48.0, 1.5)
	if not await _beat(id, 1.25):
		return
	var back := _player.global_position - _stand_spot(0.0)
	back.y = 0.0
	_walk_to(_player.global_position + back.normalized() * 0.55, 0.8)
	if not await _beat(id, 0.95):
		return
	# 2. К завалу
	_set_phase(Phase.GAP)
	_player.set_lamp(false)
	_glow(_fill, 0.4, 0.5)
	_lens(70.0, 0.3)
	_look_to(_gap + Vector3(0.0, 1.0, 0.0), 120.0)
	var way: Array = _spec.way.map(func(w: Array) -> Vector3: return _shift(w[0], w[1]))
	_run_to(way + [_shift(0.06, 1.66)], _spec.run)
	if not await _arrive(id, 4.0, 0.4):
		return
	_pace = 2.4
	if not await _rip_shields(id):
		return
	# На звон трое срываются с места
	_start_running(4.55)
	if not await _throw_crate(id):
		return
	if not await _tear_beams(id):
		return
	if not await _shove_cart(id):
		return
	await _squeeze(id)


# ─── Завал ───────────────────────────────────────────────────────────────────

func _piece(kind: String, right_most := false) -> MeshInstance3D:
	var best: MeshInstance3D = null
	for n: Node3D in _home:
		if n.get_meta("kind", "") == kind and (best == null or (n.global_position.x > best.global_position.x) == right_most):
			best = n
	return best


func _shift(x: float, z: float) -> Vector3:
	return Vector3(_gap.x + x, _gap.y, _gap.z + z)


## Щиты: обеими руками за верхние края — рвёт на себя, летят за спину.
func _rip_shields(id: int) -> bool:
	var l := _piece("shield_leaning")
	var r := _piece("shield_leaning", true)
	_look_to(_gap + Vector3(0.0, 0.7, 0.1), 150.0)
	_hold_piece("Left", l, _shift(-0.5, 0.7) + Vector3.UP * 1.05)
	_hold_piece("Right", r, _shift(0.5, 0.7) + Vector3.UP * 1.05)
	_push_camera(Vector3(-0.05, 0.0, 0.0))
	if not await _beat(id, 0.26):
		return false
	_push_camera(Vector3(0.1, 0.0, 0.05))
	_shake = 0.7
	AudioManager.play_3d("grab", _gap + Vector3.UP * 0.8, {"db": 0.0, "occlude": false})
	AudioManager.play_3d("wood_fall", _gap + Vector3.UP * 0.8, {"db": -2.0, "occlude": false})
	_toss(l, _shift(-2.9, 3.1), 0.8, 0.75, 0.55, "bronze_pan")
	_toss(r, _shift(-0.75, 4.7), 2.1, 0.95, 0.62, "wood_clack")
	if not await _beat(id, 0.17):
		return false
	_let_go()
	return await _beat(id, 0.3)


## Ящик у скалы: обхватил, рванул, швырнул через левую руку; мешок за ним валится набок.
func _throw_crate(id: int) -> bool:
	var c := _piece("crate", true)
	var at := c.global_position
	# Нагнулся, обхватил
	_player.crouch(true)
	_look_to(at + Vector3(-0.1, 0.3, -0.1), 130.0)
	_walk_to(_shift(0.34, 1.2), 2.6)
	_hold_piece("Left", c, at + Vector3(-0.32, 0.44, 0.02), false, false)
	_hold_piece("Right", c, at + Vector3(0.32, 0.44, 0.02), false, false)
	_push_camera(Vector3(-0.09, 0.0, 0.0))
	if not await _beat(id, 0.34):
		return false
	_player.crouch(false)
	_push_camera(Vector3(0.08, 0.05, 0.1))
	_shake = maxf(_shake, 0.6)
	AudioManager.play_3d("wood_strain", at, {"db": -2.0, "occlude": false})
	_toss(c, _shift(-2.5, 4.1), 0.5, 0.95, 0.62, "boards_break", true)
	_toss(_piece("sack"), _shift(-0.45, 1.75), 1.2, 0.12, 0.45, "body_fall", true)
	if not await _beat(id, 0.24):
		return false
	_let_go()
	return await _beat(id, 0.06)


## Брусья крест-накрест: дёрнул — держат, дёрнул ещё — вылетела вся крестовина.
func _tear_beams(id: int) -> bool:
	var a := _piece("gap_beam_a")
	_look_to(_gap + Vector3(0.05, 1.3, 0.1), 170.0)
	_walk_to(_shift(0.22, 1.02), 3.0)
	_hold_piece("Left", a, _shift(-0.22, 0.2) + Vector3.UP * 1.3)
	_hold_piece("Right", a, _shift(0.42, 0.2) + Vector3.UP * 1.53)
	if not await _beat(id, 0.32):
		return false
	var beams := [a, _piece("gap_beam_b"), _piece("gap_beam_c")]
	_push_camera(Vector3(0.07, 0.0, -0.03))
	_shake = maxf(_shake, 0.45)
	AudioManager.play_3d("beam_creak", _gap + Vector3.UP * 1.3, {"db": 10.0, "occlude": false})
	AudioManager.play_3d("wood_strain", _gap + Vector3.UP * 1.3, {"db": 2.0, "occlude": false})
	for i in 3:
		_nudge(beams[i], Vector3(0.0, 0.01, 0.07 - 0.015 * i), 0.16)
	if not await _beat(id, 0.32):
		return false
	_push_camera(Vector3(0.12, 0.04, 0.08))
	_shake = maxf(_shake, 0.9)
	AudioManager.play_3d("boards_break", _gap + Vector3.UP * 1.3, {"db": 5.0, "occlude": false})
	_debris.puff(_gap + Vector3(0.0, 0.7, -0.2), 0.6)
	_debris.drop(_shift(0.6, 0.5), 0.2, 1.6, 0.0, Vector3(-0.3, 0.0, 0.6))
	_toss(a, _shift(-2.0, 2.7), 0.9, 0.0, 0.46, "wood_fall", false, -0.7)
	_toss(beams[1], _shift(-1.8, 3.4), 0.35, 0.16, 0.56, "wood_clack", false, -0.6)
	_toss(beams[2], _shift(-1.3, 2.3), 1.35, 0.0, 0.44, "wood_fall", false, -0.35)
	if not await _beat(id, 0.13):
		return false
	_let_go()
	return await _beat(id, 0.12)


## Телега: упёрся — качнулась и вернулась; навалился — отъезжает, как дверь, вокруг западного края.
func _shove_cart(id: int) -> bool:
	var c := _piece("cart_side")
	var box: AABB = c.global_transform * c.mesh.get_aabb()
	var pivot := Vector3(box.position.x + 0.05, box.position.y, box.position.z + box.size.z * 0.5)
	var top := box.end.y
	_look_to(_gap + Vector3(0.3, 0.8, -0.3), 150.0)
	_walk_to(Vector3(_gap.x + 0.34, _gap.y, box.end.z + 0.66), 3.4)
	_hold_piece("Left", c, Vector3(_gap.x + 0.12, top - 0.1, box.end.z), true)
	_hold_piece("Right", c, Vector3(_gap.x + 0.6, top - 0.12, box.end.z), true)
	if not await _beat(id, 0.3):
		return false
	_push_camera(Vector3(-0.1, 0.0, 0.05))
	_shake = maxf(_shake, 0.8)
	AudioManager.play_3d("wood_strain", c.global_position, {"db": 2.0, "occlude": false})
	AudioManager.play_3d("shove", c.global_position, {"db": 6.0, "occlude": false})
	_debris.puff(box.get_center() + Vector3.DOWN * 0.3, 0.8)
	_swing(c, pivot, [[0.0, 0.0], [0.13, 0.2], [0.42, 0.1]])
	if not await _beat(id, 0.42):
		return false
	# Держит. Оглянулся, не отпуская: бегут, и уже близко
	_look_to(func() -> Vector3: return chasers[0].global_position + Vector3.UP * 1.25, 230.0)
	_lens(52.0, 0.3)
	AudioManager.play_2d("breath_struggle", {"db": -4.0})
	if not await _beat(id, 0.85):
		return false
	_lens(70.0, 0.15)
	_look_to(_gap + Vector3(0.3, 0.8, -0.3), 260.0)
	if not await _beat(id, 0.16):
		return false
	# Второй раз — плечом, всем весом
	_walk_to(Vector3(_gap.x + 0.4, _gap.y, box.end.z + 0.28), 4.2)
	_push_camera(Vector3(-0.15, 0.06, 0.13))
	if not await _beat(id, 0.12):
		return false
	_shake = 1.1
	AudioManager.play_3d("boards_break", c.global_position, {"db": 6.0, "occlude": false})
	AudioManager.play_3d("rubble_fall", c.global_position, {"db": 0.0, "occlude": false})
	AudioManager.play_2d("struggle", {"db": -6.0})
	_debris.puff(box.get_center() + Vector3(0.3, -0.3, -0.6), 1.4)
	_debris.puff(box.get_center() + Vector3(-0.3, -0.2, -1.2), 1.2)
	_swing(c, pivot, [[0.0, 0.1], [0.16, 0.75], [0.5, 1.46], [0.62, 1.42]])
	_later(id, 0.5, func() -> void:
		_shake = maxf(_shake, 0.6)
		AudioManager.play_3d("wood_fall", pivot + Vector3(0.3, 0.4, -1.2), {"db": 4.0, "occlude": false}))
	if not await _beat(id, 0.14):
		return false
	_let_go()
	return await _beat(id, 0.1)


## Вещь по дуге на землю у floor_at (её середина). roll — кувыркнулась на четверть, иначе легла плашмя; wide — на сколько
## метров вбок уходит дуга (мимо лица героя).
func _toss(n: MeshInstance3D, floor_at: Vector3, yaw: float, lift: float, time: float, sound: String, roll := false, wide := 0.0) -> void:
	var a := n.global_transform
	var ab := n.mesh.get_aabb()
	var c := ab.get_center()
	var scl := a.basis.get_scale()
	var from := a.basis.get_rotation_quaternion()
	var lie := Basis(from)
	if roll:
		lie = Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, PI * 0.5) * lie
	else:
		# Самая тонкая сторона — вверх
		var up := Vector3.ZERO
		up[(ab.size * scl).min_axis_index()] = 1.0
		var w := (lie * up).normalized()
		if w.y < 0.0:
			w = -w
		lie = Basis(Vector3.UP, yaw) * (Basis(Quaternion(w, Vector3.UP)) if w.y < 0.9999 else Basis()) * lie
	var to := lie.get_rotation_quaternion()
	var low := INF
	for i in 8:
		low = minf(low, (lie * ((ab.get_endpoint(i) - c) * scl)).y)
	var c0 := a * c
	var c1 := Vector3(floor_at.x, floor_at.y - low + 0.012, floor_at.z)
	var tw := _tween()
	tw.tween_method(func(k: float) -> void:
		var b := Basis(from.slerp(to, smoothstep(0.0, 0.95, k))) * Basis.from_scale(scl)
		n.global_transform = Transform3D(b, c0.lerp(c1, k) + Vector3(wide, lift, 0.0) * 4.0 * k * (1.0 - k) - b * c), 0.0, 1.0, time)
	tw.tween_callback(func() -> void:
		AudioManager.play_3d(sound, c1, {"db": 2.0 if sound != "bronze_pan" else -4.0, "pitch": 1.0 if sound != "bronze_pan" else 0.7,
			"occlude": false}))
	# Подпрыгнула
	tw.tween_method(func(k: float) -> void:
		n.global_position.y = c1.y - (n.global_basis * c).y + 0.09 * 4.0 * k * (1.0 - k), 0.0, 1.0, 0.16)


func _nudge(n: MeshInstance3D, by: Vector3, time: float) -> void:
	var tw := _tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(n, "global_position", n.global_position + by, time)


## Поворот вокруг вертикали через pivot; keys — [время, угол, рад]. Телега поворачивается вдоль торца стены — и отходит от
## него настолько, чтобы не войти в камень.
func _swing(n: MeshInstance3D, pivot: Vector3, keys: Array) -> void:
	var home: Transform3D = _pieces.global_transform * (_home[n] as Transform3D)
	var wall := _gap.x - 0.9 + 0.02
	var ab := n.mesh.get_aabb()
	var tw := _tween()
	for i in range(1, keys.size()):
		tw.tween_method(func(a: float) -> void:
			var b := Basis(Vector3.UP, a)
			var t := Transform3D(b * home.basis, pivot + b * (home.origin - pivot))
			t.origin.x += maxf(wall - (t * ab).position.x, 0.0)
			n.global_transform = t, keys[i - 1][1], keys[i][1],
			float(keys[i][0]) - float(keys[i - 1][0])).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


# ─── Щель ────────────────────────────────────────────────────────────────────

func _squeeze(id: int) -> void:
	_set_phase(Phase.SQUEEZE)
	AudioManager.play_3d("cloth_rustle", _player.global_position + Vector3.UP, {"db": 6.0, "occlude": false})
	# Боком вдоль скалы, левая — по камню
	_roll_goal = -0.2
	_look_to(func() -> Vector3: return trail.point(6.0) + Vector3.UP * 1.3, 90.0)
	_hold_near("Right", Vector3(0.26, -0.16, -0.34), true)
	_walk_to(_shift(0.42, -0.15), _spec.squeeze)
	if not await _arrive(id, 1.6, 0.25):
		return
	_walk_to(_shift(0.44, -1.15), _spec.squeeze)
	if not await _arrive(id, 1.4, 0.2):
		return
	# Хватают за плечо: рвануло назад — лицо под повязкой у самых глаз
	events.shoulder = true
	_let_go("", 0.08)
	var sn := chasers[0]
	_lead_hold = float(_spec.grab_time) + 0.55
	_clear_goal = 0.0
	_walk_to(_player.global_position + Vector3(-0.1, 0.0, 0.26), 1.7)
	chaser_s[0] = -_street.nearest(_player.global_position) - 1.2
	_look_to(func() -> Vector3: return sn.face_point() + Vector3.DOWN * 0.03, 330.0)
	AudioManager.play_3d("grab", _player.global_position + Vector3.UP * 1.4, {"db": 5.0, "occlude": false})
	AudioManager.play_3d("saint_growl", _player.global_position + Vector3(0.0, 1.5, 0.8), {"db": 6.0, "occlude": false})
	AudioManager.play_2d("breath_struggle", {"db": 1.0})
	_shake = 1.1
	_roll_goal = 0.12
	_push_camera(Vector3(0.16, 0.0, 0.2))
	_player.arms().set_struggle(true)
	if not await _beat(id, _spec.grab_time):
		return
	# Вырвался: оттолкнул — тот отлетел на шаг
	_speed[0] = -3.0
	_player.arms().set_struggle(false)
	AudioManager.play_3d("cloth_rustle", _player.global_position + Vector3.UP, {"db": 9.0, "occlude": false})
	AudioManager.play_2d("shove", {"db": -2.0})
	_push_camera(Vector3(-0.12, 0.0, -0.14))
	_roll_goal = 0.0
	_look_to(_ahead, 170.0)
	_goal = Vector3.INF
	hero_s = -_street.nearest(_player.global_position)
	_glance = 0
	_pace = _spec.run
	_set_phase(Phase.TRAIL)
	_shake = 0.6
	_lens(77.0, 0.6)
	_glow(_stage, 0.85, 1.5)
	_fill.omni_range = 7.0
	_glow(_fill, 0.7, 1.5)


# ─── Тропа ───────────────────────────────────────────────────────────────────

## Куда смотрит на бегу: вперёд по тропе, чуть ниже горизонта; голова гуляет.
func _ahead() -> Vector3:
	var t := _shake_t
	var s := maxf(hero_s, 0.0) + 5.5
	return trail.point(s, _lane(s) * 0.6 + 0.12 * sin(t * 2.1)) + Vector3.UP * (1.22 + 0.08 * sin(t * 3.3 + 1.0))


func _lane(s: float) -> float:
	var l: Array = _spec.lane
	for i in l.size() - 1:
		if s < float(l[i + 1][0]):
			return lerpf(l[i][1], l[i + 1][1], smoothstep(l[i][0], l[i + 1][0], s))
	return l[-1][1]


func _trail_phase(delta: float) -> void:
	hero_s = trail.locate(_player.global_position, hero_s).x if hero_s >= 0.0 or _player.global_position.z < trail.start.z \
		else -_street.nearest(_player.global_position)
	var g: Array = _spec.glances
	if _glance < g.size() and hero_s >= float(g[_glance][0]):
		_look_back(_run, g[_glance][1])
		_glance += 1
	_quake()
	_hands_event()
	_faller_event(delta)
	_bridge_event(delta)
	_collapse_event(delta)
	if hero_s >= float(_spec.end) and not _over and phase == Phase.TRAIL:
		_finish(_run)


## Оглянулся через плечо, не останавливаясь.
func _look_back(id: int, time: float) -> void:
	_look_to(func() -> Vector3:
		var p := chasers[0].global_position + Vector3.UP * 1.3
		# Через плечо: дальше 150° от бега голова не идёт
		var eye := _player.eye_camera().global_position
		return eye + (p - eye).normalized() * 3.0 + trail.right(maxf(hero_s, 0.0)) * 0.5, 210.0)
	if await _beat(id, time):
		_look_to(_ahead, 170.0)


# ─── Святые ──────────────────────────────────────────────────────────────────

func _place_chasers() -> void:
	_running = false
	for i in chasers.size():
		chaser_s[i] = -_street.left[0]
		_speed[i] = 0.0
		_gone[i] = 0.0
		var at := _spot(chaser_s[i], _side(i), _gap.y)
		chasers[i].wake_at(at, _yaw(_player.global_position - at), false)
		chasers[i].body.mood = SaintBody.Mood.SCENE


## Услышали: через due секунд первый должен быть у плеча. С места срываются тогда, когда бежать пора во всю силу.
func _start_running(due: float) -> void:
	_running = true
	_due = due
	AudioManager.play_3d("saint_growl", chasers[0].global_position + Vector3.UP * 1.5, {"db": 8.0, "occlude": false})
	for i in chasers.size():
		chasers[i]._voice("chase")


## Сдвиг поперёк: у решётки стоят рядом, на бегу — уже, в щели и на узком — друг за другом.
func _side(i: int) -> float:
	var from: float = _spec.chasers[i][1]
	return lerpf(from, _spec.aside[i], smoothstep(0.5, 6.0, _gone[i]))


func _spot(s: float, side: float, y_was: float) -> Vector3:
	if s >= 0.0:
		var room := maxf(trail.half(s) - 0.5, 0.0)
		var p := trail.point(s, lerpf(0.42, clampf(side, -room, room), smoothstep(0.0, 3.0, s)))
		p.y = trail.smooth_y(s)
		return p
	var q := _street.at(-s)
	# Вправо по ходу — плюс; лицом к герою трое стоят так же
	q += _street.dir(-s).cross(Vector3.UP) * side * lerpf(0.1, 1.0, smoothstep(1.8, 5.0, -s))
	q.y = _floor_y(Vector3(q.x, y_was, q.z))
	return q


func _floor_y(at: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.9, at + Vector3.DOWN * 1.2, 1, [_player.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return lerpf(at.y, hit.position.y, 0.5) if not hit.is_empty() else at.y


func _move_chasers(delta: float) -> void:
	_due = maxf(_due - delta, 0.0)
	_lead_hold = maxf(_lead_hold - delta, 0.0)
	var hero := _player.global_position
	var hs := hero_s if phase == Phase.TRAIL else -_street.nearest(hero)
	for i in chasers.size():
		var sn := chasers[i]
		if not sn.visible or (_broken and i == 0):
			continue
		var s: float = chaser_s[i]
		var want := 0.0
		if not _running:
			want = 0.0
		elif phase == Phase.TRAIL:
			# За героем, каждый на своём расстоянии; отстал — прибавит, догнал — сбавит
			var place: float = hs - float(_spec.behind[i]) + 0.25 * sin(_shake_t * (1.3 + 0.4 * i) + i * 2.0)
			want = clampf(_pace_now + (place - s) * 1.5, 0.0, _spec.fast)
		else:
			# К щели — ровно к тому мигу, когда схватит первый
			var place := -_street.nearest(_shift(0.44, -1.15)) - 1.2 - float(_spec.apart) * 1.05 * i
			if (_gone[i] as float) > 0.0 or place - s > _due * float(_spec.fast) * 0.9:
				want = clampf((place - s) / maxf(_due, 0.25), 0.0, _spec.fast)
		var holds := i == 0 and _lead_hold > 0.0
		if holds:
			want = 0.0
		_speed[i] = lerpf(_speed[i], want, 1.0 - exp(-7.0 * delta))
		var next := s + (_speed[i] as float) * delta
		# Друг к другу — не ближе apart (стоящие рядом у решётки ещё не разбежались)
		if i > 0 and chasers[i - 1].visible and (_gone[i] as float) > 4.0:
			next = minf(next, maxf(s, (chaser_s[i - 1] as float) - float(_spec.apart)))
		var edge := float(_spec.bridge[0]) - 0.55
		if i > 0:
			# На мостки — по одному, а первый там и остался: двое встают у края
			next = minf(next, maxf(s, edge - 0.25 * (i - 1)))
		if not _broken:
			next = minf(next, maxf(s, hs - (1.5 if phase == Phase.TRAIL else 1.15)))
		var v := (next - s) / maxf(delta, 1e-4)
		_gone[i] += next - s
		chaser_s[i] = next
		var side := _side(i)
		if i > 0 and next > edge - 2.0:
			# У края — порознь, в свете жаровни (она справа), лицом через провал
			side = lerpf(side, [0.0, -0.72, 0.3][i], smoothstep(edge - 2.0, edge - 0.4, next))
		var p := _spot(next, side, sn.global_position.y)
		var near := p.distance_to(hero)
		var to_hero := _yaw(hero - p)
		var ahead := _yaw(trail.forward(next)) if next >= 0.0 else _yaw(_street.dir(-next))
		var yaw := ahead if v > 0.4 and near > 1.6 else to_hero
		sn.body.mood = SaintBody.Mood.GRAB if holds else (SaintBody.Mood.SCENE if not _running \
			else (SaintBody.Mood.HEARD if _broken else SaintBody.Mood.CHASE))
		sn.body.reach_at = hero + Vector3.UP * 1.4 if _running and near < 4.6 and not _broken else Vector3.INF
		sn.body.look_at = hero + Vector3.UP * 1.45 if near < 20.0 else Vector3.INF
		sn.drive(p, lerp_angle(sn.rotation.y, yaw, 1.0 - exp(-11.0 * delta)), v,
			SceneClips.pick("saint_run") if v > 5.2 or SceneClips.has("saint_run") else "run")
	for i in chasers.size():
		for k in i:
			if chasers[i].visible and chasers[k].visible and not (_broken and k == 0):
				closest = minf(closest, chasers[i].global_position.distance_to(chasers[k].global_position))


## Шаги за спиной до того, как обернулся: подходят и встают.
func _far_step(i: int) -> void:
	var at := _stand_spot([0.0, -0.9, 0.9][i % 3])
	AudioManager.play_3d("chase_steps", at + Vector3(0.0, 0.1, 3.0 - 0.6 * i), {"db": -5.0})


# ─── События на тропе ────────────────────────────────────────────────────────

## 1. Толчок: с края скалы сыплются камни, пыль; закрылся рукой.
func _quake() -> void:
	if events.has("quake") or hero_s < float(_spec.quake):
		return
	events.quake = true
	_shake = 1.3
	AudioManager.play_3d("quake", _player.global_position + Vector3(0.0, 2.0, -4.0), {"occlude": false})
	for i in 14:
		var s := hero_s + 2.5 + i * 0.75
		var side := (-1.0 if i % 3 == 0 else 1.0) * trail.half(s) * _rng.randf_range(0.6, 0.98)
		_debris.drop(trail.point(s, side), _rng.randf_range(0.18, 0.55), 7.0, 0.1 + i * 0.07, Vector3.ZERO, i % 2 == 0)
	for i in 3:
		_debris.puff(trail.point(hero_s + 3.0 + i * 2.6, 0.8) + Vector3.UP * 0.4, 1.3)
	_hold_near("Left", Vector3(-0.06, 0.13, -0.3))
	_push_camera(Vector3(-0.12, 0.05, 0.06))
	_later(_run, 1.15, func() -> void: _let_go("Left", 0.3))


## 2. Расселина: белые руки тянутся сбоку и дёргают.
func _hands_event() -> void:
	var hs: float = _spec.hands[0]
	var side: float = _spec.hands[1]
	var near := hero_s > hs - 11.0 and hero_s < hs + 9.0
	for i in _hands.size():
		var a := _hands[i]
		if a.visible != near:
			a.visible = near
			a.process_mode = Node.PROCESS_MODE_INHERIT if near else Node.PROCESS_MODE_DISABLED
			if near:
				a.body.reset()
		if near:
			var d := absf(hero_s - hs)
			a.body.mood = SaintBody.Mood.CHASE
			var hero := _player.global_position
			# Пока далеко — шарят в проходе, рядом — к плечу
			var grope := trail.point(hs + 0.25 * sin(Time.get_ticks_msec() * 0.004 + i * 2.0), side * (trail.half(hs) - 0.35)) + Vector3.UP * (1.25 + 0.2 * i)
			a.body.reach_at = grope.lerp(hero + Vector3.UP * (1.35 - 0.3 * i), clampf(1.6 - d, 0.0, 1.0))
			a.body.look_at = hero + Vector3.UP * 1.4
	if events.has("hands") or hero_s < hs - 0.25:
		return
	events.hands = true
	_grabbed(_run, hs, side)


func _grabbed(id: int, hs: float, side: float) -> void:
	var pull := trail.right(hs) * side
	var at := _player.global_position + Vector3.UP * 1.3 + pull * 0.5
	_pace = 0.0
	_walk_to(trail.point(hs + 0.1, side * (trail.half(hs) - 0.5)), 2.6)
	_look_to(trail.point(hs, side * (trail.half(hs) + 0.6)) + Vector3.UP * 1.45, 320.0)
	_shake = maxf(_shake, 1.0)
	_push_camera(Vector3(0.06, 0.0, 0.22))
	AudioManager.play_3d("grab", at, {"db": 5.0, "occlude": false})
	AudioManager.play_3d("saint_growl", at, {"db": 5.0, "occlude": false})
	AudioManager.play_2d("struggle", {"db": -4.0})
	_player.arms().set_struggle(true)
	if not await _beat(id, 0.62):
		return
	_player.arms().set_struggle(false)
	_push_camera(Vector3(-0.06, 0.0, -0.18))
	AudioManager.play_3d("cloth_rustle", at, {"db": 8.0, "occlude": false})
	_goal = Vector3.INF
	_pace = _spec.run
	_look_to(_ahead, 170.0)


## 3. Святой срывается сверху впереди, лежит, поднимается — герой обегает.
func _faller_event(delta: float) -> void:
	if not events.has("faller") and hero_s >= float(_spec.faller[0]):
		events.faller = true
		_faller_s = float(_spec.faller[0]) + float(_spec.faller[1])
		_faller_t = 0.0
		var p := trail.point(_faller_s, _spec.faller[2])
		_faller.wake_at(p + Vector3.UP * 6.0, _yaw(trail.right(_faller_s)), false)
		_faller.stand_clip = "fall_flat"
		_faller.body.stand("fall_flat", true, 1.3)
		_debris.drop(trail.point(_faller_s - 0.6, -1.2), 0.35, 6.0, 0.1)
		_debris.drop(trail.point(_faller_s + 0.7, -1.3), 0.25, 6.0, 0.25)
		AudioManager.play_3d("stone_drop", p + Vector3.UP * 5.0, {"db": 3.0, "occlude": false})
	if _faller_t < 0.0:
		return
	var was := _faller_t
	_faller_t += delta
	var ground := trail.point(_faller_s, _spec.faller[2])
	const FALL := 0.62
	_faller.body.mood = SaintBody.Mood.SCENE
	if _faller_t < FALL:
		var k := _faller_t / FALL
		_faller.drive(ground + Vector3.UP * 6.0 * (1.0 - k * k), _faller.rotation.y, 0.0)
		return
	if was < FALL:
		_shake = maxf(_shake, 0.8)
		_push_camera(Vector3(0.05, 0.0, 0.08))
		AudioManager.play_3d("body_fall", ground, {"db": 10.0, "occlude": false})
		_debris.puff(ground + Vector3.UP * 0.1 - trail.forward(_faller_s) * 0.5, 0.45)
		_look_to(func() -> Vector3: return _faller.global_position + Vector3.UP * 0.5, 160.0)
		_later(_run, 0.75, func() -> void: _look_to(_ahead, 150.0))
	var t := _faller_t - FALL
	if t < 0.45:
		_faller.drive(ground, _faller.rotation.y, 0.0)
		return
	if was - FALL < 0.45:
		_faller.stand_clip = SceneClips.pick("drop_and_rise")
		_faller.character.reset_motion()
		_faller.body.stand(_faller.stand_clip, true, 1.9)
		_faller._voice("chase")
		AudioManager.play_3d("saint_growl", ground + Vector3.UP * 0.5, {"db": 4.0, "occlude": false})
	_faller.drive(ground, _faller.rotation.y, 0.0)
	if hero_s > _faller_s + 9.0:
		_faller.rest()
		_faller_t = -1.0


## 4. Мостки: трещат под героем; за ними он оборачивается — ломаются под первым, двое остаются у края.
func _bridge_event(delta: float) -> void:
	var s0: float = _spec.bridge[0]
	var s1: float = _spec.bridge[1]
	if not _broken:
		if hero_s > s0 - 0.3 and hero_s < s1 + 0.3:
			_creak -= delta
			if _creak <= 0.0:
				_creak = 0.24
				AudioManager.play_3d("beam_creak", _player.global_position, {"db": 8.0, "occlude": false})
				if _rng.randf() < 0.5:
					AudioManager.play_3d("wood_strain", _player.global_position, {"db": 0.0, "occlude": false})
				_shake = maxf(_shake, 0.4)
		if hero_s > s0 - 2.0 and hero_s < s1 + 4.0:
			for i in _boards.size() - 2:
				var home := _board_home[i]
				var d := Vector2(home.origin.x - _player.global_position.x, home.origin.z - _player.global_position.z).length()
				_boards[i].global_position = home.origin - Vector3.UP * 0.07 * exp(-d * d * 1.6)
		if hero_s > s0 + 2.0 and not events.has("dip"):
			# Доска просела под ногой
			events.dip = true
			_push_camera(Vector3(-0.16, 0.0, 0.1))
			_shake = maxf(_shake, 0.8)
			AudioManager.play_3d("boards_break", _player.global_position, {"db": 0.0, "occlude": false})
		if hero_s > s1 + 0.9 and not events.has("turn"):
			events.turn = true
			_at_edge(_run)
		if (chaser_s[0] as float) > s0 + 2.1 and events.has("turn"):
			_break_bridge()
	else:
		for i in _boards.size():
			var b := _boards[i]
			if not b.visible:
				continue
			_board_v[i] = (_board_v[i] as Vector3) + Vector3.DOWN * 12.0 * delta
			b.global_position += _board_v[i] * delta
			b.rotate_x((0.9 + 0.4 * (i % 3)) * delta * (1 if i % 2 else -1) * 3.0)
			if b.global_position.y < _board_home[i].origin.y - float(_spec.chasm_depth) - 1.0:
				b.visible = false
		var sn := chasers[0]
		if sn.visible:
			# Падает молча, руки — к герою
			_fallen_v += 9.0 * delta
			sn.drive(sn.global_position + Vector3.DOWN * _fallen_v * delta + trail.forward(s0) * 0.9 * delta, sn.rotation.y, 0.0)
			if sn.global_position.y < trail.point(s0).y - float(_spec.chasm_depth) - 1.0:
				AudioManager.play_3d("body_fall", sn.global_position, {"db": 6.0, "occlude": false})
				sn.rest()


## Остановился за провалом, обернулся, смотрит — пока скала снова не вздрогнет.
func _at_edge(id: int) -> void:
	_pace = 0.0
	_walk_to(trail.point(float(_spec.bridge[1]) + 2.1, 0.1), 2.0)
	_clear_goal = 1.0
	_lens(70.0, 0.3)
	_look_to(func() -> Vector3:
		return chasers[0].global_position + Vector3.UP * 1.1 if chasers[0].visible and chasers[0].global_position.y > trail.point(47.0).y - 3.0 \
			else trail.point(float(_spec.bridge[0]) - 0.6) + Vector3.UP * 1.25, 130.0)
	if not await _beat(id, 1.1):
		return
	# Двое стоят у края. И снова запели
	_lens(50.0, 1.6)
	for i in [1, 2]:
		chasers[i]._voice("normal")
	if not await _beat(id, float(_spec.look_back) - 1.1):
		return
	_clear_goal = 0.0
	_lens(77.0, 0.35)
	for i in [1, 2]:
		chasers[i].hush()
	_shake = 1.2
	AudioManager.play_3d("quake", _player.global_position + Vector3(0.0, 3.0, 2.0), {"db": 2.0, "occlude": false})
	_push_camera(Vector3(-0.1, 0.0, 0.1))
	if not await _beat(id, 0.35):
		return
	_goal = Vector3.INF
	_pace = float(_spec.run) + 0.2
	_look_to(_ahead, 170.0)


func _break_bridge() -> void:
	_broken = true
	events.bridge = true
	_set_solid(_bridge_body, false)
	var at := trail.point(chaser_s[0])
	AudioManager.play_3d("boards_break", at, {"db": 9.0, "occlude": false})
	AudioManager.play_3d("wood_fall", at, {"db": 4.0, "occlude": false})
	_shake = maxf(_shake, 0.7)
	_debris.puff(at, 1.2)
	for i in _boards.size():
		_board_v[i] = Vector3(_rng.randf_range(-0.6, 0.6), _rng.randf_range(-0.4, 1.6), _rng.randf_range(-0.6, 0.6))
	var sn := chasers[0]
	sn.hush()
	sn.body.look_at = _player.global_position + Vector3.UP * 1.4
	sn.stand_clip = SceneClips.pick("bridge_fall")
	_fallen_v = 0.0
	for i in [1, 2]:
		chasers[i].hush()
		chasers[i].stand_clip = SceneClips.pick("edge_stand")


## Туман отступает (видно троих в решётке, двоих у края) и сгущается обратно.
func _fog(k: float) -> void:
	if is_equal_approx(k, _clear):
		return
	if _clear <= 0.0:
		_fog_was = Vector2(PsxMaterial.global_param("psx_fog_start"), PsxMaterial.global_param("psx_fog_end"))
	_clear = k
	PsxMaterial.set_global("psx_fog_start", lerpf(_fog_was.x, 7.0, k))
	PsxMaterial.set_global("psx_fog_end", lerpf(_fog_was.y, 21.0, k))


## 5. Последние метры рушится сама скала: обвал идёт за спиной.
func _collapse_event(delta: float) -> void:
	if not events.has("collapse"):
		if hero_s < float(_spec.collapse):
			return
		events.collapse = true
		_front = hero_s - 7.0
		_rumble_t = 0.0
		_rock_t = 0.0
		_shake = 1.4
	var gap := hero_s - _front
	_front = minf(_front + remap(clampf(gap, 2.5, 9.0), 2.5, 9.0, 4.2, 6.5) * delta, maxf(_front, hero_s - 2.4))
	_shake = maxf(_shake, 0.8)
	_rumble_t -= delta
	if _rumble_t <= 0.0:
		_rumble_t = 1.5
		AudioManager.play_3d("quake", trail.point(maxf(_front, 1.0)) + Vector3.UP * 2.0, {"occlude": false})
	_rock_t -= delta
	if _rock_t <= 0.0:
		_rock_t = 0.085
		# Глыбы — сразу за спиной, во всю ширину; впереди — у стен: проход свободен, но края скалы уже нет
		var s := _front + _rng.randf_range(-1.2, 0.6)
		_debris.drop(trail.point(s, _rng.randf_range(-1.0, 1.0) * trail.half(s)), _rng.randf_range(0.7, 1.7), 6.0)
		if _rng.randf() < 0.8:
			var f := hero_s + _rng.randf_range(3.0, 9.0)
			var size := _rng.randf_range(0.25, 1.15)
			var side := (1.0 if _rng.randf() < 0.5 else -1.0) * (trail.half(f) - _rng.randf_range(-0.35, 0.1) + size * 0.25)
			_debris.drop(trail.point(f, side), size, 6.5, 0.0, trail.right(f) * -signf(side) * _rng.randf_range(0.0, 0.5))
	if hero_s > float(_spec.end) - 8.0 and not events.has("arm"):
		events.arm = true
		_hold_near("Left", Vector3(-0.05, 0.15, -0.3))


# ─── Конец ───────────────────────────────────────────────────────────────────

## Удар в спину, падение, чернота. Дальше — полная тишина и загрузка уровня 2 (GameState.to_camp).
func _finish(id: int) -> void:
	_set_phase(Phase.END)
	_fog(0.0)
	_let_go("", 0.05)
	for cts in get_tree().get_nodes_in_group("click_to_start"):
		cts.blocked = true
	_pace = 0.0
	_player.drive = Vector3.ZERO
	var eye := _player.eye_camera()
	eye.rotation = Vector3.ZERO
	_player.body().camera_kick = Vector3.ZERO
	# Падает: своя камера — вперёд и вниз, на щёку
	var cam := Camera3D.new()
	cam.fov = eye.fov
	cam.near = eye.near
	cam.far = eye.far
	cam.cull_mask = eye.cull_mask
	add_child(cam)
	cam.global_transform = eye.global_transform
	cam.make_current()
	_player.body().visible = false
	AudioManager.play_2d("hit_head")
	AudioManager.play_3d("rubble_fall", cam.global_position, {"db": 6.0, "occlude": false})
	var fw := trail.forward(hero_s)
	var from := cam.global_transform
	var to := Transform3D(Basis(Vector3.UP, _yaw(fw) + 0.5) * Basis(Vector3.RIGHT, -0.12) * Basis(Vector3.BACK, 1.35),
		trail.point(hero_s + 1.3) + Vector3.UP * 0.17)
	for i in 5:
		_debris.drop(trail.point(hero_s + 1.5 + i * 0.6, _rng.randf_range(-1.2, 1.2)), _rng.randf_range(0.3, 0.9), 6.0, i * 0.05)
	var tw := _tween()
	tw.tween_method(func(k: float) -> void:
		var b := from.basis.get_rotation_quaternion().slerp(to.basis.get_rotation_quaternion(), k)
		cam.global_transform = Transform3D(Basis(b), from.origin.lerp(to.origin, k) + Vector3.UP * 0.12 * sin(k * PI)), 0.0, 1.0, 0.55) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await tw.finished
	if id != _run:
		return
	AudioManager.play_2d("body_fall")
	if not await _beat(id, 0.12):
		return
	TravelBlack.cover(get_tree())
	_over = true


# ─── Герой: идёт, смотрит, берётся ───────────────────────────────────────────

func _physics_process(delta: float) -> void:
	if _player == null or phase == Phase.IDLE or phase == Phase.END:
		return
	ThreatDirector.report_threat(_player.global_position, 1.0, 30.0, self)
	_camera(delta)
	if phase == Phase.TRAIL:
		_trail_phase(delta)
		if phase != Phase.TRAIL:
			return
	_drive_hero(delta)
	_move_chasers(delta)
	if _clear != _clear_goal:
		_fog(move_toward(_clear, _clear_goal, delta * 1.1))
	if _running and not _broken:
		# Свет троих бежит вместе с ними: оглянулся — видно, кто сзади
		_stage.global_position = _stage.global_position.lerp(chasers[0].global_position.lerp(_player.global_position, 0.2) + Vector3.UP * 2.3,
			1.0 - exp(-9.0 * delta))
	# На тропе — впереди героя: видно, куда бежит
	var ahead := trail.forward(maxf(hero_s, 0.0)) * 2.4 if phase == Phase.TRAIL else Vector3.ZERO
	_fill.global_position = _fill.global_position.lerp(_player.eye_camera().global_position + Vector3.UP * 0.3 + ahead, 1.0 - exp(-8.0 * delta))


func _walk_to(at: Vector3, speed: float) -> void:
	_way.clear()
	_goal = at
	_pace = speed


## Бежит через точки points: до первой — по навмешу (где бы ни стоял), дальше — прямо.
func _run_to(points: Array, speed: float) -> void:
	_way = NavigationServer3D.map_get_path(get_world_3d().navigation_map, _player.global_position, points[0], true)
	if _way.size() > 1:
		_way.remove_at(0)
	_way.append_array(points)
	_goal = _way[0]
	_pace = speed


## Дошёл до точки пути — к следующей.
func _next_goal() -> void:
	if _way.is_empty():
		return
	var d := _way[0] - _player.global_position
	if Vector2(d.x, d.z).length() < 0.45:
		_way.remove_at(0)
		if not _way.is_empty():
			_goal = _way[0]


func _lens(fov: float, time: float) -> void:
	_tween().set_trans(Tween.TRANS_SINE).tween_property(_player.eye_camera(), "fov", fov, time)


func _drive_hero(delta: float) -> void:
	_pace_now = move_toward(_pace_now, _pace, delta * 16.0)
	_next_goal()
	var at := _player.global_position
	var to := Vector3.ZERO
	if _goal != Vector3.INF:
		to = Vector3(_goal.x - at.x, 0.0, _goal.z - at.z)
		var d := to.length()
		_player.drive = to / d * minf(_pace_now, d * 8.0 if _way.size() < 2 else INF) if d > 0.05 else Vector3.ZERO
	elif phase == Phase.TRAIL and _pace_now > 0.05:
		var s := hero_s + 1.3
		to = trail.point(s, _lane(s)) - at if s >= 0.0 else _street.at(-s) - at
		to.y = 0.0
		_player.drive = to.normalized() * _pace_now
	else:
		_player.drive = Vector3.ZERO
	# Зацепился (не должен) — переставить вперёд: сцена не встанет никогда
	_still_t += delta
	if _still_at.distance_to(at) > 0.25 or _player.drive.length() < 1.0:
		_still_t = 0.0
		_still_at = at
	elif _still_t > 0.5:
		stuck += 1
		_still_t = 0.0
		var on := _goal if _goal != Vector3.INF else trail.point(maxf(hero_s, 0.0) + 0.6, _lane(hero_s))
		_player.global_position = Vector3(on.x, maxf(on.y, at.y) + 0.05, on.z)


## Дошёл до цели (или прошло limit с). false — сцену прервали.
func _arrive(id: int, limit: float, near := 0.2) -> bool:
	var t := 0.0
	while t < limit:
		await get_tree().physics_frame
		if id != _run or not is_inside_tree():
			return false
		if get_tree().paused:
			continue
		t += get_physics_process_delta_time()
		var d := _goal - _player.global_position
		if _way.size() < 2 and Vector2(d.x, d.z).length() < near:
			break
	return true


## Смотреть на точку (Vector3 или Callable); k — жёсткость пружины: 30 — медленно, 120 — быстро, 300 — рывком.
func _look_to(target: Variant, k: float) -> void:
	_gaze = target
	_gaze_k = k


func _process(delta: float) -> void:
	if _player == null or phase == Phase.IDLE or phase == Phase.END or get_tree().paused:
		return
	if _gaze != null:
		var p: Vector3 = _gaze.call() if _gaze is Callable else _gaze
		var want := _player.look_at_angles(p)
		var now := _player.get_look()
		var steps := maxi(ceili(delta * 120.0), 1)
		var dt := delta / steps
		var c := 2.0 * 0.74 * sqrt(_gaze_k)
		for i in steps:
			var d := Vector2(wrapf(want.x - now.x, -PI, PI), want.y - now.y)
			_gaze_v += (d * _gaze_k - _gaze_v * c) * dt
			now += _gaze_v * dt
		_player.set_look(now.x, now.y)
	_update_hands(delta)


## Кисть side — к точке at (мир), и дальше едет вместе с вещью n. push — упёрся ладонью, иначе взялся; snap — точка
## примерная: взяться за ближайший край.
func _hold_piece(side: String, n: Node3D, at: Vector3, push := false, snap := true) -> void:
	var l := n.global_transform.affine_inverse() * (_rim(n, at) if snap else at)
	_grips[side] = {"at": func() -> Vector3: return n.global_transform * l, "push": push, "w": _grips.get(side, {}).get("w", 0.0),
		"to": 1.0, "rate": 1.0 / 0.16}


## Кисть в осях камеры: заслонился, ведёт рукой по скале (push — ладонью наружу).
func _hold_near(side: String, off: Vector3, push := false) -> void:
	_grips[side] = {"at": func() -> Vector3: return _player.eye_camera().global_transform * off, "push": push,
		"w": _grips.get(side, {}).get("w", 0.0), "to": 1.0, "rate": 1.0 / 0.2}


func _let_go(side := "", time := 0.2) -> void:
	for sd: String in _grips:
		if side == "" or sd == side:
			_grips[sd].to = 0.0
			_grips[sd].rate = 1.0 / maxf(time, 0.01)


## Вершина меша, ближайшая к точке: за неё и берётся.
func _rim(n: Node3D, at: Vector3) -> Vector3:
	var m := (n as MeshInstance3D).mesh
	var l := n.global_transform.affine_inverse() * at
	var best := INF
	var out := l
	for si in m.get_surface_count():
		for v: Vector3 in m.surface_get_arrays(si)[Mesh.ARRAY_VERTEX]:
			var d := v.distance_squared_to(l)
			if d < best:
				best = d
				out = v
	return n.global_transform * out


func _update_hands(delta: float) -> void:
	var arms := _player.arms()
	for side: String in _grips.keys():
		var g: Dictionary = _grips[side]
		g.w = move_toward(g.w, g.to, delta * float(g.rate))
		if g.w <= 0.0 and g.to <= 0.0:
			_grips.erase(side)
			arms.script_hands.erase(side)
			continue
		var mir := -1.0 if side == "Left" else 1.0
		var look := _player.global_basis
		var shoulder := _player.eye_camera().global_position + look * Vector3(0.2 * mir, -0.25, 0.02)
		var at: Vector3 = g.at.call()
		var to := (at - shoulder).normalized()
		var dir := to
		var palm := (look * Vector3(-0.6 * mir, -0.8, 0.0)).normalized()
		if g.push:
			# Ладонь вперёд, пальцы вверх и чуть внутрь
			palm = (look * Vector3(0.0, 0.0, -1.0)).normalized()
			dir = (look * Vector3(-0.25 * mir, 1.0, -0.15)).normalized()
		var wrist := at - dir * 0.09 - (palm * 0.03 if g.push else Vector3.ZERO)
		arms.script_hands[side] = {"at": wrist, "dir": dir, "palm": palm, "w": smoothstep(0.0, 1.0, g.w), "curl": 18.0 if g.push else 62.0}


# ─── Камера, помощники ───────────────────────────────────────────────────────

func _push_camera(v: Vector3) -> void:
	_kick_v += v * 14.0


## Дрожь (затухает) и толчки (пружина) — поверх взгляда героя.
func _camera(delta: float) -> void:
	_shake_t += delta
	_shake = move_toward(_shake, 0.0, delta * 1.1)
	var steps := maxi(ceili(delta * 120.0), 1)
	for i in steps:
		var dt := delta / steps
		_kick_v += (-150.0 * _kick - 17.0 * _kick_v) * dt
		_kick += _kick_v * dt
	_roll = lerpf(_roll, _roll_goal, 1.0 - exp(-7.0 * delta))
	var a := minf(_shake, 1.2) * 0.02
	var t := _shake_t
	_player.body().camera_kick = _kick + Vector3(sin(t * 41.0) * a, sin(t * 33.0 + 1.7) * a, _roll + sin(t * 27.0 + 4.0) * a * 1.2)


func _set_phase(p: Phase) -> void:
	if p == phase:
		return
	phase = p
	phase_changed.emit(p)


func _glow(l: OmniLight3D, energy: float, time: float) -> void:
	l.visible = true
	_tween().tween_property(l, "light_energy", energy, time)


func _tween() -> Tween:
	var tw := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_tweens.append(tw)
	return tw


## Пауза сценария; false — сцену за это время прервали.
func _beat(id: int, t: float) -> bool:
	await get_tree().create_timer(t, false, true).timeout
	return id == _run and is_inside_tree()


func _later(id: int, t: float, f: Callable) -> void:
	if await _beat(id, t):
		f.call()


# ─── Отладка (панель 0: «К воротам») ─────────────────────────────────────────

## Поставить прорыв в начало, как будто его ещё не было.
func rewind() -> void:
	_run += 1
	_stop_tweens()
	events = {}
	if _player == null:
		return
	_fog(0.0)
	_clear_goal = 0.0
	_set_phase(Phase.IDLE)
	_rest_all()
	for n: Node3D in _home:
		n.transform = _home[n]
	for n in _solids:
		_set_solid(_solids[n], true)
	_set_solid(_block, true)
	_set_solid(_bridge_body, true)
	_broken = false
	_fallen_v = 0.0
	for i in _boards.size():
		_boards[i].global_transform = _board_home[i]
		_boards[i].visible = true
		_board_v[i] = Vector3.ZERO
	_stage.visible = false
	_fill.visible = false
	_grips.clear()
	_player.arms().script_hands.clear()
	_player.arms().set_struggle(false)
	_gaze = null
	_goal = Vector3.INF
	_way.clear()
	_pace = 0.0
	_player.eye_camera().fov = 70.0
	_fill.omni_range = 3.4
	_player.crouch(false)
	_roll = 0.0
	_roll_goal = 0.0
	_kick = Vector3.ZERO
	_kick_v = Vector3.ZERO
	_player.body().camera_kick = Vector3.ZERO
	_player.drive = Vector3.ZERO
