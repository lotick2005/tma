class_name CampPeople
extends Node3D
## Святые лагеря (уровень 2): кто где ходит и чем занят, и сбор — рог на помосте. Числа — data/level_2_camp.gd.
## Двое от креста (CampOpening) и ещё двое ходят; один тащит тело с плаца в купальню; двое моют его там; одна поправляет
## одеяла в казарме; шестеро стоят на коленях перед воротами — не пройти. Протрубил (muster) — всё пение обрывается, все
## идут на плац и встают в строй за пустой обувью; герой дошёл до двора у ворот — через back с идут обратно к свету.

const D := preload("res://data/level_2_camp.gd")
const SAINT_SCENE := preload("res://scenes/actors/saint.tscn")

signal lined_up

var saints: Array[Saint] = []
var dragger: CampSaint
var crowd: Array[CampSaint] = []
var mustered := false
## Все дошли до своих мест.
var in_ranks := false
var leaving := false

var _level: Level2Camp
var _player: Player
var _load: Node3D
var _drag_started := false
var _muster_t := 0.0
var _back_t := 0.0


func setup(level: Level2Camp, player: Player) -> void:
	_level = level
	_player = player


func spawn_saint(look: int, at: Vector3, yaw: float, points: Array, first: Saint.State) -> CampSaint:
	var v: Array = D.SAINT_LOOKS[look]
	var sn := SAINT_SCENE.instantiate()
	sn.set_script(preload("res://scripts/camp_saint.gd"))
	var s := sn as CampSaint
	s.model = v[0]
	s.height_scale = v[1]
	s.blood = v[2]
	s.chant = v[3]
	s.name = "Saint%d" % saints.size()
	add_child(s)
	s.setup(at, yaw, points, first)
	s.caught_player.connect(_on_caught)
	saints.append(s)
	return s


func _points(list: Array) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for p: Vector2 in list:
		out.append(_level.on_ground(p))
	return out


func spawn() -> void:
	for e: Array in D.WALKERS:
		var pts := _points(e[1])
		spawn_saint(e[0], pts[0], 0.0, pts, Saint.State.WANDER)
	var tk := _points(D.TUCKER[1])
	var tucker := spawn_saint(D.TUCKER[0], tk[0], 0.0, tk, Saint.State.WANDER)
	tucker.pause_anim = SceneClips.pick(D.TUCKER[3])
	tucker.pause_yaw = deg_to_rad(D.TUCKER[2])
	tucker.wander_pause_min = 5.0
	tucker.wander_pause_max = 9.0
	for e: Array in D.WASHERS:
		var at := _level.placer().world.floor_at(Vector3(e[1], 0.4, e[2]), 0.4, 2.0)
		var w := spawn_saint(e[0], Vector3(e[1], at, e[2]), deg_to_rad(e[3]), [], Saint.State.PRAY)
		w.pray_anim = SceneClips.pick(e[4])
		w.hold_ground = true
		# Плеск глушит шаги
		w.hearing = 0.6
	for e: Array in D.GATE_CROWD:
		var g := spawn_saint(e[0], _level.on_ground(Vector2(e[1], e[2])), PI, [], Saint.State.PRAY)
		g.pray_anim = SceneClips.pick(CampSaint.KNEEL[crowd.size() % CampSaint.KNEEL.size()])
		g.scatter = true
		g.deaf = true
		crowd.append(g)
	_spawn_dragger()


## Тащит тело — ждёт, пока герой войдёт в лагерь.
func _spawn_dragger() -> void:
	var d: Dictionary = D.DRAGGER
	var path := _points(d.path)
	dragger = spawn_saint(d.look, path[0], 0.0, [], Saint.State.SCENE)
	dragger.visible = false
	dragger.hush()
	dragger.process_mode = Node.PROCESS_MODE_DISABLED
	# Две позы: ноги в руках у святого — и просто лежит, когда выпустил
	CorpsePlacer.pose_mesh(d.body[0], d.body[1])
	var pm := CorpsePlacer.pose_mesh(d.body[0], "dragged")
	var mi := MeshInstance3D.new()
	mi.name = "DragBody"
	mi.mesh = pm.mesh
	mi.material_override = CorpsePlacer.stained(CharacterModel.material(d.body[0]))
	mi.set_meta("placed_by", "corpse_placer")
	mi.set_meta("feet", (pm.bones.LeftFoot + pm.bones.RightFoot) * 0.5)
	mi.set_meta("head", pm.bones.Head)
	mi.visible = false
	dragger.body_dropped.connect(_on_dropped)
	add_child(mi)
	mi.global_position = path[0] - (path[1] - path[0]).normalized() * 1.4
	BlobShadow.attach(mi, Vector2(0.6, 1.5))
	_load = mi


