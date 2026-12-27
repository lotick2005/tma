class_name CampTent
extends Node3D
## Set kind before adding to tree. Entrance faces local -Z.
const PROPS := preload("res://data/props_camp.gd").PROPS
@export_enum("tent", "tent_closed", "tent_fallen", "tent_command") var kind := "tent"
var _skin := ShaderMaterial.new()
var _burning := false


func _ready() -> void:
	var model := load("res://models/%s.glb" % PROPS[kind].model) as PackedScene
	var tent := model.instantiate()
	add_child(tent)
	_skin.shader = preload("res://shaders/psx_tent.gdshader")
	for mesh: MeshInstance3D in tent.find_children("*", "MeshInstance3D", true, false):
		var mat := mesh.get_active_material(0) as BaseMaterial3D
		_skin.set_shader_parameter("hide_tex", mat.albedo_texture)
		mesh.material_override = _skin
		mesh.create_trimesh_collision()
		for shape: CollisionShape3D in mesh.find_children("*", "CollisionShape3D", true, false):
			shape.shape.backface_collision = true
	if kind == "tent":
		var body := StaticBody3D.new()
		add_child(body)
		var lintel := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(1.12, 0.38, 0.09)
		lintel.shape = box
		lintel.position = Vector3(0, 1.73, -1.5)
		body.add_child(lintel)


## Внутри горит светильник: стенки просвечивают, на них — тень (шейдер).
func set_lit(on: bool) -> void:
	if on:
		_skin.set_shader_parameter("to_tent", global_transform.affine_inverse())
		_skin.set_shader_parameter("lit", 1.0)
		return
	create_tween().tween_method(func(k: float) -> void: _skin.set_shader_parameter("lit", k), 0.5, 0.0, 0.12)


func ignite() -> void:
	if _burning:
		return
	_burning = true
	var front := -3.0 if kind == "tent_command" else -1.5
	var glows := Glows.new()
	for i in 5:
		var p := Vector3(0.63 + i * 0.12, 0.23 + 0.09 * (i % 3), front - 0.08)
		glows.add(p, 0.29 + i * 0.016)
	glows.add_smoke(Vector3(0.86, 0.44, front - 0.1), 0.31)
	glows.commit(self)
	var fire := OmniLight3D.new()
	fire.position = Vector3(0.86, 0.5, front - 0.39)
	fire.light_color = Glows.FIRE
	fire.omni_range = 3.2
	add_child(fire)
	var top := 2.8 if kind == "tent_command" else (0.7 if kind == "tent_fallen" else 2.0)
	create_tween().tween_method(_char_hide, 0.0, top + 0.45, top * 3.0)


func _char_hide(height: float) -> void:
	_skin.set_shader_parameter("scorch", height)
