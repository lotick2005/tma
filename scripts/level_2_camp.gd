class_name Level2Camp
extends Node3D
## Уровень 2 — лагерь когорты у Антонии (этап 8, CLAUDE.md §3). Все числа — data/level_2_camp.gd.
## Холм с гребнем на западе → крест у ворот лагеря → улица: харчевня, лупанар, лечебница, штаб; к северу палатки, казарма,
## плац, конюшня → двор и хозяйственные ворота крепости (выход). Перед воротами на коленях святые: увести их можно
## только рогом с помоста на плацу (CampPeople.muster).
## Дома строит scripts/camp_builder.gd, начало (холм, распятие, сотник) — scripts/camp_opening.gd, люди —
## scripts/camp_people.gd, укрытия и рог — scripts/camp_use.gd. Предметы и тела — только расстановщик.

const D := preload("res://data/level_2_camp.gd")
const LEVEL_ID := "level_2"

## Конец уровня (ворота крепости).
signal level_finished

@export var darkness: LightingPreset

var opening: CampOpening
var people: CampPeople
var use: CampUse
var nav_bake_ms := 0
var finished := false

var _b: LevelBuilder
var _c: CampBuilder
var _m := {}
var _glows := Glows.new()
var _placer: PropPlacer
var _phys: PhysProps
var _phys_spawns := []
var _glints: PickGlints
var _hints: Hints
var _notes: Notes
var _notes_ui: NotesUI
var _fires: Array[OmniLight3D] = []
var _flared := false
var _emitters: Array[SoundEmitter] = []
var _ritual: SoundEmitter
var _pool: PoolWater
var _splash_t := 0.0
var _fog_k := -1.0
var _flash: ColorRect
var _tower := {}
var _tent_light: OmniLight3D
var _lit_tent: CampTent
var _gate_light: OmniLight3D
var _gate_spill: OmniLight3D
var _gate_t := 0.0
var _knock_t := 3.0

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
	FootGround.clear()
	_make_materials()
	_b = LevelBuilder.new(_geometry)
	# Вещи и нутро домов дальше тумана не рисуются (стены, крыши и палатки — всегда: их видно на фоне неба)
	_b.detail_range = D.FOG_HILL.y
	_b.inner_local = true
	# Огней в лагере много, а на один меш движок светит не больше шестнадцати: куски мельче обычного
	_b.chunk = 12.0
	_c = CampBuilder.new(_b, _m)
	_build_ground()
	_build_fort()
	_build_pool()
	_build_houses()
	_build_rampart()
	_build_bounds()
	_build_props()
	_b.warm_spots = _glows.light_spots()
	_b.commit()
	_glows.commit(_geometry)
	_build_far_crosses()
	_build_navigation()
	darkness.apply($WorldEnvironment.environment, $Sun, _player.eye_camera(), $DarkSky, 1 << (LevelBuilder.INTERIOR_LAYER - 1))
	$WorldEnvironment.environment.ambient_light_energy *= 1.35
	_set_fog(1.0)
	_build_lights()
	_player.set_lamp(false, true)
	_player.position = on_ground(D.OPENING.wake) + Vector3.UP * 0.05
	_player.ladders = [_tower]
	_build_ui()
	_build_audio()
	people = CampPeople.new()
	people.name = "People"
	add_child(people)
	people.setup(self, _player)
	opening = CampOpening.new()
	opening.name = "Opening"
	add_child(opening)
	opening.setup(self, _player)
	people.spawn()
	people.set_range(D.FOG_HILL.y + 1.0)
	use = CampUse.new()
	use.name = "Use"
	add_child(use)
	use.setup(self, _player, _placer)
	_build_hands()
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
	_m.path = _photo("dirt_floor", Color(0.53, 0.46, 0.36))
	_m.gravel = _photo("dirt_floor", Color(0.5, 0.45, 0.37))
	_m.dirt = _photo("dry_ground_rocks", Color(0.4, 0.32, 0.24))
	_m.rock = _photo("rock_face_03", Color(0.58, 0.54, 0.47))
	_m.stone = PsxMaterial.make(ProcTextures.with_grain(
		ProcTextures.ashlar(64, 2, Color(0.7, 0.66, 0.58), 13, 0, false, 0.25, 0.6, 0.45, 0.05), "rock_wall_03", 0.45))
	_m.ashlar = PsxMaterial.make(ProcTextures.with_grain(ProcTextures.ashlar(128, 4, Color(0.8, 0.75, 0.62), 11), "sandstone_blocks_04", 0.7))
	_m.slab = PsxMaterial.make(ProcTextures.with_grain(
		ProcTextures.ashlar(128, 3, Color(0.76, 0.73, 0.64), 12, 0, false, 0.4, 0.9, 0.2, 0.025), "rock_face_03", 0.45))
	# Штукатурка: белёная, охра, понизу — тёмно-красная полоса, как у римлян
	_m.plaster = _photo("white_stucco_02", Color(0.72, 0.67, 0.57))
	_m.ochre = _photo("white_stucco_02", Color(0.66, 0.51, 0.32))
	_m.dado = _photo("rough_plaster_03", Color(0.42, 0.15, 0.1))
	_m.crimson = _photo("rough_plaster_03", Color(0.42, 0.21, 0.16))
	_m.tiles = PsxMaterial.make(ProcTextures.roof_tiles(64, 4, 3, Color(0.5, 0.29, 0.19), 31))
	_m.shingle = _photo("dark_wooden_planks", Color(0.3, 0.24, 0.18))
	_m.under = _photo("dark_wooden_planks", Color(0.28, 0.2, 0.13))
	_m.wood = _photo("old_wood_floor", Color(0.42, 0.31, 0.2))
	_m.boards = _photo("old_wood_floor", Color(0.36, 0.27, 0.18))
	_m.beam = _photo("dark_wooden_planks", Color(0.3, 0.21, 0.13))
	_m.stake = _photo("dark_wooden_planks", Color(0.36, 0.27, 0.18))
	_m.iron = PsxMaterial.make(null, Color(0.1, 0.095, 0.09))
	_m.gate = PsxMaterial.make(ProcTextures.photo_door("dark_wooden_planks", Color(0.42, 0.28, 0.16), Color(0.66, 0.47, 0.2), 3))
	_m.dark = PsxMaterial.make(null, Color(0.01, 0.012, 0.02))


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
	var area: Rect2i = D.GROUND_AREA
	var pool := Rect2i(int(D.POOL.x0), int(D.POOL.z0), int(D.POOL.x1) - int(D.POOL.x0), -int(D.POOL.z0))
	# Углы клеток сдвинуты вбок; по краям купальни, у дальней земли и под валом — на месте
	var rng := RandomNumberGenerator.new()
	rng.seed = 33
	var corners := {}
	for x in range(area.position.x, area.end.x + 1):
		for z in range(area.position.y, area.end.y + 1):
			var off := Vector2(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0)) * float(D.GROUND_JITTER)
			if pool.grow(1).has_point(Vector2i(x, z)) and x >= pool.position.x and z >= pool.position.y and x <= pool.end.x \
					or z == area.position.y or x > 47 or z < -37:
				off = Vector2.ZERO
			elif x == int(D.HILL.foot_x):
				# Подножие холма: ровное остаётся ровным
				off.x = 0.0
			corners[Vector2i(x, z)] = on_ground(Vector2(x, z) + off)
	# Кусками: на каждый — свои огни
	var parts := {}
	for x in range(area.position.x, area.end.x):
		for z in range(area.position.y, area.end.y):
			if pool.has_point(Vector2i(x, z)):
				continue
			var mat := ""
			for e: Array in D.GROUND:
				if x >= e[0] and x < e[1] and z >= e[2] and z < e[3]:
					mat = e[4]
			var key := "%s:%d:%d" % [mat, floori(x / _b.chunk), floori(z / _b.chunk)]
			if not parts.has(key):
				var st := SurfaceTool.new()
				st.begin(Mesh.PRIMITIVE_TRIANGLES)
				parts[key] = [st, mat]
			PsxMesh._quad(parts[key][0], [corners[Vector2i(x, z)], corners[Vector2i(x + 1, z)], corners[Vector2i(x + 1, z + 1)], corners[Vector2i(x, z + 1)]],
				Vector3.UP, 3.0)
	for key: String in parts:
		_b.mesh_with_trimesh((parts[key][0] as SurfaceTool).commit(), Transform3D(), _m[parts[key][1]], false)
	var f: Array = D.GROUND_FAR
	for i in 7:
		_b.mesh_with_trimesh(PsxMesh.terrain(lerpf(f[0], f[1], i / 7.0), lerpf(f[0], f[1], (i + 1) / 7.0), f[3], f[2], Level2Camp.height, 3.0, f[5]),
			Transform3D(), _m[f[4]], false)


