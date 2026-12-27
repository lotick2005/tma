class_name KeyChain
extends Node3D
## Четыре ключа заставы. Первые три размещены по KEY_CHAIN (тело на рынке,
## кувшин в кладовой и крыша), ведро и четвёртый ключ находятся в Courtyard.
## Снятые замки сохраняются. Остальные ключи при смерти возвращаются на места.

const D := preload("res://data/level_1_western_street.gd")
## Подсказка «ПКМ — …»: предмет не дальше, м (от глаз), и не дальше угла от взгляда, °.
const REACH := 2.0
const REACH_ANGLE := 22.0
## Лестница: взять — герой не дальше, м от неё.
const LADDER_REACH := 1.5
## Решётка: герой не дальше, м.
const GATE_REACH := 1.8
## Створка решётки: ширина (половина прохода), толщина рамы.
const LEAF_T := 0.08
## Замки на цепи: высоты над землёй, м.
const LOCK_HEIGHTS := [0.87, 1.06, 1.25, 1.44]

var _lvl: Node3D
## Блик на ключах (полировка демо 12, ставит уровень со стелсом).
var glints: PickGlints:
	set(v):
		glints = v
		for n in _key_nodes:
			if n != null and glints:
				glints.add(n, false, true)
var _placer: PropPlacer
var _player: Player
var _phys: PhysProps
var _key_nodes: Array = [null, null, null]
var _ladder_node: MeshInstance3D
var _carry_mesh: MeshInstance3D
var _carry_t := 0.0
var _ladder_spawned := false
var _gate_z := 0.0
var _gate_x := Vector2.ZERO
var _gate_y := 0.0
var _leaves: Array[Node3D] = []
var _gate_bodies: Array[StaticBody3D] = []
var _locks: Array = []
var _prompt: Label
var _msg := ""
var _msg_t := 0.0
var _creak_t := 0.0
var _shake_t := 0.0
var _layer: CanvasLayer


## Собрать при сборке уровня (предметы — расстановщиком, пока он собирает уровень).
func build(lvl: Node3D, placer: PropPlacer) -> void:
	_lvl = lvl
	_placer = placer
	name = "KeyChain"
	add_to_group("key_chain")
	var kc: Dictionary = D.KEY_CHAIN
	for i in 3:
		_spawn_key(i)
	_spawn_ladder()
	_build_gate()
	_layer = CanvasLayer.new()
	_layer.layer = 6
	add_child(_layer)
	_prompt = Label.new()
	_prompt.add_theme_font_size_override("font_size", UIFonts.TEXT)
	_prompt.add_theme_color_override("font_color", Color(0.85, 0.8, 0.7))
	_prompt.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	_prompt.add_theme_constant_override("outline_size", 2)
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.position = Vector2(0.0, 198.0)
	_prompt.size = Vector2(320.0, 16.0)
	_prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_prompt)
	set_process(false)
	if kc.is_empty():
		push_warning("KeyChain: нет KEY_CHAIN в данных уровня")


## Начало игры (после вступления): герой, предметы с физикой.
func start(player: Player, phys: PhysProps) -> void:
	_player = player
	_phys = phys
	_phys.prop_broken.connect(_on_prop_broken)
	if _player.hands():
		_player.hands().interact_hook = interact
	if GameState.ladder_state == "placed":
		_register_ladder()
	set_process(true)


func _cell(c: Vector2i) -> Vector3:
	return _lvl.cell_point(c.x, c.y)


# ─── Ключи ───────────────────────────────────────────────────────────────────

