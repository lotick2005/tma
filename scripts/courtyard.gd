extends Node3D
## Колодец гончара. Четвёртый ключ хранится в поднятом ведре.
const SPEC := preload("res://data/level_1_western_street.gd").COURTYARD
enum Stage { SEALED, LOOSE, CARRIED, FITTED, RAISED, KEY }
var stage := Stage.SEALED
var well: MeshInstance3D
var slats: MeshInstance3D
var handle: MeshInstance3D
var wheel: MeshInstance3D
var pail: MeshInstance3D
var line: MeshInstance3D
var key: MeshInstance3D
var chest: MeshInstance3D
var lid: MeshInstance3D
var pottery: Array[MeshInstance3D] = []
var hero: Player
var chain: KeyChain
var glints: PickGlints
var furniture := []
var doors := []
var raised := 0.0
var winding := false

var _tick := 0.0
var _exit: Transform3D
var _pitch: float
var _key_registered := false
var _lid_motion: Tween


func build(level: Node3D, placer: PropPlacer) -> void:
	for e in placer.placed:
		if e[0] == "table":
			furniture.append([e[0], e[1]])
	for d in SPEC.doors:
		doors.append([level.cell_point(d[0],d[1]) + Vector3.UP*1.25, d[2], 0.0])
	var c: Vector2i = SPEC.well
	well = placer.place_node("draw_well", level.cell_point(c.x,c.y), 0, self)
	c = SPEC.chest
	chest = placer.place_node("cedar_chest", level.cell_point(c.x,c.y)+Vector3(-0.23,0,0.12), PI, self)
	c = SPEC.boards
	slats = placer.place_node("rotting_slats", level.cell_point(c.x,c.y), NAN, self, {"side":Vector3.LEFT})
	if not well or not chest or not slats:
		push_error("Двор гончара: проверьте колодец, доски и сундук")
		return
	_solid(well, Vector3(1.13,0.68,1.13), Vector3.UP*0.34)
	_solid(chest, Vector3(1.46,0.92,0.92), Vector3.UP*0.46)
	_solid(slats, Vector3(0.9,0.76,0.055), Vector3(0,1.2,-0.19), _break_slats)
	for cell in SPEC.pottery:
		var jar := placer.place_node("jar_storage", level.cell_point(cell.x, cell.y), 0, self)
		if jar:
			pottery.append(jar)
			_solid(jar,Vector3(0.4,0.64,0.4), Vector3.UP*0.32, _shatter.bind(jar))
	lid = _part(placer, chest, "cedar_lid", Vector3(0,0.822,0.45))
	# Расстановщик задаёт мировой поворот. Петля должна наследовать поворот сундука.
	lid.basis = Basis.IDENTITY
	_part(placer, lid, "cedar_lining", Vector3.ZERO).basis = Basis.IDENTITY
	wheel = _part(placer, well, "winch", Vector3.UP*1.56)
	handle = _part(placer, slats, "handle", Vector3(-0.15,1.35,-0.091))
	handle.rotation.y = PI / 2
	pail = _part(placer, well, "pail", Vector3.UP*0.055)
	key = _part(placer, pail, "key", Vector3.UP*0.216)
	key.scale = Vector3.ONE*1.65
	# В глубине шахты ни ведра, ни блика ключа не видно.
	_part(placer, well, "well_dark", Vector3.UP*0.16)
	line = _part(placer, well, "well_line", Vector3.UP*1.46)
	_lift()


# Дочерние части движутся вместе с осью или ведром.
func _part(placer: PropPlacer, parent: Node3D, kind: String, offset: Vector3) -> MeshInstance3D:
	var mesh := placer.place_node(kind, parent.global_position, 0, parent, {"on":"over","lift":offset.y})
	mesh.position = offset
	return mesh


func _solid(parent: Node3D, size: Vector3, offset: Vector3, strike := Callable()) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	body.position = offset
	if strike.is_valid():
		body.set_meta("on_strike", strike)
	body.add_child(shape)
	parent.add_child(body)


func start(player: Player, keys: KeyChain, lights: PickGlints) -> void:
	hero = player
	chain = keys
	glints = lights


