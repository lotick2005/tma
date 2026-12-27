class_name Crucified
extends Node3D
## Сотник на кресте (уровень 2). Узел стоит на земле у основания столба, лицом (−Z) от столба; крест и гвозди — здесь же.
## Клипы — crucified* (data/scene_clips.gd); пока их нет, позу держит код (_own_pose): руки к перекладине, вес на руках,
## дыхание, крик, голова поднимается говорить, последний выдох. Модель — SceneClips.model("centurion").

const FEET := 0.85
const HANDS := Vector2(0.86, 2.45)

var character: CharacterModel
var dead := false
var _own_pose := false
var _screaming := 0.0
var _speak := 0.0
var _speak_on := false
var _die := 0.0
var _t := 0.0
var _rig: PoseRig
var _bones := []
var _once := 0.0


func _ready() -> void:
	character = CharacterModel.new()
	character.model = SceneClips.model("centurion")
	add_child(character)
	character.build()
	_own_pose = not SceneClips.has("crucified")
	if _own_pose:
		for b in ["Hips", "Spine", "Chest", "Neck", "Head", "LeftUpperArm", "RightUpperArm", "LeftLowerArm", "RightLowerArm",
				"LeftHand", "RightHand", "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot"]:
			_bones.append(b)
		_rig = PoseRig.new(character.skeleton, _bones)
		character.anim.stop()
	else:
		character.play("crucified", 0.0)
	_pose()


## Лицо — сюда смотрит камера и герой.
func head_point() -> Vector3:
	var sk := character.skeleton
	return sk.global_transform * (sk.get_bone_global_pose(sk.find_bone("Head")).origin + Vector3(0.0, 0.06, 0.05))


func feet_point() -> Vector3:
	return to_global(Vector3(0.0, FEET, -0.24))


func scream() -> void:
	if dead:
		return
	_screaming = 1.4
	if not _own_pose:
		character.play("crucified_scream", 0.08, 1.0, true)
		_once = 1.75


func speak(on: bool) -> void:
	_speak_on = on
	if not _own_pose and not dead:
		character.play("crucified_speak" if on else "crucified", 0.5)
		_once = 0.0


func die() -> void:
	dead = true
	_speak_on = false
	if not _own_pose:
		character.play("crucified_die", 0.4, 1.0, true)


func _process(delta: float) -> void:
	_t += delta
	if not _own_pose:
		if _once > 0.0:
			_once -= delta
			if _once <= 0.0 and not dead:
				character.play("crucified", 0.15)
		return
	_screaming = maxf(0.0, _screaming - delta)
	_speak = move_toward(_speak, 1.0 if _speak_on else 0.0, delta / 1.2)
	_die = move_toward(_die, 1.0 if dead else 0.0, delta / 3.2)
	_pose()


# ─── Поза кодом ──────────────────────────────────────────────────────────────

func _pose() -> void:
	if not _own_pose:
		return
	var sk := character.skeleton
	_rig.rest()
	var breath := sin(_t * 2.1) * (1.0 - _die)
	var pain := smoothstep(0.0, 0.35, _screaming)
	var sag := 0.03 + 0.012 * breath + 0.05 * smoothstep(0.35, 1.0, _die) - 0.04 * pain
	# Стопы — на своей высоте, колени чуть согнуты: таз опускается
	var ankle := sk.get_bone_global_rest(_rig.ids.LeftFoot).origin.y
	var root := FEET - ankle
	sk.set_bone_pose_position(_rig.ids.Hips, sk.get_bone_rest(_rig.ids.Hips).origin + Vector3(0.0, root - sag - 0.03, 0.02))
	_rig.turn("Spine", Vector3.RIGHT, 0.05 - 0.1 * pain)
	_rig.turn("Chest", Vector3.RIGHT, -0.05 + 0.03 * breath + 0.12 * _die)
	var bow := lerpf(0.62, 0.05, maxf(_speak * (0.92 + 0.08 * sin(_t * 5.3)), pain))
	bow = lerpf(bow, 0.95, smoothstep(0.15, 0.7, _die))
	_rig.turn("Neck", Vector3.RIGHT, bow * 0.45 - 0.35 * pain)
	_rig.turn("Head", Vector3.RIGHT, bow * 0.55 - 0.35 * pain)
	_rig.turn("Head", Vector3.UP, 0.18 * (1.0 - _speak))
	for side in ["Left", "Right"]:
		var sgn := 1.0 if side == "Left" else -1.0
		_rig.reach(side + "UpperArm", side + "LowerArm", side + "Hand", Vector3(HANDS.x * sgn, HANDS.y, 0.04), Vector3(0.0, -1.0, -0.4))
		_rig.reach(side + "UpperLeg", side + "LowerLeg", side + "Foot", Vector3(0.055 * sgn, FEET, 0.1), Vector3(0.12 * sgn, 0.0, 1.0))
		_rig.turn(side + "Foot", Vector3.RIGHT, 0.75)
