extends Node3D
## Тестовый уровень «Коридор ангела» (этап 6, часть 1). Данные — data/test_angel.gd. Вход и выход — отладочная панель (0),
## страница «Ангел». Зал: ангел дрейфует; вышел в коридор — погоня; в конце дверь захлопывается за героем.
## Поймал — обычное пробуждение (Awaken): в передней, а если герой уже был в коридоре — в начале коридора.

const D := preload("res://data/test_angel.gd")
const LEVEL_ID := "test_angel"

@export var darkness: LightingPreset

var angel: Angel
var veil: AngelVeil
var door: StaticBody3D
var saved := false

var _b: LevelBuilder
var _glows := Glows.new()
var _door_shape: CollisionShape3D
var _in_corridor := false
var _door_tween: Tween

@onready var _player: Player = $Player
@onready var _geometry: Node3D = $Geometry


func _ready() -> void:
	GameState.current_level = LEVEL_ID
	GameState.intro_done = true
	GameState.has_lamp = true
	PropRegistry.clear()
	_build()
	_build_door()
	_build_navigation()
	darkness.apply($WorldEnvironment.environment, $Sun, _player.eye_camera(), null, 0)
	# Под крышей неба нет: только цвет тумана и светильник
	$Sun.visible = false
	$WorldEnvironment.environment.background_color = darkness.fog_color
	_player.position = D.START
	_player.set_lamp(true, true)
	_build_zones()
	angel = (load("res://scenes/actors/angel.tscn") as PackedScene).instantiate()
	angel.position = D.ANGEL_HOME
	add_child(angel)
	angel.zone = _boxes(D.ZONE)
	angel.chase_area = _boxes(D.CHASE_AREA)
	angel.patrol.assign(D.PATROL)
	veil = AngelVeil.new()
	veil.name = "AngelVeil"
	add_child(veil)
	veil.setup(_player, angel)
	var hints := Hints.new()
	add_child(hints)
	hints.setup(_player)
	# Здесь учимся одному: закрывать глаза
	GameState.hints_shown["crouch"] = true
	GameState.hints_shown["lamp"] = true
	hints.request("cover")
	Awaken.respawn_handler = _respawn
	Awaken.woke_up.connect(_on_woke)
	AudioManager.surface_provider = Callable()
	AudioManager.false_alarms_enabled = false
	for id in ["cellar", "menu", "panic", "stampede"]:
		AudioManager.clear_layer(id, 0.3)
	AudioManager.set_layer("bg", "ambient_drone", 2.0)
	AudioManager.set_layer("wind", "wind_drone", 2.0)


func _exit_tree() -> void:
	if Awaken.woke_up.is_connected(_on_woke):
		Awaken.woke_up.disconnect(_on_woke)


# ─── Геометрия ───────────────────────────────────────────────────────────────

func _build() -> void:
	var stone := PsxMaterial.make(ProcTextures.with_grain(
		ProcTextures.ashlar(128, 4, Color(0.66, 0.62, 0.53), 11), "sandstone_blocks_04", 0.7))
	var mats := {
		"paving": PsxMaterial.make(ProcTextures.with_grain(
			ProcTextures.ashlar(64, 2, Color(0.6, 0.57, 0.5), 13, 0, false, 0.25, 0.6, 0.45, 0.05), "rock_wall_03", 0.45)),
		"slab": PsxMaterial.make(ProcTextures.with_grain(
			ProcTextures.ashlar(128, 3, Color(0.64, 0.61, 0.54), 12, 0, false, 0.4, 0.9, 0.2, 0.025), "rock_face_03", 0.45)),
	}
	_b = LevelBuilder.new(_geometry)
	for r: Array in D.ROOMS:
		_b.box_between(Vector3(r[0], -0.5, r[1]), Vector3(r[2], 0.0, r[3]), mats[r[5]], 2.0)
		_b.box_between(Vector3(r[0], r[4], r[1]), Vector3(r[2], float(r[4]) + 0.4, r[3]), stone, 2.0)
	for w: Array in D.WALLS:
		_b.box_between(Vector3(w[0], w[4], w[1]), Vector3(w[2], w[5], w[3]), stone, 2.0)
	for c: Array in D.COLUMNS:
		_b.column(Vector3(c[0], 0.0, c[1]), D.COLUMN_RADIUS, D.HALL_H, stone, 10, 2.0)
		_b.box(Vector3(c[0], 0.0, c[1]), Vector3(1.1, 0.22, 1.1), stone, 1.0)
		_b.box(Vector3(c[0], D.HALL_H - 0.35, c[1]), Vector3(1.15, 0.35, 1.15), stone, 1.0, false)
	var h: float = D.CORRIDOR_H
	for z: float in D.RIBS.straight:
		_b.box_between(Vector3(-1.5, h - D.RIB, z - 0.2), Vector3(1.5, h, z + 0.2), stone, 2.0, false)
	for x: float in D.RIBS.cross:
		_b.box_between(Vector3(x - 0.2, h - D.RIB, -38.0), Vector3(x + 0.2, h, -35.0), stone, 2.0, false)
	for z: float in D.RIBS.last:
		_b.box_between(Vector3(9.5, h - D.RIB, z - 0.2), Vector3(12.5, h, z + 0.2), stone, 2.0, false)
	for f: Array in D.FLAMES:
		_glows.add(Vector3(f[0], f[1], f[2]), 0.16)
	_b.warm_spots = _glows.light_spots()
	_b.commit()
	_glows.commit(_geometry)


