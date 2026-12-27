class_name Level2Camp
extends Node3D
## Уровень 2 — лагерь когорты у Антонии (этап 8, часть 2, CLAUDE.md §3). Все числа — data/level_2_camp.gd.
## Холм с гребнем на западе → крест у костра → ряды палаток → плац → хозяйственные ворота крепости (выход).
## Начало (чернота, холм, распятие, сотник) — scripts/camp_opening.gd. Предметы и тела — только расстановщик
## (PropPlacer, карты квартала здесь нет). Палатка — scripts/camp_tent.gd, вода — scripts/pool_water.gd, когда они есть;
## до того — призма (CampStubs) и ровная тёмная вода.

const D := preload("res://data/level_2_camp.gd")
const LEVEL_ID := "level_2"
const SAINT_SCENE := preload("res://scenes/actors/saint.tscn")
const TENT_SCRIPT := "res://scripts/camp_tent.gd"
const WATER_SCRIPT := "res://scripts/pool_water.gd"

## Конец уровня (выломанные ворота).
signal level_finished

@export var darkness: LightingPreset

var opening: CampOpening
var nav_bake_ms := 0
var finished := false

var _b: LevelBuilder
var _m := {}
var _glows := Glows.new()
var _placer: PropPlacer
var _phys: PhysProps
var _phys_spawns := []
var _glints: PickGlints
var _hints: Hints
var _notes: Notes
var _notes_ui: NotesUI
var _saints: Array[Saint] = []
var _dragger: CampSaint
var _drag_load: Node3D
var _drag_started := false
var _fires: Array[OmniLight3D] = []
var _emitters: Array[SoundEmitter] = []
var _pool: MeshInstance3D
var _splash_t := 0.0
var _fog_k := -1.0
var _flash: ColorRect
var _exit_z := 0.0

@onready var _player: Player = $Player
@onready var _geometry: Node3D = $Geometry


func _ready() -> void:
	# Чернота прорыва уже на экране; вошли иначе (панель, запуск сцены) — такая же своя
	TravelBlack.cover(get_tree())
	var t0 := Time.get_ticks_msec()
	GameState.current_level = LEVEL_ID
	GameState.intro_done = true
	GameState.has_lamp = true
	GameState.lamp_out = false
	PropRegistry.clear()
	_make_materials()
	_b = LevelBuilder.new(_geometry)
	_build_ground()
	_build_fort()
	_build_pool()
	_build_boxes()
	_build_rampart()
	_build_bounds()
	_build_props()
	_b.warm_spots = _glows.light_spots()
	_b.commit()
	_glows.commit(_geometry)
	_build_far_crosses()
	_build_navigation()
	darkness.apply($WorldEnvironment.environment, $Sun, _player.eye_camera(), $DarkSky, 1 << (LevelBuilder.INTERIOR_LAYER - 1))
	_set_fog(1.0)
	_build_lights()
	_player.set_lamp(false, true)
	_player.position = on_ground(D.OPENING.wake) + Vector3.UP * 0.05
	_build_ui()
	_build_audio()
	opening = CampOpening.new()
	opening.name = "Opening"
	add_child(opening)
	opening.setup(self, _player)
	_spawn_people()
	_build_zones()
	Awaken.respawn_handler = _respawn
	opening.opened.connect(_on_opened)
	opening.asked.connect(_on_asked)
	CorpsePlacer.free_models()
	if OS.is_debug_build():
		print(_placer.report("Лагерь"))
	print("Лагерь собран за %d мс (навмеш %d мс)" % [Time.get_ticks_msec() - t0, nav_bake_ms])
	if not GameState.clicked_once:
		# Сцену запустили напрямую: ждём первый клик (звук)
		await $ClickToStart.started
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	opening.run()


# ─── Рельеф и постройки ──────────────────────────────────────────────────────

func _photo(id: String, target: Color) -> ShaderMaterial:
	return PsxMaterial.make(ProcTextures.photo(id), ProcTextures.photo_tint(id, target))


