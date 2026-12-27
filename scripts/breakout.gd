class_name Breakout
extends Node3D
## Прорыв — концовка уровня 1 в полной игре (этап 8, часть 1; CLAUDE.md §3 «Концовка уровня 1»). После креста над скалой
## (scripts/demo_end.gd) сюда передаётся управление:
##  1. TURN  — тишина, сзади топот босых ног, голову рывком разворачивает к решётке; чекпойнт breakout;
##  2. RUN   — трое святых бегут по улице, герой в три рывка (ПКМ) растаскивает завал в щели (набор gap_barricade);
##  3. SQUEEZE — протискивается сам, хватают за плечо, вырывается;
##  4. TRAIL — тропа (scripts/breakout_trail.gd): толчок, руки из расселины, святой сверху, мостки, обвал;
##  5. END   — удар в спину, падение, чернота; в тишине грузится уровень 2.
## Святых ведёт сценарий, а не слух: по улице — по навмешу, по тропе — по её оси, скорость — от расстояния до героя.
## Поймали — обычное «очнулся» у breakout: on_respawn() возвращает всё на места.
## В сборке itch прорыва нет (tma/demo/end_at_gate): остаётся конец демо у ворот.

const D := preload("res://data/level_1_western_street.gd")
enum Phase { IDLE, TURN, RUN, SQUEEZE, TRAIL, END }

## Тест: 1 — прорыв есть, 0 — нет, −1 — по настройке проекта.
static var force := -1

signal finished
signal phase_changed(phase: Phase)

var phase := Phase.IDLE
var pulls := 0
var catches := 0
var trail: BreakoutTrail
## Где герой на тропе (м вдоль, поперёк) и ближайший преследователь — для теста и отладки.
var hero_s := 0.0
var chasers: Array[BreakoutSaint] = []
var chaser_s := [0.0, 0.0, 0.0]
var events := {}

var _spec: Dictionary = D.BREAKOUT
var _lvl: Node3D
var _player: Player
var _mats: Dictionary
var _gap := Vector3.ZERO
var _block: StaticBody3D
var _back_wall: StaticBody3D
var _pieces: Node3D
var _home := {}
var _solids := {}
var _debris: BreakoutDebris
var _faller: BreakoutSaint
var _faller_body: StaticBody3D
var _faller_t := -1.0
var _faller_s := 0.0
var _faller_side := 0.0
var _hands: Array[CutsceneActor] = []
var _boards: Array[MeshInstance3D] = []
var _board_home: Array[Transform3D] = []
var _board_v: Array = []
var _bridge_body: StaticBody3D
var _edge_wall: StaticBody3D
var _broken := false
var _fallen_v := 0.0
var _creak := 0.0
var _front := 0.0
var _rock_t := 0.0
var _rumble_t := 0.0
var _busy_pull := false
var _hold := 0.0
var _run_t := 0.0
var _wait := 0.0
var _smooth_speed := 0.0
var _slow_t := 0.0
var _path: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array(), PackedVector3Array()]
var _repath := 0.0
var _shake := 0.0
var _shake_t := 0.0
var _kick := Vector3.ZERO
var _kick_v := Vector3.ZERO
var _roll := 0.0
var _squeeze := 0.0
var _tweens: Array[Tween] = []
var _rng := RandomNumberGenerator.new()
## Туман у провала: 0 — обычный, 1 — отступил; обычные начало и конец.
var _clear := 0.0
var _fog_was := Vector2.ZERO
## Каждая поимка и каждый старт — новый номер: ждущие шаги прошлого захода по нему узнают, что опоздали.
var _run := 0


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
	_back_wall = _wall_at(0.4)
	_edge_wall = _wall_at(float(_spec.bridge[1]) + 0.05)
	_set_solid(_back_wall, false)
	_set_solid(_edge_wall, false)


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


## Невидимая стена поперёк тропы.
func _wall_at(s: float) -> StaticBody3D:
	var b := _solid(self, Vector3(5.0, 4.0, 0.3), Vector3.UP * 1.5)
	b.global_position = trail.point(s)
	b.rotation.y = _yaw(trail.forward(s))
	return b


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
		var e: Array = _spec.chasers[i]
		chasers.append(_saint(e[0], "Chaser%d" % i))
	_faller = _saint(1, "Faller")
	_faller_body = StaticBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = CylinderShape3D.new()
	cs.shape.radius = 0.42
	cs.shape.height = 0.7
	cs.position.y = 0.35
	_faller_body.add_child(cs)
	add_child(_faller_body)
	_set_solid(_faller_body, false)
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
	# Разбор клипов — заранее: первый кадр с новым клипом иначе дёргается
	for sn: BreakoutSaint in chasers + [_faller]:
		for clip in ["run", "run_fast", "idle_old", "walk_injured_fast", "hold_down", "fall_flat", SceneClips.pick("drop_and_rise")]:
			ClipSteps.of(sn.character.skeleton, sn.character.model, clip)
	Awaken.woke_up.connect(_on_woke_up)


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
	sn.caught_player.connect(func(s: Saint) -> void: Awaken.caught_by_saint(s, _player))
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
	_set_solid(_faller_body, false)
	for a in _hands:
		a.visible = false
		a.process_mode = Node.PROCESS_MODE_DISABLED
	_debris.clear()


# ─── Начало ──────────────────────────────────────────────────────────────────

