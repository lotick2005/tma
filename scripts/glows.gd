class_name Glows
extends RefCounted
## Огоньки уровня (shaders/glow.gdshader): пламя в нишах, жаровни, маяк. Тёплые точки видны сквозь
## туман и ведут игрока. Все огоньки одного вида — один меш, то есть один вызов отрисовки.
## Виды: NEAR — ближние (ниши, светильники: гаснут к ~45 м), FAR — дальние (жаровни, маяк: видны через весь уровень),
## Дым (печь гончара) — с полировки демо 11 частицами: add_smoke → CPUParticles3D (shaders/smoke_particles.gdshader),
## медленный столб мягких тёмно-серых клубов, поднимается на 2–3 м, расширяется и тает; один вызов отрисовки на столб.
## Настоящий свет (OmniLight3D) огоньки не дают — только картинку; где нужен свет, его ставит уровень.

enum Kind { NEAR, FAR, SMOKE }

## Тёплый цвет огня.
const FIRE := Color(1.0, 0.58, 0.22)

var _quads := {Kind.NEAR: [], Kind.FAR: [], Kind.SMOKE: []}


## Огонёк: центр в мировых координатах, радиус (м), цвет, яркость. warm = false — не даёт тёплого пятна
## (ореол вокруг огня светильника: пятно уже есть от ядра).
func add(pos: Vector3, radius: float, kind: Kind = Kind.NEAR, color: Color = FIRE, intensity: float = 1.0, warm := true) -> void:
	(_quads[kind] as Array).append([pos, radius, Color(color.r, color.g, color.b, intensity), warm])


## Тёплые пятна для запечённого света (VertexLight): [позиция, радиус, сила] — ниши и светильники (NEAR) —
## на VertexLight.WARM_NEAR м, жаровни и маяк (FAR) — на WARM_FAR м. Сила — по яркости огонька.
func light_spots() -> Array:
	var out := []
	for q: Array in _quads[Kind.NEAR]:
		if q.size() < 4 or q[3]:
			out.append([q[0], VertexLight.WARM_NEAR, clampf((q[2] as Color).a, 0.2, 1.0)])
	for q: Array in _quads[Kind.FAR]:
		if q.size() < 4 or q[3]:
			out.append([q[0], VertexLight.WARM_FAR, clampf((q[2] as Color).a, 0.2, 1.0)])
	return out


## Столб дыма над точкой pos (radius — ширина устья, м): частицы создаются в commit().
func add_smoke(pos: Vector3, radius: float, _clouds: int = 0) -> void:
	_smokes.append([pos, radius])


var _smokes: Array = []

## Дым: частиц на столб, сколько живёт клуб (с), скорость подъёма (м/с) — за жизнь поднимается на ~2,6 м,
## размер клуба в начале и в конце (м).
const SMOKE_AMOUNT := 24
const SMOKE_LIFE := 6.5
const SMOKE_RISE := 0.4
const SMOKE_SIZE := Vector2(0.5, 1.8)


var _puff: ImageTexture

func _smoke_particles(pos: Vector3, radius: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "Smoke"
	p.amount = SMOKE_AMOUNT if radius > 0.3 else 13
	p.visibility_range_end = 32.0
	p.fixed_fps = 20
	p.lifetime = SMOKE_LIFE
	p.preprocess = SMOKE_LIFE
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = radius * 0.35
	p.direction = Vector3.UP
	p.spread = 12.0
	p.gravity = Vector3(0.03, 0.0, 0.0)
	p.initial_velocity_min = SMOKE_RISE * 0.8
	p.initial_velocity_max = SMOKE_RISE * 1.15
	p.damping_min = 0.02
	p.damping_max = 0.05
	p.angle_min = 0.0
	p.angle_max = 360.0
	p.angular_velocity_min = -8.0
	p.angular_velocity_max = 8.0
	p.scale_amount_min = SMOKE_SIZE.x * minf(radius * 2.4, 1.0)
	p.scale_amount_max = p.scale_amount_min * 1.3
	# Предел кривой — до точек (иначе значение 3,6 обрезается до 1 и клуб не растёт)
	var sc := Curve.new()
	sc.max_value = SMOKE_SIZE.y / SMOKE_SIZE.x
	sc.add_point(Vector2(0.0, 1.0))
	sc.add_point(Vector2(1.0, SMOKE_SIZE.y / SMOKE_SIZE.x))
	p.scale_amount_curve = sc
	# Внизу — тёплый отсвет огня, выше — тёмно-серый, появляется и тает плавно
	var g := Gradient.new()
	g.set_color(0, Color(0.36, 0.24, 0.17, 0.0))
	g.set_color(1, Color(0.2, 0.2, 0.21, 0.0))
	g.add_point(0.1, Color(0.36, 0.27, 0.21, 0.62))
	g.add_point(0.5, Color(0.3, 0.3, 0.31, 0.48))
	g.add_point(0.8, Color(0.26, 0.26, 0.27, 0.25))
	p.color_ramp = g
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	p.mesh = quad
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/smoke_particles.gdshader")
	if not _puff:
		_puff = _puff_texture()
	mat.set_shader_parameter("puff_texture", _puff)
	p.material_override = mat
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.position = pos
	p.visibility_aabb = AABB(Vector3(-2.0, -0.5, -2.0), Vector3(4.0, 4.5, 4.0))
	return p


## Мягкий клуб: круг с размытым краем и неровной плотностью, 32×32.
static func _puff_texture() -> ImageTexture:
	var n := 32
	var img := Image.create_empty(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var c := Vector2(x + 0.5, y + 0.5) / n * 2.0 - Vector2.ONE
			var r := c.length()
			var wob := 0.12 * sin(c.x * 7.0 + 1.3) * cos(c.y * 6.0 - 0.7)
			var a := clampf(1.0 - (r + wob), 0.0, 1.0)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a * a))
	return ImageTexture.create_from_image(img)