## Северная стена крепости: низ — облицованная скала, выше — кладка; ворота выломаны изнутри наружу. В глубине прохода —
## вторая дверь, заперта; из щелей — белый свет.
func _build_fort() -> void:
	var f: Dictionary = D.FORT
	var g: Dictionary = D.GATE
	var deep := float(g.depth)
	for seg: Array in [[f.x0, g.x0], [g.x1, f.x1]]:
		var n := maxi(ceili((seg[1] - seg[0]) / 10.0), 1)
		for i in n:
			var a := lerpf(seg[0], seg[1], float(i) / n)
			var c := lerpf(seg[0], seg[1], float(i + 1) / n)
			_b.box_between(Vector3(a, -1.5, 0.0), Vector3(c, f.height, deep), _m.ashlar, 4.0)
			_b.box_between(Vector3(a, -1.5, -0.5), Vector3(c, f.rock_h, 0.0), _m.slab, 4.0)
	_b.box_between(Vector3(g.x0, g.h, 0.0), Vector3(g.x1, f.height, deep), _m.ashlar, 4.0)
	_b.box_between(Vector3(g.x0, -0.4, -0.5), Vector3(g.x1, 0.0, deep), _m.stone, 2.0)
	# Вторая дверь: две створки, щель посередине и понизу
	var iz: float = g.inner_z
	var mid := (float(g.x0) + float(g.x1)) * 0.5
	_b.box_between(Vector3(float(g.x0) + 0.05, 0.13, iz), Vector3(mid - 0.045, float(g.h) - 0.06, iz + 0.16), _m.gate, 1.7)
	_b.box_between(Vector3(mid + 0.045, 0.13, iz), Vector3(float(g.x1) - 0.05, float(g.h) - 0.06, iz + 0.16), _m.gate, 1.7)
	_b.collision_box(Transform3D(Basis(), Vector3(mid, 1.8, iz + 0.1)), Vector3(3.4, 3.6, 0.2))
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.disable_fog = true
	glow.albedo_color = Color(0.94, 0.97, 1.0)
	for e: Array in [[Vector3(mid, 1.8, iz + 0.12), Vector3(3.4, 3.6, 0.02)]]:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = e[1]
		mi.mesh = bm
		mi.material_override = glow
		mi.set_meta("placed_by", "level")
		_geometry.add_child(mi)
		mi.position = e[0]
	# Косяки и перемычка
	_b.box_between(Vector3(float(g.x0) - 0.5, 0.0, -0.75), Vector3(g.x0, float(g.h) + 0.5, 0.0), _m.stone, 1.5)
	_b.box_between(Vector3(g.x1, 0.0, -0.75), Vector3(float(g.x1) + 0.5, float(g.h) + 0.5, 0.0), _m.stone, 1.5)
	_b.box_between(Vector3(float(g.x0) - 0.5, g.h, -0.75), Vector3(float(g.x1) + 0.5, float(g.h) + 0.6, 0.0), _m.stone, 1.5)
	# Контрфорсы: стена читается издалека
	var x := float(f.x0) + 4.0
	while x < float(f.x1):
		if (x < 3.0 or x > 25.0) and absf(x - 37.1) > 4.0 and absf(x - 44.4) > 4.0 and absf(x - 28.0) > 3.8:
			_b.box_between(Vector3(x - 0.7, 0.0, -0.9), Vector3(x + 0.7, 9.0, 0.0), _m.slab, 4.0)
		x += float(f.buttress[0])
	# Створка лежит снаружи, вторая — косо в проёме на одной петле, засов переломлен
	_b.box(Vector3(35.9, 0.0, -4.4), Vector3(1.6, 0.13, 3.2), _m.gate, 1.7, true, 0.35)
	var leaf := Transform3D(Basis(Vector3.UP, -1.32) * Basis(Vector3.RIGHT, 0.1), Vector3(38.62, 1.62, -1.35))
	_b.mesh_with_trimesh(PsxMesh.box(Vector3(1.5, 3.3, 0.13), 1.7), leaf, _m.gate)
	_b.box(Vector3(39.4, 0.0, -4.1), Vector3(1.5, 0.14, 0.16), _m.wood, 1.0, false, -0.7)
	_b.box(Vector3(34.4, 0.0, -4.3), Vector3(1.1, 0.14, 0.16), _m.wood, 1.0, false, 0.5)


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
		# По ступеням ходят как по скату (святые иначе не поднимутся), ступни — на видимых ступенях
		_ramp(Vector3((float(basin[0]) + float(basin[1])) * 0.5, p.bottom, float(p.in_z0) + float(p.step_w) * n),
			Vector3((float(basin[0]) + float(basin[1])) * 0.5, 0.0, p.in_z0), float(basin[1]) - float(basin[0]), n)
	var size := Vector2(float(p.in_x1) - float(p.in_x0), float(p.in_z1) - float(p.in_z0))
	_pool = PoolWater.new()
	_pool.size = size
	_pool.name = "Pool"
	_pool.position = Vector3(float(p.in_x0) + size.x * 0.5, p.water, float(p.in_z0) + size.y * 0.5)
	_geometry.add_child(_pool)


