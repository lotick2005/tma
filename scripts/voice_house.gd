extends Node3D
## Однократная встреча. Дверь и выход остаются открыты после смерти.
const H := preload("res://data/level_1_western_street.gd").VOICE_HOUSE
enum Phase { QUIET, CALL, KNOCK, PLEA, WAIT, OPEN, DELAY, APPROACH, REPEAT, DONE }
var phase := Phase.QUIET
var hero: Player
var pivot := StaticBody3D.new()
var passage: Vector3
var bed: Vector3
var saint: Saint
var caption: Label
var emitter: SoundEmitter
var timer := 0.0
var crossed := false
## Где святой входит в дом (снаружи у входной двери) и где встаёт перед проходом.
var outside: Vector3
var stand: Vector3
var _walk_t := 0.0


func build(level: Node3D, placer: PropPlacer) -> void:
	global_position = level.cell_point(H.door.x,H.door.y)
	passage = level.cell_point(H.passage.x,H.passage.y)
	outside = global_position + Vector3.BACK*float(H.outside)
	stand = passage + Vector3.RIGHT*float(H.stand)
	var expected: Vector3 = level.cell_point(H.bed.x,H.bed.y)
	for entry in placer.placed:
		if entry[0] == "bed" and entry[1].origin.distance_to(expected) < 1.5:
			bed = entry[1].origin
			break
	add_child(pivot)
	pivot.add_to_group("moving_doors")
	pivot.position = Vector3(0.48,0,-0.4)
	var size := Vector3(0.96,2.06,0.07)
	var leaf := MeshInstance3D.new()
	leaf.mesh = PsxMesh.box(size,1,1)
	leaf.material_override = level._m.door
	leaf.position = Vector3(-0.48,1.05,0)
	pivot.add_child(leaf)
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	shape.position = leaf.position
	pivot.add_child(shape)


func start(player: Player, keys: KeyChain) -> void:
	hero = player
	caption = keys._prompt.duplicate()
	caption.position.y = 158
	caption.size.y = 34
	caption.text = ""
	keys._layer.add_child(caption)


func target(eye: Vector3, look: Vector3) -> Array:
	if not hero:
		return []
	if phase < Phase.OPEN and eye.distance_squared_to(global_position) < 10:
		var q := PhysicsRayQueryParameters3D.create(eye,eye+look*2.6,1,[hero.get_rid()])
		if get_world_3d().direct_space_state.intersect_ray(q).get("collider") == pivot:
			return ["voice","open","ПКМ — открыть"]
	if bed != Vector3.ZERO and get_parent()._yard._aim(eye,look,bed+Vector3.UP*0.34,25):
		return ["voice","bed","ПКМ — под ложе"]
	return []


func use(action: String) -> void:
	if action == "bed":
		get_parent()._yard._enter("bed", bed, 0.16)
	elif action == "open" and phase < Phase.OPEN:
		interrupt()
		phase = Phase.OPEN
		create_tween().set_trans(Tween.TRANS_SINE).tween_property(pivot,"rotation:y",-1.56,0.5)
		AudioManager.play_3d("alarm_door_creak",global_position,{"db":-6.0})


func interrupt() -> void:
	if is_instance_valid(emitter):
		emitter.queue_free()
	caption.text = ""
	timer = 0.0
	if phase < Phase.OPEN:
		phase = Phase.QUIET
	elif phase == Phase.DELAY:
		phase = Phase.OPEN
	elif phase in [Phase.APPROACH, Phase.REPEAT]:
		phase = Phase.DONE
	crossed = false


func _say(call_first: bool, at: Vector3) -> void:
	var sound := "mimic_call" if call_first else "mimic_open"
	emitter = AudioManager.play_3d(sound,at)
	caption.text = H.call.replace(" Помоги","\nПомоги") if call_first else H.plea
	timer = AudioManager.get_stream(sound).get_length()


func _physics_process(delta: float) -> void:
	if not hero or phase == Phase.DONE or hero.locked or Awaken.busy:
		return
	var p := hero.global_position
	var d := p-global_position
	var behind := global_position + Vector3(0,1.4,-0.72)
	timer -= delta
	if phase < Phase.OPEN:
		if d.z < 0 or d.length_squared() > 25:
			if phase != Phase.QUIET:
				interrupt()
			return
		if timer > 0:
			return
		match phase:
			Phase.QUIET:
				phase = Phase.CALL
				_say(true,behind)
			Phase.CALL:
				caption.text = ""
				if d.length_squared() <= 12.25:
					phase = Phase.KNOCK
					emitter = AudioManager.play_3d("wood_clack",behind,{"pitch":0.65})
					timer = 0.55
			Phase.KNOCK:
				phase = Phase.PLEA
				_say(false,behind)
			Phase.PLEA:
				caption.text = ""
				phase = Phase.WAIT
	elif phase in [Phase.OPEN, Phase.DELAY]:
		# Обе комнаты занимают ряды 15–17. Запоминаем вход, пока герой
		# не вышел наружу. Шаг обратно в проход не отключает встречу.
		var local := p-passage
		var inside := absf(local.y) < 0.6 and absf(local.z) <= 1.5
		if not inside or local.x < -4.5 or local.x > 6.5:
			crossed = false
			phase = Phase.OPEN
			return
		if local.x > 0.5:
			crossed = true
		if local.x > -0.5:
			phase = Phase.OPEN
		elif crossed and phase == Phase.OPEN:
			phase = Phase.DELAY
			timer = H.delay
		elif phase == Phase.DELAY and timer <= 0 and local.x < -0.9:
			# Святой не возникает из воздуха: входит с улицы через открытую дверь.
			# Скрип двери и шорох пелен, потом его напев и босые шаги всё ближе.
			phase = Phase.APPROACH
			timer = H.approach_limit
			saint = get_parent()._spawn_saint(H.variant,outside,0.0,[stand],Saint.State.WANDER)
			AudioManager.play_3d("alarm_door_creak",global_position+Vector3.UP*1.2,{"db":-2.0})
			AudioManager.play_3d("cloth_rustle",outside+Vector3.UP,{"db":6.0})
	elif phase == Phase.APPROACH:
		if not is_instance_valid(saint):
			phase = Phase.DONE
			return
		# Дошёл до прохода (или уже услышал героя и идёт к нему) — замолкает и говорит человеческим голосом.
		var near := saint.global_position.distance_to(stand) < 0.7 or saint.global_position.distance_to(passage) < 1.2
		if near or timer <= 0:
			phase = Phase.REPEAT
			saint.imitate(H.pause,p)
			_say(false,saint.head_point())
	elif timer <= 0:
		caption.text = ""
		phase = Phase.DONE