func _start_drag() -> void:
	_drag_started = true
	var d: Dictionary = D.DRAGGER
	dragger.process_mode = Node.PROCESS_MODE_INHERIT
	dragger.visible = true
	_load.visible = true
	var pts := _points(d.patrol)
	dragger.patrol = pts
	dragger.home = pts[0]
	dragger.start_drag(_load, _points(d.path), d.speed)


## Выпустил: ноги упали, тело лежит там же и так же повёрнуто.
func _on_dropped() -> void:
	var b: Array = D.DRAGGER.body
	var was: float = _load.rotation.y + float(CorpsePlacer.pose_mesh(b[0], "dragged").head_yaw)
	var pm := CorpsePlacer.pose_mesh(b[0], b[1])
	(_load as MeshInstance3D).mesh = pm.mesh
	_load.rotation.y = was - float(pm.head_yaw)


## Дальше far метров святых не рисовать: их всё равно закрыл туман. Те, что у ворот, — тени на белом свету, видны дальше.
func set_range(far: float) -> void:
	for sn in saints:
		for n in sn.find_children("*", "GeometryInstance3D", true, false):
			(n as GeometryInstance3D).visibility_range_end = maxf(far, 27.0) if sn in crowd else far


func chased() -> bool:
	return saints.any(func(sn: Saint) -> bool: return sn.state == Saint.State.CHASE)


func rest() -> void:
	for sn in saints:
		sn.process_mode = Node.PROCESS_MODE_DISABLED


func _process(delta: float) -> void:
	if _level.opening == null or not _level.opening.done:
		return
	if not _drag_started and not mustered and _player.global_position.x > float(D.DRAGGER.from_x):
		_start_drag()
	if mustered:
		_follow_muster(delta)


# ─── Сбор ────────────────────────────────────────────────────────────────────

## Рог протрубил: тишина во всём лагере, потом босые шаги отовсюду.
func muster() -> void:
	if mustered and not leaving:
		return
	mustered = true
	in_ranks = false
	leaving = false
	_muster_t = 0.0
	_level.hush_far()
	if not _drag_started:
		_drag_started = true
		dragger.process_mode = Node.PROCESS_MODE_INHERIT
		dragger.visible = true
		dragger.setup(_level.on_ground(D.DRAGGER.patrol[0]), 0.0, [], Saint.State.PRAY)
	# Ближние к плацу — на ближние места: дорогу друг другу не переходят
	var center := _level.rank_point(1, 4)
	var order := saints.duplicate()
	order.sort_custom(func(a: Saint, b: Saint) -> bool:
		return a.global_position.distance_squared_to(center) < b.global_position.distance_squared_to(center))
	for i in order.size():
		var s: Array = D.MUSTER.slots[i % D.MUSTER.slots.size()]
		# За пустой обувью: ступни — сразу позади пары
		var at := _level.rank_point(s[0], s[1]) + Vector3(0.0, 0.0, 0.34)
		(order[i] as CampSaint).answer_call(at, 0.0, float(D.MUSTER.hush) + 0.35 * i + randf_range(0.0, 0.5), D.MUSTER.speed)


func _follow_muster(delta: float) -> void:
	_muster_t += delta
	if not in_ranks:
		if saints.all(func(sn: Saint) -> bool: return (sn as CampSaint).in_line) or _muster_t > 70.0:
			in_ranks = true
			lined_up.emit()
		return
	if leaving or _player.global_position.z < float(D.MUSTER.back_z) or absf(_player.global_position.x - 37.0) > 9.0:
		return
	_back_t += delta
	if _back_t > float(D.MUSTER.back):
		leaving = true
		# Обратно, к свету: медленно и с пением
		for i in crowd.size():
			var g := crowd[i]
			var e: Array = D.GATE_CROWD[i]
			g.dismiss(_level.on_ground(Vector2(e[1], e[2])), PI, 0.9 + 0.05 * i)


# ─── Поимка ──────────────────────────────────────────────────────────────────

func _on_caught(saint: Saint) -> void:
	for sn in saints:
		if sn != saint and sn.state == Saint.State.CHASE:
			sn.reset()
	Awaken.caught_by_saint(saint, _player)


func respawn() -> void:
	_back_t = 0.0
	leaving = false
	for sn: CampSaint in saints:
		if sn == dragger and not _drag_started:
			continue
		if mustered:
			sn.stand_in_line()
		else:
			sn.reset()