## Невидимый скат поверх ступеней: от низа from до верха to, ширина width, ступеней count.
func _ramp(from: Vector3, to: Vector3, width: float, count: int) -> void:
	var side := (to - from).cross(Vector3.UP).normalized() * width * 0.5
	var shape := ConvexPolygonShape3D.new()
	shape.points = PackedVector3Array([from - side, from + side, to - side, to + side, Vector3(to.x, from.y, to.z) - side, Vector3(to.x, from.y, to.z) + side])
	_b.collision_shape(shape, Transform3D())
	FootGround.add(from, to, width, count)


func _build_houses() -> void:
	for id: String in D.HOUSES:
		_c.house(D.HOUSES[id])
	for e: Dictionary in D.PORCHES:
		_c.porch(e)
	for e: Array in D.PALISADES:
		_c.palisade(e[0], e[1], e[2])
	_tower = _c.tower(D.TOWER)
	_build_west_gate()
	_build_tribunal()
	for e: Array in D.BOXES:
		var was := _b.layer
		_b.layer = LevelBuilder.INTERIOR_LAYER if _in_house(Vector2((e[0] + e[2]) * 0.5, (e[1] + e[3]) * 0.5)) else 1
		_b.box_between(Vector3(e[0], e[4], e[1]), Vector3(e[2], e[5], e[3]), _m[e[6]], 1.4)
		_b.layer = was


