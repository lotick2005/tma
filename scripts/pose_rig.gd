class_name PoseRig
extends RefCounted
## Поза скелета кодом, когда клипа нет (Crucified, HeroProne): повернуть кость, дотянуть руку или ногу до точки.
## Всё — в осях модели (скелета): лицо — +Z, верх — +Y.

var sk: Skeleton3D
var ids := {}


func _init(skeleton: Skeleton3D, bones: Array) -> void:
	sk = skeleton
	for b: String in bones:
		ids[b] = sk.find_bone(b)


## Все кости — в позу покоя.
func rest() -> void:
	for i: int in ids.values():
		sk.set_bone_pose_rotation(i, sk.get_bone_rest(i).basis.get_rotation_quaternion())


func at(bone: String) -> Vector3:
	return sk.get_bone_global_pose(ids[bone]).origin


## Довернуть кость (вместе с тем, что на ней висит).
func turn(bone: String, axis: Vector3, angle: float) -> void:
	var i: int = ids[bone]
	var g := sk.get_bone_global_pose(i).basis.get_rotation_quaternion()
	var parent := sk.get_bone_parent(i)
	var pg := sk.get_bone_global_pose(parent).basis.get_rotation_quaternion() if parent >= 0 else Quaternion.IDENTITY
	sk.set_bone_pose_rotation(i, (pg.inverse() * Quaternion(axis, angle) * g).normalized())


## Повернуть кость так, чтобы направление from (к следующему суставу) стало to.
func aim(bone: String, from: Vector3, to: Vector3) -> void:
	var q := Quaternion(from.normalized(), to.normalized())
	if q.get_angle() > 0.0001:
		turn(bone, q.get_axis().normalized(), q.get_angle())


## Две кости (a → b → c): c — в точку to, сустав b — в сторону pole.
func reach(a: String, b: String, c: String, to: Vector3, pole: Vector3) -> void:
	var pa := at(a)
	var l1 := pa.distance_to(at(b))
	var l2 := at(b).distance_to(at(c))
	var d := to - pa
	var dist := clampf(d.length(), 0.05, l1 + l2 - 0.001)
	var dir := d.normalized()
	var side := (pole - dir * pole.dot(dir)).normalized()
	var x := (l1 * l1 - l2 * l2 + dist * dist) / (2.0 * dist)
	var knee := pa + dir * x + side * sqrt(maxf(0.0, l1 * l1 - x * x))
	aim(a, at(b) - pa, knee - pa)
	aim(b, at(c) - at(b), pa + dir * dist - at(b))
