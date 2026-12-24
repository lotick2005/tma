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
var pushes := 0
var visitor: CutsceneActor
var swing: Tween
var elapsed := -1.0
var knocks := 0
var held := false
var finished := false
var _park: float
## Звуки гостя: напев, пока идёт (замолкает у двери — «тишина = опасность»), и шаги.
var _chant: SoundEmitter
var _step_t := 0.0
## Стоит у двери, не касаясь створки (полотно на 0,42 м, руки святого тянутся на ~0,5 м).
const STAND_Z := -0.5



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
	pushes = 0
	if visitor:
		visitor.queue_free()
		visitor = null
	_chant = null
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
	if not hero or hero.nook != "" or hero.locked or hero.carrying or get_tree().paused or Cutscenes.playing:
		return
	if global_position.distance_squared_to(hero.global_position) > 15.0:
		return
	if not event.is_action_pressed("interact") or to_local(hero.global_position).z < 1.4:
		return
	var aimed := _aim()
	if not aimed:
		return
	get_viewport().set_input_as_handled()
	if hero.hands():
		hero.hands().reach_look()
	if aimed == leaf:
		if pushes > 0 or (swing and swing.is_running()):
			return
		swing = create_tween()
		var closing := pivot.rotation.y > 0.1
		swing.tween_property(pivot, "rotation:y", 0.0 if closing else OPEN, 0.32)
		# Скрип петель; закрылась — глухой хлопок створки о косяк.
		AudioManager.play_3d("alarm_door_creak", global_position + Vector3.UP * 1.2, {"db": 0.0})
		if closing:
			swing.tween_callback(func() -> void: AudioManager.play_3d("door_slam", global_position + Vector3.UP * 1.0, {"db": -2.0}))
	elif pivot.rotation.y <= 0.1:
		if pushes == 3:
			pushes = 0
		else:
			pushes += 1
		chest.position.x = lerpf(_park,0.0,pushes/3.0)
		AudioManager.play_3d("wood_drag",chest.global_position,{"db":4.0})
	else:
		keys._message("Сначала закрой дверь", 0.8)


func _physics_process(delta: float) -> void:
	if not hero:
		return
	var p := to_local(hero.global_position)
	if not hero.locked and hero.nook == "" and p.length_squared() < 12.0 and p.z >= 1.4 and not hero.carrying:
		var aimed := _aim()
		if aimed and keys._msg_t <= 0.15:
			var prompt := "ПКМ — убрать сундук" if pushes == 3 else "Жми ПКМ — толкать %d/3" % pushes
			if aimed == leaf:
				prompt = "ПКМ — закрыть" if pivot.rotation.y > 0.1 else "ПКМ — открыть"
			keys._message(prompt, 0.12)
	if finished or hero.locked:
		return
	if elapsed < 0:
		if p.z < 1.55 or p.z > 3.4 or absf(p.x) > 1.6 or absf(p.y) > 0.45:
			return
		elapsed = 0
		visitor = CutsceneActor.new()
		visitor.model = "saint_a"
		visitor.anim = "idle"
		visitor.saint_body = true
		visitor.position = Vector3(-2.2, 0, -5.0)
		visitor.rotation.y = PI
		add_child(visitor)
		# Появление слышно: шорох пелен и хрип у входа во двор, дальше — напев и босые шаги всё ближе.
		AudioManager.play_3d("cloth_rustle", visitor.global_position + Vector3.UP, {"db": 8.0})
		AudioManager.play_3d("saint_growl", visitor.global_position + Vector3.UP * 1.5, {"db": 6.0})
		_chant = AudioManager.add_emitter("saint_chant_02", visitor, Vector3(0, 1.55, 0), {"db": 4.0})
		keys._message("ПКМ — дверь, затем сундук", 1.0)
	elapsed += delta
	if p.z < -0.1 or p.length() > 8:
		elapsed = maxf(elapsed, 13.6)
		knocks = 3
	if elapsed < 13.6:
		var goal := Vector3(0,0,STAND_Z)
		var was := visitor.position
		visitor.position = visitor.position.move_toward(goal,delta * 0.58)
		if visitor.position.distance_to(was) > 0.001:
			_steps(delta)
		elif is_instance_valid(_chant):
			# Встал у двери: напев обрывается, пауза (ухом к створке) — и стук.
			visitor.anim = "idle_old"
			visitor.body.mood = SaintBody.Mood.HEARD
			visitor.body.look_at = to_global(Vector3(0.0, 1.4, 0.6))
			_chant.queue_free()
			_chant = null
	if elapsed >= 10.0 + knocks * 1.4 and knocks < 3:
		knocks += 1
		held = pushes == 3 and pivot.rotation.y <= 0.23
		visitor.anim = "point_angry"
		visitor.body.mood = SaintBody.Mood.CALM
		visitor.body.look_at = Vector3.INF
		visitor.position = Vector3(0, 0, STAND_Z)
		_knock()
		if not held:
			pushes = 0
			chest.position.x = _park
			NoiseSystem.make_noise(global_position, 14.0, "impact", self)
		var angle := minf(OPEN, pivot.rotation.y + (0.04 if held else 0.58))
		swing = create_tween()
		swing.tween_property(pivot, "rotation:y", angle, 0.14)
		if held:
			swing.tween_property(pivot, "rotation:y", 0.0, 0.25)
	elif elapsed >= 13.6:
		# Отходит к выходу из двора. Не удаляем на глазах у игрока.
		var goal := Vector3(-1.6,0,-5.0)
		var dir := goal - visitor.position
		if dir.length() > 0.05:
			visitor.body.mood = SaintBody.Mood.CALM
			visitor.body.look_at = Vector3.INF
			visitor.rotation.y = atan2(-dir.x,-dir.z)
			visitor.position = visitor.position.move_toward(goal,delta * 0.85)
			_steps(delta)
			return
		visitor.anim = "idle"
		var cam := hero.eye_camera()
		for h in [0.2,0.9,1.65]:
			var pt: Vector3 = visitor.global_position + Vector3.UP*h
			if cam.is_position_in_frustum(pt):
				var ray := PhysicsRayQueryParameters3D.create(cam.global_position,pt,1,[hero.get_rid()])
				if get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
					return
		visitor.queue_free()
		visitor = null
		finished = true


## Босые шаги гостя, пока он идёт.
func _steps(delta: float) -> void:
	_step_t -= delta
	if _step_t <= 0.0:
		_step_t = 0.62
		AudioManager.play_3d("steps_barefoot", visitor.global_position + Vector3.UP * 0.05, {"db": 2.0})


## Стук в деревянную дверь: три тяжёлых удара ладонью подряд, по самой створке.
func _knock() -> void:
	var at := global_position + Vector3(0, 1.3, 0.42)
	for i in 3:
		AudioManager.play_3d("door_palm", at, {"db": 4.0, "occlude": false})
		if not AudioManager.new_sounds:
			AudioManager.play_3d("wood_clack", at, {"db": 2.0, "pitch": 0.55, "occlude": false})
		await get_tree().create_timer(0.34).timeout
		if not is_instance_valid(self):
			return