func _make_materials() -> void:
	_m.earth = _photo("gravelly_sand", Color(0.5, 0.42, 0.32))
	_m.path = _photo("dirt_floor", Color(0.56, 0.49, 0.39))
	_m.rock = _photo("rock_face_03", Color(0.58, 0.54, 0.47))
	_m.stone = PsxMaterial.make(ProcTextures.with_grain(
		ProcTextures.ashlar(64, 2, Color(0.7, 0.66, 0.58), 13, 0, false, 0.25, 0.6, 0.45, 0.05), "rock_wall_03", 0.45))
	_m.ashlar = PsxMaterial.make(ProcTextures.with_grain(ProcTextures.ashlar(128, 4, Color(0.8, 0.75, 0.62), 11), "sandstone_blocks_04", 0.7))
	_m.slab = PsxMaterial.make(ProcTextures.with_grain(
		ProcTextures.ashlar(128, 3, Color(0.76, 0.73, 0.64), 12, 0, false, 0.4, 0.9, 0.2, 0.025), "rock_face_03", 0.45))
	_m.wood = _photo("old_wood_floor", Color(0.42, 0.31, 0.2))
	_m.stake = _photo("dark_wooden_planks", Color(0.36, 0.27, 0.18))
	_m.gate = PsxMaterial.make(ProcTextures.photo_door("dark_wooden_planks", Color(0.42, 0.28, 0.16), Color(0.66, 0.47, 0.2), 3))
	_m.dark = PsxMaterial.make(null, Color(0.01, 0.012, 0.02))
	_m.water = PsxMaterial.make(null, Color(0.05, 0.08, 0.1))


## Высота земли, м.
static func height(x: float, z: float) -> float:
	var h: Dictionary = D.HILL
	var up := smoothstep(h.foot_x, h.crest_x, x)
	var y := up * lerpf(float(h.crest) + 0.2 * sin(z * 0.6 + 0.8), h.back, smoothstep(h.crest_x, h.back_x, x))
	y += up * 0.07 * sin(x * 2.3 + z * 1.7)
	var side := smoothstep(h.side_x[0], h.side_x[1], x)
	y = maxf(y, side * float(h.south[2]) * smoothstep(h.south[0], h.south[1], z))
	y = maxf(y, side * float(h.north[2]) * smoothstep(h.north[0], h.north[1], z))
	y = maxf(y, float(h.west[2]) * smoothstep(h.west[0], h.west[1], x))
	var r: Dictionary = D.RAMPART
	var out := 1.0 - smoothstep(float(r.north[1]) - float(r.top), float(r.north[1]) - float(r.top) - 2.5, z)
	y = maxf(y, float(r.north[2]) * smoothstep(r.north[0], r.north[1], z) * out)
	y = maxf(y, float(r.east[2]) * smoothstep(r.east[0], r.east[1], x) * (1.0 if z > float(r.north[1]) else out))
	return maxf(y, float(D.FAR_SLOPE[2]) * smoothstep(D.FAR_SLOPE[0], D.FAR_SLOPE[1], z))


## Точка (x, z) на земле.
func on_ground(p: Vector2) -> Vector3:
	return Vector3(p.x, height(p.x, p.y), p.y)


func _build_ground() -> void:
	for e: Array in D.GROUND:
		var mesh := PsxMesh.terrain(e[0], e[1], e[3], e[2], Level2Camp.height, 4.0, e[5])
		_b.mesh_with_trimesh(mesh, Transform3D(), _m[e[4]], false)


