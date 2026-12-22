class_name Angel
extends CharacterBody3D
## Ангел (этап 6, CLAUDE.md §4). Сцена — res://scenes/actors/angel.tscn. Начало узла — на полу под ним, перёд — +Z.
##
## Сборка: тело, диск с глазом и шесть крыльев из models/angel_*.glb. Поза с открытым глазом — docs/angel/assembly.json
## (OPEN_*), её не менять на глаз; закрытый глаз — четыре малых крыла повёрнуты от корня и накрывают диск, как ладони
## (CLOSED_*); дрейф и погоня — свои позы больших крыльев (BIG_DRIFT, BIG_CHASE). Правые крылья — левые в зеркале.
## Живость (взмах, запаздывание перьев, «пальцы», хвост, перья по полу и стенам) — shaders/angel_feather.gdshader.
##
## Глаз: CLOSED → WARNING → OPEN по таймеру. Убивает увиденное: открытый глаз в поле зрения героя (угол < kill_angle,
## луч без стен, глаза открыты) — blind растёт, полный — смерть. Опасен с любой стороны от ангела.
## Режимы: DRIFT — медленно к герою и к шуму; CHASE — погоня, потерял — летит туда, где видел, и снова дрейф;
## TAKEN — догнал (герой против воли оборачивается — scripts/angel_veil.gd); HOLD — ждёт (герой «без сознания»).
## Свою зону (zone — коробки, задаёт уровень) не покидает. В chase_area дрейф сам переходит в погоню, если видит героя.

enum Mode { DRIFT, CHASE, TAKEN, HOLD }
enum Eye { CLOSED, WARNING, OPEN }

signal mode_changed(mode: Mode)
signal eye_changed(eye: Eye)
## Догнал: управление у героя отнято, дальше — AngelVeil.
signal touched(player: Player)
## Шкала ослепления полная.
signal blinded(player: Player)

@export_group("Глаз")
## Сколько секунд закрыт (случайно от и до), предупреждение, открыт.
@export var closed_min := 5.0
@export var closed_max := 8.0
@export var warning_time := 1.8
@export var open_time := 3.0
## За сколько секунд открытый глаз выжигает всё и за сколько отпускает.
@export var blind_time := 0.8
@export var recover_time := 1.6
## Глаз «в поле зрения»: угол от центра взгляда, град; дальше этого, м, не жжёт.
@export var kill_angle := 25.0
@export var kill_range := 30.0

@export_group("Движение")
## Дрейф: чуть быстрее героя с закрытыми глазами (1,0) — зажать Пробел и переждать нельзя.
@export var drift_speed := 1.25
@export var chase_speed := 3.4
## Разгон: в погоне мал — на повороте заносит к стене.
@export var drift_accel := 1.6
@export var chase_accel := 8.5
@export var turn_rate_drift := 1.4
@export var turn_rate_chase := 4.2
## Касание: ближе этого по полу, м.
@export var touch_radius := 1.0
## Видит героя не дальше, м (по прямой, без стен). Глаз «смотрит» во все стороны.
@export var sight_range := 24.0
## Сколько секунд ищет на месте, где потерял, прежде чем вернуться в дрейф.
@export var search_time := 1.6
## Начало погони: вскидывается, прежде чем сорваться, с.
@export var rear_time := 0.55

@export_group("Вид")
## Центр диска над полом: дрейф и погоня, м.
@export var hover_drift := 2.3
@export var hover_chase := 2.08
## Наклон корпуса вперёд в погоне, град.
@export var chase_lean := 21.0
@export var light_closed := 0.55
@export var light_open := 3.2

const FEATHER := preload("res://shaders/angel_feather.gdshader")
const DISC := preload("res://shaders/angel_disc.gdshader")
const CORONA := preload("res://shaders/angel_corona.gdshader")
## Слой отрисовки ангела: его собственный свет без теней — только на него (тени от своих перьев не нужны).
const RENDER_LAYER := 12
## Сетка упрощения модели для тени, м.
const SHADOW_GRID := 0.085
static var _shadow_cache: ArrayMesh
static var _shadow_shader_cache: Shader

## Поза с открытым глазом — docs/angel/assembly.json: столбцы Basis и корень (левые; правые — зеркало по X).
const OPEN_BIG := Transform3D(Vector3(0.6082, 0.2736, -0.4419), Vector3(-0.2214, 0.7518, 0.1608),
	Vector3(0.4702, 0.0, 0.6472), Vector3(-0.2, 0.08, -0.12))
const OPEN_UPPER := Transform3D(Vector3(0.7794, -0.45, 0.0), Vector3(-0.45, -0.7794, 0.0),
	Vector3(0.0, 0.0, 0.9), Vector3(-0.16, 0.36, -0.05))
const OPEN_LOWER := Transform3D(Vector3(-0.9633, 0.1736, -0.2048), Vector3(0.1699, 0.9848, 0.0361),
	Vector3(-0.2079, 0.0, 0.9781), Vector3(-0.74, -0.5, 0.36))