## После креста: пение оборвалось, силуэт ещё над скалой. Топот, рывок головы, управление, чекпойнт.
func begin() -> void:
	_run += 1
	var id := _run
	_set_phase(Phase.TURN)
	_player.set_locked(true)
	# Остальные святые уровня своё отыграли: в погоне их нет
	for sn in _lvl.saints():
		sn.visible = false
		sn.process_mode = Node.PROCESS_MODE_DISABLED
	if _player.hands():
		_player.hands().drop_all()
	AudioManager.false_alarms_enabled = false
	_lvl.fire_shadows = false
	_place_chasers()
	var far: Vector3 = _lvl.cell_point(_spec.from.x, _spec.from.y)
	for i in 3:
		_later(id, float(_spec.steps_before_turn) * i / 3.0, func() -> void: _far_steps(far))
	await _pause(_spec.steps_before_turn)
	if id != _run:
		return
	# Рывок: голову разворачивает к решётке, с перелётом
	var gate: Dictionary = D.KEY_CHAIN.gate
	var at: Vector3 = _lvl.cell_point((int(gate.from) + int(gate.to)) / 2, gate.row) + Vector3.UP * 1.3
	var from := _player.get_look()
	var to := _player.look_at_angles(at)
	AudioManager.play_2d("shove", {"db": -4.0})
	_player.footstep.emit(Player.MoveMode.WALK)
	_shake = 0.5
	var turn := wrapf(to.x - from.x, -PI, PI)
	var tw := _tween()
	tw.tween_method(func(k: float) -> void: _player.set_look(from.x + turn * k, lerpf(from.y, to.y, minf(k, 1.0))), 0.0, 1.06, 0.26) \
		.set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tw.tween_method(func(k: float) -> void: _player.set_look(from.x + turn * k, to.y), 1.06, 1.0, 0.16)
	await tw.finished
	if id != _run:
		return
	_player.set_locked(false)
	_free_hero()
	# Чекпойнт: лицом к щели — очнувшись, герой сразу видит, куда бежать
	var spot := _player.global_position
	_lvl.set_checkpoint("breakout", spot, _yaw(_gap - spot))
	_start_run()


## Решётка открыта, крест уже был: сразу погоня (отладка) или после «очнулся».
func _start_run() -> void:
	_free_hero()
	_wait = float(_spec.mercy) if catches >= int(_spec.mercy_after) else 0.0
	_run_t = 0.0
	_repath = 0.0
	_set_phase(Phase.RUN)
	if _wait <= 0.0:
		_wake_chasers()


func _free_hero() -> void:
	_player.free_run = true
	_lvl.hints().only = "run"
	_player.stamina = _player.stamina_max
	_player.set("_exhausted", false)
	_player.pinned = false
	_player.drive = Vector3.ZERO


func _place_chasers() -> void:
	var from: Vector3 = _lvl.cell_point(_spec.from.x, _spec.from.y)
	for i in chasers.size():
		var e: Array = _spec.chasers[i]
		chasers[i].home = from + Vector3(e[1], 0.0, e[2])
		chaser_s[i] = -100.0


func _wake_chasers() -> void:
	_place_chasers()
	for i in chasers.size():
		chasers[i].wake_at(chasers[i].home, 0.0)
		_path[i] = PackedVector3Array()


func _on_woke_up() -> void:
	if phase == Phase.IDLE and GameState.current_checkpoint == "breakout" and events.get("respawn", false):
		events.erase("respawn")
		_run += 1
		_start_run()


## Уровень возвращает мир к чекпойнту (в черноте): завал, мостки, святые — как были.
func on_respawn() -> void:
	if phase == Phase.IDLE and _run == 0:
		return
	_run += 1
	for tw in _tweens:
		if tw and tw.is_valid():
			tw.kill()
	_tweens.clear()
	catches += 1
	_reset_world()
	events = {"respawn": true}
	for sn in _lvl.saints():
		sn.visible = false
		sn.process_mode = Node.PROCESS_MODE_DISABLED


func _reset_world() -> void:
	_fog(0.0)
	_set_phase(Phase.IDLE)
	pulls = 0
	_busy_pull = false
	_hold = 0.0
	hero_s = 0.0
	_rest_all()
	for n: Node3D in _home:
		n.transform = _home[n]
	for n in _solids:
		_set_solid(_solids[n], true)
	_set_solid(_block, true)
	_set_solid(_back_wall, false)
	_set_solid(_edge_wall, false)
	_set_solid(_bridge_body, true)
	_broken = false
	_fallen_v = 0.0
	for i in _boards.size():
		_boards[i].global_transform = _board_home[i]
		_boards[i].visible = true
		_board_v[i] = Vector3.ZERO
	_front = 0.0
	_shake = 0.0
	_roll = 0.0
	_kick = Vector3.ZERO
	_kick_v = Vector3.ZERO
	_player.body().camera_kick = Vector3.ZERO
	_player.pinned = false
	_player.drive = Vector3.ZERO


# ─── Кадр ────────────────────────────────────────────────────────────────────

