class_name CampSaint
extends Saint
## Святой лагеря (уровень 2). Обычный святой (Saint) плюс сцены: держит клип у креста (hold_clip), потом встаёт и уходит
## бродить (go_to_work); тащит тело спиной вперёд (start_drag) — услышал шум или задел героя: тело падает из рук; на рог
## идёт на плац и встаёт в строй (answer_call).

## Тело выпало из рук или дотащил.
signal body_dropped

const DRAG_CLIP := "drag_body"

var dragging := false
## Тело: узел, где от него кисти (в осях святого: вперёд, м).
var _load: Node3D
var _path: Array[Vector3] = []
var _path_i := 0
var _pace := 0.7


## Держать клип сцены (на коленях у креста). Своего пути, слуха и зрения нет.
func hold_clip(clip: String, voice := "scene") -> void:
	_enter(State.SCENE, true)
	_scene_anim = SceneClips.pick(clip)
	character.set_update_interval(0.0)
	body.stand(_scene_anim, true)
	_voice(voice)


func hush() -> void:
	_voice("silent")


## Клип замирает на последнем движении (слушает).
func freeze_clip() -> void:
	character.set_speed(0.0)


func clip_time() -> float:
	return character.anim.current_animation_position if character.anim.is_playing() else 0.0


## Встал с колен и пошёл по своим точкам; отсюда и дальше (после «очнулся») он просто ходит.
func go_to_work(points: Array[Vector3]) -> void:
	patrol = points.duplicate()
	home = points[0]
	character.set_speed(1.0)
	stand_and_leave()


## Сцену пропустили: сразу на месте, ходит.
func skip_to_work(points: Array[Vector3]) -> void:
	setup(points[0], rotation.y, points, State.WANDER)
	_patrol_i = mini(1, points.size() - 1)


## Тащит load_node по path спиной вперёд, лицом к телу. У тела в метаданных — где щиколотки и голова (в его осях).
func start_drag(load_node: Node3D, path: Array[Vector3], pace: float) -> void:
	_load = load_node
	_path = path
	_path_i = 1
	_pace = pace
	dragging = true
	_enter(State.SCENE, true)
	_scene_anim = ""
	global_position = path[0]
	var d := path[1] - path[0]
	rotation.y = atan2(d.x, d.z)
	_voice("normal")


## Выпустил тело: оно остаётся лежать, святой ходит у этого места.
func drop_body() -> void:
	if not dragging:
		return
	dragging = false
	AudioManager.play_3d("body_fall", _load.global_position, {"db": -4.0})
	start_state = State.WANDER
	_enter(State.WANDER, true)
	_timer = 1.2
	body_dropped.emit()


# ─── Сбор: рог на плацу ──────────────────────────────────────────────────────

## Пошёл на сбор и встал в строй. in_line — уже на месте.
var called := false
var in_line := false
## На коленях у ворот: на стук и шаги не оборачивается, только если подойти вплотную.
var deaf := false
## Чем занят на остановках (пусто — обычное) и лицом куда (рад).
var pause_anim := ""
var pause_yaw := 0.0
## Клип начать со случайного места: толпа не дышит в такт.
var scatter := false
## На коленях перед светом; в строю.
const KNEEL := ["kneel_light_a", "kneel_light_b", "kneel_light_c"]
const RANK := ["rank_stand_a", "rank_stand_b"]
## В строю и у ворот: ближе этого, м, — схватил.
const TOUCH := 1.05

var _slot := Vector3.ZERO
var _slot_yaw := 0.0
var _call_t := 0.0
var _march := 1.4


## Рог: замолчал, поднял голову; через wait с пошёл к своему месту at, лицом yaw.
func answer_call(at: Vector3, yaw: float, wait: float, speed: float) -> void:
	drop_body()
	called = true
	in_line = false
	deaf = false
	hold_ground = false
	_slot = at
	_slot_yaw = yaw
	_call_t = wait
	_march = speed
	_enter(State.PRAY, true)
	_voice("silent")
	_heard_times.clear()


## Уже в строю («очнулся» после сбора).
func stand_in_line() -> void:
	home = _slot
	home_yaw = _slot_yaw
	patrol.clear()
	start_state = State.PRAY
	pray_anim = _rank_clip()
	reset()
	in_line = true
	_voice("silent")


## Из строя — обратно к свету, с пением.
func dismiss(at: Vector3, yaw: float, speed: float) -> void:
	called = false
	in_line = false
	home = at
	home_yaw = yaw
	wander_speed = speed
	pray_anim = SceneClips.pick(KNEEL[get_index() % KNEEL.size()])
	deaf = true
	_returning = true
	_enter(State.PRAY, true)