## Закрытый глаз: те же корни, крылья накрывают диск (посчитано по вершинам: диск закрыт весь, в чашу не входят).
const CLOSED_UPPER := Basis(Vector3(-0.0051, 0.637, -0.6357), Vector3(-0.8866, -0.1129, -0.106),
	Vector3(0.1548, -0.6257, -0.6282))
const CLOSED_LOWER := Basis(Vector3(-0.6042, -0.7966, 0.0201), Vector3(-0.7715, 0.5785, -0.2648),
	Vector3(-0.1993, 0.1756, 0.964))
## Большие крылья в дрейфе (полураскрыты) и в погоне (сложены вперёд, проходят в 3 м): поворот Y, X, Z, град.
const BIG_DRIFT := Vector3(47.0, 6.0, -4.0)
const BIG_CHASE := Vector3(60.0, -6.0, 8.0)
const BIG_REAR := Vector3(18.0, -10.0, 38.0)
const BIG_SCALE := 0.8

## Середина зала / коридора, где он живёт (коробки в мире): за них не выходит.
var zone: Array[AABB] = []
## Где дрейф, увидев героя, переходит в погоню.
var chase_area: Array[AABB] = []
## Точки, по которым дрейфует, когда не знает, где герой.
var patrol: Array[Vector3] = []
var player: Player

var mode: Mode = Mode.DRIFT
var eye: Eye = Eye.CLOSED
## Шкала ослепления 0…1.
var blind := 0.0
## Насколько раскрыты малые крылья 0…1 и насколько белый свет 0…1 (для AngelVeil, звука, тестов).
var openness := 0.0
var white := 0.0
## Видит ли героя сейчас; где видел или слышал в последний раз.
var sees_player := false
var target := Vector3.INF

var _home := Transform3D()
var _eye_t := 0.0
var _rear := 0.0
var _search := 0.0
var _patrol_i := 0
var _yaw := 0.0
var _roll := 0.0
var _stuck := 0.0
var _stuck_from := Vector3.ZERO
var _detour := Vector3.INF

var _rig: Node3D
var _eye_node: Node3D
var _mats: Array[ShaderMaterial] = []
var _body_mat: ShaderMaterial
var _big: Array[Node3D] = []
var _big_mat: Array[ShaderMaterial] = []
var _shadow_mat: Array[ShaderMaterial] = []
var _upper: Array[Node3D] = []
var _lower: Array[Node3D] = []
var _small_mat: Array[ShaderMaterial] = []
var _disc_mat: ShaderMaterial
var _corona_mat: ShaderMaterial
var _halo_mat: ShaderMaterial
var _light: OmniLight3D
var _self_light: OmniLight3D
var _time := 0.0
var _flap := [0.0, 1.9]
var _alive := 1.0
var _w_chase := 0.0
var _w_open := 0.0
var _w_rear := 0.0
var _look := Vector2.ZERO
var _look_jump := Vector2.ZERO
var _look_t := 0.0
var _tail_mid := Vector3.INF
var _tail_tip := Vector3.INF
var _clear := [3.0, 3.0]
var _clear_n := [Vector3.RIGHT, Vector3.LEFT]
var _floor := 0.0
var _hover := 2.3
var _twitch := 0.0
var _twitch_t := 3.0

var _wings_snd: SoundEmitter
var _chord: Array[SoundEmitter] = []
var _chord_t := 0.0
var _chord_i := 0
var _rustle_t := 0.0
var _scrape_t := 0.0

@onready var _agent: NavigationAgent3D = $NavigationAgent3D


func _ready() -> void:
	add_to_group("angels")
	_build()
	_home = global_transform
	_yaw = rotation.y
	rotation = Vector3.ZERO
	_floor = global_position.y
	_hover = hover_drift
	_start_eye(Eye.CLOSED)
	NoiseSystem.noise.connect(_on_noise)
	_wings_snd = AudioManager.add_emitter("angel_wings", _eye_node, Vector3.ZERO)
	# Хор: два слоя, каждый — две копии внахлёст (запись 10 с с нарастанием и спадом). Второй слой с близостью уходит
	# вверх по высоте — аккорд начинает фальшивить
	for i in 4:
		var em := AudioManager.add_emitter("angel_chord", _eye_node, Vector3.ZERO, {"active": false})
		_chord.append(em)
	_animate(0.0)


# ─── Сборка ──────────────────────────────────────────────────────────────────

