extends SceneTree

const OUT := "docs/qa/polish18"
var qa
var lvl
var gs

func _initialize() -> void:
	_run.call_deferred()

func shot(label: String, point: Vector3, offset: Vector3) -> void:
	var path := "%s/%03d" % [OUT, qa.n]
	await qa.shot_from(point+offset, point, label, true)
	DirAccess.rename_absolute(path+".png",OUT+"/"+label+".png")
	DirAccess.remove_absolute(path+".txt")

func _run() -> void:
	await process_frame
	gs = root.get_node("GameState")
	gs.intro_done = true
	lvl = load("res://scenes/levels/level_1_western_street.tscn").instantiate()
	root.add_child(lvl)
	for i in 6:
		await process_frame
	qa = preload("res://tools/tests/qa_dark.gd").new(self,lvl,OUT)
	await qa.setup()
	var key: Vector3 = lvl._keys._key_nodes[2].global_position
	print("KEY ",key)
	var index := -1
	for b in CorpsePlacer.placed_bodies:
		index += 1
		if b[0] == "мать":
			await shot("mother",b[1],Vector3(0.65,1.42,0.2))
			await shot("mother_side",b[1],Vector3(-0.62,0.75,1.05))
		if b[0].begins_with("крыша"):
			await shot("guard",b[1],Vector3(-0.55,1.45,0.2))
			for j in [2, 4]:
				await shot("hand" if j == 2 else "foot", CorpsePlacer.debug_points[index*6+j][0],Vector3(-0.17,0.77,0.27))
			await shot("key3",key,Vector3(0.15,0.93,0.58))
	var views := {"olive_tree":Vector3(-1.47,0.04,3.98),"toy_bird":Vector3(0.56,0.91,0.32),"notice_board":Vector3(0.6,0.65,2.1),"hearth_embers":Vector3(1,1.55,1.2),"curtain":Vector3(0.3,0.35,2.3),"brazier":Vector3(1.0,1.45,1.1)}
	for e in lvl._placer.placed:
		var k: String = e[0]
		if k.contains("brazier") or k in ["hide_screen","curtain","pergola"]:
			print("AT ",k,e[1].origin)
		if not views.has(k):
			continue
		var xf: Transform3D = e[1]
		var bounds := xf * PropLibrary.mesh(k).get_aabb()
		print(k,bounds)
		await shot(k,bounds.get_center(),xf.basis.orthonormalized()*views[k] if k=="curtain" else views[k])
		views.erase(k)
	for e in lvl._quarter.door_decor:
		if e[0] == "curtain":
			await shot("curtain",e[1].origin+Vector3.UP,e[1].basis.z*2.15)
			break
	for sn in lvl._saints:
		if sn.model == "saint_b":
			sn.visible = true
			await shot("hood",sn.global_position + Vector3.UP*0.76,Vector3(1.42,0.52,1.58))
			break
	var ui = lvl.get_node("NotesUI")
	ui.process_mode = Node.PROCESS_MODE_ALWAYS
	ui.visible = true
	root.content_scale_size = Vector2i(320,240)
	ui.open_note("l1_supper")
	await screen("hebrew")
	ui._close()
	gs.read_notes.clear()
	for id in preload("res://data/notes/notes.gd").NOTES:
		gs.read_notes.append(id)
	ui._sel = 4
	ui._fill_list()
	ui._show(2)
	await screen("journal")
	quit()

func screen(label: String) -> void:
	for i in 5:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OUT+"/"+label+".png")
