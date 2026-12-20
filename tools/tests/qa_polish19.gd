extends SceneTree

const OUT := "docs/qa/polish19"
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
	for i in [0,1,2,3,9,11,12]:
		var b = CorpsePlacer.placed_bodies[i]
		var at: Vector3 = b[1]
		var feet: Vector3 = (CorpsePlacer.debug_points[i*6+4][0] + CorpsePlacer.debug_points[i*6+5][0])*0.5
		print("BODY ",i,b[0],at,feet)
		await shot("body%d"%i,at,Vector3(0.35,1.42,0.22))
		if i in [2,9]:
			await shot("side%d"%i,at,Vector3(0.94,0.5,0.93))
		if i in [9,11]:
			await shot("feet%d"%i,feet,Vector3(0.12,0.75,0.18))
	for e in lvl._placer.placed:
		if e[0] == "olive_tree":
			await shot("branches", e[1].origin+Vector3.UP*2.83, Vector3(0.6,-1.38,-1.3))
			await shot("forks", e[1].origin+Vector3.UP*2.50, Vector3(1.6,-1.03,0.65))
	for sn in lvl._saints:
		if sn.model == "saint_b":
			sn.visible = true
			sn.character.play("pray_stand",0.0)
			sn.character.anim.seek(sn.character.anim.current_animation_length * 0.55,true)
			sn.process_mode = Node.PROCESS_MODE_DISABLED
			await shot("cloth",sn.global_position+Vector3.UP*1.03,sn.global_basis*Vector3(-1.25,0.20,-0.35))
			break
	quit()
