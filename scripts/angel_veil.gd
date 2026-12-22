class_name AngelVeil
extends CanvasLayer
## Что герой видит и слышит рядом с ангелом (этап 6): ослепление (экран выгорает в белое, звон в ушах), ладонь на
## глазах (Пробел, Player.eye_cover) и «касание» — герой против воли рывками оборачивается, белый свет, чернота,
## пробуждение через Awaken. Рисуется под пост-эффектом (слой 0), шейдер — shaders/angel_veil.gdshader.

## Рывки, которыми голову тянет к ангелу: [доля поворота, за сколько с]. Герой сопротивляется — возвращается назад.
const PULL := [[0.24, 0.16], [0.10, 0.26], [0.48, 0.15], [0.32, 0.30], [0.76, 0.17], [0.62, 0.26], [1.0, 0.34]]
## Сколько белое держится перед чернотой, с.
const WHITE_HOLD := 0.55

var player: Player
var angel: Angel
var busy := false

var _lamp: OilLamp
var _rect: ColorRect
var _mat: ShaderMaterial
var _ring: AudioStreamPlayer
var _burn := 0.0
var _shake := 0.0


func _ready() -> void:
	layer = 0
	_rect = ColorRect.new()
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mat = ShaderMaterial.new()
	_mat.shader = preload("res://shaders/angel_veil.gdshader")
	_rect.material = _mat
	_rect.visible = false
	add_child(_rect)
	_ring = AudioStreamPlayer.new()
	_ring.bus = "Angel"
	_ring.volume_db = -60.0
	_ring.finished.connect(func() -> void: _ring.play())
	add_child(_ring)


func setup(p: Player, a: Angel) -> void:
	player = p
	angel = a
	player.can_cover_eyes = true
	angel.player = p
	# Тень героя лежит на слое, которого его камера не видит, — и движок не рисует саму тень. Здесь она нужна
	player.eye_camera().cull_mask |= 1 << (Player.HEAD_LAYER - 1)
	for l in player.find_children("*", "OilLamp", true, false):
		_lamp = l as OilLamp
	angel.touched.connect(_on_touched)
	angel.blinded.connect(_on_blinded)
	Awaken.blacked_out.connect(_on_blacked_out)


func _exit_tree() -> void:
	if Awaken.blacked_out.is_connected(_on_blacked_out):
		Awaken.blacked_out.disconnect(_on_blacked_out)


## Насколько сейчас бело (для тестов и отладки).
func burn() -> float:
	return maxf(_burn, angel.blind if angel else 0.0)


func _process(_delta: float) -> void:
	if player == null or angel == null:
		return
	var b := burn()
	var cover := player.eye_cover
	_rect.visible = b > 0.001 or cover > 0.001
	_mat.set_shader_parameter("burn", b)
	_mat.set_shader_parameter("cover", cover)
	var cam := player.eye_camera()
	var at := angel.eye_point()
	var uv := Vector2(0.5, 0.5)
	if not cam.is_position_behind(at):
		uv = cam.unproject_position(at) / get_viewport().get_visible_rect().size
	_mat.set_shader_parameter("eye_uv", uv.clamp(Vector2(-0.3, -0.3), Vector2(1.3, 1.3)))
	var dist := cam.global_position.distance_to(at)
	var reach := clampf(1.0 - dist / 16.0, 0.0, 1.0)
	_mat.set_shader_parameter("light", clampf(angel.white * (0.35 + reach), 0.0, 1.0))
	# Белый свет забивает светильник: иначе свою тень на полу не видно
	if _lamp:
		_lamp.outshone = 1.0 - 0.85 * angel.white * clampf(1.4 - dist / 14.0, 0.0, 1.0)
	# Звон в ушах: вплотную и вместе с ослеплением
	var near := clampf(1.0 - (dist - 1.5) / 4.0, 0.0, 1.0) * (0.0 if Awaken.busy and not busy else 1.0)
	var ring := maxf(b, near * 0.4)
	if ring > 0.01 and not _ring.playing and AudioManager.unlocked:
		_ring.stream = AudioManager.get_stream("ring_ears")
		_ring.play()
	_ring.volume_db = linear_to_db(maxf(ring, 0.001)) + 2.0
	if ring <= 0.01 and _ring.playing:
		_ring.stop()


func _on_blinded(p: Player) -> void:
	if busy:
		return
	busy = true
	p.set_locked(true)
	_burn = 1.0
	await _finish(p)


func _on_touched(p: Player) -> void:
	if busy or Awaken.busy:
		return
	busy = true
	p.set_locked(true)
	if p.hands():
		p.hands().drop_all()
	# Вблизи ангела воли нет: ладонь сама сползает с лица
	p.drop_cover()
	AudioManager.play_3d("grab", p.global_position + Vector3.UP * 1.5, {"db": 0.0})
	AudioManager.play_3d("angel_wings_near", angel.eye_point(), {"db": 2.0})
	var from := p.get_look()
	var cur := 0.0
	var whites := 0.0
	for i in PULL.size():
		var step: Array = PULL[i]
		var to: float = step[0]
		var t := 0.0
		var time: float = step[1]
		if i % 2 == 0:
			AudioManager.play_3d("cloth_rustle", angel.eye_point(), {"db": 8.0, "pitch": 0.5})
		if i == 4:
			angel.set_eye(Angel.Eye.OPEN)
			AudioManager.play_2d("choke")
		while t < time:
			await get_tree().process_frame
			if not is_instance_valid(p) or not is_inside_tree():
				return
			var dt := get_process_delta_time()
			t += dt
			var k := smoothstep(0.0, 1.0, clampf(t / time, 0.0, 1.0))
			var pull := lerpf(cur, to, k)
			var aim := p.look_at_angles(angel.eye_point())
			var tremor := Vector2(sin(t * 61.0), cos(t * 47.0)) * 0.014
			p.set_look(lerp_angle(from.x, aim.x, pull) + tremor.x, lerpf(from.y, aim.y, pull) + tremor.y)
			if i >= 4:
				angel.openness = move_toward(angel.openness, 1.0, dt / 0.5)
				angel.white = move_toward(angel.white, 1.0, dt / 0.5)
			if i == PULL.size() - 1:
				whites = k * k
				_burn = whites * 0.75
		cur = to
	var tw := create_tween()
	tw.tween_property(self, "_burn", 1.0, 0.28)
	await tw.finished
	await _finish(p)


## Белое — чернота — «очнулся».
func _finish(p: Player) -> void:
	AudioManager.play_2d("angel_burn")
	await get_tree().create_timer(WHITE_HOLD, false).timeout
	# За это время уровень могли сменить (панель 0)
	if is_instance_valid(p) and is_inside_tree():
		Awaken.pass_out(p)


func _on_blacked_out() -> void:
	_burn = 0.0
	busy = false
	if angel:
		angel.blind = 0.0