func _in_house(p: Vector2) -> bool:
	for id: String in D.HOUSES:
		var r: Array = D.HOUSES[id].rect
		if p.x > r[0] and p.x < r[2] and p.y > r[1] and p.y < r[3]:
			return true
	return false


## Ворота лагеря: столбы, перекладина, створки распахнуты внутрь.
func _build_west_gate() -> void:
	var g: Dictionary = D.WEST_GATE
	var x: float = g.x
	var h: float = g.h
	for z: float in g.z:
		_c.post(Vector3(x, 0.0, z), h + 0.35, 0.3)
	_b.box_between(Vector3(x - 0.14, h, float(g.z[0]) - 0.5), Vector3(x + 0.14, h + 0.26, float(g.z[1]) + 0.5), _m.beam, 1.2, false)
	var wide := (float(g.z[1]) - float(g.z[0])) * 0.5 - 0.2
	for i in 2:
		# Створка: петля у столба, развёрнута внутрь лагеря
		var side := 1.0 if i == 0 else -1.0
		var yaw := -0.32 * side
		var hinge := Vector3(x + 0.2, 0.0, float(g.z[i]) + 0.12 * side)
		var along := Basis(Vector3.UP, yaw) * Vector3.RIGHT
		_b.box(hinge + along * wide * 0.5, Vector3(wide, 2.45, 0.09), _m.gate, 1.4, true, yaw)