func _physics_process(delta: float) -> void:
	if _player == null or phase == Phase.IDLE or phase == Phase.END:
		return
	_camera(delta)
	if Awaken.busy:
		return
	ThreatDirector.report_threat(_player.global_position, 1.0, 30.0, self)
	var v := Vector2(_player.velocity.x, _player.velocity.z).length()
	_smooth_speed = lerpf(_smooth_speed, v, 1.0 - exp(-7.0 * delta))
	match phase:
		Phase.RUN:
			_run_phase(delta)
		Phase.SQUEEZE:
			_squeeze_phase(delta)
		Phase.TRAIL:
			_trail_phase(delta)


## Бежит ли герой (или его держит сценарий): тогда его не догоняют.
func _safe() -> bool:
	return _smooth_speed > float(_spec.run_speed) or _hold > 0.0 or _player.locked or GameState.god_mode


func _run_phase(delta: float) -> void:
	if _wait > 0.0:
		_wait -= delta
		if _wait > 0.0:
			_far_beat(delta)
			_prompt()
			return
		_wake_chasers()
	_run_t += delta
	_far_beat(delta)
	_repath -= delta
	var fresh := _repath <= 0.0
	if fresh:
		_repath = 0.2
	for i in chasers.size():
		_run_to_hero(i, fresh, delta)
	_prompt()


## По улице и площади — путь по навмешу к герою.
func _run_to_hero(i: int, fresh: bool, delta: float) -> void:
	var sn := chasers[i]
	if sn.state == Saint.State.CATCH:
		return
	var at := sn.global_position
	var hero := _player.global_position
	var to := Vector2(hero.x - at.x, hero.z - at.z)
	if to.length() < 6.0 + i:
		sn.body.reach_at = hero + Vector3.UP * 1.35
		sn.body.look_at = sn.body.reach_at
	if to.length() < float(_spec["catch"]) and not GameState.god_mode and not Awaken.busy:
		sn.seize()
		return
	if fresh or _path[i].is_empty():
		var map := get_world_3d().navigation_map
		var side := Vector3((i - 1) * 0.7, 0.0, 0.0) if to.length() > 5.0 else Vector3.ZERO
		_path[i] = NavigationServer3D.map_get_path(map, at, hero + side, true)
	var goal := hero
	if to.length() > 1.6:
		for p in _path[i]:
			if Vector2(p.x - at.x, p.z - at.z).length() > 0.45 and p != _path[i][0]:
				goal = p
				break
	var dir := Vector3(goal.x - at.x, 0.0, goal.z - at.z)
	# Далеко отстал (герой убежал в город) — прибавляет
	var speed: float = _spec.speed if to.length() < 40.0 else _spec.fast
	speed *= [1.0, 0.985, 1.01][i]
	if dir.length() > 0.05:
		at += dir.normalized() * minf(speed * delta, dir.length())
	at.y = _floor_y(at)
	var yaw := lerp_angle(sn.rotation.y, _yaw(dir if dir.length() > 0.05 else hero - at), 1.0 - exp(-10.0 * delta))
	sn.body.mood = SaintBody.Mood.CHASE
	sn.drive(at, yaw, speed)