## Северная стена крепости: низ — облицованная скала, выше — кладка; ворота выломаны изнутри наружу.
func _build_fort() -> void:
	var f: Dictionary = D.FORT
	var g: Dictionary = D.GATE
	var deep := float(g.depth)
	for seg: Array in [[f.x0, g.x0], [g.x1, f.x1]]:
		_b.box_between(Vector3(seg[0], -1.5, 0.0), Vector3(seg[1], f.height, deep), _m.ashlar, 4.0)
		_b.box_between(Vector3(seg[0], -1.5, -0.5), Vector3(seg[1], f.rock_h, 0.0), _m.slab, 4.0)
	_b.box_between(Vector3(g.x0, g.h, 0.0), Vector3(g.x1, f.height, deep), _m.ashlar, 4.0)
	_b.box_between(Vector3(g.x0, -0.4, -0.5), Vector3(g.x1, 0.0, deep), _m.stone, 2.0)
	_b.box_between(Vector3(g.x0, 0.0, deep - 0.4), Vector3(g.x1, g.h, deep), _m.dark, 2.0)
	# Косяки и перемычка
	_b.box_between(Vector3(float(g.x0) - 0.5, 0.0, -0.75), Vector3(g.x0, float(g.h) + 0.5, 0.0), _m.stone, 1.5)
	_b.box_between(Vector3(g.x1, 0.0, -0.75), Vector3(float(g.x1) + 0.5, float(g.h) + 0.5, 0.0), _m.stone, 1.5)
	_b.box_between(Vector3(float(g.x0) - 0.5, g.h, -0.75), Vector3(float(g.x1) + 0.5, float(g.h) + 0.6, 0.0), _m.stone, 1.5)
	# Контрфорсы: стена читается издалека
	var x := float(f.x0) + 4.0
	while x < float(f.x1):
		if (x < 3.0 or x > 25.0) and absf(x - 37.1) > 4.0 and absf(x - 44.3) > 3.4 and absf(x - 28.0) > 3.4:
			_b.box_between(Vector3(x - 0.7, 0.0, -0.9), Vector3(x + 0.7, 9.0, 0.0), _m.slab, 4.0)
		x += float(f.buttress[0])
	# Створка лежит снаружи, вторая — косо в проёме на одной петле, засов переломлен
	_b.box(Vector3(36.0, 0.0, -2.9), Vector3(1.6, 0.13, 3.4), _m.gate, 1.7, true, 0.35)
	var leaf := Transform3D(Basis(Vector3.UP, -1.15) * Basis(Vector3.RIGHT, 0.16), Vector3(38.35, 1.62, -1.25))
	_b.mesh_with_trimesh(PsxMesh.box(Vector3(1.6, 3.3, 0.13), 1.7), leaf, _m.gate)
	_b.box(Vector3(38.7, 0.0, -3.9), Vector3(1.5, 0.14, 0.16), _m.wood, 1.0, false, -0.7)
	_b.box(Vector3(35.0, 0.0, -4.1), Vector3(1.1, 0.14, 0.16), _m.wood, 1.0, false, 0.5)
	_exit_z = g.end_z


## Купальня Струтион: два бассейна, ступени с севера, вода по колено.
func _build_pool() -> void:
	var p: Dictionary = D.POOL
	var low := float(p.bottom) - 0.5
	var mat: Material = _m.stone
	_b.box_between(Vector3(p.x0, low, p.z0), Vector3(p.x1, 0.0, p.in_z0), mat, 2.0)
	_b.box_between(Vector3(p.x0, low, p.in_z0), Vector3(p.in_x0, 0.0, 0.0), mat, 2.0)
	_b.box_between(Vector3(p.in_x1, low, p.in_z0), Vector3(p.x1, 0.0, 0.0), mat, 2.0)
	var half := float(p.wall_w) * 0.5
	_b.box_between(Vector3(float(p.wall_x) - half, low, p.in_z0), Vector3(float(p.wall_x) + half, 0.0, 0.0), mat, 2.0)
	_b.box_between(Vector3(p.in_x0, low, p.in_z0), Vector3(p.in_x1, p.bottom, 0.0), _m.slab, 2.0)
	var n: int = p.steps
	for basin: Array in [[p.in_x0, float(p.wall_x) - half], [float(p.wall_x) + half, p.in_x1]]:
		for i in n - 1:
			var top := float(p.bottom) * (i + 1) / n
			var z := float(p.in_z0) + float(p.step_w) * i
			_b.box_between(Vector3(basin[0], p.bottom, z), Vector3(basin[1], top, z + float(p.step_w)), mat, 2.0)
	var size := Vector2(float(p.in_x1) - float(p.in_x0), float(p.in_z1) - float(p.in_z0))
	if ResourceLoader.exists(WATER_SCRIPT):
		_pool = (load(WATER_SCRIPT) as GDScript).new()
		_pool.set("size", size)
	else:
		_pool = MeshInstance3D.new()
		var plane := PlaneMesh.new()
		plane.size = size
		_pool.mesh = plane
		_pool.material_override = _m.water
	_pool.name = "Pool"
	_pool.position = Vector3(float(p.in_x0) + size.x * 0.5, p.water, float(p.in_z0) + size.y * 0.5)
	_geometry.add_child(_pool)


func _build_boxes() -> void:
	for e: Array in D.BOXES:
		_b.box_between(Vector3(e[0], e[4], e[1]), Vector3(e[2], e[5], e[3]), _m[e[6]], 2.0)


