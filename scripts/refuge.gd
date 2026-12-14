extends Node3D

const D := preload("res://data/level_1_western_street.gd")
var screens: Array[Node3D] = []
var targets := {}
var player: Player
var survivor: CutsceneActor
var keys: KeyChain
var _exclude: Array[RID]
var _home: float
var _check := 0.0
var _speaks := false
var departed := false
var trail: MeshInstance3D
var _body: StaticBody3D
var _seen := false
var _ring := 0.0


func build(level: Node3D, placer: PropPlacer) -> void:
	process_physics_priority = -5
	var cell: Vector2i = D.COURTYARD.trail
	trail = placer.place_node("blood_drag",level.cell_point(cell.x, cell.y),-PI/4,self,{"on":"over","lift":0.012,"scale":0.72})
	trail.hide()
	for row in D.HIDES:
		var at: Vector3 = level.cell_point(row[0], row[1])
		if row.size() > 3:
			at += Vector3(row[3], 0, row[4])
		var screen := placer.place_node("hide_screen", at, deg_to_rad(row[2]), self, {"avoid_bodies": true})
		if screen:
			screens.append(screen)
	for row in D.STRIKERS:
		var mesh := placer.place_node(row[0], level.cell_point(row[1], row[2]), NAN, self, {"side": row[3]})
		if not mesh:
			continue
		var disc := StaticBody3D.new()
		disc.collision_layer = 1 << (PhysProp.LAYER - 1)
		disc.collision_mask = 0
		disc.position = Vector3(0, 1.48, -0.23)
		disc.set_meta("on_strike", _strike.bind(row[0]))
		mesh.add_child(disc)
		var shape := CollisionShape3D.new()
		var cylinder := CylinderShape3D.new()
		cylinder.radius = 0.21 if row[0] == "latch_pin" else 0.32
		cylinder.height = 0.10
		shape.shape = cylinder
		shape.rotation.x = PI * 0.5
		disc.add_child(shape)
		targets[row[0]] = disc


func start(hero: Player, actor: CutsceneActor, body: StaticBody3D, chain: KeyChain) -> void:
	player = hero
	survivor = actor
	_body = body
	keys = chain
	_home = survivor.rotation.y
	_exclude = [body.get_rid(), hero.get_rid()]


func _strike(kind: String) -> void:
	if not player:
		return
	if kind == "latch_pin":
		keys.release_bolt()
	elif _ring <= 0.0:
		_ring = 2.4
		var at: Vector3 = targets[kind].global_position
		for i in 3:
			AudioManager.play_3d("bolt_clank", at, {"pitch": 0.74 + i * 0.06, "db": -3.0 * i})
			NoiseSystem.make_noise(at, 18.0 - i * 2.0, "impact", self)
			await get_tree().create_timer(0.55, false).timeout


func _physics_process(delta: float) -> void:
	if not player:
		return
	_ring -= delta
	if GameState.bolt_open and targets.has("latch_pin"):
		targets.latch_pin.get_parent().queue_free()
		targets.erase("latch_pin")
	player.cover = null
	for screen in screens:
		var p := screen.to_local(player.global_position)
		if absf(p.x) < 0.61 and absf(p.z) < 0.47 and absf(p.y) < 0.45:
			player.cover = screen
			break
	if departed:
		return
	_check -= delta
	var d := player.global_position - survivor.global_position
	if _check <= 0.0:
		_check = 0.16
		# Только после разговора и ухода за пределы дома. Не исчезать в поле зрения.
		if _speaks and d.length_squared() > 64.0:
			var ray := PhysicsRayQueryParameters3D.create(player.eye_camera().global_position,survivor.head_point(),1,_exclude)
			if not get_world_3d().direct_space_state.intersect_ray(ray).is_empty() or player.eye_camera().is_position_behind(survivor.global_position):
				departed = true
				survivor.hide()
				survivor.process_mode = PROCESS_MODE_DISABLED
				_body.collision_layer = 0
				trail.show()
				return
		var near := d.length_squared() < 625.0
		if near != survivor.visible:
			survivor.visible = near
			survivor.process_mode = PROCESS_MODE_INHERIT if near else PROCESS_MODE_DISABLED
		_seen = false
		if d.length_squared() < 36.0 and not player.concealed_from(survivor.global_position):
			var q := PhysicsRayQueryParameters3D.create(survivor.head_point(), player.eye_camera().global_position, 1, _exclude)
			_seen = get_world_3d().direct_space_state.intersect_ray(q).is_empty()
		var alarm := ThreatDirector.threat > 0.35 or (_seen and (GameState.lamp_out or d.length_squared() < 1.0))
		survivor.anim = "kneel_inspect" if alarm else ("kneel_idle" if _seen else "crouch_idle")
		if _seen and not _speaks and d.length_squared() < 12.25:
			_speaks = true
			keys._message("Тише… За ткань. Пригнись и гаси свет.", 3.5)
	if survivor.visible:
		var yaw := atan2(-d.x, -d.z) if _seen else _home
		survivor.rotation.y = lerp_angle(survivor.rotation.y, yaw, 1.0 - exp(-4.0 * delta))