func _rank_clip() -> String:
	return SceneClips.pick(RANK[get_index() % RANK.size()])


func _voice(mode: String) -> void:
	# В строю не поют
	super("silent" if called and mode in ["normal", "scene"] else mode)


func _update_call(delta: float) -> void:
	if _call_t > 0.0:
		_call_t -= delta
		body.mood = SaintBody.Mood.HEARD
		body.look_at = _slot + Vector3.UP * 1.6
		if _call_t <= 0.0:
			home = _slot
			home_yaw = _slot_yaw
			patrol.clear()
			start_state = State.PRAY
			pray_anim = _rank_clip()
			wander_speed = _march
			_returning = true
			_repath = true
		return
	if state != State.PRAY or _returning:
		in_line = false
		return
	# Последние полметра — точно на место
	var d := _slot - global_position
	d.y = 0.0
	if d.length() > 0.03:
		global_position += d.limit_length(delta * 0.5)
	in_line = d.length() < 0.5


func _look(delta: float) -> void:
	if not (deaf or called):
		super(delta)
		return
	# Стоит на молитве, идёт на рог или в строю: не смотрит по сторонам, но того, кто задел, хватает
	if _player == null or _player.locked or GameState.god_mode or Awaken.busy or state in [State.CATCH, State.SCENE]:
		return
	var to := _player.global_position - global_position
	if Vector2(to.x, to.z).length() < TOUCH and absf(to.y) < 0.8 and not _player.concealed_from(global_position):
		_enter(State.CATCH)


func _update_anim(speed: float) -> void:
	if pause_anim != "" and state == State.WANDER and not _moving and _timer > 0.9:
		body.reach_at = Vector3.INF
		body.look_at = Vector3.INF
		body.mood = SaintBody.Mood.SCENE
		_turn_to_yaw(pause_yaw, get_physics_process_delta_time())
		body.stand(pause_anim)
		return
	super(speed)
	if scatter and character.anim and character.anim.is_playing():
		scatter = false
		character.randomize_phase()


func _on_noise(pos: Vector3, radius: float, source: String, maker: Object) -> void:
	if deaf or (called and not in_line):
		return
	if in_line and (source != "step" or radius < 3.0 or global_position.distance_to(pos) > radius * 0.6):
		return
	if dragging and maker != self:
		if not _hears(pos, radius * hearing):
			return
		drop_body()
	super(pos, radius, source, maker)


func _physics_process(delta: float) -> void:
	if not dragging:
		if called:
			_update_call(delta)
			if _call_t > 0.0:
				_move(Vector3.ZERO, 0.0, delta)
				body.stand("idle_old")
				_update_sounds(delta)
				return
		super(delta)
		return
	var to := _path[_path_i]
	var d := Vector3(to.x - global_position.x, 0.0, to.z - global_position.z)
	if d.length() < 0.15:
		_path_i += 1
		if _path_i >= _path.size():
			drop_body()
			return
		to = _path[_path_i]
		d = Vector3(to.x - global_position.x, 0.0, to.z - global_position.z)
	# Лицом к телу, идёт спиной; тянет рывками
	rotation.y = rotate_toward(rotation.y, atan2(d.x, d.z), delta * 0.9)
	var pull := _pace * (1.0 + 0.35 * sin(Time.get_ticks_msec() * 0.0062))
	velocity = global_basis.z * pull + Vector3.DOWN * 2.0
	move_and_slide()
	_moving = true
	_walked += pull * delta
	body.mood = SaintBody.Mood.SCENE
	body.walk(SceneClips.pick(DRAG_CLIP), pull)
	_follow_load()
	_update_sounds(delta)
	_report_threat()
	# Наткнулся на героя: бросает тело — и за ним
	if _player and not GameState.god_mode and not Awaken.busy and not _player.locked \
			and global_position.distance_to(_player.global_position) < 1.3:
		drop_body()
		hear(_player.global_position)


## Тело волочится следом: щиколотки в кистях, голова догоняет, как на верёвке.
func _follow_load() -> void:
	var grip := body.grip_point()
	var feet: Vector3 = _load.get_meta("feet")
	var head: Vector3 = _load.get_meta("head")
	var tail := _load.global_transform * head - grip
	tail.y = 0.0
	var dir := tail.normalized() if tail.length() > 0.05 else -global_basis.z
	_load.rotation.y = atan2(dir.x, dir.z) - atan2(head.x - feet.x, head.z - feet.z)
	var at := grip - _load.global_basis * feet
	_load.global_position = Vector3(at.x, 0.0, at.z)


## «Очнулся»: если ещё тащит — тащит дальше с того же места, иначе — как все.
func reset() -> void:
	if dragging:
		return
	super()
