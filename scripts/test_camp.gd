extends Node3D
## Space cycles views. F lights the tent. R sends a ripple across the pool.
var camera := Camera3D.new()
var views := {}
var index := 0
var first := CampTent.new()


func _ready() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("101422")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("727e94")
	env.ambient_light_energy = 0.38
	camera.fov = 56
	camera.environment = env
	add_child(camera)
	var lamp := OilLamp.new()
	var light := OmniLight3D.new()
	light.name = "Light"
	lamp.add_child(light)
	lamp.position = Vector3(0.41, -0.32, -0.78)
	lamp.light_range = 8
	lamp.light_energy = 4
	camera.add_child(lamp)
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(150, 150)
	floor_mesh.mesh = plane
	var earth := StandardMaterial3D.new()
	earth.albedo_color = Color("544134")
	floor_mesh.material_override = earth
	add_child(floor_mesh)
	for kind in ["tent", "tent_closed", "tent_fallen", "tent_command"]:
		var tent := first if kind == "tent" else CampTent.new()
		tent.kind = kind
		tent.position.x = views.size() * 9
		add_child(tent)
		var k := 1.46 if kind == "tent_command" else 1.0
		views[kind] = [tent.position + Vector3(1.95, 1.52, -4.4)*k, tent.position + Vector3.UP*0.83*k]
	views.fire = views.tent
	_actors()
	_fittings()
	_pool()
	_show_view()
	if "--qa" in OS.get_cmdline_user_args():
		await get_tree().physics_frame
		_check_entry()
		for key in views:
			index = views.keys().find(key)
			_show_view()
			if actors.has(key):
				var actor: CharacterModel = actors[key]
				actor.anim.play(key)
				actor.anim.seek(actors_time[key], true)
				actor.anim.pause()
				var sk := actor.skeleton
				if key.begins_with("crucified"):
					for side in ["Left", "Right"]:
						assert(absf(sk.get_bone_global_pose(sk.find_bone(side + "Hand")).origin.y - 2.45) < 0.01)
						assert(absf(sk.get_bone_global_pose(sk.find_bone(side + "Foot")).origin.y - 0.85) < 0.01)
				if key == "hammer_feet":
					var hand := sk.get_bone_global_pose(sk.find_bone("RightHand"))
					var hit := hand * (_grip_basis * Vector3(0,0.208,0.085))
					print("impact ", hit)
					assert(hit.distance_to(Vector3(-0.045,0.85,0.45)) < 0.02)
				print(key," ",actor.anim.current_animation_length," ",sk.get_bone_global_pose(sk.find_bone("RightHand")).origin," ",sk.get_bone_global_pose(sk.find_bone("LeftFoot")).origin)
			if key == "splash":
				assert(pool.mesh.get_faces().size() == 12 * 8 * 6)
				pool.splash(pool.global_position + Vector3.RIGHT * 10)
				assert(not pool.is_processing())
				pool.splash(pool.global_position, 1.4)
				await get_tree().create_timer(0.52).timeout
			if key == "fire":
				first.ignite()
				await get_tree().create_timer(1.8).timeout
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg("res://docs/qa/camp/%s.jpg" % key, 0.92)
		await get_tree().create_timer(1.3).timeout
		assert(not pool.is_processing())
		get_tree().quit()


func _check_entry() -> void:
	var q := PhysicsShapeQueryParameters3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.3
	q.shape = capsule
	for h in [1.4, 1.8]:
		capsule.height = h
		q.transform = Transform3D(Basis.IDENTITY, Vector3(0,h/2,-1.5))
		assert(get_world_3d().direct_space_state.intersect_shape(q).is_empty() == (h == 1.4))


func _show_view() -> void:
	var view: Array = views.values()[index]
	camera.look_at_from_position(view[0], view[1])
	var key: String = views.keys()[index]
	if actors.has(key):
		actors[key].play(key, 0.0, 1.0, true)


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_pressed():
		if event.keycode == KEY_SPACE:
			index = (index + 1) % views.size()
			_show_view()
		if event.keycode == KEY_R:
			pool.splash(pool.global_position, 1.4)
		if event.keycode == KEY_F:
			first.ignite()