## Помост командира: доски со щелями на южной стороне (под ним прячутся), ступени с востока.
func _build_tribunal() -> void:
	var r: Array = D.TRIBUNAL.rect
	var h: float = D.TRIBUNAL.h
	_b.box_between(Vector3(float(r[0]) - 0.06, h - 0.09, float(r[1]) - 0.06), Vector3(float(r[2]) + 0.06, h, float(r[3]) + 0.06), _m.wood, 1.4, false)
	_b.collision_box(Transform3D(Basis(), Vector3((r[0] + r[2]) * 0.5, h * 0.5, (r[1] + r[3]) * 0.5)), Vector3(r[2] - r[0], h, r[3] - r[1]))
	for side: Array in [[r[0], r[1], r[0], r[3]], [r[0], r[1], r[2], r[1]], [r[2], r[1], r[2], r[3]]]:
		_b.box_between(Vector3(float(side[0]) - 0.03, 0.0, float(side[1]) - 0.03), Vector3(float(side[2]) + 0.03, h - 0.09, float(side[3]) + 0.03), _m.stake, 1.0, false)
	var x: float = r[0]
	var i := 0
	while x < float(r[2]) - 0.05:
		var w := 0.27 if i % 3 else 0.2
		_b.box_between(Vector3(x, 0.0, float(r[3]) - 0.03), Vector3(minf(x + w, r[2]), h - 0.09, float(r[3]) + 0.03), _m.stake, 1.0, false)
		x += w + 0.13
		i += 1
	_b.box_between(Vector3(r[0], h - 0.24, float(r[3]) + 0.02), Vector3(r[2], h - 0.09, float(r[3]) + 0.09), _m.beam, 1.2, false)
	var n: int = D.TRIBUNAL.steps
	for k in n - 1:
		var top := h * (n - 1 - k) / n
		_b.box_between(Vector3(float(r[2]) + 0.3 * k, 0.0, float(r[1]) + 0.5), Vector3(float(r[2]) + 0.3 * (k + 1), top, float(r[1]) + 1.7), _m.wood, 1.2)
	_ramp(Vector3(float(r[2]) + 0.3 * n, 0.0, float(r[1]) + 1.1), Vector3(r[2], h, float(r[1]) + 1.1), 1.2, n)


## Частокол по дальнему валу: доски разной высоты.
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
	for id: String in D.HOUSES:
		var r: Array = D.HOUSES[id].rect
		_placer.rooms.append(Rect2(r[0], r[1], r[2] - r[0], r[3] - r[1]))
	_place_tents()
	# Крест — тот самый; лицо модели — +Z, сотника — −Z
	_placer.place("cross", on_ground(D.OPENING.cross), deg_to_rad(float(D.OPENING.cross_yaw) + 180.0), {"on": "over"})
	for e: Array in D.PROPS:
		_placer.place(e[0], on_ground(Vector2(e[1], e[2])), NAN if e[3] == null else deg_to_rad(e[3]), e[4] if e.size() > 4 else {})
	for e: Array in D.SETS:
		_placer.place_set(e[0], on_ground(Vector2(e[1], e[2])), deg_to_rad(e[3]))
	_place_ranks()
	for e: Array in D.BODIES:
		CorpsePlacer.place_resting(_placer, on_ground(Vector2(e[2], e[3])) + Vector3.UP * (0.5 if e[1] == "laid" else 0.0), e[0], e[1], e[4])
	for e: Array in D.TUCKED:
		var at := on_ground(Vector2(e[1], e[2])) + Vector3.UP * 0.4
		CorpsePlacer.place_resting(_placer, at, e[0], "laid", e[3], 0.09)
		_placer.place(e[4], at, deg_to_rad(e[3]), {"on": "over"})
	var w: Array = D.WASHED
	CorpsePlacer.place_resting(_placer, on_ground(Vector2(w[2], w[3])) + Vector3.UP * 0.4, w[0], w[1], w[4])
	for e: Array in D.PHYS:
		var xf: Variant = _placer.place(e[0], on_ground(Vector2(e[1], e[2])), NAN, {"phys": true})
		if xf != null:
			_phys_spawns.append([e[0], (xf as Transform3D).origin, (xf as Transform3D).basis.get_euler().y])
	_b.local = false


## Строй пустой обуви: ровно, носками к помосту. Одного места нет.
func _place_ranks() -> void:
	var r: Dictionary = D.RANKS
	for row in int(r.rows):
		for col in int(r.cols):
			if Vector2i(row, col) != r.gap:
				_placer.place("boots", rank_point(row, col), 0.0, {"solo": true, "no_shift": true, "tag": "строй"})


func rank_point(row: int, col: int) -> Vector3:
	var r: Dictionary = D.RANKS
	return Vector3(float(r.x) + float(r.dx) * col, 0.0, float(r.z) + float(r.dz) * row)


