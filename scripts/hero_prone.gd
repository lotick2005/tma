class_name HeroProne
extends CharacterModel
## Герой лежит ничком и подтягивается на руках (уровень 2, холм): тело позади камеры, в кадре — только руки.
## Ладони стоят на земле, пока тело ползёт мимо них; вперёд выносится то левая, то правая.

const BONES := ["Hips", "Neck", "Head", "LeftUpperArm", "RightUpperArm", "LeftLowerArm", "RightLowerArm", "LeftHand", "RightHand"]
## Куда ставит ладонь: вперёд от глаз и вбок, м; дуга выноса — на сколько поднимает.
const AHEAD := 0.56
const SIDE := 0.15
const LIFT := 0.07

var ground: Callable
var _rig: PoseRig
var _from := [Vector3.ZERO, Vector3.ZERO]
var _hand := [Vector3.ZERO, Vector3.ZERO]


func _init() -> void:
	model = "hero"


## eye — глаза, fwd — куда ползёт (единичный, по земле).
func setup(eye: Vector3, fwd: Vector3, ground_at: Callable) -> void:
	build()
	anim.stop()
	ground = ground_at
	_rig = PoseRig.new(skeleton, BONES)
	for i in 2:
		_hand[i] = _spot(i, eye, fwd, 0.3 + 0.12 * i)
		_from[i] = _hand[i]


func _spot(i: int, eye: Vector3, fwd: Vector3, ahead: float) -> Vector3:
	var right := fwd.cross(Vector3.UP)
	var p := eye + fwd * ahead + right * (SIDE if i == 1 else -SIDE)
	return ground.call(Vector2(p.x, p.z)) + Vector3.UP * 0.045


## reaching — какая рука выносится (0 — левая, −1 — обе стоят), k — 0…1.
func pose(eye: Vector3, fwd: Vector3, reaching: int, k: float) -> void:
	if reaching >= 0:
		if k <= 0.0:
			_from[reaching] = _hand[reaching]
		var to := _spot(reaching, eye, fwd, AHEAD)
		_hand[reaching] = (_from[reaching] as Vector3).lerp(to, smoothstep(0.0, 1.0, k)) + Vector3.UP * LIFT * sin(PI * k)
	global_rotation = Vector3(0.0, atan2(-fwd.x, -fwd.z), 0.0)
	_rig.rest()
	# Ничком: таз — лицом вниз, голова вперёд; руки — ладонями вниз, как в позе покоя
	_rig.turn("Hips", Vector3.RIGHT, PI * 0.5)
	skeleton.set_bone_pose_scale(_rig.ids["Head"], Vector3.ONE * 0.01)
	global_position += eye - Vector3.UP * 0.15 - skeleton.global_transform * _rig.at("Head")
	var inv := skeleton.global_transform.affine_inverse()
	for i in 2:
		var s: String = ["Left", "Right"][i]
		var out := 1.0 if i == 0 else -1.0
		_rig.turn(s + "UpperArm", Vector3.RIGHT, -PI * 0.5)
		_rig.reach(s + "UpperArm", s + "LowerArm", s + "Hand", inv * (_hand[i] as Vector3), Vector3(out, -0.25, 0.0))
		# Ладонь — плашмя
		var h: int = _rig.ids[s + "Hand"]
		var palm := skeleton.get_bone_global_pose(h).basis.y.normalized()
		_rig.aim(s + "Hand", palm, Vector3(palm.x * 0.5, -0.05, maxf(palm.z, 0.5)))