## Частокол по валу: доски разной высоты.
func _build_rampart() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 22
	var r: Dictionary = D.RAMPART
	var z := float(r.north[1]) - 0.4
	var x := 2.0
	while x < 52.0:
		if rng.randf() > 0.07:
			_b.box(Vector3(x, height(x, z) - 0.2, z), Vector3(0.94, rng.randf_range(1.25, 1.75), 0.14), _m.stake, 1.0, false,
				rng.randf_range(-0.06, 0.06))
		x += 1.0
	x = float(r.east[1]) + 0.4
	z = -40.0
	while z < -6.0:
		if rng.randf() > 0.07:
			_b.box(Vector3(x, height(x, z) - 0.2, z), Vector3(0.14, rng.randf_range(1.25, 1.75), 0.94), _m.stake, 1.0, false)
		z += 1.0


func _build_bounds() -> void:
	_b.occlude = false
	for e: Array in D.BOUNDS:
		var a := Vector3(e[0], -5.0, e[1])
		var b := Vector3(e[2], 30.0, e[3])
		_b.collision_box(Transform3D(Basis(), (a + b) * 0.5), b - a)
	_b.occlude = true


## ─── Предметы и тела ─────────────────────────────────────────────────────────
func _build_props() -> void:
	_b.local = true
	_placer = PropPlacer.new(_b.place_world(), null, _b, _glows, 82)
	_place_tents()
	# Крест — тот самый; лицо модели — +Z, сотника — −Z
	_placer.place("cross", on_ground(D.OPENING.cross), deg_to_rad(float(D.OPENING.cross_yaw) + 180.0), {"on": "over"})
	for e: Array in D.PROPS:
		_placer.place(e[0], on_ground(Vector2(e[1], e[2])), NAN if e[3] == null else deg_to_rad(e[3]), e[4] if e.size() > 4 else {})
	for e: Array in D.SETS:
		_placer.place_set(e[0], on_ground(Vector2(e[1], e[2])), deg_to_rad(e[3]))
	for e: Array in D.BODIES:
		CorpsePlacer.place_resting(_placer, on_ground(Vector2(e[2], e[3])), e[0], e[1], e[4])
	for e: Array in D.PHYS:
		var xf: Variant = _placer.place(e[0], on_ground(Vector2(e[1], e[2])), NAN, {"phys": true})
		if xf != null:
			_phys_spawns.append([e[0], (xf as Transform3D).origin, (xf as Transform3D).basis.get_euler().y])
	_b.local = false


## Палатка: место находит расстановщик; модуль (camp_tent.gd) ставит свою модель с входом и коллизией.
func _place_tents() -> void:
	var module: GDScript = load(TENT_SCRIPT) if ResourceLoader.exists(TENT_SCRIPT) else null
	for e: Array in D.TENTS:
		var kind: String = e[0]
		var xf: Variant = _placer.place(kind, on_ground(Vector2(e[1], e[2])), deg_to_rad(e[3]), {"node": _geometry, "tag": "палатка"})
		if xf == null:
			continue
		if module:
			_placer.last_node.queue_free()
			var tent: Node3D = module.new()
			tent.set("kind", kind)
			tent.transform = xf
			_geometry.add_child(tent)
			continue
		var s: Array = D.TENT_SIZE[kind]
		var hull := ConvexPolygonShape3D.new()
		var x := float(s[0]) * 0.5
		var z := float(s[1]) * 0.5
		hull.points = PackedVector3Array([Vector3(-x, 0, -z), Vector3(x, 0, -z), Vector3(0, s[2], -z),
			Vector3(-x, 0, z), Vector3(x, 0, z), Vector3(0, s[2], z)])
		_b.collision_shape(hull, xf)


## Предмет, который появился по ходу игры (молоток у креста).
func drop_prop(kind: String, at: Vector3) -> void:
	_placer.place_node(kind, at, randf() * TAU, self, {"solo": true, "force": true, "tag": "уронили"})


## Кресты на дальнем склоне: чёрные силуэты на фоне зарева.
func _build_far_crosses() -> void:
	var black := StandardMaterial3D.new()
	black.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	black.disable_fog = true
	black.albedo_color = Color(0.012, 0.01, 0.01)
	var g: Dictionary = D.FAR_GLOW
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.disable_fog = true
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	glow.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	glow.albedo_texture = DemoEnd._glow_texture()
	glow.albedo_color = Color(g.color.r, g.color.g, g.color.b, g.alpha)
	for e: Array in D.FAR_CROSSES:
		var at := on_ground(Vector2(e[0], e[1]))
		var cross := MeshInstance3D.new()
		cross.mesh = PropLibrary.mesh("cross")
		cross.material_override = black
		cross.set_meta("placed_by", "prop_placer")
		cross.position = at
		cross.rotation.y = deg_to_rad(e[2])
		add_child(cross)
		var man := MeshInstance3D.new()
		man.mesh = CharacterModel.bake_pose("soldier", SceneClips.pick("crucified"), 0.0)
		man.material_override = black
		man.set_meta("placed_by", "corpse_placer")
		if SceneClips.has("crucified"):
			cross.add_child(man)
			man.rotation.y = PI
		else:
			man.free()
		var quad := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(g.size, float(g.size) * 0.7)
		quad.mesh = qm
		quad.material_override = glow
		quad.position = at + Vector3(0.0, 1.2, -5.0)
		add_child(quad)