func _spawn_key(i: int) -> void:
	if GameState.keys_taken[i] or _key_nodes[i] != null:
		return
	var e: Dictionary = D.KEY_CHAIN.keys[i]
	if not e.has("cell"):
		return   # ключ в кувшине — появится, когда кувшин разобьют
	var off: Vector2 = e.get("offset", Vector2.ZERO)
	var at := _cell(e.cell) + Vector3(off.x, 0.0, off.y)
	var opts := {"scale": 1.35, "no_shift": true, "tag": "ключ %d" % (i + 1)}
	if e.get("roof", false):
		opts.on = "roof"
	_key_nodes[i] = _placer.place_node("key", at, 0.4 + i * 1.3, self, opts)
	if glints and _key_nodes[i]:
		glints.add(_key_nodes[i], false, true)


## Кувшин разбился: если это кувшин с ключом — ключ остаётся среди черепков.
func _on_prop_broken(kind: String, at: Vector3) -> void:
	for i in 3:
		var e: Dictionary = D.KEY_CHAIN.keys[i]
		if e.get("jar", "") == kind and not GameState.keys_taken[i] and _key_nodes[i] == null:
			_key_nodes[i] = _placer.place_node("key", at + Vector3(0.12, 0.0, 0.08), randf() * TAU, self,
				{"scale": 1.35, "no_shift": true, "solo": true, "tag": "ключ из кувшина"})
			if glints and _key_nodes[i]:
				glints.add(_key_nodes[i], false, true)


func _take_key(i: int) -> void:
	var n: Node3D = _key_nodes[i]
	AudioManager.play_3d("key_pickup", n.global_position)
	n.queue_free()
	_key_nodes[i] = null
	GameState.keys_taken[i] = true
	GameState.keys += 1
	GameState.keys_order.append(i)
	_checkpoint("key%d" % (i + 1), D.KEY_CHAIN.keys[i].checkpoint)


func _checkpoint(id: String, e: Array) -> void:
	_lvl._set_checkpoint(id, _lvl.cell_point(e[0], e[1]), deg_to_rad(float(e[2])))


# ─── Лестница ────────────────────────────────────────────────────────────────

func _spawn_ladder() -> void:
	var l: Dictionary = D.KEY_CHAIN.ladder
	if GameState.ladder_state == "placed":
		_place_leaning()
		return
	var off: Vector2 = l.get("offset", Vector2.ZERO)
	# solo: после смерти место во дворе ещё «занято» самой лестницей в журнале расстановщика (полировка демо 12 —
	# раньше лестница, которую несли, пропадала: второй раз расстановщик её не ставил)
	_ladder_node = _placer.place_node("ladder_carry", _cell(l.cell) + Vector3(off.x, 0.0, off.y), deg_to_rad(float(l.yaw)), self,
		{"no_shift": true, "solo": _ladder_spawned, "tag": "лестница во дворе"})
	if _ladder_node == null:
		push_warning("KeyChain: лестница во дворе не встала")
	_ladder_spawned = true


func _place_leaning() -> void:
	var l: Dictionary = D.KEY_CHAIN.ladder
	var side: Vector2i = QuarterBuilder.SIDE_DIRS[l.side]
	_ladder_node = _placer.place_node("ladder_leaning", place_point(), NAN, self,
		{"side": Vector3(side.x, 0.0, side.y), "no_shift": true, "door_ok": true, "tag": "лестница у обвала"})


## Куда ставят лестницу: середина клетки у стены (KEY_CHAIN.ladder.place).
func place_point() -> Vector3:
	return _cell(D.KEY_CHAIN.ladder.place)


## Поставленная лестница — подъём для героя (Player.ladders): низ у стены, наружу от стены, верх крыши.
func ladder_info() -> Dictionary:
	if _ladder_node == null or GameState.ladder_state != "placed":
		return {}
	var foot := _ladder_node.global_position
	var n: Vector3 = _ladder_node.global_basis * Vector3.FORWARD
	n.y = 0.0
	n = n.normalized()
	var top := _placer.world.floor_at(foot - n * 0.4 + Vector3.UP * 3.0, 2.0, 1.5)
	return {"foot": foot, "n": n, "top": top}


func _register_ladder() -> void:
	var li := ladder_info()
	if _player and not li.is_empty():
		_player.ladders = [li]


