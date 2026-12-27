class_name CampSaint
extends Saint
## Святой лагеря (уровень 2). Обычный святой (Saint) плюс две сцены: держит клип у креста (hold_clip), потом встаёт и
## уходит бродить (go_to_work); тащит тело спиной вперёд (start_drag) — услышал шум или задел героя: тело падает из рук.

## Тело выпало из рук или дотащил.
signal body_dropped

const DRAG_CLIP := "drag_body"

var dragging := false
## Тело: узел, где от него кисти (в осях святого: вперёд, м).
var _load: Node3D
var _load_yaw := 0.0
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


## Тащит load_node по path спиной вперёд, лицом к телу.
func start_drag(load_node: Node3D, load_yaw: float, path: Array[Vector3], pace: float) -> void:
	_load = load_node
	_load_yaw = load_yaw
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


func _on_noise(pos: Vector3, radius: float, source: String, maker: Object) -> void:
	if dragging and maker != self:
		if not _hears(pos, radius * hearing):
			return
		drop_body()
	super(pos, radius, source, maker)


func _physics_process(delta: float) -> void:
	if not dragging:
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
	_follow_load(delta)
	_update_sounds(delta)
	_report_threat()
	# Наткнулся на героя: бросает тело — и за ним
	if _player and not GameState.god_mode and not Awaken.busy and not _player.locked \
			and global_position.distance_to(_player.global_position) < 1.3:
		drop_body()
		hear(_player.global_position)


## Тело волочится следом: конец у кистей, остальное догоняет, как на верёвке.
func _follow_load(delta: float) -> void:
	var grip := global_position - global_basis.z * 0.75
	var tail := _load.global_position - grip
	tail.y = 0.0
	var dir := tail.normalized() if tail.length() > 0.05 else -global_basis.z
	var want := grip + dir * 0.85
	_load.global_position = Vector3(want.x, 0.0, want.z)
	_load.rotation.y = rotate_toward(_load.rotation.y, atan2(dir.x, dir.z) + _load_yaw, delta * 2.5)


## «Очнулся»: если ещё тащит — тащит дальше с того же места, иначе — как все.
func reset() -> void:
	if dragging:
		return
	super()