func _build_lights() -> void:
	for f: Dictionary in _placer.fires:
		var l := OmniLight3D.new()
		l.name = "Fire_" + String(f.kind)
		l.light_color = Color(1.0, 0.55, 0.25)
		l.light_energy = float(f.energy) * (0.46 if f.kind == "brazier" else 1.0)
		l.omni_range = f.range
		l.omni_attenuation = 1.1
		l.shadow_enabled = false
		l.position = f.light
		l.set_script(preload("res://scripts/flicker_light.gd"))
		add_child(l)
		l.add_to_group("exposing_fires")
		_fires.append(l)
	if _pool and _pool.has_method("set_fires"):
		var at := PackedVector3Array()
		for l in _fires:
			at.append(l.global_position)
		_pool.call("set_fires", at)


## Навмеш святых — как на уровне 1: из коллизий, радиус 0,25.
func _build_navigation() -> void:
	var t0 := Time.get_ticks_msec()
	var nm := NavigationMesh.new()
	nm.agent_radius = 0.25
	nm.agent_height = 1.6
	nm.agent_max_climb = 0.4
	nm.agent_max_slope = 40.0
	nm.cell_size = 0.25
	nm.cell_height = 0.1
	nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nm.geometry_collision_mask = 1
	var a: Array = D.NAV_AABB
	nm.filter_baking_aabb = AABB(Vector3(a[0], -1.6, a[1]), Vector3(a[2] - a[0], 6.4, a[3] - a[1]))
	var src := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(nm, src, _geometry)
	NavigationServer3D.bake_from_source_geometry_data(nm, src)
	NavigationServer3D.map_set_cell_height(get_world_3d().navigation_map, nm.cell_height)
	var region := NavigationRegion3D.new()
	region.name = "Navigation"
	region.navigation_mesh = nm
	add_child(region)
	nav_bake_ms = Time.get_ticks_msec() - t0


# ─── Люди, руки, звук ────────────────────────────────────────────────────────

func spawn_saint(look: int, at: Vector3, yaw: float, points: Array, first: Saint.State) -> CampSaint:
	var v: Array = D.SAINT_LOOKS[look]
	var sn := SAINT_SCENE.instantiate()
	sn.set_script(preload("res://scripts/camp_saint.gd"))
	var s := sn as CampSaint
	s.model = v[0]
	s.height_scale = v[1]
	s.blood = v[2]
	s.chant = v[3]
	s.name = "Saint%d" % _saints.size()
	add_child(s)
	s.setup(at, yaw, points, first)
	s.caught_player.connect(_on_caught)
	_saints.append(s)
	return s


func _spawn_people() -> void:
	for e: Array in D.WALKERS:
		var pts := []
		for p: Vector2 in e[1]:
			pts.append(on_ground(p))
		spawn_saint(e[0], pts[0], 0.0, pts, Saint.State.WANDER)
	var pr: Array = D.PRAYING
	var altar := spawn_saint(pr[0], on_ground(Vector2(pr[1], pr[2])), deg_to_rad(pr[3]), [], Saint.State.PRAY)
	altar.pray_anim = "pray_kneel"
	# Тащит тело — ждёт, пока герой спустится
	var d: Dictionary = D.DRAGGER
	var path := _drag_path()
	_dragger = spawn_saint(d.look, path[0], 0.0, [], Saint.State.SCENE)
	_dragger.visible = false
	_dragger.hush()
	_dragger.process_mode = Node.PROCESS_MODE_DISABLED
	var pm := CorpsePlacer.pose_mesh(d.body[0], d.body[1])
	_drag_load = MeshInstance3D.new()
	_drag_load.name = "DragBody"
	(_drag_load as MeshInstance3D).mesh = pm.mesh
	(_drag_load as MeshInstance3D).material_override = CorpsePlacer.stained(CharacterModel.material(d.body[0]))
	_drag_load.set_meta("placed_by", "corpse_placer")
	_drag_load.set_meta("head_yaw", pm.head_yaw)
	_drag_load.visible = false
	add_child(_drag_load)
	_drag_load.global_position = path[0] - (path[1] - path[0]).normalized() * 1.4
	BlobShadow.attach(_drag_load, Vector2(0.6, 1.5))
	# Руки героя: что можно взять и кинуть, журнал
	_phys = PhysProps.new()
	_phys.name = "PhysProps"
	add_child(_phys)
	_glints = PickGlints.new()
	add_child(_glints)
	_spawn_phys()
	_notes = Notes.new()
	_notes.name = "Notes"
	add_child(_notes)
	var hands := _player.hands()
	hands.props = _phys
	hands.notes = _notes
	hands.notes_ui = _notes_ui
	hands.interact_hook = opening.try_ask