## Палатка: место находит расстановщик; CampTent ставит свою модель с входом и коллизией.
func _place_tents() -> void:
	for e: Array in D.TENTS:
		var xf: Variant = _placer.place(e[0], on_ground(Vector2(e[1], e[2])), deg_to_rad(e[3]), {"node": _geometry, "tag": "палатка"})
		if xf == null:
			continue
		_placer.last_node.queue_free()
		var tent := CampTent.new()
		tent.kind = e[0]
		tent.transform = xf
		_geometry.add_child(tent)
		if (D.LIT_TENT.at as Vector2).distance_to(Vector2(e[1], e[2])) < 0.1:
			_lit_tent = tent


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
		var l := _omni("Fire_" + String(f.kind), f.light, Color(1.0, 0.57, 0.27), float(f.energy) * (1.35 if f.kind == "brazier" else 1.2),
			D.FIRE_REACH.get(f.kind, minf(f.range, 6.0)), true)
		l.omni_attenuation = 1.0
		l.add_to_group("exposing_fires")
		_fires.append(l)
	for e: Array in D.LIGHTS:
		_omni("Light", Vector3(e[0], e[1], e[2]), e[3], e[4], e[5], e[6])
	var g: Dictionary = D.GATE
	var mid := (float(g.x0) + float(g.x1)) * 0.5
	# Вплотную к створкам: сами они тёмные, светло — из щелей
	_gate_light = _omni("GateLight", Vector3(mid, 0.5, float(g.inner_z) - 0.16), D.GATE_LIGHT.color, D.GATE_LIGHT.energy, D.GATE_LIGHT.range, false)
	_gate_light.omni_attenuation = 0.8
	_gate_spill = _omni("GateSpill", Vector3(mid, 1.9, 1.2), D.GATE_LIGHT.color, D.GATE_LIGHT.spill, D.GATE_LIGHT.spill_range, false)
	if _lit_tent:
		_lit_tent.set_lit(true)
		_tent_light = _omni("TentLight", _lit_tent.global_position + Vector3(0.0, 0.35, -3.1), Color(1.0, 0.62, 0.32), 0.25, 3.0, true)
	var at := PackedVector3Array()
	for l in _fires:
		at.append(l.global_position)
	_pool.set_fires(at)


## Рог: огни у помоста вытягиваются сами — видно строй.
func flare() -> void:
	if _flared:
		return
	_flared = true
	var h: Vector3 = D.MUSTER.horn
	for l in _fires:
		if Vector2(l.global_position.x - h.x, l.global_position.z - h.z).length() < float(D.MUSTER.flare[0]):
			l.call("swell", D.MUSTER.flare[1], D.MUSTER.flare[2], 1.6)


func _omni(title: String, at: Vector3, color: Color, energy: float, reach: float, flicker: bool) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.name = title
	l.light_color = color
	l.light_energy = energy
	l.omni_range = reach
	l.shadow_enabled = false
	l.position = at
	if flicker:
		l.set_script(preload("res://scripts/flicker_light.gd"))
	add_child(l)
	return l


## Навмеш святых — как на уровне 1: из коллизий, радиус 0,25.
func _build_navigation() -> void:
	var t0 := Time.get_ticks_msec()
	var nm := NavigationMesh.new()
	nm.agent_radius = 0.25
	nm.agent_height = 1.6
	nm.agent_max_climb = 0.3
	nm.agent_max_slope = 40.0
	nm.cell_size = 0.25
	nm.cell_height = 0.1
	nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nm.geometry_collision_mask = 1
	var a: Array = D.NAV_AABB
	nm.filter_baking_aabb = AABB(Vector3(a[0], -1.6, a[1]), Vector3(a[2] - a[0], 5.2, a[3] - a[1]))
	var src := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(nm, src, _geometry)
	# Лупанар: святым сюда хода нет
	var q: Array = D.SANCTUARY
	src.add_projected_obstruction(PackedVector3Array([Vector3(q[0], 0.0, q[1] - 0.5), Vector3(q[2], 0.0, q[1] - 0.5), Vector3(q[2], 0.0, q[3]), Vector3(q[0], 0.0, q[3])]),
		-0.5, 3.0, true)
	NavigationServer3D.bake_from_source_geometry_data(nm, src)
	NavigationServer3D.map_set_cell_height(get_world_3d().navigation_map, nm.cell_height)
	var region := NavigationRegion3D.new()
	region.name = "Navigation"
	region.navigation_mesh = nm
	add_child(region)
	nav_bake_ms = Time.get_ticks_msec() - t0


# ─── Руки, звук ──────────────────────────────────────────────────────────────