func _build() -> void:
	_rig = Node3D.new()
	_rig.name = "Rig"
	add_child(_rig)
	_body_mat = _feather("angel_body")
	_body_mat.set_shader_parameter("is_tail", true)
	_body_mat.set_shader_parameter("sway", 1.0)
	_body_mat.set_shader_parameter("gain", 1.9)
	_rig.add_child(_part("angel_body", _body_mat))
	for side in 2:
		var mirror := Node3D.new()
		mirror.name = "Left" if side == 0 else "Right"
		if side == 1:
			mirror.scale = Vector3(-1.0, 1.0, 1.0)
		_rig.add_child(mirror)
		var bm := _feather("angel_wing_big")
		_big_mat.append(bm)
		var big := _part("angel_wing_big", bm)
		# Тень больших крыльев на стенах — от огрублённой копии модели: шесть граней кубической тени × 20 000 — дорого
		var dark := ShaderMaterial.new()
		dark.shader = _shadow_shader()
		_shadow_mat.append(dark)
		_mats.append(dark)
		var shadow := _part("angel_wing_big", dark)
		shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		shadow.mesh = _shadow_mesh(shadow.mesh)
		big.add_child(shadow)
		mirror.add_child(big)
		_big.append(big)
		for k in 2:
			var sm := _feather("angel_wing_small")
			sm.set_shader_parameter("arm_len", 0.85)
			sm.set_shader_parameter("hang_from", 0.25)
			sm.set_shader_parameter("hang_len", 0.75)
			sm.set_shader_parameter("gain", 1.7)
			_small_mat.append(sm)
			var w := _part("angel_wing_small", sm)
			mirror.add_child(w)
			(_upper if k == 0 else _lower).append(w)
	_eye_node = Node3D.new()
	_eye_node.name = "Eye"
	_eye_node.position = Vector3(0.0, 0.0, 0.36)
	_rig.add_child(_eye_node)
	_disc_mat = _quad(DISC, 0.27, Vector3.ZERO, 0)
	_corona_mat = _quad(CORONA, 0.95, Vector3(0.0, 0.0, 0.02), 1)
	_corona_mat.set_shader_parameter("inner", 0.28)
	_corona_mat.set_shader_parameter("thickness", 0.03)
	_corona_mat.set_shader_parameter("rays", 0.13)
	_halo_mat = _quad(CORONA, 1.5, Vector3(0.0, 0.0, -0.9), 2)
	_halo_mat.set_shader_parameter("billboard", true)
	_halo_mat.set_shader_parameter("inner", 0.0)
	_halo_mat.set_shader_parameter("thickness", 0.03)
	_halo_mat.set_shader_parameter("rays", 0.42)
	_halo_mat.set_shader_parameter("haze", 0.4)
	_light = OmniLight3D.new()
	_light.light_color = Color(0.9, 0.95, 1.0)
	_light.omni_attenuation = 0.9
	_light.shadow_enabled = true
	_light.omni_shadow_mode = OmniLight3D.SHADOW_CUBE
	_light.shadow_bias = 0.06
	_light.shadow_normal_bias = 1.0
	_light.light_cull_mask = 0xFFFFF & ~(1 << (RENDER_LAYER - 1))
	_light.position = Vector3(0.0, 0.0, 0.35)
	_eye_node.add_child(_light)
	_self_light = OmniLight3D.new()
	_self_light.light_color = _light.light_color
	_self_light.omni_range = 3.4
	_self_light.light_cull_mask = 1 << (RENDER_LAYER - 1)
	_self_light.position = Vector3(0.0, 0.15, 0.75)
	_eye_node.add_child(_self_light)


func _feather(model: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = FEATHER
	m.set_shader_parameter("albedo_texture", load("res://models/%s_Image_0.jpg" % model))
	_mats.append(m)
	return m


func _part(model: String, mat: Material) -> MeshInstance3D:
	var scene: Node = (load("res://models/%s.glb" % model) as PackedScene).instantiate()
	var src := scene.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var mi := MeshInstance3D.new()
	mi.name = model
	mi.mesh = src.mesh
	mi.material_override = mat
	mi.layers = 1 << (RENDER_LAYER - 1)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Без LOD: при 320×240 движок сам упростил бы перья до треугольников
	mi.lod_bias = 128.0
	mi.custom_aabb = mi.mesh.get_aabb().grow(1.6)
	scene.free()
	return mi


## Тот же шейдер перьев, но двусторонний: в огрублённой копии часть граней смотрит не туда.
static func _shadow_shader() -> Shader:
	if _shadow_shader_cache == null:
		_shadow_shader_cache = Shader.new()
		_shadow_shader_cache.code = FEATHER.code.replace("render_mode ", "render_mode cull_disabled, ")
	return _shadow_shader_cache


## Для тени: вершины сведены к сетке SHADOW_GRID, схлопнувшиеся и повторные треугольники выброшены. Силуэт тот же.
static func _shadow_mesh(src: Mesh) -> Mesh:
	if _shadow_cache:
		return _shadow_cache
	var arrays := src.surface_get_arrays(0)
	var from: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var cells := {}
	var points := PackedVector3Array()
	var remap := PackedInt32Array()
	remap.resize(from.size())
	for i in from.size():
		var cell := Vector3i((from[i] / SHADOW_GRID).round())
		if not cells.has(cell):
			cells[cell] = points.size()
			points.append(from[i])
		remap[i] = cells[cell]
	var seen := {}
	var out := PackedInt32Array()
	for t in range(0, index.size(), 3):
		var a := remap[index[t]]
		var b := remap[index[t + 1]]
		var c := remap[index[t + 2]]
		if a == b or b == c or a == c:
			continue
		var lo := mini(a, mini(b, c))
		var hi := maxi(a, maxi(b, c))
		var key := Vector3i(lo, a + b + c - lo - hi, hi)
		if seen.has(key):
			continue
		seen[key] = true
		out.append_array([a, b, c])
	var normals := PackedVector3Array()
	normals.resize(points.size())
	normals.fill(Vector3.UP)
	var mesh: Array = []
	mesh.resize(Mesh.ARRAY_MAX)
	mesh[Mesh.ARRAY_VERTEX] = points
	mesh[Mesh.ARRAY_NORMAL] = normals
	mesh[Mesh.ARRAY_INDEX] = out
	_shadow_cache = ArrayMesh.new()
	_shadow_cache.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, mesh)
	return _shadow_cache


