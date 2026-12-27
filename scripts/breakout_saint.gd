class_name BreakoutSaint
extends Saint
## Святой прорыва (scripts/breakout.gd): сам не слышит, не смотрит и не ищет путь — место и скорость каждый кадр даёт
## сценарий (drive). Тело, голос погони, шаги и «схватил» — обычного святого. Пока не нужен — спит (rest).

var _driven := false
## Клип и скорость этого кадра; пусто — стоит (stand_clip).
var _run_clip := ""
var _run_speed := 0.0
var stand_clip := "idle_old"


## Спит: невидим, не считается, не звучит.
func rest() -> void:
	_driven = false
	visible = false
	stand_clip = "idle_old"
	_enter(State.SCENE, true)
	_voice("silent")
	character.position = Vector3.ZERO
	process_mode = Node.PROCESS_MODE_DISABLED


## Проснулся: в точке at, голос погони (или молча).
func wake_at(at: Vector3, yaw: float, voiced := true) -> void:
	process_mode = Node.PROCESS_MODE_INHERIT
	setup(at, yaw, [], State.SCENE)
	visible = true
	_driven = true
	_run_clip = ""
	_run_speed = 0.0
	_scene_anim = ""
	state = State.CHASE
	_voice("chase" if voiced else "silent")


## Место на этот кадр: точка, поворот, скорость (для клипа), клип.
func drive(at: Vector3, yaw: float, speed: float, clip := "run") -> void:
	global_position = at
	rotation.y = yaw
	velocity = Vector3.ZERO
	_run_speed = speed
	_run_clip = clip if speed > 0.15 else ""


func hush() -> void:
	_voice("silent")


## Схватил: дальше — обычная поимка (Awaken).
func seize() -> void:
	_driven = false
	_enter(State.CATCH)


func _on_noise(_pos: Vector3, _radius: float, _source: String, _maker: Object) -> void:
	pass


func _physics_process(delta: float) -> void:
	if not _driven or state == State.CATCH:
		if state == State.CATCH:
			super(delta)
		return
	_moving = _run_clip != ""
	_speed = _run_speed
	_walked += _run_speed * delta
	_update_twitch(delta)
	body.jerk = _twitch_w
	body.jerk_rot = _twitch_rot
	if _moving:
		body.walk(_run_clip, _run_speed)
	else:
		body.stand(stand_clip)
	_update_sounds(delta)
