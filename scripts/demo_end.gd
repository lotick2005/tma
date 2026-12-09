class_name DemoEnd
extends Node
## Конец демо у запертых ворот Антонии (этап 5б, CLAUDE.md §3 «Демо»; полировка демо 5 — чтобы было понятно):
##  1. управление отнимается, герой смотрит на створки и дёргает их GATE_TUGS раза: створка гремит (gate_rattle), засов
##     лязгает в скобе (bolt_clank), камера вздрагивает — заперто;
##  2. пауза PAUSE_TIME с, камера по-прежнему не своя (всё из глаз героя, без отъезда — полировка демо 12): герой
##     отшатывается на шаг, голова поворачивается к щели между стеной и скалой (завал,
##     отсвет за ним, тропа на север — GAP_LOOK доля TURN_TIME), потом медленно поднимается к краю скалы над ней; фон тьмы
##     приглушается на AMBIENCE_DUCK дБ, а из-за скалы ясно слышно (без окклюзии, громче фона): обряд (ritual_far),
##     напевы святых, треск огня (fire_crackle_far), удары молотка по одному (hammer_far, паузы HAMMER_PAUSE), крик
##     (scream_pain), стоны (groan_pain); над краем скалы — отсвет огня (glow), на последних CROSS_TIME с на его фоне
##     медленно поднимается тёмный силуэт креста, без деталей, балка скрипит под нагрузкой (wood_strain);
##  3. чернота и тишина (Master без звука, игра на паузе);
##  4. название, «Конец демо», через паузу — «Начать заново (ПКМ)»: GameState.reset_run() и уровень заново.
## Узел работает и на паузе (PROCESS_MODE_ALWAYS), таймеры — тоже.

## Рывков створки.
const GATE_TUGS := 3
const HAMMER_PAUSE := Vector2(1.5, 2.6)
## Пауза после рывков (поворот к скале, звуки, крест), с; поворот головы, с; крест поднимается последние CROSS_TIME с
## паузы (доделка «три ключа»: 4,5 с, начинает, когда голова уже поднялась к краю), потом стоит CROSS_HOLD с — и чернота.
const PAUSE_TIME := 10.6
const TURN_TIME := 4.6
const CROSS_TIME := 4.6
const CROSS_HOLD := 2.0
## Пауза между ударом молотка и криком, с (была 0,35 — крик сразу за ударом; теперь — тишина, потом крик).
const SCREAM_DELAY := 1.1
## Сколько раз скрипит балка, пока поднимается крест (wood_strain).
const WOOD_STRAINS := 2
## Удар, после которого крик.
const SCREAM_AFTER := 2
## Насколько тише фон тьмы на время паузы, дБ; добавка к звукам из-за скалы, дБ (к реестру).
const AMBIENCE_DUCK := -10.0
const ROCK_DB := 6.0
## Крест: ширина перекладины, высота, толщина, м; насколько выходит над краем скалы в конце, м (перекладина — на 0,74
## высоты: над краем); дальше края на, м. Чёрный силуэт без деталей.
const CROSS_SIZE := Vector3(1.9, 4.4, 0.22)
const CROSS_RISE := 3.2
const CROSS_BEHIND := 3.5
## Над краем крест виден не меньше чем под этим углом, градусы (размер растёт с расстоянием до края).
const CROSS_MIN_ANGLE := 9.0
## Крест на скале: к северу от стены ворот, м (полировка демо 12: скала 10,4 м ниже стены ворот 12 м — из-за стены край
## скалы к северу не виден, поэтому крест — на краю скалы рядом со щелью, чуть южнее стены: минус — к югу); предел
## наклона расчёта и масштаба
const CROSS_NORTH := -2.0
const CROSS_MAX_PITCH := 79.0
const CROSS_MAX_K := 1.0
## Крест на скале виден над краем не меньше чем под этим углом, °
const CROSS_ROCK_ANGLE := 18.0
## Высота низкой стенки по краю скалы, м (data: ANTONIA.low_wall) — коробка скалы в _boxes выше верха скалы на неё
const D_LOW_WALL := 1.2
## Куда смотреть над щелью: от середины щели, м (−Z — на север, вдоль тропы; +X — край скалы над тропой).
const TRAIL_LOOK := Vector3(1.0, 0.0, 0.3)
## Отсвет — дальше края на, м; в сторону звука — не дальше EDGE_YAW градусов
## от перпендикуляра к стене (дальше край стены виден слишком круто вверх).
const GLOW_BEHIND := 9.0
## Куда смотрит голова в конце: доля CROSS_RISE над краем скалы (над краем — крест на фоне отсвета).
const VIEW_CROSS := 0.4
const EDGE_YAW := 35.0
## Сколько от поворота головы — сначала на щель с завалом (доля TURN_TIME), сколько секунд смотрит туда.
const GAP_LOOK := 0.45
const GAP_HOLD := 1.2
## Отшатнулся от ворот на, м, за, с (в начале паузы).
const STEP_BACK := 3.0
## Полировка демо 12 — без отъезда камеры: отшатнулся от створок на STEP_BACK м за STEP_BACK_TIME с (из проёма ворот
## на площадь), дальше только голова (камера в глазах).
const STEP_BACK_TIME := 2.0
## Отсвет огня за скалой: размер, м (ширина, высота), цвет и сила в конце.
const GLOW_SIZE := Vector2(22.0, 13.0)
const GLOW_COLOR := Color(1.0, 0.45, 0.16)
const GLOW_ALPHA := 0.55
## Отсвет больше видимой над краем части креста во столько раз (крест — силуэт на его фоне).
const GLOW_OVER_CROSS := 1.8