## Руки героя: что можно взять и кинуть, журнал, ПКМ на том, что в лагере можно сделать.
func _build_hands() -> void:
	_phys = PhysProps.new()
	_phys.name = "PhysProps"
	add_child(_phys)
	_glints = PickGlints.new()
	add_child(_glints)
	_spawn_phys()
	_notes = Notes.new()
	_notes.name = "Notes"
	add_child(_notes)
	for e: Array in D.NOTES:
		var at := on_ground(Vector2(e[1], e[2]))
		var from: float = e[4] if e.size() > 4 else 1.3
		at.y = _placer.rest_height(at, from)
		_notes.spawn(e[0], at + Vector3.UP * 0.012, deg_to_rad(e[3]), _placer._indoor_at(at))
	for s: Array in _placer.signs:
		_notes.add_sign(s[0], s[1], s[2])
	_near_only(_notes)
	var hands := _player.hands()
	hands.props = _phys
	hands.notes = _notes
	hands.notes_ui = _notes_ui
	hands.interact_hook = func() -> bool: return opening.try_ask() or use.try_use()


func _spawn_phys() -> void:
	for p in _phys.bodies.duplicate():
		if is_instance_valid(p):
			p.queue_free()
	_phys.bodies.clear()
	for e: Array in _phys_spawns:
		var p := _phys.spawn(e[0], e[1], e[2], true, "prop_placer")
		if p and p.pick_limit() > 0:
			_glints.add(p)
	_near_only(_phys)


## Мелочь под node не рисуется дальше тумана.
func _near_only(node: Node) -> void:
	for n in node.find_children("*", "GeometryInstance3D", true, false):
		(n as GeometryInstance3D).visibility_range_end = D.FOG_CAMP.y + 2.0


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
	for id: String in D.HOUSES:
		var r: Array = D.HOUSES[id].rect
		zones.add_box(SoundZones.ROOM, Vector3(r[0], -0.5, r[1]), Vector3(r[2], 3.4, r[3]), 1.5)
	var g: Dictionary = D.GATE
	zones.add_box(SoundZones.CELLAR, Vector3(g.x0, -0.5, 0.0), Vector3(g.x1, g.h, g.depth), 2.0)
	AudioManager.surface_provider = Callable()
	AudioManager.false_alarms_enabled = false
	for id in ["cellar", "menu", "panic", "stampede"]:
		AudioManager.clear_layer(id, 0.1)
	for f: Dictionary in _placer.fires:
		if f.sound != "":
			_emitters.append(AudioManager.add_emitter(f.sound, self, f.at))
	_emitters.append(AudioManager.add_emitter("embers", self, Vector3(17.0, 0.2, -14.3)))
	# За дальним валом — обряд: кресты стоят и там
	var far: Array = D.FAR_CROSSES[0]
	_ritual = AudioManager.add_emitter("ritual_far", self, on_ground(Vector2(far[0], far[1])), {"db": -8.0, "occlude": false})


func saints() -> Array[Saint]:
	return people.saints


func hints() -> Hints:
	return _hints


func placer() -> PropPlacer:
	return _placer


func dragger() -> CampSaint:
	return people.dragger


func spawn_saint(look: int, at: Vector3, yaw: float, points: Array, first: Saint.State) -> CampSaint:
	return people.spawn_saint(look, at, yaw, points, first)


func exit_point() -> Vector3:
	var g: Dictionary = D.GATE
	return Vector3((float(g.x0) + float(g.x1)) * 0.5, 0.0, float(g.end_z) + 0.4)


# ─── Ход уровня ──────────────────────────────────────────────────────────────

func _process(delta: float) -> void:
	var at := _player.global_position
	_set_fog(1.0 if opening and opening.active else smoothstep(0.9, 2.8, at.y))
	_update_gate(delta)
	if opening == null or not opening.done:
		return
	if opening.can_ask():
		_hints.request("ask")
	_update_water(delta)
	_update_tent()
	if not finished and at.z > float(D.GATE.end_z) and absf(at.x - exit_point().x) < 2.0 \
			and not Awaken.busy and not _player.locked and not GameState.god_mode:
		finish()


## На холме видно далеко, внизу туман сгущается.
func _set_fog(k: float) -> void:
	if absf(k - _fog_k) < 0.004:
		return
	_fog_k = k
	PsxMaterial.set_global("psx_fog_start", lerpf(D.FOG_CAMP.x, D.FOG_HILL.x, k))
	var far := lerpf(D.FOG_CAMP.y, D.FOG_HILL.y, k)
	PsxMaterial.set_global("psx_fog_end", far)
	# Полкуска запаса: дальность считается от середины куска
	if absf(far + 6.0 - _b.detail_range) > 1.0 or k in [0.0, 1.0]:
		_b.set_detail_range(far + 6.0)
		if people:
			people.set_range(far + 1.0)