var _grip_basis := Basis(Vector3.BACK, Vector3.LEFT, Vector3.DOWN).inverse()
var actors := {}
var actors_time := {
	"crucified": 0.0, "crucified_scream": 0.23, "crucified_speak": 1.5, "crucified_die": 4.93,
	"hammer_feet": 0.9, "hold_feet": 1.3, "drag_body": 0.26, "drop_and_rise": 0.6,
}


func _prop(kind: String, parent: Node3D, at: Vector3) -> Node3D:
	var model := load("res://models/prop_%s.glb" % kind) as PackedScene
	var prop := model.instantiate() as Node3D
	parent.add_child(prop)
	prop.position = at
	return prop


func _actors() -> void:
	for key: String in actors_time:
		var actor := CharacterModel.new()
		var cross := key.begins_with("crucified")
		actor.model = "centurion_camp" if cross else "saint_a"
		actor.rotation.y = PI
		actor.position = Vector3(actors.size()*6, 0, 14)
		add_child(actor)
		actor.play(key, 0)
		actors[key] = actor
		if cross:
			_prop("cross", self, actor.position)
		if key == "hammer_feet":
			var grip := BoneAttachment3D.new()
			actor.skeleton.add_child(grip)
			grip.bone_name = "RightHand"
			var hammer := _prop("hammer", grip, Vector3.ZERO)
			hammer.basis = _grip_basis
			hammer.position = hammer.basis * Vector3(0,-0.113,0)
			_prop("nail", self, actor.position + Vector3(-0.045,0.85,0.59)).rotation.x = -PI/2
		var eye := Vector3(1.43,1.79,3.4) if cross else Vector3(-1.78,1.13,1.68)
		var aim := Vector3(0,1.55,0) if cross else Vector3(0,0.71,0.17)
		views[key] = [actor.position + eye, actor.position + aim]


func _fittings() -> void:
	var at := Vector3(-9,0,0)
	for kind in ["signum", "camp_altar", "anvil"]:
		_prop(kind, self, at)
		if kind == "signum":
			views.signum = [at + Vector3(0.67,1.81,-3.15), at + Vector3.UP*1.45]
			views.palm = [at + Vector3(0.41,2.4,-1.23), at + Vector3.UP*2.35]
		else:
			views[kind] = [at + Vector3(0.76,1.25,-1.21), at + Vector3.UP*0.49]
		at.x -= 5


var pool := PoolWater.new()


func _pool() -> void:
	pool.position = Vector3(0,0.12,-14)
	add_child(pool)
	var edge := StandardMaterial3D.new()
	edge.albedo_color = Color("695244")
	for s in [-1,1]:
		for side in [true,false]:
			var block := MeshInstance3D.new()
			var shape := BoxMesh.new()
			shape.size = Vector3(0.3,0.31,4.0) if side else Vector3(6.6,0.31,0.3)
			block.mesh = shape
			block.material_override = edge
			block.position = pool.position + Vector3(3.15*s if side else 0,0.035,0 if side else 2.15*s)
			add_child(block)
	var glows := Glows.new()
	var lights := PackedVector3Array()
	for x in [-2.2,-0.65,1.53]:
		var stand := MeshInstance3D.new()
		var pillar := BoxMesh.new()
		pillar.size = Vector3(0.25,0.39,0.25)
		stand.mesh = pillar
		stand.material_override = edge
		stand.position = pool.position + Vector3(x,0.365,2.18)
		add_child(stand)
		var pos := stand.position + Vector3.UP*0.25
		lights.append(pos)
		glows.add(pos,0.18)
		var fire := OmniLight3D.new()
		fire.position = pos
		fire.light_color = Glows.FIRE
		fire.omni_range = 1.7
		add_child(fire)
	glows.commit(self)
	pool.set_fires(lights)
	views.water = [pool.position + Vector3(0,1.62,-4.35),pool.position]
	views.splash = [pool.position + Vector3(1.39,1.35,-2.61),pool.position]