var _level: Node3D
var _player: Player
var _gate: Vector3
var _behind: Vector3
var _emitters: Array[SoundEmitter] = []
var _hammer_on := false
var _can_restart := false
var _layer: CanvasLayer
var _black: ColorRect
var _title: Label
var _sub: Label
var _again: Label
var _cross: Node3D
var _cross_from := Vector3.ZERO
var _cross_to := Vector3.ZERO
var _glow: MeshInstance3D
var _view_point := Vector3.ZERO
var _boxes: Array[AABB] = []
var _gap := Vector3.INF


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


## gate — середина створок у земли (со стороны героя), behind — откуда звук за скалой; boxes — коробки скалы,
## здания и башен Антонии и стены у ворот (край скалы на фоне неба).
func run(level: Node3D, player: Player, gate: Vector3, behind: Vector3, saints: Array, boxes: Array[AABB] = [],
		gap := Vector3.INF) -> void:
	_level = level
	_gap = gap
	_boxes = boxes
	_player = player
	_gate = gate
	_behind = behind
	player.set_locked(true)
	AudioManager.false_alarms_enabled = false
	# Святые замирают и замолкают: в конце никто не ловит
	for sn: Node in saints:
		if is_instance_valid(sn):
			sn.process_mode = Node.PROCESS_MODE_DISABLED
	_build_screen()
	# 1. Смотрит на створки, дёргает: заперто — створка гремит, засов лязгает в скобе
	await _turn_to(_gate + Vector3.UP * 1.3, 0.7)
	for i in GATE_TUGS:
		AudioManager.play_3d("gate_rattle", _gate + Vector3.UP * 1.2)
		# Засов бьёт в скобу вслед за рывком: створка подалась — и встала
		_delay(0.22, func() -> void: AudioManager.play_3d("bolt_clank", _gate + Vector3.UP * 1.1))
		await _jolt(0.8)
		await _wait(0.3 + 0.25 * i)
	await _wait(0.5)
	# 2. Пауза: фон тише, из-за скалы ясно слышно; голова сама медленно поворачивается к скале; над краем — отсвет
	AudioManager.duck_ambience(AMBIENCE_DUCK, 1.5)
	var rock := {"db": ROCK_DB, "occlude": false}
	_emitters.append(AudioManager.add_emitter("ritual_far", _level, _behind, rock))
	# Огонь за скалой: треск (отсвет над краем — тот же огонь)
	_emitters.append(AudioManager.add_emitter("fire_crackle_far", _level, _behind + Vector3(-3.0, 0.5, -2.0), rock))
	_emitters.append(AudioManager.add_emitter("saint_chant_01", _level, _behind + Vector3(2.5, 0.0, -3.0), {"db": ROCK_DB + 6.0, "occlude": false}))
	_emitters.append(AudioManager.add_emitter("saint_chant_02", _level, _behind + Vector3(-2.0, 0.5, 2.5), {"db": ROCK_DB + 6.0, "occlude": false}))
	_emitters.append(AudioManager.add_emitter("saint_chant_01", _level, _behind + Vector3(5.0, 0.0, 1.5), {"db": ROCK_DB + 3.0, "occlude": false}))
	_hammer_on = true
	_hammer_loop()
	# Отшатнулся на несколько шагов; куда смотреть — от того места, где остановится
	var away := Vector3(_player.global_position.x - _gate.x, 0.0, _player.global_position.z - _gate.z)
	away = away.normalized() if away.length() > 0.1 else Vector3.BACK
	var back := STEP_BACK
	_build_silhouette(_player.eye_camera().global_position + away * back)
	_step_back(away, back, STEP_BACK_TIME)
	_look_gap_then_edge()
	var tw := create_tween()
	tw.tween_method(func(a: float) -> void: _set_glow(a), 0.0, GLOW_ALPHA, 3.0)
	await _wait(PAUSE_TIME - CROSS_TIME)
	# Последние секунды: над краем скалы медленно поднимается тёмный крест
	_cross.visible = true
	# Крест поднимают: балка скрипит под нагрузкой, два раза за подъём
	for i in WOOD_STRAINS:
		_after(CROSS_TIME * i / WOOD_STRAINS + 0.1, func() -> void:
			AudioManager.play_3d("wood_strain", _behind + Vector3.UP * 2.0, {"db": ROCK_DB, "occlude": false}))
	var ct := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	ct.tween_property(_cross, "global_position", _cross_to, CROSS_TIME)
	await _wait(CROSS_TIME + CROSS_HOLD)
	_blackout()


