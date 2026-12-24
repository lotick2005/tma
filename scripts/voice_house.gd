extends Node3D
## Однократная встреча: голос и стук за закрытой дверью. Открыл — тишина, внутри никого живого, только тело.
## Дверь остаётся открытой и после смерти.
const H := preload("res://data/level_1_western_street.gd").VOICE_HOUSE
enum Phase { QUIET, CALL, KNOCK, PLEA, WAIT, OPEN }
var phase := Phase.QUIET
var hero: Player
var pivot := StaticBody3D.new()
var passage: Vector3
var bed: Vector3
var caption: Label
var emitter: SoundEmitter
var timer := 0.0


func build(level: Node3D, placer: PropPlacer) -> void:
	global_position = level.cell_point(H.door.x,H.door.y)
	passage = level.cell_point(H.passage.x,H.passage.y)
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


func _say(call_first: bool, at: Vector3) -> void:
	var sound := "mimic_call" if call_first else "mimic_open"
	emitter = AudioManager.play_3d(sound,at)
	caption.text = H.call.replace(" Помоги","\nПомоги") if call_first else H.plea
	timer = AudioManager.get_stream(sound).get_length()


func _physics_process(delta: float) -> void:
	if not hero or phase == Phase.OPEN or hero.locked or Awaken.busy:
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
					_knock(behind)
					timer = 1.2
			Phase.KNOCK:
				phase = Phase.PLEA
				_say(false,behind)
			Phase.PLEA:
				caption.text = ""
				phase = Phase.WAIT


## Стук изнутри: три удара ладонью по створке.
func _knock(at: Vector3) -> void:
	for i in 3:
		AudioManager.play_3d("door_palm",at,{"db":2.0})
		if not AudioManager.new_sounds:
			AudioManager.play_3d("wood_clack",at,{"db":0.0,"pitch":0.6})
		await get_tree().create_timer(0.3).timeout
		if not is_inside_tree():
			return
