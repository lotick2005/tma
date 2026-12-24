extends Node3D

const D := preload("res://data/level_1_western_street.gd")
var screens: Array[Node3D] = []
var targets := {}
var player: Player
var _ring := 0.0


func build(level: Node3D, placer: PropPlacer) -> void:
	process_physics_priority = -5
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


func _strike(kind: String) -> void:
	if not player:
		return
	if _ring <= 0.0:
		_ring = 2.4
		var at: Vector3 = targets[kind].global_position
		for i in 3:
			# Чаша звенит сама (один удар); раньше звон изображали три удара засова
			if i == 0:
				AudioManager.play_3d("bronze_pan", at)
			elif not AudioManager.new_sounds:
				AudioManager.play_3d("bolt_clank", at, {"pitch": 0.74 + i * 0.06, "db": -3.0 * i})
			NoiseSystem.make_noise(at, 18.0 - i * 2.0, "impact", self)
			await get_tree().create_timer(0.55, false).timeout


func _physics_process(delta: float) -> void:
	if not player:
		return
	_ring -= delta
	player.cover = null
	for screen in screens:
		var p := screen.to_local(player.global_position)
		if absf(p.x) < 0.61 and absf(p.z) < 0.47 and absf(p.y) < 0.45:
			player.cover = screen
			break