## Удары молотка по одному, крик после SCREAM_AFTER-го, потом стоны — пока идёт пауза.
func _hammer_loop() -> void:
	await _wait(0.6)
	var hits := 0
	while _hammer_on:
		AudioManager.play_3d("hammer_far", _behind, {"db": ROCK_DB, "occlude": false})
		hits += 1
		if hits == SCREAM_AFTER:
			_after(SCREAM_DELAY, func() -> void: AudioManager.play_3d("scream_pain", _behind + Vector3.UP, {"db": ROCK_DB, "occlude": false}))
		elif hits > SCREAM_AFTER and hits % 2 == 0:
			_after(0.4, func() -> void: AudioManager.play_3d("groan_pain", _behind + Vector3.UP, {"db": ROCK_DB, "occlude": false}))
		await _wait(randf_range(HAMMER_PAUSE.x, HAMMER_PAUSE.y))


## Край скалы на фоне неба (Антония: скала, здание, башни — коробки уровня) в сторону звука, но не дальше EDGE_YAW от
## перпендикуляра к стене: луч из глаз поднимается, пока не уйдёт мимо всех коробок. Там отсвет огня и (спрятанный за
## краем) крест; крест — такого размера, чтобы над краем был виден под углом CROSS_ANGLE.
func _build_silhouette(eye: Vector3) -> void:
	if _gap != Vector3.INF and _boxes.size() >= 2:
		_build_rock_cross(eye)
		return
	var to := Vector3(_behind.x - eye.x, 0.0, _behind.z - eye.z).normalized()
	var yaw := clampf(atan2(-to.x, -to.z), -deg_to_rad(EDGE_YAW), deg_to_rad(EDGE_YAW))
	if _gap != Vector3.INF:
		# Над щелью: над обломанным концом стены, вдоль тропы на север (скала справа) — край там низкий, крест
		# встаёт над тропой, а не над башней в 50 м над головой
		var over := _gap + TRAIL_LOOK - eye
		yaw = atan2(-over.x, -over.z)
	var flat := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var edge_pitch := deg_to_rad(40.0)
	var r_wall := 20.0
	var prev := -1.0
	for i in 170:
		var p := deg_to_rad(i * 0.5)
		var dir := flat * cos(p) + Vector3.UP * sin(p)
		var hd := -1.0
		for box: AABB in _boxes:
			var hit: Variant = box.intersects_segment(eye, eye + dir * 300.0)
			if hit != null:
				var h := Vector2((hit as Vector3).x - eye.x, (hit as Vector3).z - eye.z).length()
				hd = h if hd < 0.0 else minf(hd, h)
		if hd < 0.0:
			edge_pitch = p
			r_wall = maxf(prev, 2.0)
			break
		prev = hd
	var d := r_wall + CROSS_BEHIND
	# Край неровный (зубцы, башни): основание креста — чуть выше найденного края
	var sky_y := eye.y + tan(edge_pitch + deg_to_rad(1.5)) * d
	# Край — силуэт крепости (скала, здание, башни) в десятках метров: на таком расстоянии крест в CROSS_RISE м над краем
	# виден не меньше чем под углом CROSS_MIN_ANGLE (иначе — чёрточка у края), т. е. как 5–6 м вблизи
	# Сколько метров над краем дают угол CROSS_MIN_ANGLE при взгляде снизу вверх (вертикаль сжимается с наклоном)
	var e := edge_pitch + deg_to_rad(1.5)
	var rise_m := d * (tan(minf(e + deg_to_rad(CROSS_MIN_ANGLE), deg_to_rad(84.0))) - tan(e))
	var k := maxf(1.0, rise_m / CROSS_RISE)
	# Голова смотрит на середину того, что выйдет над краем: край — ниже середины кадра, встающий крест — выше
	_view_point = eye + flat * d + Vector3.UP * (sky_y - eye.y + CROSS_RISE * k * VIEW_CROSS)
	# Крест: тёмный, без света и тумана — плоский силуэт
	var black := StandardMaterial3D.new()
	black.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	black.albedo_color = Color(0.015, 0.012, 0.012)
	_cross = Node3D.new()
	_cross.name = "CrossSilhouette"
	_level.add_child(_cross)
	var cs := CROSS_SIZE * k
	for part: Array in [[Vector3(cs.z, cs.y, cs.z), Vector3(0.0, cs.y * 0.5, 0.0)],
			[Vector3(cs.x, cs.z, cs.z), Vector3(0.0, cs.y * 0.74, 0.0)]]:
		var mi := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = part[0]
		mi.mesh = box
		mi.material_override = black
		mi.position = part[1]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_cross.add_child(mi)
	_cross_to = eye + flat * d + Vector3.UP * (sky_y - eye.y + (CROSS_RISE - CROSS_SIZE.y) * k)
	_cross_from = _cross_to - Vector3.UP * (CROSS_RISE + 0.4) * k
	_cross.global_transform = Transform3D(Basis(Vector3.UP, yaw), _cross_from)
	_cross.visible = false
	# Отсвет огня: тёплое пятно за краем стены (дальше креста), нижняя часть — за стеной
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.albedo_texture = _glow_texture()
	mat.albedo_color = Color(GLOW_COLOR, 0.0)
	_glow = MeshInstance3D.new()
	var quad := QuadMesh.new()
	var gk := (d + GLOW_BEHIND) / cos(edge_pitch) / 25.0
	var gd := d + GLOW_BEHIND
	# Крест — чёрный на чёрном небе: отсвет за ним (на том же луче из глаз, дальше) больше видимой над краем части
	var cross_mid := _cross_to + Vector3.UP * (CROSS_SIZE.y * k - CROSS_RISE * k * 0.5)
	var far := gd / maxf(d, 0.1)
	quad.size = (GLOW_SIZE * maxf(1.0, gk)).max(Vector2(cs.x, CROSS_RISE * k) * far * GLOW_OVER_CROSS)
	_glow.mesh = quad
	_glow.material_override = mat
	_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_level.add_child(_glow)
	_glow.global_position = eye + (cross_mid - eye) * far


