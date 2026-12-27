class_name BreakoutDebris
extends Node3D
## Обломки и пыль прорыва. Всё готово заранее (в вебе новый узел в кадре — рывок): камни лежат под землёй невидимые,
## пыль — запас частиц. Без физики: камень падает по формуле, один раз отскакивает и остаётся лежать.

const G := 13.0
const PUFFS := 9

var _rocks: Array[Dictionary] = []
var _next := 0
var _puffs: Array[CPUParticles3D] = []
var _next_puff := 0
var _rng := RandomNumberGenerator.new()
var _last_sound := -1.0


func setup(mat: Material, count: int, dust_texture: Texture2D) -> void:
	_rng.seed = 91
	var meshes: Array[ArrayMesh] = []
	for i in 6:
		meshes.append(_rock_mesh())
	for i in count:
		var mi := MeshInstance3D.new()
		mi.mesh = meshes[i % meshes.size()]
		mi.material_override = mat
		mi.visible = false
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		_rocks.append({"node": mi, "on": false})
	for i in PUFFS:
		var p := _dust(dust_texture)
		add_child(p)
		_puffs.append(p)


func _rock_mesh() -> ArrayMesh:
	var c := []
	for k in 2:
		for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			c.append(Vector3(q.x * _rng.randf_range(0.28, 0.55), (k - 0.5) * _rng.randf_range(0.6, 0.95),
				q.y * _rng.randf_range(0.28, 0.55)))
	return PsxMesh.hexahedron(c, 1.6)


func _dust(tex: Texture2D) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.one_shot = true
	p.explosiveness = 0.85
	p.amount = 12
	p.lifetime = 1.9
	p.fixed_fps = 20
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.45
	p.direction = Vector3.UP
	p.spread = 80.0
	p.gravity = Vector3(0.0, -0.35, 0.0)
	p.initial_velocity_min = 0.5
	p.initial_velocity_max = 1.7
	p.damping_min = 0.6
	p.damping_max = 1.2
	p.scale_amount_min = 0.9
	p.scale_amount_max = 1.7
	var g := Gradient.new()
	g.set_color(0, Color(0.2, 0.18, 0.155, 0.0))
	g.set_color(1, Color(0.12, 0.115, 0.11, 0.0))
	g.add_point(0.08, Color(0.2, 0.18, 0.155, 0.42))
	g.add_point(0.5, Color(0.15, 0.14, 0.13, 0.22))
	p.color_ramp = g
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	p.mesh = quad
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/smoke_particles.gdshader")
	mat.set_shader_parameter("puff_texture", tex)
	p.material_override = mat
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(Vector3(-3.0, -1.5, -3.0), Vector3(6.0, 5.0, 6.0))
	return p


## Камень упадёт в точку floor_at (земля) с высоты height; size — поперечник, м.
func drop(floor_at: Vector3, size: float, height: float, delay := 0.0, push := Vector3.ZERO, loud := true) -> void:
	var r := _rocks[_next]
	_next = (_next + 1) % _rocks.size()
	var n: MeshInstance3D = r.node
	var fall := sqrt(2.0 * height / G)
	r.on = true
	r.wait = delay
	r.pos = floor_at + Vector3.UP * height - push * fall
	r.vel = push
	r.spin = Vector3(_rng.randf_range(-6, 6), _rng.randf_range(-3, 3), _rng.randf_range(-6, 6))
	r.floor = floor_at.y + size * 0.3
	r.size = size
	r.hits = 0
	r.loud = loud
	n.visible = delay <= 0.0
	n.basis = Basis.from_euler(Vector3(_rng.randf() * TAU, _rng.randf() * TAU, _rng.randf() * TAU)).scaled(Vector3.ONE * size)
	n.global_position = r.pos


func puff(at: Vector3, size := 1.0) -> void:
	var p := _puffs[_next_puff]
	_next_puff = (_next_puff + 1) % _puffs.size()
	p.global_position = at
	p.scale_amount_min = 0.9 * size
	p.scale_amount_max = 1.7 * size
	p.restart()


func clear() -> void:
	for r in _rocks:
		r.on = false
		(r.node as Node3D).visible = false
	for p in _puffs:
		p.emitting = false


func _physics_process(delta: float) -> void:
	for r in _rocks:
		if not r.on:
			continue
		if r.wait > 0.0:
			r.wait -= delta
			if r.wait <= 0.0:
				(r.node as Node3D).visible = true
			continue
		var n: MeshInstance3D = r.node
		r.vel.y -= G * delta
		r.pos += r.vel * delta
		if r.pos.y <= r.floor and r.vel.y < 0.0:
			r.pos.y = r.floor
			r.hits += 1
			if r.hits == 1:
				_landed(r)
			r.vel = Vector3(r.vel.x * 0.35, -r.vel.y * 0.16, r.vel.z * 0.35)
			r.spin *= 0.3
			if r.hits > 2:
				r.on = false
		n.global_position = r.pos
		var w: Vector3 = r.spin * delta
		if w.length_squared() > 1e-8:
			n.global_basis = Basis(w.normalized(), w.length()) * n.global_basis


func _landed(r: Dictionary) -> void:
	if r.size > 0.55:
		puff(r.pos, clampf(r.size, 0.6, 1.4))
	var now := Time.get_ticks_msec() / 1000.0
	if r.loud and now - _last_sound > 0.09:
		_last_sound = now
		AudioManager.play_3d("rubble_fall" if r.size > 0.5 else "stone_drop", r.pos, {"db": lerpf(-4.0, 4.0, clampf(r.size, 0.0, 1.0)), "occlude": false})
