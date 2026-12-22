extends Node3D
## Площадка для кадров и проверки движения святых: ровный светлый пол, ступени по 0,2 м с пандусом
## под ними (как в уровне), навмеш из пяти четырёхугольников.
const STEP_FROM := -3.0
const STEP_DEPTH := 0.5
const STEP_RISE := 0.2
const STEP_COUNT := 8

var hero: Node3D


func _ready() -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, 35, 0)
	sun.light_energy = 2.2
	add_child(sun)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.32, 0.35, 0.4)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.7, 0.75, 0.85)
	env.environment.ambient_light_energy = 0.7
	add_child(env)
	PsxMaterial.set_global("psx_fog_start", 200.0)
	PsxMaterial.set_global("psx_fog_end", 300.0)
	# Ровная часть и ступени: видимые коробки, коллизия — плита и наклонный пандус
	_box(Vector3(40, 1, 60), Vector3(-20.0 - 3.0, -0.5, 0), true)
	_box(Vector3(40, 1, 33), Vector3(17, -0.5, 16.5 + STEP_FROM), true)
	var run := STEP_DEPTH * STEP_COUNT
	for i in STEP_COUNT:
		var top := STEP_RISE * (i + 1)
		_box(Vector3(3, top, STEP_DEPTH), Vector3(0, top * 0.5, STEP_FROM - STEP_DEPTH * (i + 0.5)), false)
	_box(Vector3(3, 1, 12), Vector3(0, STEP_RISE * STEP_COUNT - 0.5, STEP_FROM - run - 6.0), true)
	var a := Vector3(0, 0, STEP_FROM + STEP_DEPTH * 0.5)
	var b := Vector3(0, STEP_RISE * STEP_COUNT, STEP_FROM - run + STEP_DEPTH * 0.5)
	var ramp := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(3, 0.4, a.distance_to(b))
	ramp.add_child(shape)
	add_child(ramp)
	ramp.look_at_from_position((a + b) * 0.5, b)
	ramp.position -= ramp.basis.y * 0.2
	FootGround.clear()
	FootGround.add(Vector3(0, 0, STEP_FROM), Vector3(0, b.y, STEP_FROM - run), 3.0, STEP_COUNT)
	var nav := NavigationRegion3D.new()
	nav.navigation_mesh = NavigationMesh.new()
	var top_z := b.z - 9.0
	nav.navigation_mesh.vertices = PackedVector3Array([
		Vector3(-20, 0, a.z), Vector3(-1.2, 0, a.z), Vector3(1.2, 0, a.z), Vector3(20, 0, a.z),
		Vector3(-20, 0, 28), Vector3(-1.2, 0, 28), Vector3(1.2, 0, 28), Vector3(20, 0, 28),
		Vector3(-1.2, b.y, b.z), Vector3(1.2, b.y, b.z), Vector3(-1.2, b.y, top_z), Vector3(1.2, b.y, top_z),
		Vector3(-20, 0, -28), Vector3(-4, 0, -28), Vector3(-4, 0, a.z)])
	for q: Array in [[0, 14, 5, 4], [14, 1, 5], [1, 2, 6, 5], [2, 3, 7, 6], [8, 9, 2, 1], [10, 11, 9, 8], [12, 13, 14, 0]]:
		nav.navigation_mesh.add_polygon(PackedInt32Array(q))
	add_child(nav)


func _box(size: Vector3, at: Vector3, solid: bool) -> void:
	var m := MeshInstance3D.new()
	m.mesh = BoxMesh.new()
	m.mesh.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = _checker()
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_scale = Vector3.ONE
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.material_override = mat
	m.position = at
	add_child(m)
	if solid:
		var body := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		shape.shape.size = size
		body.add_child(shape)
		body.position = at
		add_child(body)


static func _checker() -> ImageTexture:
	var img := Image.create(32, 32, false, Image.FORMAT_RGB8)
	for y in 32:
		for x in 32:
			var on := (x / 16 + y / 16) % 2 == 0
			img.set_pixel(x, y, Color(0.36, 0.34, 0.31) if on else Color(0.27, 0.26, 0.25))
	return ImageTexture.create_from_image(img)


## Святой в точке at, смотрит на yaw (рад).
func saint(at: Vector3, yaw := 0.0, model := "saint_a", blood := 0.45) -> Saint:
	var s: Saint = load("res://scenes/actors/saint.tscn").instantiate()
	s.model = model
	s.blood = blood
	s.position = at
	s.twitch_min = 90.0
	s.twitch_max = 91.0
	add_child(s)
	s.setup(at, yaw, [], Saint.State.PRAY)
	return s