## Крест на краю скалы над щелью (CLAUDE.md §3, конец демо): на верху скалы у западного края, в полосе между краем и
## стеной здания, в CROSS_NORTH м к северу от стены ворот. Снизу его закрывает сам край скалы; поднимаясь, он выходит
## над краем на CROSS_RISE м (не меньше CROSS_MIN_ANGLE по углу — иначе вырастает весь), перекладина — над краем.
## Позади — отсвет огня (мягкое пятно поверх всего): чёрный силуэт на тёплом пятне.
func _build_rock_cross(eye: Vector3) -> void:
	var rock: AABB = _boxes[0]
	var house_x: float = _boxes[1].position.x
	var edge_y := rock.end.y
	var base := Vector3(rock.position.x + (house_x - rock.position.x) * 0.45, edge_y, _gap.z - CROSS_NORTH)
	var to := base - eye
	var flat := Vector3(to.x, 0.0, to.z)
	var d := flat.length()
	flat /= maxf(d, 0.01)
	var yaw := atan2(-flat.x, -flat.z)
	# Видимый угол над краем: CROSS_RISE м на таком расстоянии — не меньше CROSS_MIN_ANGLE, иначе крест крупнее
	var e := atan2(edge_y - eye.y, d)
	var rise_m := d * tan(minf(e + deg_to_rad(CROSS_ROCK_ANGLE), deg_to_rad(CROSS_MAX_PITCH))) - (edge_y - eye.y)
	var k := clampf(rise_m / CROSS_RISE, 1.0, CROSS_MAX_K)
	# Полировка демо 12: за крестом теперь стена крепости (скала ниже), а её глубину psx-шейдер тянет к камере — крест
	# с проверкой глубины пропадал. Крест рисуется поверх всего, без тумана, а ниже края скалы (линия взгляда через
	# край — clip_y на месте креста) обрезается: он по-прежнему выходит из-за края.
	var d_edge := d * 0.9
	if flat.x > 0.01:
		d_edge = clampf((rock.position.x - eye.x) / flat.x, 0.5, d)
	# Край — верх скалы без низкой стенки по краю (стенка тонкая, у самой кромки)
	var rim_y := edge_y - float(D_LOW_WALL)
	var clip_y := rim_y + (rim_y - eye.y) * (d - d_edge) / maxf(d_edge, 0.5)
	var black := ShaderMaterial.new()
	black.shader = _cross_shader()
	black.set_shader_parameter("clip_y", clip_y)
	black.render_priority = 1
	_cross = Node3D.new()
	_cross.name = "CrossSilhouette"
	_level.add_child(_cross)
	var cs := CROSS_SIZE * k
	for part: Array in [[Vector3(cs.z, cs.y, cs.z), Vector3(0.0, cs.y * 0.5, 0.0)],
			[Vector3(cs.x, cs.z, cs.z), Vector3(0.0, cs.y * 0.74, 0.0)]]:
		var mi := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = part[0]
		mi.mesh = box
		mi.material_override = black
		mi.position = part[1]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_cross.add_child(mi)
	# Верх — на CROSS_RISE·k над краем; внизу целиком спрятан за краем
	_cross_to = base + Vector3.UP * (CROSS_RISE - CROSS_SIZE.y) * k
	_cross_from = base - Vector3.UP * (CROSS_SIZE.y * k + 0.5)
	_cross.global_transform = Transform3D(Basis(Vector3.UP, yaw), _cross_from)
	_cross.visible = false
	# Голова — на середину того, что выйдет над краем, чуть выше: край в нижней части кадра
	_view_point = base + Vector3.UP * CROSS_RISE * k * VIEW_CROSS
	# Отсвет огня за крестом: мягкое пятно лицом к герою, поверх всего (без глубины — стена здания и башня рядом его не
	# режут), края в ноль; крест рисуется поверх
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.no_depth_test = true
	mat.albedo_texture = _glow_texture()
	mat.albedo_color = Color(GLOW_COLOR, 0.0)
	_glow = MeshInstance3D.new()
	var quad := QuadMesh.new()
	# Полировка демо 12: отсвет шире и ниже — у самой кромки скалы, чтобы край читался силуэтом, а крест вставал из-за него
	quad.size = Vector2(maxf(cs.x * 4.5, 11.0), CROSS_RISE * k * 4.5)
	_glow.mesh = quad
	_glow.material_override = mat
	_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_level.add_child(_glow)
	_glow.global_position = Vector3(base.x, clip_y + CROSS_RISE * k * 0.3, base.z) + flat * 1.5