func _pick_ladder() -> void:
	_ladder_node.queue_free()
	_ladder_node = null
	AudioManager.play_3d("wood_clack", _player.global_position, {"db": -6.0, "pitch": 0.8})
	_player.set_carrying(true)
	_player.carry_speed = float(D.KEY_CHAIN.carry_speed)
	_carry_mesh = MeshInstance3D.new()
	_carry_mesh.name = "CarriedLadder"
	_carry_mesh.set_meta("placed_by", "held")
	_carry_mesh.mesh = PropLibrary.mesh("ladder_carry")
	_carry_mesh.material_override = PropLibrary.material_for("ladder_carry")
	_carry_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_carry_mesh)
	_carry_mesh.top_level = true
	_update_carry(0.0)


func _put_ladder() -> void:
	_carry_mesh.queue_free()
	_carry_mesh = null
	_player.set_carrying(false)
	GameState.ladder_state = "placed"
	_place_leaning()
	AudioManager.play_3d("wood_clack", place_point() + Vector3.UP * 2.0, {"db": -2.0, "pitch": 0.7})
	NoiseSystem.make_noise(place_point(), float(D.KEY_CHAIN.carry_noise), "impact", self)
	_register_ladder()
	_checkpoint("ladder", D.KEY_CHAIN.ladder.checkpoint)


## Лестница на левом плече: на ребре, передний конец чуть выше; пока идёт — скрежет и шум (KEY_CHAIN.carry_*).
func _update_carry(delta: float) -> void:
	if _carry_mesh == null:
		return
	var b := _player.global_basis.orthonormalized()
	var fwd := -b.z
	var left := -b.x
	var bob := sin(Time.get_ticks_msec() * 0.009) * 0.02 if _player.move_mode == Player.MoveMode.WALK else 0.0
	var shoulder := _player.global_position + Vector3.UP * (1.42 + bob) + left * 0.34
	var basis := b * Basis(Vector3.RIGHT, 0.18) * Basis(Vector3.BACK, PI * 0.5)
	var dir := basis * Vector3.FORWARD
	_carry_mesh.global_transform = Transform3D(basis, shoulder - dir * 2.4)
	var hv := Vector2(_player.velocity.x, _player.velocity.z).length()
	if hv > 0.3:
		_carry_t -= delta
		if _carry_t <= 0.0:
			_carry_t = float(D.KEY_CHAIN.carry_every)
			var at := _player.global_position + fwd * 1.0 + Vector3.UP * 0.2
			AudioManager.play_3d("ladder_drag", at)
			NoiseSystem.make_noise(at, float(D.KEY_CHAIN.carry_noise), "impact", self)
	else:
		_carry_t = minf(_carry_t, 0.2)


## Несёт ли герой лестницу (бросать нельзя — HeroHands).
func carrying() -> bool:
	return _carry_mesh != null


# ─── Решётка (застава) ───────────────────────────────────────────────────────

func _build_gate() -> void:
	var g: Dictionary = D.KEY_CHAIN.gate
	var q: QuarterBuilder = _lvl._quarter
	_gate_z = q.z0 + float(g.row)
	_gate_x = Vector2(q.x0 + float(g.from), q.x0 + float(g.to) + 1.0)
	_gate_y = q.ground[g.row]
	var hgt: float = g.height
	var half := (_gate_x.y - _gate_x.x) * 0.5
	for k in 2:
		var pivot := Node3D.new()
		pivot.name = "GateLeaf%d" % k
		add_child(pivot)
		var hinge_x := _gate_x.x if k == 0 else _gate_x.y
		pivot.position = Vector3(hinge_x, _gate_y, _gate_z)
		var sgn := 1.0 if k == 0 else -1.0
		var mi := MeshInstance3D.new()
		mi.mesh = _leaf_mesh(half - 0.02, hgt, sgn, k == 0)
		mi.material_override = PropLibrary.material()
		pivot.add_child(mi)
		var body := StaticBody3D.new()
		body.collision_layer = 1
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(half, hgt, 0.16)
		cs.shape = box
		cs.position = Vector3(sgn * half * 0.5, hgt * 0.5, 0.0)
		body.add_child(cs)
		pivot.add_child(body)
		_leaves.append(pivot)
		body.add_to_group("moving_doors")
		_gate_bodies.append(body)
	if GameState.gate_open:
		_open_gate(true)
	else:
		for i in range(GameState.locks_open, LOCK_HEIGHTS.size()):
			_spawn_lock(i)