func _drag_path() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for p: Vector2 in D.DRAGGER.path:
		out.append(on_ground(p))
	return out


func _start_drag() -> void:
	_drag_started = true
	var d: Dictionary = D.DRAGGER
	_dragger.process_mode = Node.PROCESS_MODE_INHERIT
	_dragger.visible = true
	_drag_load.visible = true
	var pts: Array[Vector3] = []
	for p: Vector2 in d.patrol:
		pts.append(on_ground(p))
	_dragger.patrol = pts
	_dragger.home = pts[0]
	# Ногами или головой к кистям: головой — тащит за руки
	_dragger.start_drag(_drag_load, PI - float(_drag_load.get_meta("head_yaw")), _drag_path(), d.speed)


func _spawn_phys() -> void:
	for p in _phys.bodies.duplicate():
		if is_instance_valid(p):
			p.queue_free()
	_phys.bodies.clear()
	for e: Array in _phys_spawns:
		var p := _phys.spawn(e[0], e[1], e[2], true, "prop_placer")
		if p and p.pick_limit() > 0:
			_glints.add(p)


func _build_ui() -> void:
	_hints = Hints.new()
	add_child(_hints)
	_hints.setup(_player)
	_notes_ui = NotesUI.new()
	_notes_ui.name = "NotesUI"
	add_child(_notes_ui)
	_notes_ui.setup(_player)


func _build_audio() -> void:
	var zones := SoundZones.new()
	zones.name = "SoundZones"
	add_child(zones)
	zones.add_box(SoundZones.PLAZA, Vector3(-13.0, -2.0, -40.0), Vector3(50.0, 9.0, 0.0), 0.5)
	var g: Dictionary = D.GATE
	zones.add_box(SoundZones.CELLAR, Vector3(g.x0, -0.5, 0.0), Vector3(g.x1, g.h, g.depth), 2.0)
	AudioManager.surface_provider = Callable()
	AudioManager.false_alarms_enabled = false
	for id in ["cellar", "menu", "panic", "stampede"]:
		AudioManager.clear_layer(id, 0.1)
	for f: Dictionary in _placer.fires:
		if f.sound != "":
			_emitters.append(AudioManager.add_emitter(f.sound, self, f.at))
	# За дальним валом — обряд: кресты стоят и там
	var far: Array = D.FAR_CROSSES[0]
	_emitters.append(AudioManager.add_emitter("ritual_far", self, on_ground(Vector2(far[0], far[1])), {"db": -8.0, "occlude": false}))


func saints() -> Array[Saint]:
	return _saints


func hints() -> Hints:
	return _hints


func placer() -> PropPlacer:
	return _placer


func dragger() -> CampSaint:
	return _dragger


func exit_point() -> Vector3:
	var g: Dictionary = D.GATE
	return Vector3((float(g.x0) + float(g.x1)) * 0.5, 0.0, _exit_z + 0.4)


# ─── Ход уровня ──────────────────────────────────────────────────────────────

func _process(delta: float) -> void:
	var y := _player.global_position.y
	_set_fog(1.0 if opening and opening.active else smoothstep(0.4, 2.6, y))
	if opening == null or not opening.done:
		return
	if not _drag_started and _player.global_position.x > float(D.DRAGGER.from_x):
		_start_drag()
	if opening.can_ask():
		_hints.request("ask")
	_update_water(delta)
	if not finished and _player.global_position.z > _exit_z and absf(_player.global_position.x - exit_point().x) < 2.0 \
			and not Awaken.busy and not _player.locked and not GameState.god_mode:
		finish()