func _floor_y(at: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.9, at + Vector3.DOWN * 1.2, 1, [_player.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return lerpf(at.y, hit.position.y, 0.5) if not hit.is_empty() else at.y


## Топот вдалеке, пока святых не видно в тумане.
func _far_beat(delta: float) -> void:
	_creak -= delta
	if _creak > 0.0:
		return
	_creak = 0.17
	var sn: BreakoutSaint = chasers[_rng.randi() % 3]
	var at := sn.global_position if sn.visible else sn.home
	if at.distance_to(_player.global_position) > 9.0:
		_far_steps(at)


func _far_steps(at: Vector3) -> void:
	AudioManager.play_3d("chase_steps", at + Vector3.UP * 0.1)


# ─── Завал ───────────────────────────────────────────────────────────────────

func _near_gap() -> bool:
	if phase != Phase.RUN or _busy_pull or _player.locked or pulls >= 3:
		return false
	var to := _gap + Vector3.UP * 0.9 - _player.eye_camera().global_position
	var flat := Vector2(to.x, to.z)
	if flat.length() > float(_spec.reach) + (1.6 if pulls < 2 else 1.0) or absf(_player.global_position.x - _gap.x) > 1.7:
		return false
	var look := -_player.eye_camera().global_basis.z
	return Vector2(look.x, look.z).angle_to(flat) < 1.0 and Vector2(look.x, look.z).angle_to(flat) > -1.0


func _prompt() -> void:
	if _near_gap():
		_lvl.key_chain()._message("Жми ПКМ — растащить завал %d/3" % (pulls + 1), 0.12)


func _input(event: InputEvent) -> void:
	if phase == Phase.RUN and event.is_action_pressed("interact") and not get_tree().paused and not Awaken.busy and _near_gap():
		get_viewport().set_input_as_handled()
		pull()


## Рывок: щиты в сторону — рогатки валятся — плечом в телегу, она опрокидывается внутрь.
func pull() -> void:
	if _busy_pull or phase != Phase.RUN:
		return
	_busy_pull = true
	pulls += 1
	var id := _run
	var n := pulls
	_player.crouch(false)
	_player.pinned = true
	var time: float = _spec.pull_time
	var at := _gap + Vector3.UP * 0.8
	if _player.hands():
		_player.hands().reach_for(_piece_point(n), null, true)
	if n < 3:
		# Тянет на себя: корпус вперёд, потом рывок назад
		_push_camera(Vector3(-0.05, 0.0, 0.03))
		await _pause(time * 0.36)
	else:
		_player.drive = Vector3(_gap.x + 0.15 - _player.global_position.x, 0.0, _gap.z + 0.9 - _player.global_position.z).limit_length(1.0) * 3.0
		_push_camera(Vector3(-0.08, 0.1, 0.08))
		await _pause(time * 0.4)
		_player.drive = Vector3.ZERO
	if id != _run:
		return
	_shake = maxf(_shake, 0.75)
	_push_camera(Vector3(0.09, 0.03 * (1 if n % 2 else -1), 0.06 * (-1 if n % 2 else 1)))
	NoiseSystem.make_noise(at, 14.0, "impact", self)
	_debris.puff(at - Vector3.UP * 0.5, 1.1)
	_debris.drop(Vector3(_gap.x - 1.3, _gap.y, _gap.z + 0.7), 0.3, 2.6, 0.05, Vector3(-0.4, 0.0, 0.3))
	match n:
		1:
			AudioManager.play_3d("bronze_pan", at, {"db": -4.0, "pitch": 0.7, "occlude": false})
			AudioManager.play_3d("wood_fall", at, {"occlude": false})
			_throw_pieces("shield_leaning", [Vector3(-2.6, 0.0, 1.9), Vector3(-2.0, 0.0, 3.0)])
			_throw_pieces("spear_broken", [Vector3(-2.7, 0.0, 0.8)])
		2:
			AudioManager.play_3d("boards_break", at, {"db": 3.0, "occlude": false})
			AudioManager.play_3d("wood_fall", at, {"db": 3.0, "occlude": false})
			_throw_pieces("stakes", [Vector3(-1.75, 0.0, 0.5)])
			for s in _solids:
				_set_solid(_solids[s], false)
			_debris.puff(at + Vector3(-1.0, -0.6, 1.4), 1.2)
		3:
			AudioManager.play_3d("wood_strain", at, {"db": 0.0, "occlude": false})
			AudioManager.play_3d("boards_break", at, {"db": 5.0, "occlude": false})
			AudioManager.play_3d("rubble_fall", at, {"db": 2.0, "occlude": false})
			_tip_cart()
			_debris.puff(at + Vector3(0.0, -0.4, -2.0), 1.4)
	await _pause(time * (0.64 if n < 3 else 0.6))
	if id != _run:
		return
	_busy_pull = false
	_player.pinned = false
	if n >= 3:
		_begin_squeeze()


func _piece_point(n: int) -> Vector3:
	var want: String = ["shield_leaning", "stakes", "cart_side"][n - 1]
	for p: Node3D in _home:
		if p.get_meta("kind", "") == want:
			return p.global_position + Vector3.UP * 0.6
	return _gap + Vector3.UP


## Предметы вида kind отлетают на сдвиги to (от щели, м) и ложатся плашмя.
func _throw_pieces(kind: String, to: Array) -> void:
	var i := 0
	for n: Node3D in _home:
		if n.get_meta("kind", "") != kind:
			continue
		var a: Transform3D = _home[n]
		var goal: Vector3 = _pieces.to_local(_gap + (to[i % to.size()] as Vector3))
		var ab: AABB = (n as MeshInstance3D).mesh.get_aabb()
		# Лечь: самая тонкая сторона — вверх
		var thin := ab.size.min_axis_index()
		var up := Vector3.ZERO
		up[thin] = 1.0
		var flat := Basis(Quaternion(a.basis.orthonormalized() * up, Vector3.UP)) if thin != Vector3.AXIS_Y \
			else Basis(Vector3.RIGHT, 0.0)
		var turn := Basis(Vector3.UP, 0.7 + i * 1.1) * flat * a.basis
		if kind == "stakes":
			turn = Basis(Vector3.UP, 0.5) * Basis(Vector3.BACK, 0.95) * a.basis
		var low := 1e9
		for c in 8:
			low = minf(low, (turn * ab.get_endpoint(c)).y)
		goal.y = _pieces.to_local(Vector3(0.0, _gap.y - 0.02, 0.0)).y - low + 0.015
		var lift := 0.8 if kind == "shield_leaning" else 0.25
		var tw := _tween()
		tw.tween_method(func(k: float) -> void:
			var q := a.basis.get_rotation_quaternion().slerp(turn.get_rotation_quaternion(), minf(k * 1.1, 1.0))
			n.transform = Transform3D(Basis(q).scaled(a.basis.get_scale()), a.origin.lerp(goal, k) + Vector3.UP * lift * 4.0 * k * (1.0 - k)),
			0.0, 1.0, 0.42 if kind != "stakes" else 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_callback(func() -> void:
			AudioManager.play_3d("wood_clack" if kind != "stakes" else "wood_fall", n.global_position, {"db": 2.0, "occlude": false}))
		i += 1


## Телега опрокидывается внутрь: заваливается на север и встаёт у западного откоса — у скалы остаётся проход.
func _tip_cart() -> void:
	for n: Node3D in _home:
		if n.get_meta("kind", "") != "cart_side":
			continue
		var a: Transform3D = _home[n]
		var goal := _pieces.to_local(trail.point(1.9, -0.86))
		var turn := Basis(Vector3.UP, 0.06) * Basis(Vector3.FORWARD, -0.5) * a.basis
		var ab: AABB = (n as MeshInstance3D).mesh.get_aabb()
		var low := 1e9
		for c in 8:
			low = minf(low, (turn * ab.get_endpoint(c)).y)
		goal.y = _pieces.to_local(trail.point(1.9)).y - low * 0.75
		var tw := _tween()
		tw.tween_method(func(k: float) -> void:
			var q := a.basis.get_rotation_quaternion().slerp(turn.get_rotation_quaternion(), k)
			n.transform = Transform3D(Basis(q).scaled(a.basis.get_scale()), a.origin.lerp(goal, k) + Vector3.UP * 0.7 * 4.0 * k * (1.0 - k)),
			0.0, 1.0, 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_callback(func() -> void:
			_shake = maxf(_shake, 0.6)
			AudioManager.play_3d("wood_fall", n.global_position, {"db": 4.0, "occlude": false}))


# ─── Щель ────────────────────────────────────────────────────────────────────

func _begin_squeeze() -> void:
	_set_solid(_block, false)
	_player.set_locked(true)
	_squeeze = 0.0
	events.shoulder = false
	_set_phase(Phase.SQUEEZE)
	AudioManager.play_3d("cloth_rustle", _player.global_position + Vector3.UP, {"db": 6.0, "occlude": false})


func _squeeze_phase(delta: float) -> void:
	var id := _run
	# Путь: к щели, вдоль скалы, на первую ступень
	var way := [Vector3(_gap.x + 0.32, 0.0, _gap.z), Vector3(_gap.x + 0.42, 0.0, trail.start.z + 0.3), trail.point(0.0, 0.42), trail.point(1.15, 0.45)]
	var at := _player.global_position
	var i := int(_squeeze)
	while i < way.size() - 1 and Vector2(way[i].x - at.x, way[i].z - at.z).length() < 0.3:
		i += 1
	_squeeze = maxf(_squeeze, float(i))
	if _hold > 0.0:
		_hold -= delta
	else:
		var to := Vector3(way[i].x - at.x, 0.0, way[i].z - at.z)
		_player.drive = to.normalized() * float(_spec.squeeze_speed)
		# Боком: корпус к стене, взгляд вперёд
		_roll = lerpf(_roll, -0.2, 1.0 - exp(-8.0 * delta))
		var look := _player.get_look()
		var want := _player.look_at_angles(trail.point(6.0) + Vector3.UP * 1.3)
		_player.set_look(lerp_angle(look.x, want.x, 1.0 - exp(-7.0 * delta)), lerpf(look.y, want.y, 1.0 - exp(-7.0 * delta)))
	# Святые уже у щели: первый — вплотную за спиной (герой туда не смотрит)
	var z_from := _gap.z + 1.0
	var k := clampf((z_from - at.z) / (z_from - way[-1].z), 0.0, 1.0)
	_chase_line(delta)
	if k >= float(_spec.grab_at) and not events.shoulder:
		events.shoulder = true
		_shoulder(id)
	elif Vector2(way[-1].x - at.x, way[-1].z - at.z).length() < 0.35 and _hold <= 0.0 and events.shoulder:
		_player.drive = Vector3.ZERO
		_player.set_locked(false)
		_set_solid(_back_wall, true)
		_roll = 0.0
		hero_s = trail.locate(at).x
		_smooth_speed = 5.0
		events.grace = float(_spec.grace)
		_lvl.hints().request("run")
		_set_phase(Phase.TRAIL)


## Хватают за плечо: голову дёргает назад — белая рука, лицо под повязкой, — вырвался.
func _shoulder(id: int) -> void:
	_hold = 9.0
	_player.drive = Vector3.ZERO
	var sn := chasers[0]
	var s := trail.locate(_player.global_position).x
	chaser_s[0] = s - 0.95
	sn.global_position = _chaser_spot(chaser_s[0], 0.1, trail.start.y)
	events.lead_hold = float(_spec.grab_time) + 0.75
	AudioManager.play_3d("grab", _player.global_position + Vector3.UP * 1.4, {"db": 5.0, "occlude": false})
	AudioManager.play_3d("saint_growl", _player.global_position + Vector3(0.0, 1.5, 0.8), {"db": 6.0, "occlude": false})
	AudioManager.play_2d("breath_struggle", {"db": 1.0})
	_shake = 1.0
	_push_camera(Vector3(0.12, 0.0, 0.16))
	sn.body.reach_at = _player.global_position + Vector3.UP * 1.45
	await _yank(sn.global_position + Vector3(0.0, 1.5, 0.0), _spec.grab_time)
	if id != _run:
		return
	AudioManager.play_3d("cloth_rustle", _player.global_position + Vector3.UP, {"db": 8.0, "occlude": false})
	_push_camera(Vector3(-0.1, 0.0, -0.1))
	_hold = 0.0
	sn.body.reach_at = Vector3.INF


# ─── Тропа ───────────────────────────────────────────────────────────────────

func _trail_phase(delta: float) -> void:
	var at := _player.global_position
	var where := trail.locate(at, hero_s)
	hero_s = where.x
	if _hold > 0.0:
		_hold -= delta
		if _hold <= 0.0:
			_player.pinned = false
			_player.drive = Vector3.ZERO
	_chase_line(delta)
	_quake()
	_hands_event(delta)
	_faller_event(delta)
	_bridge_event(delta)
	_collapse_event(delta)
	if hero_s >= float(_spec.end):
		_finish()


## Преследователи на оси тропы. Первый держит расстояние, остальные — за ним, каждый со своей стороны.
func _chase_line(delta: float) -> void:
	var s := trail.locate(_player.global_position, hero_s if phase == Phase.TRAIL else -1.0).x if phase == Phase.TRAIL \
		else _south_s(_player.global_position)
	var grace: float = events.get("grace", 0.0)
	if grace > 0.0:
		events.grace = grace - delta
	var safe := _safe() or grace > 0.0
	_slow_t = 0.0 if safe else _slow_t + delta
	var hold: float = events.get("lead_hold", 0.0)
	if hold > 0.0:
		events.lead_hold = hold - delta
	for i in chasers.size():
		var sn := chasers[i]
		if sn.state == Saint.State.CATCH or not sn.visible or (_broken and i == 0):
			continue
		if chaser_s[i] < -90.0:
			# С площади — на ось: сколько ему бежать до щели, но к рывку за плечо успевает
			chaser_s[i] = clampf(_south_s(sn.global_position), s - 7.5 - i, s - 2.4 - i * 1.3)
		var gap: float = s - chaser_s[i] - i * 1.5
		var speed := remap(clampf(gap, _spec.near, _spec.far), _spec.near, _spec.far, _spec.slow, _spec.fast)
		if not safe:
			speed = maxf(speed, _spec.speed)
		if i == 0 and hold > 0.0:
			speed = 0.0
		var limit := s - (0.2 if _slow_t > 0.35 else float(_spec.keep)) - (0.0 if _slow_t > 0.35 else i * 1.1)
		var edge := float(_spec.bridge[0]) - 0.62 - 0.12 * i
		if _broken:
			limit = minf(limit, edge)
		elif i > 0:
			# На мостки — по одному: первый, остальные ждут, пока он не пройдёт
			limit = minf(limit, edge if chaser_s[0] < float(_spec.bridge[1]) else INF)
		var next := chaser_s[i] as float
		if next < limit:
			next = minf(next + speed * delta, limit)
		elif i == 0 and hold <= 0.0 and safe and phase == Phase.TRAIL:
			# Подошёл ближе, чем можно к бегущему, — отстаёт (не пятится: просто медленнее героя)
			next += minf(speed, 3.4) * delta * 0.6
		var v := (next - (chaser_s[i] as float)) / maxf(delta, 1e-4)
		chaser_s[i] = next
		var wide: float = minf(trail.half(maxf(next, 0.0)) - 0.55, [0.0, 0.62, 0.62][i])
		var side: float = [0.1, -1.0, 1.0][i] * maxf(wide, 0.0) if i > 0 else 0.1
		if i > 0 and next > edge - 1.5 and next < edge + 1.0:
			# Двое у края — порознь, в свете жаровни (она справа), лицом через провал
			side = [0.0, -0.75, 0.2][i]
		if _faller_t >= 0.0 and absf(next - _faller_s) < 2.5:
			side = maxf(side, 0.55)
		var p := _chaser_spot(next, side, lerpf(sn.global_position.y, trail.start.y, minf(8.0 * delta, 1.0)))
		var stopped := v < 0.2
		var yaw := _yaw(trail.forward(maxf(next, 0.0)))
		var hero := _player.global_position
		if stopped:
			yaw = _yaw(hero - p)
		sn.body.mood = SaintBody.Mood.CHASE if not (_broken and stopped) else SaintBody.Mood.HEARD
		var near := p.distance_to(hero)
		sn.body.reach_at = hero + Vector3.UP * 1.35 if near < 5.0 and not _broken else Vector3.INF
		sn.body.look_at = hero + Vector3.UP * 1.4 if near < 16.0 else Vector3.INF
		sn.drive(p, lerp_angle(sn.rotation.y, yaw, 1.0 - exp(-12.0 * delta)), v, "run_fast" if v > 5.4 else "run")
		if near < float(_spec["catch"]) and phase == Phase.TRAIL and not safe and _slow_t > 0.3 and not Awaken.busy:
			sn.seize()
			return


## Где стоит преследователь: на тропе — по её оси, в щели — вдоль скалы.
func _chaser_spot(s: float, side: float, south_y: float) -> Vector3:
	if s >= 0.0:
		var p := trail.point(s, side)
		p.y = trail.smooth_y(s)
		return p
	var q := trail.point(0.0) + Vector3(0.35 + side * 0.4, 0.0, -s)
	q.y = south_y
	return q


## Голову дёргает к точке, держит hold с и отпускает: взгляд возвращается сам.
func _yank(at: Vector3, hold: float) -> void:
	var from := _player.get_look()
	var to := _player.look_at_angles(at)
	var turn := wrapf(to.x - from.x, -PI, PI)
	var look := func(k: float) -> void: _player.set_look(from.x + turn * k, lerpf(from.y, to.y, k))
	var tw := _tween()
	tw.tween_method(look, 0.0, 1.0, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_interval(maxf(hold - 0.16, 0.05))
	tw.tween_method(look, 1.0, 0.0, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await tw.finished


## s для точки к югу от начала тропы (в щели и на площади) — отрицательное.
func _south_s(p: Vector3) -> float:
	return trail.start.z - p.z if p.z > trail.start.z else trail.locate(p).x


## 1. Толчок: с края скалы сыплются камни, пыль.
func _quake() -> void:
	if events.has("quake") or hero_s < float(_spec.quake):
		return
	events.quake = true
	_shake = 1.3
	AudioManager.play_3d("quake", _player.global_position + Vector3(0.0, 2.0, -4.0), {"occlude": false})
	for i in 14:
		var s := hero_s + 2.5 + i * 0.75
		var side := (-1.0 if i % 3 == 0 else 1.0) * trail.half(s) * _rng.randf_range(0.55, 0.95)
		_debris.drop(trail.point(s, side), _rng.randf_range(0.18, 0.62), 7.0, 0.1 + i * 0.07, Vector3.ZERO, i % 2 == 0)
	for i in 3:
		_debris.puff(trail.point(hero_s + 3.0 + i * 2.6, 0.8) + Vector3.UP * 0.4, 1.3)


## 2. Расселина: белые руки тянутся сбоку и дёргают.
func _hands_event(_delta: float) -> void:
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
	if events.has("hands") or hero_s < hs - 0.1:
		return
	events.hands = true
	_hold = 0.52
	_player.pinned = true
	var pull := trail.right(hs) * side
	var room := trail.half(hs) - 0.42 - side * trail.locate(_player.global_position, hero_s).y
	_player.drive = pull * clampf(room, 0.0, 0.6) * 4.0
	_later(_run, 0.16, func() -> void: _player.drive = Vector3.ZERO)
	_shake = maxf(_shake, 0.9)
	var at := _player.global_position + Vector3.UP * 1.3 + pull * 0.5
	_push_camera(Vector3(0.06, 0.0, 0.2))
	_yank(trail.point(hs, side * (trail.half(hs) + 0.6)) + Vector3.UP * 1.45, 0.34)
	AudioManager.play_3d("grab", at, {"db": 5.0, "occlude": false})
	AudioManager.play_3d("saint_growl", at, {"db": 5.0, "occlude": false})
	AudioManager.play_2d("struggle", {"db": -4.0})


## 3. Святой срывается сверху впереди, секунду лежит, встаёт — обогнуть.
func _faller_event(delta: float) -> void:
	if not events.has("faller") and hero_s >= float(_spec.faller[0]):
		events.faller = true
		_faller_s = hero_s + float(_spec.faller[1]) + 3.2
		var lat := trail.locate(_player.global_position, hero_s).y
		_faller_side = -0.75 if lat > -0.2 else 0.75
		_faller_t = 0.0
		var p := trail.point(_faller_s, _faller_side)
		_faller.wake_at(p + Vector3.UP * 6.0, _yaw(-trail.right(_faller_s) * signf(_faller_side)), false)
		_faller.stand_clip = "fall_flat"
		_faller.body.stand("fall_flat", true, 1.3)
		_debris.drop(trail.point(_faller_s - 0.6, _faller_side * 1.6), 0.35, 6.0, 0.1)
		_debris.drop(trail.point(_faller_s + 0.7, _faller_side * 1.7), 0.25, 6.0, 0.25)
		AudioManager.play_3d("stone_drop", p + Vector3.UP * 5.0, {"db": 3.0, "occlude": false})
	if _faller_t < 0.0:
		return
	var was := _faller_t
	_faller_t += delta
	var ground := trail.point(_faller_s, _faller_side)
	const FALL := 0.7
	_faller.body.mood = SaintBody.Mood.SCENE
	if _faller_t < FALL:
		var k := _faller_t / FALL
		_faller.drive(ground + Vector3.UP * 6.0 * (1.0 - k * k), _faller.rotation.y, 0.0)
		return
	if was < FALL:
		_shake = maxf(_shake, 0.7)
		AudioManager.play_3d("body_fall", ground, {"db": 10.0, "occlude": false})
		_debris.puff(ground + Vector3.UP * 0.2, 1.1)
		_faller_body.global_position = ground
		_set_solid(_faller_body, true)
	var t := _faller_t - FALL
	if t < 1.0:
		_faller.drive(ground, _faller.rotation.y, 0.0)
		return
	if was - FALL < 1.0:
		_faller.stand_clip = SceneClips.pick("drop_and_rise")
		_faller.character.reset_motion()
		_faller.body.stand(_faller.stand_clip, true, 1.7)
		_faller._voice("chase")
		AudioManager.play_3d("saint_growl", ground + Vector3.UP * 0.5, {"db": 4.0, "occlude": false})
	var up := t > 2.6
	if up:
		_faller.body.mood = SaintBody.Mood.CHASE
		_faller.body.look_at = _player.global_position + Vector3.UP * 1.4
		if _faller.stand_clip != "idle_old":
			_faller.stand_clip = "idle_old"
			_faller.character.reset_motion()
	_faller.drive(ground, _faller.rotation.y if not up else lerp_angle(_faller.rotation.y, _yaw(_player.global_position - ground), 4.0 * delta), 0.0)
	var near := _faller.global_position.distance_to(_player.global_position)
	if t > 1.6 and near < 1.05 and not _safe() and not Awaken.busy:
		_faller.seize()
	elif hero_s > _faller_s + 13.0:
		_faller.rest()
		_set_solid(_faller_body, false)
		_faller_t = -1.0


## 4. Мостки: трещат под героем, под первым преследователем ломаются.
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
				_shake = maxf(_shake, 0.35)
		if hero_s > s0 - 2.0 and hero_s < s1 + 4.0:
			for i in _boards.size() - 2:
				var home := _board_home[i]
				var d := Vector2(home.origin.x - _player.global_position.x, home.origin.z - _player.global_position.z).length()
				_boards[i].global_position = home.origin - Vector3.UP * 0.07 * exp(-d * d * 1.6)
		if (chaser_s[0] as float) > s0 + 1.7 and hero_s > s1 + 0.5:
			_break_bridge()
	else:
		_fog(move_toward(_clear, 1.0 if hero_s < float(_spec.collapse) + 1.5 else 0.0, delta * 1.4))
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
		if sn.visible and sn.state != Saint.State.CATCH:
			# Падает молча
			_fallen_v += 12.0 * delta
			sn.drive(sn.global_position + Vector3.DOWN * _fallen_v * delta + trail.forward(s0) * 1.2 * delta, sn.rotation.y, 0.0)
			if sn.global_position.y < trail.point(s0).y - float(_spec.chasm_depth) - 1.0:
				AudioManager.play_3d("body_fall", sn.global_position, {"db": 6.0, "occlude": false})
				sn.rest()


func _break_bridge() -> void:
	_broken = true
	events.bridge = true
	_set_solid(_bridge_body, false)
	_set_solid(_edge_wall, true)
	var at := trail.point((chaser_s[0] as float))
	AudioManager.play_3d("boards_break", at, {"db": 9.0, "occlude": false})
	AudioManager.play_3d("wood_fall", at, {"db": 4.0, "occlude": false})
	_shake = maxf(_shake, 0.6)
	_debris.puff(at, 1.2)
	for i in _boards.size():
		_board_v[i] = Vector3(_rng.randf_range(-0.6, 0.6), _rng.randf_range(-0.4, 1.6), _rng.randf_range(-0.6, 0.6))
	var sn := chasers[0]
	sn.hush()
	sn.body.reach_at = Vector3.INF
	sn.body.look_at = Vector3.INF
	sn.stand_clip = "fall_back"
	_fallen_v = 0.0
	for i in [1, 2]:
		chasers[i].hush()


## Пока герой за провалом один, туман отступает: видно тех, кто остался на том краю. Дальше — опять густой.
func _fog(k: float) -> void:
	if is_equal_approx(k, _clear):
		return
	if _clear <= 0.0:
		_fog_was = Vector2(PsxMaterial.global_param("psx_fog_start"), PsxMaterial.global_param("psx_fog_end"))
	_clear = k
	PsxMaterial.set_global("psx_fog_start", lerpf(_fog_was.x, 6.0, k))
	PsxMaterial.set_global("psx_fog_end", lerpf(_fog_was.y, 17.0, k))


## 5. Последние метры рушится сама скала: обвал идёт за спиной, встал — накрыло.
func _collapse_event(delta: float) -> void:
	if hero_s < float(_spec.collapse) and not events.has("collapse"):
		return
	if not events.has("collapse"):
		events.collapse = true
		_front = hero_s - 6.0
		_rumble_t = 0.0
		_rock_t = 0.0
		_shake = 1.4
	var gap := hero_s - _front
	var speed := remap(clampf(gap, 2.5, 9.0), 2.5, 9.0, 3.9, 6.5)
	_front = _front + speed * delta if not _safe() else minf(_front + speed * delta, maxf(_front, hero_s - 2.4))
	_shake = maxf(_shake, 0.75)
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
	if gap < 0.45 and not _safe() and not Awaken.busy:
		_shake = 1.0
		AudioManager.play_2d("hit_head")
		Awaken.pass_out(_player)


# ─── Конец ───────────────────────────────────────────────────────────────────

## Удар в спину, падение, чернота. Дальше — полная тишина и загрузка уровня 2 (GameState.to_camp).
func _finish() -> void:
	_run += 1
	var id := _run
	_set_phase(Phase.END)
	_fog(0.0)
	for cts in get_tree().get_nodes_in_group("click_to_start"):
		cts.blocked = true
	_player.set_locked(true)
	_player.pinned = false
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
	await _pause(0.12)
	finished.emit()
	GameState.to_camp()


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
	if phase != Phase.SQUEEZE:
		_roll = lerpf(_roll, 0.0, 1.0 - exp(-6.0 * delta))
	var a := minf(_shake, 1.2) * 0.02
	var t := _shake_t
	_player.body().camera_kick = _kick + Vector3(sin(t * 41.0) * a, sin(t * 33.0 + 1.7) * a, _roll + sin(t * 27.0 + 4.0) * a * 1.2)


func _set_phase(p: Phase) -> void:
	if p == phase:
		return
	phase = p
	phase_changed.emit(p)


func _tween() -> Tween:
	var tw := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_tweens.append(tw)
	return tw


func _pause(t: float) -> void:
	await get_tree().create_timer(t, false, true).timeout


func _later(id: int, t: float, f: Callable) -> void:
	await _pause(t)
	if id == _run and is_inside_tree():
		f.call()


# ─── Отладка (панель 0: «К воротам») ─────────────────────────────────────────

## Поставить прорыв в начало, как будто его ещё не было.
func rewind() -> void:
	_run += 1
	for tw in _tweens:
		if tw and tw.is_valid():
			tw.kill()
	_tweens.clear()
	catches = 0
	if _player:
		_reset_world()
		_player.free_run = false
		_lvl.hints().only = ""
	events = {}