## Дверь стоит распахнутой в безопасную комнату и захлопывается за героем.
func _build_door() -> void:
	var d: Dictionary = D.DOOR
	door = StaticBody3D.new()
	door.name = "Door"
	door.position = d.hinge
	add_child(door)
	var size := Vector3(d.width, d.height, 0.09)
	var mi := MeshInstance3D.new()
	mi.mesh = PsxMesh.box(size, 1.0, 0.6)
	mi.material_override = PsxMaterial.make(ProcTextures.wood(64, 5, Color(0.36, 0.24, 0.14), 4))
	mi.position = Vector3(size.x * 0.5, size.y * 0.5, 0.0)
	door.add_child(mi)
	_door_shape = CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size + Vector3(0.0, 0.0, 0.1)
	_door_shape.shape = box
	_door_shape.position = mi.position
	door.add_child(_door_shape)
	_open_door()


func _open_door() -> void:
	if _door_tween:
		_door_tween.kill()
	saved = false
	door.rotation.y = deg_to_rad(D.DOOR.open_deg)
	_door_shape.disabled = true


func _close_door() -> void:
	saved = true
	_door_shape.set_deferred("disabled", false)
	_door_tween = create_tween()
	_door_tween.tween_property(door, "rotation:y", 0.0, 0.22).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	_door_tween.tween_callback(func() -> void:
		AudioManager.play_3d("door_slam", door.global_position + Vector3(0.6, 1.2, 0.0), {"db": 6.0}))
	# Ангел долетает и бьётся в дверь
	_door_tween.tween_interval(1.6)
	for i in 3:
		_door_tween.tween_callback(_hit_door)
		_door_tween.tween_property(door, "rotation:y", 0.035, 0.05)
		_door_tween.tween_property(door, "rotation:y", 0.0, 0.14)
		_door_tween.tween_interval(0.5 + 0.35 * i)


func _hit_door() -> void:
	if angel.global_position.distance_to(door.global_position) < 7.0:
		AudioManager.play_3d("thud_far", door.global_position + Vector3(0.6, 1.4, 0.0), {"db": 6.0})
		AudioManager.play_3d("angel_scrape", door.global_position + Vector3(0.6, 1.4, 0.3), {"db": 4.0})


func _build_navigation() -> void:
	var nm := NavigationMesh.new()
	nm.agent_radius = 0.75
	nm.agent_height = 2.0
	nm.agent_max_climb = 0.1
	nm.cell_size = 0.25
	nm.cell_height = 0.1
	nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nm.geometry_collision_mask = 1
	# Только зал и коридор: передняя (z > 2) и комната за дверью (z < −50) — не его
	nm.filter_baking_aabb = AABB(Vector3(-6.5, -0.4, -50.0), Vector3(19.5, 2.9, 52.0))
	var src := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(nm, src, _geometry)
	NavigationServer3D.bake_from_source_geometry_data(nm, src)
	NavigationServer3D.map_set_cell_height(get_world_3d().navigation_map, nm.cell_height)
	var region := NavigationRegion3D.new()
	region.name = "Navigation"
	region.navigation_mesh = nm
	add_child(region)


func _build_zones() -> void:
	var zones := SoundZones.new()
	add_child(zones)
	for i in D.ROOMS.size():
		var r: Array = D.ROOMS[i]
		zones.add_box(SoundZones.PLAZA if i == 2 else SoundZones.CELLAR, Vector3(r[0], -0.2, r[1]), Vector3(r[2], r[4], r[3]))


func _boxes(list: Array) -> Array[AABB]:
	var out: Array[AABB] = []
	for r: Array in list:
		out.append(AABB(Vector3(r[0], -1.0, r[1]), Vector3(r[2] - r[0], 6.0, r[3] - r[1])))
	return out


# ─── Ход ─────────────────────────────────────────────────────────────────────

func _physics_process(_delta: float) -> void:
	if Awaken.busy or veil.busy or GameState.god_mode:
		return
	var z := _player.global_position.z
	if z < -10.5:
		if not _in_corridor and z < D.CHASE_FROM_Z:
			_in_corridor = true
			angel.start_chase()
	if not saved and z < D.DOOR.close_z:
		_close_door()


func _respawn() -> void:
	var at: Vector3 = D.CORRIDOR_START if _in_corridor else D.START
	_in_corridor = false
	_open_door()
	_player.teleport(at, 0.0)
	angel.reset()
	angel.hold(true)


func _on_woke() -> void:
	angel.hold(false)
