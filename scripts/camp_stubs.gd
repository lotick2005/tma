class_name CampStubs
extends RefCounted
## Простые формы предметов лагеря (уровень 2, этап 8, часть 2), пока в реестре нет моделей: появился
## data/props_camp.gd с "model" у вида — эти формы больше не строятся (PropLibrary.mesh). Один атлас предметов.
## Размеры — по договору: палатка 3 × 3 × 2 м, вход к −Z; крест — столб 3,1 м, перекладина 1,9 м на высоте 2,45 м, лицом к +Z.

const T := PropLibrary.Tile
const KINDS := ["tent", "tent_closed", "tent_fallen", "tent_command", "cross", "hammer", "nail", "signum", "camp_altar", "anvil", "campfire"]


static func has(kind: String) -> bool:
	return kind in KINDS


static func mesh(kind: String) -> ArrayMesh:
	var b := PropLibrary.PB.new()
	match kind:
		"tent":
			_prism(b, 3.0, 3.0, 2.0)
			# Тёмный вход
			b.quad(Vector3(-0.02, 1.62, -1.505), Vector3(0.02, 1.62, -1.505), Vector3(-0.42, 0.02, -1.505), Vector3(0.42, 0.02, -1.505), T.SOOT)
		"tent_closed":
			_prism(b, 3.0, 3.0, 2.0)
			b.box(Vector3(0.0, 0.9, -1.51), Vector3(0.05, 1.75, 0.03), T.STRAW)
		"tent_fallen":
			_prism(b, 3.2, 3.2, 0.7)
		"tent_command":
			_prism(b, 4.4, 6.0, 2.8)
			b.quad(Vector3(0.6, 2.0, -3.005), Vector3(-0.6, 2.0, -3.005), Vector3(-0.75, 0.02, -3.005), Vector3(0.75, 0.02, -3.005), T.SOOT)
		"cross":
			b.box(Vector3(0.0, 1.55, 0.0), Vector3(0.17, 3.1, 0.17), T.WOOD_DARK)
			b.box(Vector3(0.0, 2.45, 0.0), Vector3(1.9, 0.15, 0.15), T.WOOD)
			b.box(Vector3(0.0, 0.78, 0.13), Vector3(0.22, 0.08, 0.16), T.WOOD)
		"hammer":
			b.box(Vector3(0.0, 0.17, 0.0), Vector3(0.035, 0.34, 0.035), T.WOOD)
			b.box(Vector3(0.0, 0.32, 0.0), Vector3(0.07, 0.08, 0.17), T.IRON)
		"nail":
			b.box(Vector3(0.0, 0.07, 0.0), Vector3(0.014, 0.14, 0.014), T.IRON)
			b.box(Vector3(0.0, 0.142, 0.0), Vector3(0.032, 0.008, 0.032), T.IRON)
		"signum":
			b.box(Vector3(0.0, 1.25, 0.0), Vector3(0.05, 2.5, 0.05), T.WOOD_DARK)
			b.box(Vector3(0.0, 2.2, 0.0), Vector3(0.5, 0.05, 0.05), T.METAL)
			b.box(Vector3(0.0, 1.9, -0.03), Vector3(0.42, 0.5, 0.015), T.CLOTH_RED)
			for y: float in [1.2, 1.42, 1.64]:
				b.lathe([Vector2(0.0, -0.02), Vector2(0.1, -0.02), Vector2(0.1, 0.02), Vector2(0.0, 0.02)], 8, T.METAL,
					Vector3(0.0, y, -0.04), Basis(Vector3.RIGHT, PI * 0.5))
		"camp_altar":
			b.box(Vector3(0.0, 0.07, 0.0), Vector3(0.5, 0.14, 0.5), T.STONE)
			b.box(Vector3(0.0, 0.5, 0.0), Vector3(0.38, 0.74, 0.38), T.STONE)
			b.box(Vector3(0.0, 0.93, 0.0), Vector3(0.5, 0.14, 0.5), T.STONE)
		"anvil":
			b.lathe([Vector2(0.0, 0.0), Vector2(0.22, 0.0), Vector2(0.2, 0.55), Vector2(0.0, 0.55)], 8, T.BARK)
			b.box(Vector3(0.0, 0.665, 0.0), Vector3(0.4, 0.23, 0.15), T.IRON)
		"campfire":
			# Круг камней, зола, поленья шалашом
			b.lathe([Vector2(0.0, 0.03), Vector2(0.4, 0.0)], 9, T.SOOT)
			for i in 9:
				var a := TAU * i / 9.0
				b.box(Vector3(cos(a) * 0.42, 0.07, sin(a) * 0.42), Vector3(0.2, 0.14 + 0.03 * (i % 3), 0.16), T.STONE, Basis(Vector3.UP, -a + 0.2 * (i % 2)))
			for i in 5:
				var a := TAU * i / 5.0 + 0.3
				var from := Vector3(cos(a) * 0.3, 0.05, sin(a) * 0.3)
				var to := Vector3(-cos(a) * 0.05, 0.36, -sin(a) * 0.05)
				b.box((from + to) * 0.5, Vector3(0.07, 0.07, from.distance_to(to)), T.SOOT if i % 2 else T.BARK,
					Basis.looking_at(to - from, Vector3.UP))
	return b.commit()


## Двускатная призма: конёк вдоль Z, скаты — к ±X, торцы закрыты.
static func _prism(b: PropLibrary.PB, w: float, d: float, h: float) -> void:
	var x := w * 0.5
	var z := d * 0.5
	var top := Vector3(0.0, h, 0.0)
	for i in 3:
		# Скаты — по три полосы: текстура не тянется на всю палатку
		var z0 := -z + d * i / 3.0
		var z1 := -z + d * (i + 1) / 3.0
		b.quad(top + Vector3(0, 0, z1), top + Vector3(0, 0, z0), Vector3(x, 0, z0), Vector3(x, 0, z1), T.SACK)
		b.quad(top + Vector3(0, 0, z0), top + Vector3(0, 0, z1), Vector3(-x, 0, z1), Vector3(-x, 0, z0), T.SACK)
	b.quad(top + Vector3(0.001, 0, -z), top + Vector3(-0.001, 0, -z), Vector3(-x, 0, -z), Vector3(x, 0, -z), T.SACK)
	b.quad(top + Vector3(-0.001, 0, z), top + Vector3(0.001, 0, z), Vector3(x, 0, z), Vector3(-x, 0, z), T.SACK)
	b.box(Vector3(0.0, h, 0.0), Vector3(0.05, 0.05, d + 0.3), T.WOOD_DARK)