## Створка: рама и частые прутья из тёмного дерева, железные полосы; у западной — цепь со скобой посередине.
func _leaf_mesh(w: float, hgt: float, sgn: float, chain: bool) -> ArrayMesh:
	var b := PropLibrary.PB.new()
	var cx := sgn * w * 0.5
	for y in [0.12, hgt * 0.5, hgt - 0.1]:
		b.box(Vector3(cx, y, 0.0), Vector3(w, 0.1, LEAF_T), PropLibrary.Tile.WOOD_DARK)
	for x in [0.05, w - 0.04]:
		b.box(Vector3(sgn * x, hgt * 0.5, 0.0), Vector3(0.09, hgt, LEAF_T + 0.01), PropLibrary.Tile.WOOD_DARK)
	var n := int(w / 0.16)
	for i in n:
		var x := 0.12 + (w - 0.2) * i / maxf(n - 1, 1)
		b.box(Vector3(sgn * x, hgt * 0.5 + 0.08, 0.0), Vector3(0.045, hgt + 0.16, 0.045), PropLibrary.Tile.WOOD)
	for y in [0.6, hgt - 0.6]:
		b.box(Vector3(cx, y, 0.045), Vector3(w, 0.05, 0.012), PropLibrary.Tile.IRON)
	if chain:
		# Цепь поперёк стыка створок (с южной стороны): звенья вниз от скобы, на них висят замки
		for i in 9:
			var y := 1.42 - i * 0.055
			b.box(Vector3(sgn * (w - 0.02), y, 0.07), Vector3(0.022 if i % 2 else 0.012, 0.05, 0.022 if i % 2 == 0 else 0.012),
				PropLibrary.Tile.IRON)
		b.box(Vector3(sgn * (w - 0.08), 1.45, 0.06), Vector3(0.14, 0.03, 0.03), PropLibrary.Tile.IRON)
	return b.commit()


func _lock_point(i: int) -> Vector3:
	return Vector3((_gate_x.x + _gate_x.y) * 0.5, _gate_y, _gate_z + 0.11)


func _spawn_lock(i: int) -> void:
	var off := Vector3(0.05 * (i - 1), 0.0, 0.0)
	var n := _placer.place_node("padlock", _lock_point(i) + off, 0.0, self,
		{"on": "over", "lift": LOCK_HEIGHTS[i] - 0.13, "no_shift": true, "tag": "замок заставы %d" % (i + 1)})
	_locks.append(n)


func _gate_text() -> String:
	if GameState.locks_open == 0:
		return "Заперто. Четыре замка."
	return "Осталось замков: %d" % (LOCK_HEIGHTS.size() - GameState.locks_open)


func _use_gate() -> void:
	var at := _lock_point(0) + Vector3.UP * 1.1
	if GameState.keys <= GameState.locks_open:
		AudioManager.play_3d("gate_rattle", at)
		NoiseSystem.make_noise(at, 6.0, "impact", self)
		return
	GameState.locks_open += 1
	var n: Node3D = _locks.pop_back() if not _locks.is_empty() else null
	if n:
		n.queue_free()
	AudioManager.play_3d("padlock_open", at)
	if GameState.locks_open >= LOCK_HEIGHTS.size():
		GameState.gate_open = true
		_open_gate(false)