func _break_slats() -> void:
	if stage != Stage.SEALED:
		return
	stage = Stage.LOOSE
	var at := slats.to_global(Vector3(0,1.18,-0.2))
	AudioManager.play_3d("boards_break", at)
	NoiseSystem.make_noise(at, 12, "impact", self)
	handle.reparent(self)
	glints.add(handle, true)
	slats.get_child(0).queue_free()
	var tw := slats.create_tween()
	tw.tween_property(slats, "rotation:x", -1.28, 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(slats.queue_free)


func _shatter(jar: MeshInstance3D) -> void:
	if not is_instance_valid(jar) or jar.is_queued_for_deletion():
		return
	var at := jar.global_position
	jar.queue_free()
	AudioManager.play_3d("pot_break", at)
	NoiseSystem.make_noise(at, 15, "impact", self)
	get_parent()._phys.spawn_shards(at + Vector3.UP*0.3, 3, Vector3.ZERO)


func _lift() -> void:
	wheel.rotation.x = -raised * TAU * 1.15
	pail.position.y = lerpf(-2.85, 0.841, raised)
	pail.visible = pail.position.y > -0.22
	key.visible = stage == Stage.RAISED and not GameState.keys_taken[3]
	line.scale.y = 1.46 - pail.position.y - 0.42


func _aim(eye: Vector3, look: Vector3, p: Vector3, angle := 27.0) -> bool:
	var ray := p-eye
	if ray.length_squared() > 5.29 or rad_to_deg(look.angle_to(ray)) > angle:
		return false
	var q := PhysicsRayQueryParameters3D.create(eye, p, 1, [hero.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return hit.is_empty() or hit.position.distance_to(p) < 0.62


func target(eye: Vector3, look: Vector3) -> Array:
	if not hero or not well or not chest:
		return []
	if hero.nook != "":
		return ["yard", "exit", "ПКМ — вылезти"]
	if stage == Stage.LOOSE and _aim(eye,look,handle.global_position):
		return ["yard","handle","ПКМ — взять рукоять"]
	if stage == Stage.SEALED and _aim(eye,look,slats.to_global(Vector3(0,1.2,-0.2))):
		return ["yard","boards","Гнилые доски"]
	if not GameState.keys_taken[3] and stage <= Stage.RAISED and _aim(eye,look,well.global_position + Vector3.UP*1.18, 38):
		match stage:
			Stage.CARRIED: return ["yard","fit","ПКМ — вставить рукоять"]
			Stage.FITTED: return ["yard","turn","Поднимаю…" if winding else "ПКМ — крутить ворот"]
			Stage.RAISED: return ["yard","key","ПКМ — взять ключ"]
			_: return ["yard","missing","Нет рукояти"]
	if _aim(eye,look,chest.global_position + Vector3.UP*0.67, 32):
		return ["yard","chest","ПКМ — залезть в сундук"]
	for i in furniture.size():
		var entry: Array = furniture[i]
		var xf: Transform3D = entry[1]
		if _aim(eye,look,xf.origin + Vector3.UP*0.42, 22):
			return ["yard",i,"ПКМ — под стол"]
	return []


func use(action: Variant) -> void:
	if action is int:
		var e: Array = furniture[action]
		var xf: Transform3D = e[1]
		var at := xf.origin
		_enter("table", at, 0.38)
		return
	match action:
		"boards": chain._message("Ударить бы камнем…",1.7)
		"missing": chain._message("Кладовая за рынком…",2)
		"handle":
			handle.hide()
			AudioManager.play_3d("wood_clack",handle.global_position)
			stage = Stage.CARRIED
		"fit":
			handle.reparent(wheel)
			handle.transform = Transform3D(Basis.IDENTITY, Vector3.RIGHT*0.63)
			handle.show()
			glints.weaken(handle)
			AudioManager.play_3d("bolt_clank", wheel.global_position)
			stage = Stage.FITTED
		"turn":
			if not winding:
				winding = true
				AudioManager.play_3d("well_winch",wheel.global_position)
				NoiseSystem.make_noise(wheel.global_position,8,"impact",self)
				var tw := create_tween()
				tw.tween_method(_wind,0.0,1.0,2.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
				tw.tween_callback(restore_key)
		"key":
			if stage == Stage.RAISED and not GameState.keys_taken[3]:
				key.hide()
				stage = Stage.KEY
				GameState.keys_taken[3] = true
				GameState.keys_order.append(3)
				GameState.keys += 1
				chain._checkpoint("key4",SPEC.checkpoint)
				AudioManager.play_3d("key_pickup",pail.global_position)
				chain._message("Ключ от решётки (%d/4)" % GameState.keys,2.0)
		"chest": _enter("chest",chest.global_position,0.71)
		"exit":
			var here := hero.global_position + Vector3.UP * 0.5
			if hero.nook == "chest":
				AudioManager.play_3d("chest_lid_close", chest.global_position + Vector3.UP * 0.8, {"occlude": false})
			AudioManager.play_3d("hide_out", here, {"occlude": false})
			leave()


func _open(on: bool) -> void:
	if _lid_motion:
		_lid_motion.kill()
	_lid_motion = create_tween()
	_lid_motion.tween_property(lid,"rotation:x",0.045 if on else 0.0,0.42)


func _enter(kind: String, at: Vector3, height: float) -> void:
	if GameState.lamp_out or hero.hands().held_count > 0:
		chain._message("Сначала освободи руки",1.6)
		return
	_exit = hero.global_transform
	_pitch = hero.get_look().y
	var side := -chest.global_basis.z if kind == "chest" else (_exit.origin-at).normalized()
	hero.nook = kind
	hero.nook_eye = height
	hero.global_position = at
	hero.set_body_visible(false)
	hero.set_look(atan2(-side.x,-side.z),0)
	if kind == "chest":
		_open(true)
		AudioManager.play_3d("chest_lid_open", chest.global_position + Vector3.UP * 0.8, {"occlude": false})
	AudioManager.play_3d("hide_in", at + Vector3.UP * 0.4, {"occlude": false})
	chain._msg_t = 0.0


func leave() -> void:
	if not hero or hero.nook == "":
		return
	if hero.nook == "chest":
		_open(false)
	hero.nook = ""
	hero.set_body_visible(true)
	hero.teleport(_exit.origin,_exit.basis.get_euler().y,_pitch)


func _wind(progress: float) -> void:
	raised = progress
	_lift()


func restore_key() -> void:
	winding = false
	stage = Stage.RAISED
	_lift()
	if not _key_registered:
		_key_registered = true
		glints.add(key,false,true)
		AudioManager.play_3d("well_bucket",pail.global_position)


func _physics_process(delta: float) -> void:
	if not hero:
		return
	_tick -= delta
	if _tick > 0 or hero.locked:
		return
	_tick = 0.25
	for d in doors:
		d[2] -= 0.25
		if d[2] <= 0 and hero.global_position.distance_squared_to(d[0]) < 9:
			AudioManager.play_3d(d[1],d[0],{"db":-6.0})
			d[2] = randf_range(24,44)