func _quad(shader: Shader, half: float, at: Vector3, order: int) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader
	m.render_priority = order
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2.ONE * half * 2.0
	mi.mesh = q
	mi.material_override = m
	mi.position = at
	mi.layers = 1 << (RENDER_LAYER - 1)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_eye_node.add_child(mi)
	return m


# ─── Снаружи ─────────────────────────────────────────────────────────────────

## Центр глаза в мире.
func eye_point() -> Vector3:
	return _eye_node.global_position


func start_chase() -> void:
	if mode == Mode.CHASE or mode == Mode.TAKEN:
		return
	_set_mode(Mode.CHASE)
	_rear = rear_time
	_search = 0.0
	if player:
		target = player.global_position
	AudioManager.play_3d("angel_strike", eye_point(), {"db": -4.0, "pitch": 1.5})


## Ждать: не двигается, глаз закрыт, никого не трогает (герой «без сознания»).
func hold(on: bool) -> void:
	_set_mode(Mode.HOLD if on else Mode.DRIFT)
	_start_eye(Eye.CLOSED)


## На место, как в начале (герой очнулся).
func reset() -> void:
	global_position = _home.origin
	_yaw = _home.basis.get_euler().y
	velocity = Vector3.ZERO
	blind = 0.0
	target = Vector3.INF
	_detour = Vector3.INF
	_tail_mid = Vector3.INF
	_rear = 0.0
	_set_mode(Mode.DRIFT)
	_start_eye(Eye.CLOSED)
	openness = 0.0
	white = 0.0


func set_eye(e: Eye) -> void:
	_start_eye(e)


func _set_mode(m: Mode) -> void:
	if m == mode:
		return
	mode = m
	mode_changed.emit(m)


# ─── Глаз ────────────────────────────────────────────────────────────────────

func _start_eye(e: Eye) -> void:
	eye = e
	match e:
		Eye.CLOSED:
			_eye_t = randf_range(closed_min, maxf(closed_min, closed_max))
		Eye.WARNING:
			_eye_t = warning_time
			AudioManager.play_3d("angel_fear_not", eye_point(), {"db": 5.0})
		Eye.OPEN:
			_eye_t = open_time
			AudioManager.play_3d("angel_strike", eye_point(), {"db": -2.0})
	eye_changed.emit(e)


func _update_eye(delta: float) -> void:
	if mode == Mode.TAKEN:
		return
	if mode != Mode.HOLD:
		_eye_t -= delta
		if _eye_t <= 0.0:
			_start_eye(((eye + 1) % 3) as Eye)
	match eye:
		Eye.CLOSED:
			openness = move_toward(openness, 0.0, delta / 0.45)
			white = move_toward(white, 0.0, delta / 0.7)
		Eye.WARNING:
			var k := 1.0 - clampf(_eye_t / maxf(warning_time, 0.01), 0.0, 1.0)
			openness = maxf(openness, 0.5 * smoothstep(0.1, 1.0, k))
			white = maxf(white, 0.6 * k * k)
		Eye.OPEN:
			openness = move_toward(openness, 1.0, delta / 0.16)
			white = move_toward(white, 1.0, delta / 0.12)


## Открытый глаз в поле зрения героя: без стен, глаза героя открыты.
func eye_in_view() -> bool:
	if player == null or eye != Eye.OPEN or player.eyes_shut():
		return false
	var cam := player.eye_camera()
	var to := eye_point() - cam.global_position
	if to.length() > kill_range or (-cam.global_basis.z).angle_to(to) > deg_to_rad(kill_angle):
		return false
	return _clear_line(cam.global_position, eye_point())


func _update_blind(delta: float) -> void:
	if mode == Mode.TAKEN or mode == Mode.HOLD or Awaken.busy or GameState.god_mode or player == null or player.locked:
		if mode != Mode.TAKEN:
			blind = move_toward(blind, 0.0, delta / maxf(recover_time, 0.05))
		return
	if eye_in_view():
		blind = minf(1.0, blind + delta / maxf(blind_time, 0.05))
		if blind >= 1.0:
			_set_mode(Mode.TAKEN)
			blinded.emit(player)
	else:
		blind = move_toward(blind, 0.0, delta / maxf(recover_time, 0.05))