# Остывшие хлопья в воздухе над углями. У каждой частицы есть толщина.
func _ash(pos: Vector3) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "Ash"
	p.position = pos + Vector3.UP * 1.85
	p.amount = 19
	p.lifetime = 5.0
	p.preprocess = p.lifetime
	p.fixed_fps = 18
	p.visibility_range_end = 12.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(1.35, 0.22, 1.45)
	p.direction = Vector3.DOWN
	p.gravity = Vector3(0.025, -0.07, 0)
	p.spread = 32
	p.initial_velocity_min = 0.13
	p.initial_velocity_max = 0.2
	p.angular_velocity_min = -170
	p.angular_velocity_max = 170
	p.scale_amount_min = 0.45
	p.scale_amount_max = 1.1
	var m := BoxMesh.new()
	m.size = Vector3(0.016, 0.004, 0.011)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.21, 0.17, 0.13)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.material = mat
	p.mesh = m
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


## Создать меши под узлом parent. Вызвать один раз в конце сборки.
func commit(parent: Node3D) -> void:
	var tex := _texture()
	var params := {
		Kind.NEAR: {"fade_start": 30.0, "fade_end": 45.0, "flicker": 0.3, "min_angle": 0.011},
		Kind.FAR: {"fade_start": 400.0, "fade_end": 500.0, "flicker": 0.22, "min_angle": 0.022},
		Kind.SMOKE: {"rise": 9.0, "speed": 0.05},
	}
	for sm: Array in _smokes:
		parent.add_child(_smoke_particles(sm[0], sm[1]))
		if sm[1] < 0.3:
			parent.add_child(_ash(sm[0]))
	for kind in _quads:
		var list: Array = _quads[kind]
		if list.is_empty():
			continue
		var v := PackedVector3Array()
		var uv := PackedVector2Array()
		var uv2 := PackedVector2Array()
		var col := PackedColorArray()
		var corners := [Vector2(-1, 1), Vector2(1, 1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]
		for q: Array in list:
			for c: Vector2 in corners:
				v.append(q[0])
				uv.append(Vector2(c.x * 0.5 + 0.5, 0.5 - c.y * 0.5))
				uv2.append(c * float(q[1]))
				col.append(q[2])
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = v
		arrays[Mesh.ARRAY_TEX_UV] = uv
		arrays[Mesh.ARRAY_TEX_UV2] = uv2
		arrays[Mesh.ARRAY_COLOR] = col
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://shaders/smoke.gdshader") if kind == Kind.SMOKE else preload("res://shaders/glow.gdshader")
		mat.set_shader_parameter("glow_texture", tex)
		for key in params[kind]:
			mat.set_shader_parameter(key, params[kind][key])
		var mi := MeshInstance3D.new()
		mi.name = "Glows" + ["Near", "Far", "Smoke"][kind]
		mi.mesh = mesh
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# Квадраты разворачиваются в шейдере: границы меша — только центры, добавим запас
		mi.extra_cull_margin = 16.0
		parent.add_child(mi)


## Круглое пятно: яркая серединка и мягкий ореол (альфа), 32×32.
static func _texture() -> ImageTexture:
	var n := 32
	var img := Image.create_empty(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var r := (Vector2(x + 0.5, y + 0.5) / n * 2.0 - Vector2.ONE).length()
			var halo := clampf(1.0 - r, 0.0, 1.0)
			var core := clampf(1.0 - r * 3.2, 0.0, 1.0)
			var a := clampf(halo * halo * 0.55 + core, 0.0, 1.0)
			# Серединка белее: огонь светится жёлто-белым, ореол — цветом огня
			img.set_pixel(x, y, Color(1.0, lerpf(0.75, 1.0, core), lerpf(0.55, 1.0, core), a))
	return ImageTexture.create_from_image(img)