## Чёрный силуэт креста: без света и тумана, поверх всего, ниже clip_y (край скалы) не рисуется.
func _cross_shader() -> Shader:
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode unshaded, depth_test_disabled, fog_disabled, cull_disabled;
uniform float clip_y = 0.0;
varying float wy;
void vertex() { wy = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y; }
void fragment() {
	if (wy < clip_y) { discard; }
	ALBEDO = vec3(0.015, 0.012, 0.012);
}
"""
	return sh


## Отшатнулся от ворот: несколько медленных шагов назад (от створок), со звуком шагов.
func _step_back(away: Vector3, dist: float, time: float) -> void:
	var from := _player.global_position
	var tw := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_method(func(k: float) -> void:
		if is_instance_valid(_player):
			_player.global_position = from + away * dist * k, 0.0, 1.0, time)
	var n := maxi(int(dist / 0.7), 1)
	for i in n:
		await _wait(time / n)
		if is_instance_valid(_player):
			_player.footstep.emit(Player.MoveMode.WALK)


func _set_glow(a: float) -> void:
	if _glow:
		(_glow.material_override as StandardMaterial3D).albedo_color = Color(GLOW_COLOR, a)


## Мягкое пятно 32×32: ярче в середине, к краям в ноль.
func _glow_texture() -> ImageTexture:
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 32:
			var r := Vector2((x - 15.5) / 15.5, (y - 15.5) / 15.5).length()
			var k := clampf(1.0 - r, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, k * k))
	return ImageTexture.create_from_image(img)


func _delay(t: float, f: Callable) -> void:
	await _wait(t)
	f.call()


## В _input, а не в _unhandled_input (полировка демо 12): клик мыши раньше доходит до GUI — любой Control под курсором
## (панель паузы, подсказки) его съедал, и «Начать заново (ПКМ)» не срабатывало.
func _input(event: InputEvent) -> void:
	if not _can_restart:
		return
	var rmb := event is InputEventMouseButton and (event as InputEventMouseButton).pressed \
			and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_RIGHT
	if rmb or event.is_action_pressed("interact"):
		_can_restart = false
		get_viewport().set_input_as_handled()
		_restart()


# ─── Чернота и титр ──────────────────────────────────────────────────────────

func _blackout() -> void:
	_hammer_on = false
	_black.color.a = 1.0
	if _cross:
		_cross.queue_free()
	if _glow:
		_glow.queue_free()
	# Тишина сразу: вся игра без звука и на паузе
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Master"), true)
	get_tree().paused = true
	await _wait(2.5)
	for em in _emitters:
		if is_instance_valid(em):
			em.queue_free()
	_emitters.clear()
	AudioManager.stop_one_shots()
	AudioManager.duck_ambience(0.0, 0.01)
	await _fade(_title, 2.0)
	await _wait(1.0)
	await _fade(_sub, 1.2)
	await _wait(3.0)
	await _fade(_again, 1.0)
	_can_restart = true


func _restart() -> void:
	GameState.reset_run()
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Master"), false)
	get_tree().paused = false
	get_tree().reload_current_scene()


# ─── Помощники ───────────────────────────────────────────────────────────────

## Плавно повернуть взгляд на точку за time секунд (с замедлением в начале и в конце).
func _turn_to(point: Vector3, time: float) -> void:
	var from := _player.get_look()
	var to := _player.look_at_angles(point)
	var tw := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_method(func(t: float) -> void:
		if is_instance_valid(_player):
			_player.set_look(lerp_angle(from.x, to.x, t), lerpf(from.y, to.y, t)), 0.0, 1.0, time)
	await tw.finished


## Сначала — на щель с завалом у земли (отсвет за ним), потом голова поднимается к краю скалы.
func _look_gap_then_edge() -> void:
	if _gap == Vector3.INF:
		await _turn_to(_view_point, TURN_TIME)
		return
	await _turn_to(_gap + Vector3.UP * 1.2, TURN_TIME * GAP_LOOK)
	await _wait(GAP_HOLD)
	await _turn_to(_view_point, TURN_TIME * (1.0 - GAP_LOOK))


## Рывки створки: камера мелко вздрагивает за time секунд.
func _jolt(time: float) -> void:
	var base := _player.get_look()
	var tw := create_tween()
	var n := 5
	for i in n:
		var k := 1.0 - float(i) / n
		var off := Vector2(randf_range(-0.012, 0.012), randf_range(0.01, 0.025)) * k
		tw.tween_method(func(o: Vector2) -> void: _player.set_look(base.x + o.x, base.y + o.y),
			Vector2.ZERO, off, time / n * 0.4)
		tw.tween_method(func(o: Vector2) -> void: _player.set_look(base.x + o.x, base.y + o.y),
			off, Vector2.ZERO, time / n * 0.6)
	await tw.finished


func _after(t: float, f: Callable) -> void:
	await _wait(t)
	if _hammer_on:
		f.call()


func _wait(t: float) -> void:
	await get_tree().create_timer(t, true).timeout


func _fade(node: Control, time: float) -> void:
	var tw := create_tween()
	tw.tween_property(node, "modulate:a", 1.0, time)
	await tw.finished


func _build_screen() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 11
	add_child(_layer)
	_black = ColorRect.new()
	_black.color = Color(0, 0, 0, 0)
	_black.set_anchors_preset(Control.PRESET_FULL_RECT)
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_black)
	_title = _line("ТЬМА ПО ВСЕЙ ЗЕМЛЕ", 92.0, UIFonts.TITLE_SIZE, UIFonts.BONE)
	# Название — Prata, цвет кости на чёрном (остальное — общий пиксельный шрифт)
	_title.add_theme_font_override("font", UIFonts.TITLE_FONT)
	_title.size.y = 32.0
	_sub = _line("Конец демо", 128.0, UIFonts.TEXT, Color(0.6, 0.56, 0.5))
	_again = _line("Начать заново (ПКМ)", 196.0, UIFonts.TEXT, Color(1.0, 0.8, 0.5))
	# Пока идёт конец, экран «Кликни, чтобы продолжить» не нужен (ПКМ работает и без захваченного курсора)
	for cts in get_tree().get_nodes_in_group("click_to_start"):
		cts.blocked = true


func _line(text: String, y: float, font_size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.position = Vector2(0.0, y)
	l.size = Vector2(320.0, 20.0)
	l.modulate.a = 0.0
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(l)
	return l