func _clear_line(a: Vector3, b: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(a, b, NoiseSystem.WALL_MASK, [get_rid(), player.get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


# ─── Поведение ───────────────────────────────────────────────────────────────

func _on_noise(pos: Vector3, radius: float, _source: String, _maker: Object) -> void:
	if mode == Mode.TAKEN or mode == Mode.HOLD or sees_player:
		return
	if NoiseSystem.audible(pos, radius, eye_point(), get_world_3d()):
		target = pos
		_search = 0.0


func _physics_process(delta: float) -> void:
	_update_eye(delta)
	_update_blind(delta)
	sees_player = false
	if player and not GameState.god_mode and not Awaken.busy:
		var chest := player.global_position + Vector3.UP * 1.2
		sees_player = chest.distance_to(eye_point()) < sight_range and _clear_line(eye_point(), chest)
	var goal := Vector3.INF
	match mode:
		Mode.DRIFT:
			goal = _think_drift()
		Mode.CHASE:
			goal = _think_chase(delta)
	_move(goal, delta)
	_measure_walls(delta)
	if (mode == Mode.DRIFT or mode == Mode.CHASE) and player and not player.locked and not Awaken.busy \
			and not GameState.god_mode:
		var to := player.global_position - global_position
		if Vector2(to.x, to.z).length() < touch_radius and absf(to.y) < 2.5 and _in_zone_or_near():
			_set_mode(Mode.TAKEN)
			velocity = Vector3.ZERO
			touched.emit(player)


## За закрытой дверью и за краем зоны не достаёт: между ним и героем не должно быть стены.
func _in_zone_or_near() -> bool:
	return _clear_line(global_position + Vector3.UP * 1.2, player.global_position + Vector3.UP * 1.2)


func _think_drift() -> Vector3:
	if sees_player:
		target = player.global_position
		if _inside(chase_area, player.global_position):
			start_chase()
			return target
	if target != Vector3.INF:
		if not sees_player and _flat(target - global_position) < 0.9:
			target = Vector3.INF
		else:
			return target
	if patrol.is_empty():
		return Vector3.INF
	if _flat(patrol[_patrol_i] - global_position) < 1.0:
		_patrol_i = (_patrol_i + 1) % patrol.size()
	return patrol[_patrol_i]


func _think_chase(delta: float) -> Vector3:
	if sees_player:
		target = player.global_position
		_search = 0.0
		return target
	if target == Vector3.INF or _flat(target - global_position) < 0.9 or _blocked_at_edge():
		_search += delta
		if _search >= search_time:
			target = Vector3.INF
			_patrol_i = _nearest_patrol()
			_set_mode(Mode.DRIFT)
		return Vector3.INF
	return target


## Дальше к цели пути нет (она за краем навмеша: дверь закрыта, герой в укрытии).
func _blocked_at_edge() -> bool:
	return _nav_ready() and _agent.is_navigation_finished() and _agent.target_position.distance_to(target) < 0.4


func _nearest_patrol() -> int:
	var best := 0
	for i in patrol.size():
		if _flat(patrol[i] - global_position) < _flat(patrol[best] - global_position):
			best = i
	return best


func _flat(v: Vector3) -> float:
	return Vector2(v.x, v.z).length()


func _inside(boxes: Array[AABB], p: Vector3) -> bool:
	for b in boxes:
		if b.has_point(p + Vector3.UP * 0.5):
			return true
	return false


func _nav_ready() -> bool:
	return NavigationServer3D.map_get_iteration_id(_agent.get_navigation_map()) > 0


func _move(goal: Vector3, delta: float) -> void:
	var chasing := mode == Mode.CHASE
	var speed := chase_speed if chasing else drift_speed
	if _rear > 0.0:
		_rear -= delta
		speed = 0.0
	var dir := Vector3.ZERO
	if goal != Vector3.INF and speed > 0.0:
		if _detour != Vector3.INF:
			goal = _detour
			if _flat(goal - global_position) < 0.5:
				_detour = Vector3.INF
		if _nav_ready():
			if _agent.target_position.distance_to(goal) > 0.25:
				_agent.target_position = goal
			if not _agent.is_navigation_finished():
				dir = _agent.get_next_path_position() - global_position
			# Вплотную к герою навмеш уже «дошёл» — дальше напрямик
			elif sees_player and _flat(goal - global_position) < 2.5:
				dir = goal - global_position
		else:
			dir = goal - global_position
	dir.y = 0.0
	dir = dir.normalized() if dir.length() > 0.05 else Vector3.ZERO
	var accel := chase_accel if chasing else drift_accel
	var v := Vector3(velocity.x, 0.0, velocity.z).move_toward(dir * speed, accel * delta)
	# Занос: на повороте скорость не падает, меняется только направление (не быстрее, чем позволяет разгон)
	if chasing and dir != Vector3.ZERO and v.length() > 0.1:
		v = v.normalized() * minf(speed, v.length() + accel * 0.5 * delta)
	velocity = v
	var before := global_position
	move_and_slide()
	global_position.y = _floor
	if not zone.is_empty() and not _inside(zone, global_position):
		global_position = before
		velocity = Vector3.ZERO
	_watch_stuck(speed if dir != Vector3.ZERO else 0.0, delta)
	# Куда смотрит: на героя, если знает, где он; иначе — куда летит
	var face := velocity
	if player and (sees_player or mode == Mode.TAKEN):
		face = player.global_position - global_position
	if _flat(face) > 0.2:
		var want := atan2(face.x, face.z)
		var rate := turn_rate_chase if mode != Mode.DRIFT else turn_rate_drift
		var diff := wrapf(want - _yaw, -PI, PI)
		var step := clampf(diff * 3.0, -rate, rate) * delta
		_yaw = wrapf(_yaw + step, -PI, PI)
		_roll = lerpf(_roll, clampf(-step / maxf(delta, 1e-4) * (0.10 if chasing else 0.05), -0.32, 0.32), 1.0 - exp(-4.0 * delta))
	else:
		_roll = lerpf(_roll, 0.0, 1.0 - exp(-4.0 * delta))


## Не продвинулся за секунду — обходит через ближайшую точку навмеша сбоку.
func _watch_stuck(speed: float, delta: float) -> void:
	if speed <= 0.0:
		_stuck = 0.0
		_stuck_from = global_position
		return
	_stuck += delta
	if _stuck < 1.0:
		return
	if _flat(global_position - _stuck_from) < speed * 0.2 and _nav_ready():
		var side := Vector3(randf_range(-1.0, 1.0), 0.0, randf_range(-1.0, 1.0)).normalized() * 1.4
		_detour = NavigationServer3D.map_get_closest_point(_agent.get_navigation_map(), global_position + side)
	else:
		_detour = Vector3.INF
	_stuck = 0.0
	_stuck_from = global_position


## Стены слева и справа: перья упираются в них и гнутся вдоль.
func _measure_walls(delta: float) -> void:
	var space := get_world_3d().direct_space_state
	var from := global_position + Vector3.UP * (_hover - 0.3) + Basis(Vector3.UP, _yaw) * Vector3(0.0, 0.0, 0.5)
	for i in 2:
		var d := Basis(Vector3.UP, _yaw) * (Vector3.LEFT if i == 0 else Vector3.RIGHT)
		var q := PhysicsRayQueryParameters3D.create(from, from + d * 2.6, NoiseSystem.WALL_MASK, [get_rid()])
		var hit := space.intersect_ray(q)
		var want := 3.2
		if not hit.is_empty():
			var n: Vector3 = hit.normal
			n.y = 0.0
			if n.length() > 0.5:
				_clear_n[i] = n.normalized()
				want = absf((hit.position as Vector3 - global_position).dot(_clear_n[i]))
		_clear[i] = minf(want, _clear[i] + 3.0 * delta) if want > _clear[i] else lerpf(_clear[i], want, 1.0 - exp(-14.0 * delta))


# ─── Живость ─────────────────────────────────────────────────────────────────

func _process(delta: float) -> void:
	_animate(delta)
	_sound(delta)
	if player and mode != Mode.HOLD:
		ThreatDirector.report_threat(global_position + Vector3.UP * 1.6, 1.0 if mode != Mode.DRIFT else 0.85,
			34.0 if mode == Mode.CHASE else 20.0, self)


static func _quat(b: Basis, s: float, mirrored: bool) -> Quaternion:
	if mirrored:
		b = b * Basis.from_scale(Vector3(-1.0, 1.0, 1.0))
	return Basis(b.x / s, b.y / s, b.z / s).orthonormalized().get_rotation_quaternion()


static func _wing(from: Quaternion, to: Basis, k: float, s: float, mirrored: bool) -> Basis:
	if k >= 0.999:
		return to
	var q := from.slerp(_quat(to, s, mirrored), k)
	var b := Basis(q)
	if mirrored:
		b = b * Basis.from_scale(Vector3(-1.0, 1.0, 1.0))
	return b * Basis.from_scale(Vector3.ONE * s)


static func _euler_q(deg: Vector3) -> Quaternion:
	return Basis.from_euler(Vector3(deg_to_rad(deg.y), deg_to_rad(deg.x), deg_to_rad(deg.z)), EULER_ORDER_YXZ) \
		.get_rotation_quaternion()


func _animate(delta: float) -> void:
	_time += delta
	var chasing := mode == Mode.CHASE
	var smooth := func(rate: float) -> float: return 1.0 - exp(-rate * delta)
	_w_chase = lerpf(_w_chase, 1.0 if chasing and _rear <= 0.0 else 0.0, smooth.call(5.0))
	_w_rear = lerpf(_w_rear, 1.0 if _rear > 0.0 or mode == Mode.TAKEN else 0.0, smooth.call(9.0))
	# Предупреждение: взмахи замирают; открытый глаз — ровно поза сборки
	_alive = lerpf(_alive, 1.0 if eye == Eye.CLOSED and mode != Mode.TAKEN else 0.0, smooth.call(4.0))
	_w_open = lerpf(_w_open, clampf(openness, 0.0, 1.0), smooth.call(8.0))
	if eye == Eye.OPEN and _w_open > 0.97:
		_w_open = 1.0

	# Корпус
	_hover = lerpf(_hover, hover_chase if chasing else hover_drift, smooth.call(3.0))
	_twitch_t -= delta
	if _twitch_t <= 0.0:
		_twitch_t = randf_range(2.5, 6.0) if not chasing else randf_range(0.7, 1.6)
		_twitch = randf_range(-1.0, 1.0)
	_twitch = lerpf(_twitch, 0.0, smooth.call(7.0))
	var bob := sin(_time * 0.9) * 0.05 * _alive + sin(_time * 5.2) * 0.035 * _w_chase * _alive
	var lean := deg_to_rad(chase_lean) * _w_chase - 0.16 * _w_rear + 0.03 * sin(_time * 0.7) * _alive
	_rig.position = Vector3(0.0, _hover + bob + 0.12 * _w_rear, 0.0)
	_rig.basis = Basis(Vector3.UP, _yaw + _twitch * 0.10 * _alive) * Basis(Vector3.RIGHT, lean) \
		* Basis(Vector3.BACK, _roll + _twitch * 0.14 * _alive)

	# Большие крылья
	var q_move := _euler_q(BIG_DRIFT).slerp(_euler_q(BIG_CHASE), _w_chase).slerp(_euler_q(BIG_REAR), _w_rear * 0.85)
	# В погоне глаз открывается, а крылья остаются сложенными: иначе в 3 м не пройти
	var open_big := _w_open * lerpf(1.0, 0.3, _w_chase)
	var rate := lerpf(0.36, 1.15, _w_chase) * TAU
	var amp := lerpf(0.15, 0.13, _w_chase) * _alive
	var keep := 1.0 - open_big
	for i in 2:
		_flap[i] += delta * rate * (1.0 if i == 0 else 0.91) * _alive
		var ph: float = _flap[i]
		var beat := sin(ph) + 0.3 * sin(ph * 2.0 + 0.6)
		var late := sin(ph - 0.95) + 0.3 * sin((ph - 0.95) * 2.0 + 0.6)
		var b := _wing(q_move, OPEN_BIG.basis, open_big, BIG_SCALE, false)
		# Взмах корня: вверх-вниз и чуть вперёд
		b = Basis(Vector3.UP, beat * amp * 0.35) * Basis(Vector3.BACK, -beat * amp * 0.6) * b
		_big[i].transform = Transform3D(b, OPEN_BIG.origin)
		var grasp := 0.5 + 0.5 * sin(_time * 3.1 + i * 2.2)
		var n: Vector3 = _clear_n[i]
		var at: float = _clear[i]
		var wall := Vector4(0.0, 1.0, 0.0, -1000.0)
		if at < 3.0:
			wall = Vector4(n.x, n.y, n.z, n.dot(global_position) - at)
		for m: ShaderMaterial in [_big_mat[i], _shadow_mat[i]]:
			m.set_shader_parameter("flap", beat * amp * 0.5)
			m.set_shader_parameter("flap_lag", (late - beat) * amp * 0.9)
			m.set_shader_parameter("swing", (lerpf(-0.12, 0.10 + 0.14 * grasp, _w_chase) + 0.3 * _w_rear) * keep)
			m.set_shader_parameter("curl", (lerpf(0.0, -0.95 + 0.40 * grasp, _w_chase) - 0.25 * _w_rear) * keep)
			m.set_shader_parameter("sway", keep)
			m.set_shader_parameter("wall_plane", wall)

	# Малые: ладони на глазу
	var tremble := sin(_time * 31.0) * 0.012 * (openness if eye == Eye.WARNING else 0.0)
	var ku := smoothstep(0.0, 1.0, openness)
	for i in 2:
		var breath := sin(_time * 1.1 + i * 0.7) * 0.025 * _alive
		var turn := Basis(Vector3.BACK, breath + tremble)
		_upper[i].transform = Transform3D(turn * _wing(_quat(CLOSED_UPPER, 0.9, true), OPEN_UPPER.basis, ku, 0.9, true),
			OPEN_UPPER.origin)
		_lower[i].transform = Transform3D(turn * _wing(_quat(CLOSED_LOWER, 1.0, true), OPEN_LOWER.basis, ku, 1.0, true),
			OPEN_LOWER.origin)
	for m in _small_mat:
		m.set_shader_parameter("sway", _alive * 0.5)
	# Под «ладонями» диск утоплен в чашу, раскрылись — выходит вперёд, к краю перьев
	_eye_node.position.z = lerpf(0.23, 0.36, smoothstep(0.1, 0.6, openness))

	_update_tail(delta)
	_update_light(delta)


## Хвост: середина и конец идут за телом с опозданием, на повороте остаются снаружи.
func _update_tail(delta: float) -> void:
	var rest_mid := _rig.global_transform * Vector3(0.0, -1.35, -0.2)
	var rest_tip := _rig.global_transform * Vector3(0.0, -2.35, -0.3)
	if _tail_mid == Vector3.INF:
		_tail_mid = rest_mid
		_tail_tip = rest_tip
	_tail_mid = _tail_mid.lerp(rest_mid, 1.0 - exp(-6.5 * delta))
	_tail_tip = _tail_tip.lerp(rest_tip, 1.0 - exp(-2.6 * delta))
	var om := (_tail_mid - rest_mid).limit_length(0.7)
	var ot := (_tail_tip - rest_tip).limit_length(1.35)
	_tail_mid = rest_mid + om
	_tail_tip = rest_tip + ot
	# Отстал — значит вытянулся назад: концы приподнимаются к полу, а не растягиваются
	ot.y += ot.length() * 0.22
	var inv := _rig.global_basis.inverse()
	_body_mat.set_shader_parameter("tail_mid", inv * om)
	_body_mat.set_shader_parameter("tail_tip", inv * ot)


func _update_light(delta: float) -> void:
	var flick := 1.0 + 0.05 * sin(_time * 17.0) + 0.04 * sin(_time * 41.0)
	_light.light_energy = lerpf(light_closed, light_open, white) * flick
	_light.omni_range = lerpf(6.0, 17.0, white)
	_self_light.light_energy = lerpf(0.4, 1.25, white) * flick
	for m in _mats:
		m.set_shader_parameter("eye_world", eye_point())
		m.set_shader_parameter("floor_y", _floor)
		m.set_shader_parameter("leak_radius", lerpf(0.36, 0.5, white))
		m.set_shader_parameter("leak", lerpf(0.9, 3.0, white) * flick)
	_corona_mat.set_shader_parameter("power", lerpf(0.8, 1.9, white) * flick)
	_halo_mat.set_shader_parameter("power", lerpf(0.10, 0.75, white) * flick)
	_disc_mat.set_shader_parameter("ring_glow", lerpf(0.35, 1.0, white))
	_disc_mat.set_shader_parameter("lid", smoothstep(0.55, 1.0, openness))
	# Зрачок следит за героем, иногда срывается
	_look_t -= delta
	if _look_t <= 0.0:
		_look_t = randf_range(0.25, 1.1)
		_look_jump = Vector2(randf_range(-0.12, 0.12), randf_range(-0.08, 0.08))
	var want := Vector2.ZERO
	var cam := get_viewport().get_camera_3d()
	if cam:
		var l := (_eye_node.global_transform.affine_inverse() * cam.global_position).normalized()
		want = Vector2(l.x, l.y) * 1.3
	_look = _look.lerp((want + _look_jump).limit_length(1.0), 1.0 - exp(-14.0 * delta))
	_disc_mat.set_shader_parameter("look", _look)


# ─── Звук ────────────────────────────────────────────────────────────────────

func _sound(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or _wings_snd == null:
		return
	var dist := cam.global_position.distance_to(eye_point())
	var close := clampf(1.0 - (dist - 2.0) / 16.0, 0.0, 1.0)
	# Крылья: в дрейфе почти беззвучны, в погоне громче и чаще; на предупреждении замирают
	_set_em(_wings_snd, lerpf(-9.0, 4.0, _w_chase) - 8.0 * (1.0 - _alive), lerpf(0.72, 1.3, _w_chase))
	# Хор
	_chord_t -= delta
	if _chord_t <= 0.0 and AudioManager.unlocked and _chord.size() == 4:
		_chord_t = 7.6
		_chord_i = 1 - _chord_i
		for k in 2:
			var em := _chord[_chord_i + k * 2]
			for p: AudioStreamPlayer3D in [em.main, em.twin]:
				if p:
					p.play(0.0)
	for i in _chord.size():
		var second := i >= 2
		var swell := 7.0 * white
		var db := lerpf(-22.0, -2.0, close) + swell - (lerpf(14.0, 1.0, close * close) if second else 0.0)
		_set_em(_chord[i], db, 1.0 + (0.075 * close * close + 0.02 * white if second else 0.0))
	# Шорох перьев
	_rustle_t -= delta
	if _rustle_t <= 0.0 and mode != Mode.HOLD:
		_rustle_t = randf_range(0.18, 0.38) if _w_chase > 0.5 else randf_range(1.6, 3.2)
		if _alive > 0.4:
			AudioManager.play_3d("cloth_rustle", eye_point() + Vector3.DOWN * 0.8,
				{"db": lerpf(-2.0, 9.0, _w_chase), "pitch": randf_range(0.55, 0.75)})
	# Перья скребут по стене
	_scrape_t -= delta
	var near_wall := minf(_clear[0], _clear[1])
	if _scrape_t <= 0.0 and mode == Mode.CHASE and near_wall < 1.2 and _flat(velocity) > 1.5:
		_scrape_t = randf_range(0.16, 0.3)
		var side := 0 if _clear[0] < _clear[1] else 1
		AudioManager.play_3d("angel_scrape", global_position + Vector3.UP * 1.5 - (_clear_n[side] as Vector3) * near_wall)


func _set_em(em: SoundEmitter, db: float, pitch: float) -> void:
	if em == null:
		return
	em.volume_db = db
	em.apply()
	for p: AudioStreamPlayer3D in [em.main, em.twin]:
		if p:
			p.pitch_scale = pitch