## Идёт по воде — круги.
func _update_water(delta: float) -> void:
	_splash_t -= delta
	var p := _player.global_position
	if _splash_t > 0.0 or p.y > float(D.POOL.water) - 0.05 or _player.velocity.length() < 0.4:
		return
	_splash_t = 0.42
	_pool.splash(Vector3(p.x, D.POOL.water, p.z), clampf(_player.velocity.length() * 0.4, 0.4, 1.6))


## Свет из-под второй двери дышит; время от времени в неё стучат изнутри.
func _update_gate(delta: float) -> void:
	_gate_t += delta
	var e: float = D.GATE_LIGHT.energy
	var breath := 0.86 + 0.1 * sin(_gate_t * 0.9) + 0.05 * sin(_gate_t * 2.3 + 1.0)
	_gate_light.light_energy = e * breath
	_gate_spill.light_energy = float(D.GATE_LIGHT.spill) * breath
	if finished or not opening or not opening.done:
		return
	_knock_t -= delta
	if _knock_t > 0.0:
		return
	_knock_t = randf_range(13.0, 21.0)
	if _player.global_position.distance_to(_gate_light.global_position) < 22.0:
		_knock(3)


func _knock(times: int) -> void:
	var at := Vector3(exit_point().x, 1.4, float(D.GATE.inner_z) - 0.1)
	for i in times:
		AudioManager.play_3d("door_palm", at, {"db": 2.0, "occlude": false})
		await get_tree().create_timer(0.62, false).timeout
		if not is_inside_tree():
			return


## Подошёл к палатке, где горел свет, — погас. Внутри никого.
func _update_tent() -> void:
	if _lit_tent == null or not _tent_light.visible:
		return
	if _player.global_position.distance_to(_lit_tent.global_position) < float(D.LIT_TENT.near):
		_lit_tent.set_lit(false)
		_tent_light.visible = false
		AudioManager.play_3d("lamp_off", _lit_tent.global_position + Vector3.UP * 0.6, {"db": 8.0, "occlude": false})


func _on_opened() -> void:
	_set_checkpoint("camp_hill", on_ground(D.OPENING.lookout), _player.rotation.y, false)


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
			# После сбора точка одна — у помоста: в строю стоят все
			if b is Player and opening.done and not people.mustered and not Awaken.busy and not GameState.god_mode and not people.chased():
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


func _respawn() -> void:
	_player.hands().drop_all()
	_spawn_phys()
	use.leave()
	_player.teleport(GameState.checkpoint_position + Vector3.UP * 0.05, GameState.checkpoint_yaw)
	people.respawn()


## Ворота: внутрь, к свету. Три удара изнутри, свет разгорается — чернота, название, «В главное меню».
func finish() -> void:
	if finished:
		return
	finished = true
	level_finished.emit()
	_player.set_locked(true)
	people.rest()
	for id in ["bg", "wind"]:
		AudioManager.clear_layer(id, 1.2)
	var door := Vector3(exit_point().x, 1.35, D.GATE.inner_z)
	var from := _player.get_look()
	var to := _player.look_at_angles(door)
	var tw := create_tween().set_parallel()
	tw.tween_method(func(k: float) -> void: _player.set_look(lerp_angle(from.x, to.x, k), lerpf(from.y, to.y, k)), 0.0, 1.0, 1.1).set_trans(Tween.TRANS_SINE)
	_player.drive = Vector3(0.0, 0.0, 0.7)
	await get_tree().create_timer(1.3, false).timeout
	_player.drive = Vector3.ZERO
	await _knock(3)
	await get_tree().create_timer(0.7, false).timeout
	var black := TravelBlack.cover(get_tree())
	var rect: Control = black.get_node("Black")
	rect.modulate.a = 0.0
	var tw2 := black.create_tween()
	tw2.tween_property(rect, "modulate:a", 1.0, 1.1)
	await tw2.finished
	AudioManager.stop_one_shots()
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Master"), true)
	black.show_title()


## Рог протрубил: смолкают и за валом.
func hush_far() -> void:
	if is_instance_valid(_ritual):
		_ritual.queue_free()


func set_checkpoint(id: String, at: Vector3, yaw: float) -> void:
	_set_checkpoint(id, at, yaw, false)


func _exit_tree() -> void:
	PsxMaterial.set_global("psx_fog_start", darkness.fog_start)
	PsxMaterial.set_global("psx_fog_end", darkness.fog_end)