func _open_gate(instant: bool) -> void:
	for body in _gate_bodies:
		body.collision_layer = 0
	for k in _leaves.size():
		var target := deg_to_rad(88.0 if k == 0 else -88.0)
		# Створки распахиваются на север, от героя
		if instant:
			_leaves[k].rotation.y = target
		else:
			var tw := create_tween()
			tw.tween_interval(0.35)
			tw.tween_property(_leaves[k], "rotation:y", target, 1.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if not instant:
		var at := Vector3((_gate_x.x + _gate_x.y) * 0.5, _gate_y + 1.2, _gate_z)
		AudioManager.play_3d("grille_open", at)
		NoiseSystem.make_noise(at, 10.0, "impact", self)


func gate_closed() -> bool:
	return not GameState.gate_open


# ─── ПКМ и подсказки ─────────────────────────────────────────────────────────

## Что сейчас можно сделать ПКМ: [действие, номер, текст подсказки] или [].
func _target() -> Array:
	if _player == null:
		return []
	var cam := _player.eye_camera()
	var eye := cam.global_position
	var look := -cam.global_basis.z
	if carrying():
		var pp := place_point()
		if Vector2(_player.global_position.x - pp.x, _player.global_position.z - pp.z).length() < float(D.KEY_CHAIN.ladder.place_radius):
			return ["put", 0, "ПКМ — поставить"]
		return ["carry", 0, ""]
	var extra: Array = _lvl._yard.target(eye, look)
	if not extra.is_empty():
		return extra
	# Дом с голосом использует обычную подсказку взаимодействия.
	extra = _lvl._voice.target(eye, look)
	if not extra.is_empty():
		return extra
	for i in 3:
		var n: Node3D = _key_nodes[i]
		if n and is_instance_valid(n) and _sees(eye, look, n.global_position + Vector3.UP * 0.02, REACH, REACH_ANGLE):
			return ["key", i, "ПКМ — взять"]
	if _ladder_node and GameState.ladder_state != "placed":
		var a := _ladder_node.global_position
		var b := a + _ladder_node.global_basis * Vector3(0, 0, -3.8)
		var p := Geometry3D.get_closest_point_to_segment(_player.global_position, a, b)
		if Vector2(p.x - _player.global_position.x, p.z - _player.global_position.z).length() < LADDER_REACH \
				and _sees(eye, look, p, 3.0, 40.0):
			return ["ladder", 0, "ПКМ — взять"]
	# Кувшин с крестом (полировка демо 12): ПКМ — качнулся, внутри звякнуло, «Запечатан.» — значит, разбить
	var jar := _marked_jar()
	if jar and _sees(eye, look, jar.global_position + Vector3.UP * 0.4, REACH + 0.3, 30.0):
		return ["jar", 0, ""]
	if gate_closed():
		var gc := Vector3((_gate_x.x + _gate_x.y) * 0.5, _gate_y + 1.1, _gate_z)
		if _player.global_position.z > _gate_z and _sees(eye, look, gc, GATE_REACH + 0.6, 40.0) \
				and absf(_player.global_position.z - _gate_z) < GATE_REACH:
			return ["gate", 0, _gate_text()]
	return []


func _sees(eye: Vector3, look: Vector3, p: Vector3, dist: float, angle: float) -> bool:
	var to := p - eye
	var d := to.length()
	return d < dist and (d < 0.3 or rad_to_deg(look.angle_to(to)) < angle)


## ПКМ (HeroHands.interact_hook): вернёт true, если нажатие ушло сюда.
func interact() -> bool:
	var t := _target()
	if t.is_empty():
		return false
	_reach_to(t)
	match t[0]:
		"voice":
			_lvl._voice.use(t[1])
		"yard":
			_lvl._yard.use(t[1])
		"key":
			_take_key(t[1])
		"ladder":
			_pick_ladder()
		"put":
			_put_ladder()
		"carry":
			pass   # с лестницей на плече руки заняты
		"gate":
			_use_gate()
		"jar":
			_shake_jar()
	return true


## Левая рука тянется к тому, на что нажали (HeroHands.reach_for): ключ едет в ней, остального касается.
func _reach_to(t: Array) -> void:
	var h := _player.hands()
	if h == null:
		return
	match t[0]:
		"key":
			h.reach_for((_key_nodes[t[1]] as Node3D).global_position, _key_nodes[t[1]])
		"jar":
			h.reach_for(_marked_jar().global_position + Vector3.UP * 0.4)
		"gate":
			h.reach_for(_lock_point(0) + Vector3.UP * 1.1)
		"yard":
			if t[1] is String and t[1] == "handle":
				h.reach_for(_lvl._yard.handle.global_position, _lvl._yard.handle)
			else:
				h.reach_look()
		"voice", "ladder":
			h.reach_look()


## Кувшин с ключом (KEY_CHAIN.keys — "jar"), пока цел и ключ не взят.
func _marked_jar() -> PhysProp:
	if _phys == null:
		return null
	for i in 3:
		var e: Dictionary = D.KEY_CHAIN.keys[i]
		if not e.has("jar") or GameState.keys_taken[i] or _key_nodes[i] != null:
			continue
		for p in _phys.bodies:
			if is_instance_valid(p) and p.kind == e.jar:
				return p
	return null


## ПКМ по кувшину с крестом: он качается (pot_wobble), внутри звякает металл (ключ), подсказка «Запечатан.»
## Остальные кувшины на ПКМ не звенят (до них этот код не доходит).
func _shake_jar() -> void:
	var jar := _marked_jar()
	if jar == null or _shake_t > 0.0:
		return
	_shake_t = 0.9
	var at := jar.global_position + Vector3.UP * 0.35
	AudioManager.play_3d("pot_wobble", at, {"db": -8.0})
	NoiseSystem.make_noise(at, 1.5, "impact", self)
	get_tree().create_timer(0.12).timeout.connect(func() -> void: AudioManager.play_3d("key_in_jar", at))
	if not AudioManager.new_sounds:
		get_tree().create_timer(0.34).timeout.connect(func() -> void:
			AudioManager.play_3d("bolt_clank", at, {"db": -20.0, "pitch": 2.2}))
	# Качнуть видимый меш (тело не трогаем: кувшин не должен упасть от руки)
	var mi: Node3D = null
	for c in jar.get_children():
		if c is MeshInstance3D and not c is BlobShadow:
			mi = c
	if mi:
		var base := mi.rotation
		var tw := create_tween()
		for a: float in [0.09, -0.07, 0.045, -0.025, 0.0]:
			tw.tween_property(mi, "rotation", base + Vector3(a, 0.0, a * 0.4), 0.13).set_trans(Tween.TRANS_SINE)
	_message("Запечатан.", 2.2)


func _message(text: String, sec: float) -> void:
	_msg = text
	_msg_t = sec


func _process(delta: float) -> void:
	_update_carry(delta)
	var hidden := get_tree().paused or Awaken.busy or _player == null or _player.locked or Cutscenes.playing
	var t := [] if hidden else _target()
	_shake_t -= delta
	_msg_t -= delta
	if _player and _player.nook != "":
		_msg_t = 0
	_prompt.text = _msg if _msg_t > 0.0 and not hidden else ("" if t.is_empty() else String(t[2]))
	# Балки сгоревшего дома: выше земли на 2,5 м и внутри дома — только шагом
	if _player:
		var br: Array = D.KEY_CHAIN.burnt.rect
		var pp := _player.global_position
		var a := _cell(Vector2i(br[0], br[1]))
		var b := _cell(Vector2i(br[2], br[3]))
		_player.walk_only = pp.x > a.x - 0.6 and pp.x < b.x + 0.6 and pp.z > a.z - 0.6 and pp.z < b.z + 0.6 \
				and pp.y > a.y + 2.5
		# Балка скрипит под шагом (только звук, святой внизу его не слышит)
		_creak_t -= delta
		if _player.walk_only and not hidden and Vector2(_player.velocity.x, _player.velocity.z).length() > 0.3 \
				and _creak_t <= 0.0:
			_creak_t = randf_range(1.1, 2.6)
			AudioManager.play_3d("beam_creak", pp + Vector3.DOWN * 0.1)
	# Спуск с крыш: внизу у наружной лестницы — чекпойнт
	var ds: Dictionary = D.KEY_CHAIN.descent
	var dp := _cell(ds.cell)
	if not hidden and GameState.keys_taken[2] and GameState.current_checkpoint != "descent" \
			and Vector2(_player.global_position.x - dp.x, _player.global_position.z - dp.z).length() < float(ds.radius) \
			and absf(_player.global_position.y - dp.y) < 1.0:
		_checkpoint("descent", ds.checkpoint)


## После смерти (уровень _respawn, после возврата предметов с физикой): снятые замки остаются; ключи в кармане —
## обратно на места (_return_pocket_keys); лестница на плече — обратно во двор; ключ, выпавший из кувшина, но не
## взятый, — убрать (кувшин снова цел: снимок предметов с физикой или новый кувшин).
func on_respawn() -> void:
	if _carry_mesh:
		_carry_mesh.queue_free()
		_carry_mesh = null
		_player.set_carrying(false)
		_spawn_ladder()
	_return_pocket_keys()
	for i in 3:
		var e: Dictionary = D.KEY_CHAIN.keys[i]
		if e.has("jar") and not GameState.keys_taken[i] and _key_nodes[i] != null:
			var jar_alive := false
			for p in _phys.bodies:
				if is_instance_valid(p) and p.kind == e.jar:
					jar_alive = true
			if jar_alive:
				(_key_nodes[i] as Node).queue_free()
				_key_nodes[i] = null


## Ключи в кармане (найдены, но не в замке) — снова у мёртвых. Ничего не объясняется.
func _return_pocket_keys() -> void:
	var pocket: Array[int] = GameState.keys_order.slice(GameState.locks_open)
	if pocket.is_empty():
		return
	GameState.keys_order = GameState.keys_order.slice(0, GameState.locks_open)
	for i: int in pocket:
		GameState.keys_taken[i] = false
		GameState.keys -= 1
		if i == 3:
			_lvl._yard.restore_key()
			continue
		var e: Dictionary = D.KEY_CHAIN.keys[i]
		if e.has("jar"):
			_respawn_jar(String(e.jar))
		else:
			_spawn_key(i)


## Кувшин с ключом снова цел на своём месте (если снимок чекпойнта его не вернул): там, где его поставил расстановщик.
func _respawn_jar(kind: String) -> void:
	for p in _phys.bodies:
		if is_instance_valid(p) and p.kind == kind:
			return
	for e: Array in _lvl.get("_phys_spawns"):
		if e[0] == kind:
			_phys.spawn(e[0], e[1], e[2], true, "prop_placer")
			return
	push_warning("KeyChain: нет места кувшина %s" % kind)


## Отладка (панель 0): выдать все четыре ключа.
func debug_give_keys() -> void:
	for i in GameState.keys_taken.size():
		if not GameState.keys_taken[i]:
			GameState.keys_taken[i] = true
			GameState.keys += 1
			GameState.keys_order.append(i)
			if i == 3:
				_lvl._yard.key.hide()
			elif _key_nodes[i] != null:
				(_key_nodes[i] as Node).queue_free()
				_key_nodes[i] = null


## Отладка (панель 0, «К воротам»): ключи найдены, замки сняты, решётка открыта.
func debug_open() -> void:
	debug_give_keys()
	if GameState.gate_open:
		return
	GameState.locks_open = LOCK_HEIGHTS.size()
	GameState.gate_open = true
	for n in _locks:
		if n:
			n.queue_free()
	_locks.clear()
	_open_gate(true)
