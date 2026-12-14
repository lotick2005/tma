extends Node3D
## Единственная интерактивная створка в доме с пасхальным столом.
## Координаты относительно порога. Сундук скользит вдоль стены, дверь открывается внутрь.
const SPEC := preload("res://data/level_1_western_street.gd").SIEGE
const OPEN := 1.53
var pivot := Node3D.new()
var chest: MeshInstance3D
var leaf: StaticBody3D
var box: StaticBody3D
var hero: Player
var keys: KeyChain
var grip: StaticBody3D
var visitor: CutsceneActor
var swing: Tween
var elapsed := -1.0
var knocks := 0
var held := false
var finished := false
var _park: float
var _sound := 0.0


func build(level: Node3D, placer: PropPlacer) -> void:
	global_position = level.cell_point(SPEC.door.x, SPEC.door.y)
	chest = placer.place_node("trunk", level.cell_point(SPEC.chest.x, SPEC.chest.y), 0.0, self, {"door_ok": true})
	if not chest:
		return
	_park = chest.position.x
	box = _solid(chest, Vector3(0.9,0.41,0.54), Vector3.UP*0.205)
	add_child(pivot)
	pivot.position = Vector3(0.47, 0, 0.42)
	var size := Vector3(0.94, 2.06, 0.07)
	var door := MeshInstance3D.new()
	door.mesh = PsxMesh.box(size, 1, 1)
	door.material_override = level._m.door
	door.position = Vector3(-0.47, 1.05, 0)
	pivot.add_child(door)
	leaf = _solid(pivot, size, door.position)
	pivot.rotation.y = OPEN


func _solid(parent: Node3D, size: Vector3, offset: Vector3) -> StaticBody3D:
	var b := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	shape.position = offset
	b.add_child(shape)
	b.add_to_group("moving_doors")
	parent.add_child(b)
	return b


func start(player: Player, chain: KeyChain) -> void:
	if chest:
		hero = player
		keys = chain


func reset() -> void:
	if swing:
		swing.kill()
	grip = null
	if visitor:
		visitor.queue_free()
		visitor = null
	if chest:
		chest.position.x = _park
		pivot.rotation.y = OPEN
	elapsed = -1
	knocks = 0


func _aim() -> StaticBody3D:
	var cam := hero.eye_camera()
	var eye := cam.global_position
	var ray := PhysicsRayQueryParameters3D.create(eye, eye - cam.global_basis.z * 2.65, 1, [hero.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.get("collider") in [leaf, box]:
		return hit.collider
	return null


func _input(event: InputEvent) -> void:
	if event.is_action_released("interact"):
		grip = null
	if not hero or hero.nook != "" or hero.locked or hero.carrying or get_tree().paused or Cutscenes.playing:
		return
	if global_position.distance_squared_to(hero.global_position) > 15.0:
		return
	if event.is_action_pressed("interact"):
		grip = _aim()
		if grip:
			get_viewport().set_input_as_handled()
	elif grip and event is InputEventMouseMotion:
		var v: Vector2 = event.screen_relative
		if v == Vector2.ZERO:
			v = event.relative
		_drag(v)
		get_viewport().set_input_as_handled()


func _drag(v: Vector2) -> void:
	var p := to_local(hero.global_position)
	var inside := p.z > 0.42
	if grip == leaf:
		var swing := (v.y + v.x) * (1.0 if inside else -1.0)
		var angle := clampf(pivot.rotation.y + swing * 0.008, 0, OPEN)
		# Ограничить дугу сундуком и ногами игрока.
		if chest.position.x > -0.75 and angle > 0.23:
			return
		var tip := pivot.position + Basis(Vector3.UP, angle) * Vector3.LEFT * 0.94
		if Geometry3D.get_closest_point_to_segment(p, pivot.position, tip).distance_to(p) < 0.32:
			return
		pivot.rotation.y = angle
	elif grip == box:
		var x := clampf(chest.position.x + v.x * (0.005 if inside else -0.005), _park, 0)
		if (pivot.rotation.y > 0.23 and x > -0.75) or (absf(p.x-x)<0.73 and absf(p.z-chest.position.z)<0.55):
			return
		chest.position.x = x
	if _sound <= 0.0 and v.length() > 2:
		AudioManager.play_3d("wood_drag" if grip == box else "wood_strain", grip.global_position, {"db": -10.0})
		_sound = 0.8


func _physics_process(delta: float) -> void:
	if not hero:
		return
	_sound -= delta
	var p := to_local(hero.global_position)
	if hero.locked or p.length_squared() > 15.0 or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		grip = null
	if not hero.locked and p.length_squared() < 12.0 and not hero.carrying:
		var aimed := grip if grip else _aim()
		if aimed and keys._msg_t <= 0.0:
			keys._message("ПКМ + мышь — дверь" if aimed == leaf else "ПКМ + мышь — сундук", 0.12)
	if finished or hero.locked:
		return
	if elapsed < 0:
		if p.z < 1.55 or p.z > 3.4 or absf(p.x) > 1.6 or absf(p.y) > 0.45:
			return
		elapsed = 0
		visitor = CutsceneActor.new()
		visitor.model = "saint_a"
		visitor.anim = "idle"
		visitor.position = Vector3(0, 0, -2.35)
		visitor.rotation.y = PI
		add_child(visitor)
		AudioManager.play_3d("saint_growl", visitor.global_position)
		keys._message("ПКМ + мышь — дверь, потом сундук", 2.2)
	elapsed += delta
	if p.z < -0.1 or p.length() > 8:
		reset()
		finished = true
		return
	if elapsed < 11.6:
		visitor.position.z = move_toward(visitor.position.z, -0.18, delta * 0.46)
	if elapsed >= 8.0 + knocks * 1.4 and knocks < 3:
		knocks += 1
		held = chest.position.x > -0.44 and pivot.rotation.y <= 0.23
		visitor.anim = "push_heavy"
		AudioManager.play_3d("gate_rattle", global_position)
		if not held:
			chest.position.x = _park
			NoiseSystem.make_noise(global_position, 14.0, "impact", self)
		var angle := minf(OPEN, pivot.rotation.y + (0.04 if held else 0.58))
		swing = create_tween()
		swing.tween_property(pivot, "rotation:y", angle, 0.14)
		if held:
			swing.tween_property(pivot, "rotation:y", 0.0, 0.25)
	elif elapsed >= 11.6:
		visitor.anim = "idle"
		visitor.rotation.y = 0
		visitor.position.z -= delta * 1.45
		if elapsed >= 13.0:
			visitor.queue_free()
			visitor = null
			finished = true
