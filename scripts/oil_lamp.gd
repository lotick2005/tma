class_name OilLamp
extends Node3D
## «Иродианский» глиняный масляный светильник Иудеи I века: круглое тело размером с ладонь,
## отверстие для масла сверху, широкий плоский носик, срезанный ножом, без ручки.
## Модель — models/oil_lamp.glb (Meshy, см. models/CREDITS.md): в файле носик смотрит на −X, огонь на кончике
## носика ≈ (−0,048; 0,033; 0). Здесь она повёрнута носиком в −Z, и середина дна тела — в начале узла
## (на ней лежит ладонь, hero_arms.gd). Огонёк на кончике носика мерцает вместе со светом.

const MODEL := "res://models/oil_lamp.glb"
## Середина круглого тела в файле модели (по X; носик дальше −0,025) — встаёт в начало узла.
const BODY_CENTER_X := 0.012
## Кончик носика, где горит фитиль (в осях файла модели).
const TIP_IN_FILE := Vector3(-0.048, 0.033, 0.0)
## Модель в узле: носик −X → −Z, тело — в начале узла.
const MODEL_XF := Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(0.0, 0.0, -BODY_CENTER_X))
## Кончик носика в осях узла.
var nozzle_tip: Vector3 = MODEL_XF * TIP_IN_FILE

@export var light_color := Color(1.0, 0.58, 0.265)
@export var light_energy := 0.94
## Радиус света, м: маленькое тёплое пятно. Мягкость затухания — omni_attenuation у узла Light.
@export var light_range := 4.25
## Тени от подвижного пламени можно отключить в панели 0.
@export var shadows := true
## Сила мерцания: доля яркости, на которую пламя «проседает».
@export_range(0.0, 1.0) var flicker_amount := 0.19
## Скорость мерцания.
@export var flicker_speed := 6.8
## Насколько свет дрожит в пространстве, м.
@export var flicker_wobble := 0.017
## Насколько огонь подсвечивает сам светильник и руки (0..1): свой свет их не освещает.
@export_range(0.0, 1.0) var glow_strength := 0.7
## Подсветка глины своим огнём: во сколько раз ярче glow (глина тёмная) и насколько темнее снизу (0 — ровно).
@export var clay_glow := 1.7
@export_range(0.0, 1.0) var clay_shade := 0.5

## Яркость света 0..1. Её меняет рука, когда достаёт или убирает светильник (scripts/hero_arms.gd).
var intensity := 1.0
## Свет ангела забивает огонёк: 1 — как обычно, 0 — не видно (scripts/angel_veil.gd).
var outshone := 1.0
## Встречный ветер — скорость светильника в мире, м/с (ставит hero_arms.gd): огонёк клонится против движения.
var wind := Vector3.ZERO
## Наклон огонька на 1 м/с и не больше, рад.
@export var flame_lean := 0.11
@export var flame_lean_max := 0.55
var _bent := Vector3.ZERO
## Текущая подсветка от огня 0..1 (мерцание × intensity × glow_strength) — для рук в кадре.
var glow := 0.0

var _noise := FastNoiseLite.new()
var _time := 0.0
var _flame: MeshInstance3D
var _clay: ShaderMaterial

@onready var _light: OmniLight3D = $Light
## Свет — чуть над огоньком.
@onready var _light_origin: Vector3 = nozzle_tip + Vector3(0.0, 0.015, 0.0)


func _ready() -> void:
	_build_model()
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.frequency = 1.0
	_noise.seed = randi()
	_light.light_color = light_color
	_light.omni_range = light_range
	set_shadows(shadows)
	# Тело и руки героя не загораживают собственный светильник, а руки и он сам им не освещаются
	var view_bit := 1 << (Player.VIEW_LAYER - 1)
	_light.shadow_caster_mask = 0xFFFFFFFF & ~(1 << (Player.BODY_LAYER - 1)) & ~(1 << (Player.HEAD_LAYER - 1)) & ~view_bit
	_light.light_cull_mask = 0xFFFFFFFF & ~view_bit


## Тень от светильника: кубическая (CubeMap — dual paraboloid в Compatibility не работает), радиус — как у света.
## Тело, голова и руки героя в неё не попадают (shadow_caster_mask ниже), иначе рука закрывает свет.
## Полировка демо 6: тени были почти не видны — смещения тени (bias 0,08, normal bias 1,5) съедали тени мелких
## предметов и ног, а святые теней не отбрасывали вовсе. Теперь смещения меньше, а святые и мелкие предметы (MultiMesh)
## отбрасывают тень, пока переключатель включён (группа lamp_shadow_casters, set_cast_shadows).
func set_shadows(on: bool) -> void:
	shadows = on
	shadows_on = on
	_light.shadow_enabled = on
	_light.omni_shadow_mode = OmniLight3D.SHADOW_CUBE
	_light.shadow_bias = 0.09
	_light.shadow_normal_bias = 1.15
	_light.shadow_opacity = 0.5
	if is_inside_tree():
		get_tree().call_group("lamp_shadow_casters", "set_cast_shadows", on)


## Включены ли тени светильника (новые святые берут отсюда).
static var shadows_on := false


func _process(delta: float) -> void:
	_time += delta * flicker_speed
	var n := _noise.get_noise_1d(_time) * 0.5 + 0.5  # 0..1
	var k := 1.0 - flicker_amount * n
	_light.visible = intensity > 0.01
	_light.light_energy = light_energy * k * intensity * outshone
	_light.omni_range = light_range
	glow = glow_strength * k * intensity * outshone
	_clay.set_shader_parameter("self_illum", glow * clay_glow)
	_light.position = _light_origin + Vector3(
		_noise.get_noise_2d(_time, 17.0), _noise.get_noise_2d(_time, 43.0), _noise.get_noise_2d(_time, 71.0)
	) * flicker_wobble
	# Пламя повёрнуто к камере само (не billboard): стоит вертикально и клонится от ветра
	_bent = _bent.lerp((-wind * flame_lean).limit_length(flame_lean_max), 1.0 - exp(-delta * 9.0))
	var up := (Vector3.UP + Vector3(_bent.x, 0.0, _bent.z)).normalized()
	var cam := get_viewport().get_camera_3d()
	if cam:
		var x := up.cross(cam.global_position - _flame.global_position)
		if x.length() > 1e-3:
			x = x.normalized()
			_flame.global_basis = Basis(x * (0.8 + 0.3 * k), up * (0.6 + 0.6 * k), x.cross(up))


func _build_model() -> void:
	_clay = CharacterModel.material("oil_lamp").duplicate()
	_clay.set_shader_parameter("self_illum_color", light_color)
	_clay.set_shader_parameter("self_illum_shade", clay_shade)
	var inst: Node3D = (load(MODEL) as PackedScene).instantiate()
	inst.transform = MODEL_XF
	add_child(inst)
	for m: MeshInstance3D in inst.find_children("*", "MeshInstance3D", true, false):
		m.material_override = _clay
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.layers = 1 << (Player.VIEW_LAYER - 1)

	var flame_mat := StandardMaterial3D.new()
	flame_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flame_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	flame_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	flame_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	flame_mat.albedo_texture = ProcTextures.flame(8, 16)
	var quad := QuadMesh.new()
	quad.size = Vector2(0.013, 0.026)
	quad.center_offset = Vector3(0.0, 0.013, 0.0)
	_flame = MeshInstance3D.new()
	_flame.mesh = quad
	_flame.material_override = flame_mat
	_flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flame.layers = 1 << (Player.VIEW_LAYER - 1)
	_flame.position = nozzle_tip
	add_child(_flame)