## На холме видно далеко, внизу туман сгущается.
func _set_fog(k: float) -> void:
	if absf(k - _fog_k) < 0.004:
		return
	_fog_k = k
	PsxMaterial.set_global("psx_fog_start", lerpf(D.FOG_CAMP.x, D.FOG_HILL.x, k))
	PsxMaterial.set_global("psx_fog_end", lerpf(D.FOG_CAMP.y, D.FOG_HILL.y, k))


## Идёт по воде — круги.
func _update_water(delta: float) -> void:
	_splash_t -= delta
	var p := _player.global_position
	if _splash_t > 0.0 or p.y > float(D.POOL.water) - 0.05 or _player.velocity.length() < 0.4:
		return
	_splash_t = 0.42
	if _pool.has_method("splash"):
		_pool.call("splash", Vector3(p.x, D.POOL.water, p.z), clampf(_player.velocity.length() * 0.4, 0.4, 1.6))


func _on_opened() -> void:
	var l := on_ground(D.OPENING.lookout)
	_set_checkpoint("camp_hill", l, _player.rotation.y, false)


func _on_asked() -> void:
	_set_checkpoint("camp_cross", _player.global_position, _player.rotation.y)


func _build_zones() -> void:
	for e: Array in D.CHECKPOINTS:
		var area := Area3D.new()
		area.name = "Checkpoint_" + e[0]
		area.collision_mask = 1
		var cs := CollisionShape3D.new()
		var sphere := SphereShape3D.new()
		sphere.radius = e[4]
		cs.shape = sphere
		area.add_child(cs)
		area.position = on_ground(Vector2(e[1], e[2])) + Vector3.UP
		add_child(area)
		var at := on_ground(Vector2(e[1], e[2]))
		area.body_entered.connect(func(b: Node3D) -> void:
			if b is Player and opening.done and not Awaken.busy and not GameState.god_mode:
				_set_checkpoint(e[0], at, deg_to_rad(e[3])))


func _set_checkpoint(id: String, at: Vector3, yaw: float, flash := true) -> void:
	if GameState.has_checkpoint and GameState.current_checkpoint == id:
		return
	GameState.current_checkpoint = id
	GameState.checkpoint_position = at
	GameState.checkpoint_yaw = yaw
	GameState.has_checkpoint = true
	if not flash:
		return
	if _flash == null:
		var layer := CanvasLayer.new()
		layer.layer = 5
		add_child(layer)
		_flash = ColorRect.new()
		_flash.color = Color(1.0, 1.0, 1.0, 0.0)
		_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
		_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.add_child(_flash)
	var tw := create_tween()
	tw.tween_property(_flash, "color:a", 0.28, 0.25)
	tw.tween_property(_flash, "color:a", 0.0, 0.75)


func _on_caught(saint: Saint) -> void:
	for sn in _saints:
		if sn != saint and sn.state == Saint.State.CHASE:
			sn.reset()
	Awaken.caught_by_saint(saint, _player)


func _respawn() -> void:
	_player.hands().drop_all()
	_spawn_phys()
	_player.teleport(GameState.checkpoint_position + Vector3.UP * 0.05, GameState.checkpoint_yaw)
	for sn in _saints:
		if sn != _dragger or _drag_started:
			sn.reset()


## Выломанные ворота: шаг внутрь — чернота, название, «В главное меню».
func finish() -> void:
	if finished:
		return
	finished = true
	level_finished.emit()
	_player.set_locked(true)
	_player.drive = Vector3(0.0, 0.0, 1.0)
	for sn in _saints:
		sn.process_mode = Node.PROCESS_MODE_DISABLED
	for id in ["bg", "wind"]:
		AudioManager.clear_layer(id, 1.2)
	var black := TravelBlack.cover(get_tree())
	var rect: Control = black.get_node("Black")
	rect.modulate.a = 0.0
	var tw := black.create_tween()
	tw.tween_property(rect, "modulate:a", 1.0, 1.5)
	await tw.finished
	_player.drive = Vector3.ZERO
	AudioManager.stop_one_shots()
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Master"), true)
	black.show_title()


func _exit_tree() -> void:
	PsxMaterial.set_global("psx_fog_start", darkness.fog_start)
	PsxMaterial.set_global("psx_fog_end", darkness.fog_end)
