class_name FootGround
extends RefCounted
## Высота под ступнёй. Коллизия лестниц — гладкий пандус, а видны ступени: строитель уровня записывает сюда каждый
## пандус и число ступеней (add), и на нём высота берётся по видимой ступени. В остальных местах — луч вниз.

## Пандусы: [низ, верх, половина ширины, сколько ступеней, номер нижней ступени (0 — вровень с низом, 1 — уже выше)].
static var _runs: Array = []


static func clear() -> void:
	_runs.clear()


static func add(from: Vector3, to: Vector3, width: float, count: int, first := 1) -> void:
	_runs.append([from, to, width * 0.5, count, first])


## Высота видимой поверхности под точкой p; base — уровень, на котором стоит хозяин: выше up или ниже down от него
## не ставит (стол, ящик, обрыв) — возвращает base.
static func height(space: PhysicsDirectSpaceState3D, p: Vector3, base: float, skip: Array[RID], up := 0.3, down := 0.6) -> float:
	var from := Vector3(p.x, base + 0.6, p.z)
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * (0.6 + down), 1, skip)
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		return base
	var y: float = hit.position.y
	if (hit.normal as Vector3).y < 0.9995:
		# Лестница: ступня впереди бывает и на две ступени выше
		y = _step(p, y)
		up = 0.55
	return y if y < base + up else base


static func _step(p: Vector3, y: float) -> float:
	for r: Array in _runs:
		var from: Vector3 = r[0]
		var along := (r[1] as Vector3) - from
		var rise := along.y
		along.y = 0.0
		var length := along.length()
		var dir := along / length
		var d := p - from
		d.y = 0.0
		var s := d.dot(dir) / length
		if s < 0.0 or s > 1.0 or absf(d.dot(dir.cross(Vector3.UP))) > r[2] or absf(from.y + rise * s - y) > 0.25:
			continue
		return from.y + rise * (floorf(minf(s, 0.9999) * r[3]) + r[4]) / r[3]
	return y
