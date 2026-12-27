class_name CampProps
extends RefCounted
## Предметы лагеря, которые строит код (уровень 2). Один атлас с остальными (PropLibrary.Tile), «лицо» — к −Z, низ — на земле.
## Новый предмет: функция make_<вид>() здесь и строка в data/props_camp.gd.

const T := PropLibrary.Tile

static var _makers := {}


static func has(kind: String) -> bool:
	if _makers.is_empty():
		for md: Dictionary in (load("res://scripts/camp_props.gd") as Script).get_script_method_list():
			_makers[md.name] = true
	return _makers.has("make_" + kind)


static func mesh(kind: String) -> Mesh:
	return Callable(CampProps, "make_" + kind).call()


static func _pb() -> PropLibrary.PB:
	return PropLibrary.PB.new()


## Жердь от точки до точки.
static func _pole(b: PropLibrary.PB, from: Vector3, to: Vector3, w: float, tile: int) -> void:
	var d := to - from
	b.box((from + to) * 0.5, Vector3(w, w, d.length()), tile, Basis.looking_at(d, Vector3.UP if absf(d.normalized().y) < 0.95 else Vector3.RIGHT))


# ─── Плац ────────────────────────────────────────────────────────────────────

## Пара калиг, ровно, носками к −Z: подошва, задник, ремни.
static func make_boots() -> Mesh:
	var b := _pb()
	for x: float in [-0.075, 0.075]:
		b.box(Vector3(x, 0.018, 0.0), Vector3(0.1, 0.036, 0.28), T.WOOD_DARK)
		b.box(Vector3(x, 0.1, 0.085), Vector3(0.088, 0.13, 0.09), T.SACK)
		b.box(Vector3(x, 0.066, -0.005), Vector3(0.106, 0.06, 0.035), T.SACK)
		b.box(Vector3(x, 0.052, -0.085), Vector3(0.106, 0.045, 0.035), T.SACK)
	return b.commit()


## Рог (корну): труба кольцом, раструб смотрит вперёд через плечо, посередине — перекладина.
static func make_cornu() -> Mesh:
	var b := _pb()
	var n := 26
	var sides := 10
	var ring := func(k: float, i: int, thick := 0.0) -> Vector3:
		var a := lerpf(-0.42 * PI, 1.28 * PI, k)
		var out := Vector3(cos(a), sin(a), 0.0)
		var r := 0.015 + 0.03 * k + 0.13 * pow(maxf(k - 0.8, 0.0) / 0.2, 2.6) + thick
		var an := TAU * i / sides
		return out * 0.44 + Vector3(0.0, 0.5, 0.0) + (out * cos(an) + Vector3.BACK * sin(an)) * r
	for j in n:
		var k0 := float(j) / n
		var k1 := float(j + 1) / n
		for i in sides:
			b.quad(ring.call(k0, i + 1), ring.call(k0, i), ring.call(k1, i), ring.call(k1, i + 1), T.METAL, k1 > 0.8)
	# Кольца на трубе и край раструба
	for e: Array in [[0.02, 0.012], [0.3, 0.01], [0.56, 0.01], [0.79, 0.012], [0.985, 0.014]]:
		for i in sides:
			var k0: float = e[0] - 0.008
			var k1: float = e[0] + 0.015
			b.quad(ring.call(k0, i + 1, e[1]), ring.call(k0, i, e[1]), ring.call(k1, i, e[1]), ring.call(k1, i + 1, e[1]), T.METAL)
			b.quad(ring.call(k0, i + 1), ring.call(k0, i), ring.call(k0, i, e[1]), ring.call(k0, i + 1, e[1]), T.METAL, true)
			b.quad(ring.call(k1, i + 1, e[1]), ring.call(k1, i, e[1]), ring.call(k1, i), ring.call(k1, i + 1), T.METAL, true)
	_pole(b, Vector3(-0.36, 0.26, 0.0), Vector3(0.3, 0.8, 0.0), 0.026, T.WOOD_DARK)
	return b.commit()


## Козлы под рог.
static func make_cornu_stand() -> Mesh:
	var b := _pb()
	for x: float in [-0.34, 0.34]:
		_pole(b, Vector3(x, 0.0, -0.26), Vector3(x, 1.0, 0.0), 0.05, T.WOOD_DARK)
		_pole(b, Vector3(x, 0.0, 0.26), Vector3(x, 1.0, 0.0), 0.05, T.WOOD_DARK)
	b.box(Vector3(0.0, 1.0, 0.0), Vector3(0.86, 0.05, 0.05), T.WOOD)
	return b.commit()


## Складной табурет командира.
static func make_sella() -> Mesh:
	var b := _pb()
	for z: float in [-0.2, 0.2]:
		_pole(b, Vector3(-0.24, 0.0, z), Vector3(0.24, 0.46, z), 0.035, T.METAL)
		_pole(b, Vector3(0.24, 0.0, z), Vector3(-0.24, 0.46, z), 0.035, T.METAL)
	b.box(Vector3(0.0, 0.48, 0.0), Vector3(0.54, 0.04, 0.46), T.CLOTH_RED)
	return b.commit()


## Вексиллум: полотнище на перекладине древка.
static func make_vexillum() -> Mesh:
	var b := _pb()
	b.box(Vector3(0.0, 1.35, 0.0), Vector3(0.045, 2.7, 0.045), T.WOOD_DARK)
	b.box(Vector3(0.0, 2.45, -0.03), Vector3(0.78, 0.04, 0.04), T.METAL)
	b.lathe([Vector2(0.0, 0.0), Vector2(0.05, 0.05), Vector2(0.0, 0.2)], 4, T.METAL, Vector3(0.0, 2.7, 0.0))
	var last := []
	for x in 5:
		var col := []
		for y in 5:
			var drop := 0.72 * y / 4.0 + (0.06 * (x % 2) if y == 4 else 0.0)
			col.append(Vector3(-0.34 + 0.17 * x, 2.43 - drop, -0.06 + 0.03 * sin(x * 2.2 + y * 0.7)))
		if x > 0:
			for y in 4:
				b.quad(last[y], col[y], col[y + 1], last[y + 1], T.CLOTH_OCHRE if y == 3 else T.CLOTH_RED, true)
		last = col
	return b.commit()


## Стойка с пилумами: козлы и шесть копий, прислонённых с двух сторон.
static func make_pila_rack() -> Mesh:
	var b := _pb()
	for x: float in [-0.75, 0.75]:
		_pole(b, Vector3(x, 0.0, -0.34), Vector3(x, 1.25, 0.0), 0.06, T.WOOD_DARK)
		_pole(b, Vector3(x, 0.0, 0.34), Vector3(x, 1.25, 0.0), 0.06, T.WOOD_DARK)
	b.box(Vector3(0.0, 1.25, 0.0), Vector3(1.62, 0.06, 0.06), T.WOOD_DARK)
	for i in 6:
		var x := -0.6 + i * 0.235
		var side := 1.0 if i % 2 else -1.0
		if i == 3:
			continue
		var foot := Vector3(x, 0.0, 0.36 * side)
		var tip := Vector3(x + 0.03, 2.0, -0.2 * side)
		var mid := foot.lerp(tip, 0.66)
		_pole(b, foot, mid, 0.032, T.WOOD)
		_pole(b, mid, tip, 0.014, T.IRON)
		b.box(tip, Vector3(0.03, 0.1, 0.016), T.IRON)
	return b.commit()


## Факел на столбе: железная корзина с огнём (огонь — в реестре).
static func make_torch_post() -> Mesh:
	var b := _pb()
	b.box(Vector3(0.0, 1.0, 0.0), Vector3(0.11, 2.0, 0.11), T.WOOD_DARK)
	b.lathe([Vector2(0.05, 0.0), Vector2(0.16, 0.06), Vector2(0.19, 0.24), Vector2(0.17, 0.24), Vector2(0.0, 0.1)], 7, T.IRON, Vector3(0.0, 2.0, 0.0))
	for i in 4:
		var a := TAU * i / 4.0 + 0.4
		_pole(b, Vector3(cos(a) * 0.1, 2.12, sin(a) * 0.1), Vector3(-cos(a) * 0.03, 2.38, -sin(a) * 0.03), 0.05, T.SOOT)
	return b.commit()


# ─── Казарма, лечебница ──────────────────────────────────────────────────────

## Двухъярусная койка: вдоль Z, изголовье к −Z.
static func make_bunk() -> Mesh:
	var b := _pb()
	for x: float in [-0.4, 0.4]:
		for z: float in [-0.95, 0.95]:
			b.box(Vector3(x, 0.85, z), Vector3(0.07, 1.7, 0.07), T.WOOD_DARK)
	for y: float in [0.42, 1.28]:
		for x: float in [-0.4, 0.4]:
			b.box(Vector3(x, y - 0.05, 0.0), Vector3(0.05, 0.1, 1.85), T.WOOD_DARK)
		b.box(Vector3(0.0, y - 0.02, 0.0), Vector3(0.76, 0.03, 1.85), T.WOOD)
		b.box(Vector3(0.0, y + 0.05, 0.0), Vector3(0.74, 0.1, 1.8), T.SACK)
		b.box(Vector3(0.02, y + 0.12, -0.72), Vector3(0.5, 0.08, 0.26), T.LINEN)
	b.box(Vector3(0.03, 0.53, 0.35), Vector3(0.76, 0.05, 1.0), T.CLOTH_RED, Basis(Vector3.UP, 0.05))
	b.box(Vector3(-0.05, 1.4, 0.55), Vector3(0.6, 0.09, 0.5), T.CLOTH_OCHRE, Basis(Vector3.UP, 0.2))
	return b.commit()


## Койка лечебницы: рама с ремнями, тюфяк, сбитая простыня в пятнах.
static func make_cot() -> Mesh:
	var b := _pb()
	for x: float in [-0.36, 0.36]:
		b.box(Vector3(x, 0.3, 0.0), Vector3(0.05, 0.07, 1.9), T.WOOD_DARK)
		for z: float in [-0.88, 0.88]:
			b.box(Vector3(x, 0.17, z), Vector3(0.06, 0.34, 0.06), T.WOOD_DARK)
	b.box(Vector3(0.0, 0.36, 0.0), Vector3(0.72, 0.08, 1.84), T.SACK)
	b.box(Vector3(0.04, 0.41, 0.2), Vector3(0.74, 0.03, 1.1), T.LINEN, Basis(Vector3.UP, 0.09))
	b.box(Vector3(0.05, 0.43, -0.1), Vector3(0.34, 0.012, 0.42), T.BLOOD_DARK, Basis(Vector3.UP, 0.4))
	b.box(Vector3(0.0, 0.43, -0.74), Vector3(0.48, 0.08, 0.26), T.LINEN)
	return b.commit()


## Подстилка с валиком под голову: вдоль Z, голова к −Z.
static func make_pallet() -> Mesh:
	var b := _pb()
	b.box(Vector3(0.0, 0.04, 0.0), Vector3(0.78, 0.08, 1.95), T.SACK)
	b.box(Vector3(0.0, 0.085, 0.0), Vector3(0.74, 0.012, 1.9), T.LINEN)
	b.box(Vector3(0.0, 0.11, -0.8), Vector3(0.46, 0.07, 0.24), T.LINEN)
	return b.commit()


## Одеяло на лежащем: от груди до щиколоток, края подвёрнуты; ступни и голова открыты. Голова — к −Z.
static func make_blanket() -> Mesh:
	return _blanket(T.CLOTH_RED)


static func make_blanket_white() -> Mesh:
	return _blanket(T.LINEN)


static func _blanket(tile: int) -> Mesh:
	var b := _pb()
	var secs := [[-0.5, 0.25], [-0.42, 0.31], [-0.1, 0.3], [0.25, 0.25], [0.6, 0.2], [0.74, 0.17]]
	var across := [-0.36, -0.3, -0.16, 0.0, 0.16, 0.3, 0.36]
	var lift := [0.0, 0.62, 0.95, 1.0, 0.95, 0.62, 0.0]
	var rows := []
	for i in secs.size():
		var row := []
		for k in across.size():
			row.append(Vector3(across[k], 0.075 + float(secs[i][1]) * float(lift[k]), secs[i][0]))
		rows.append(row)
	for i in rows.size() - 1:
		for k in across.size() - 1:
			b.quad(rows[i][k], rows[i][k + 1], rows[i + 1][k + 1], rows[i + 1][k], T.CLOTH_OCHRE if i == 0 and tile == T.CLOTH_RED else tile, true)
	return b.commit()


## Кожаный свёрток с инструментами лекаря.
static func make_medic_tools() -> Mesh:
	var b := _pb()
	b.box(Vector3(0.0, 0.008, 0.0), Vector3(0.42, 0.016, 0.26), T.BARK)
	for i in 7:
		var l := [0.2, 0.17, 0.22, 0.15, 0.2, 0.18, 0.21][i] as float
		b.box(Vector3(-0.17 + i * 0.056, 0.022, 0.0), Vector3(0.012, 0.01, l), T.IRON)
		b.box(Vector3(-0.17 + i * 0.056, 0.022, -l * 0.5 - 0.012), Vector3(0.022, 0.01, 0.03), T.IRON)
	b.box(Vector3(0.06, 0.018, 0.03), Vector3(0.1, 0.006, 0.12), T.BLOOD_DARK)
	return b.commit()


## Скатки полотна.
static func make_bandages() -> Mesh:
	var b := _pb()
	for e: Array in [[0.0, 0.0, 0.0], [0.13, 0.03, 0.7], [0.06, 0.13, 1.9]]:
		b.lathe([Vector2(0.0, -0.05), Vector2(0.05, -0.05), Vector2(0.05, 0.05), Vector2(0.0, 0.05)], 7, T.LINEN, Vector3(e[0], 0.05, e[1]),
			Basis(Vector3.UP, e[2]) * Basis(Vector3.BACK, PI * 0.5))
	b.box(Vector3(-0.12, 0.006, 0.05), Vector3(0.24, 0.012, 0.08), T.LINEN, Basis(Vector3.UP, 0.3))
	return b.commit()


# ─── Харчевня, лупанар ───────────────────────────────────────────────────────

## Прилавок харчевни: кладка, в плиту вмазаны три корчаги. Лицо — к −Z.
static func make_bar_counter() -> Mesh:
	var b := _pb()
	b.box(Vector3(0.0, 0.43, 0.0), Vector3(2.3, 0.86, 0.52), T.STONE)
	for i in 3:
		b.box(Vector3(-0.77 + i * 0.77, 0.42, -0.265), Vector3(0.62, 0.62, 0.012), T.CLOTH_FADED)
	b.box(Vector3(0.0, 0.9, 0.0), Vector3(2.4, 0.08, 0.62), T.STONE)
	for i in 3:
		var c := Vector3(-0.8 + i * 0.62, 0.94, 0.02)
		b.lathe([Vector2(0.21, 0.0), Vector2(0.21, 0.035), Vector2(0.15, 0.035), Vector2(0.14, 0.0)], 9, T.CLAY, c)
		b.lathe([Vector2(0.15, 0.012), Vector2(0.0, 0.004)], 9, T.SOOT, c)
	return b.commit()


## Дощечка с ценами на стене.
static func make_price_board() -> Mesh:
	var b := _pb()
	b.box(Vector3(0.0, 1.5, -0.02), Vector3(0.62, 0.46, 0.035), T.WOOD)
	b.box(Vector3(0.0, 1.74, -0.025), Vector3(0.68, 0.03, 0.05), T.WOOD_DARK)
	for i in 4:
		b.box(Vector3(-0.03 + 0.02 * (i % 2), 1.63 - 0.09 * i, -0.04), Vector3(0.4 - 0.05 * (i % 3), 0.018, 0.004), T.SOOT)
	return b.commit()


## Занавеска в проёме — тёмно-красная, сомкнута; кольца на жерди.
static func make_curtain_red() -> Mesh:
	var b := _pb()
	b.box(Vector3(0.0, 1.99, 0.0), Vector3(1.0, 0.035, 0.035), T.WOOD_DARK)
	var last := []
	for x in 15:
		var u := x / 14.0
		var col := []
		for t: float in [0.0, 0.3, 0.62, 0.9, 1.0]:
			col.append(Vector3(lerpf(-0.46, 0.46, u), 1.98 - 1.9 * t, sin(x * 1.75) * (0.022 + 0.03 * t)))
		if x > 0:
			for y in 4:
				b.quad(last[y], col[y], col[y + 1], last[y + 1], T.CLOTH_OCHRE if y == 3 else T.CLOTH_RED, true)
		last = col
	return PropLibrary._wind_mesh(b, 1.98)


## Светильник над дверью в красной глиняной чашке.
static func make_lamp_red() -> Mesh:
	var b := _pb()
	b.box(Vector3(0.0, 2.12, -0.12), Vector3(0.04, 0.04, 0.26), T.IRON)
	b.box(Vector3(0.0, 2.02, -0.24), Vector3(0.012, 0.2, 0.012), T.IRON)
	b.lathe([Vector2(0.0, 0.0), Vector2(0.07, 0.0), Vector2(0.1, 0.07), Vector2(0.085, 0.13), Vector2(0.07, 0.13)], 7, T.CLOTH_RED, Vector3(0.0, 1.84, -0.24))
	return b.commit()


## Бронзовое зеркальце на ручке.
static func make_mirror() -> Mesh:
	var b := _pb()
	b.lathe([Vector2(0.0, 0.0), Vector2(0.075, 0.0), Vector2(0.075, 0.012), Vector2(0.0, 0.012)], 9, T.METAL)
	b.box(Vector3(0.0, 0.008, 0.12), Vector3(0.018, 0.012, 0.12), T.METAL)
	return b.commit()


## Пелены, сложенные ровно, край к краю.
static func make_shroud_folded() -> Mesh:
	var b := _pb()
	for i in 3:
		b.box(Vector3(0.0, 0.022 + 0.042 * i, 0.0), Vector3(0.36 - 0.012 * i, 0.038, 0.26 - 0.01 * i), T.SHROUD)
	return b.commit()


# ─── Штаб, двор ──────────────────────────────────────────────────────────────

## Полка со свитками у стены.
static func make_scroll_rack() -> Mesh:
	var b := _pb()
	for x: float in [-0.5, 0.0, 0.5]:
		b.box(Vector3(x, 0.85, -0.16), Vector3(0.04, 1.7, 0.3), T.WOOD_DARK)
	for i in 5:
		b.box(Vector3(0.0, 0.1 + 0.4 * i, -0.16), Vector3(1.04, 0.03, 0.3), T.WOOD)
	var rng := PropLibrary._rng(77)
	for i in 4:
		for c in 2:
			for k in 3:
				if rng.randf() < 0.3:
					continue
				var at := Vector3(-0.4 + 0.5 * c + 0.12 * k, 0.16 + 0.4 * i, -0.17)
				b.lathe([Vector2(0.0, -0.13), Vector2(0.042, -0.13), Vector2(0.042, 0.13), Vector2(0.0, 0.13)], 5, T.LINEN, at, Basis(Vector3.RIGHT, PI * 0.5))
	return b.commit()


## Доска с именем когорты у ворот.
static func make_notice_camp() -> Mesh:
	var b := _pb()
	for x: float in [-0.62, 0.62]:
		b.box(Vector3(x, 0.95, 0.0), Vector3(0.09, 1.9, 0.09), T.WOOD_DARK)
	b.box(Vector3(0.0, 1.45, 0.0), Vector3(1.4, 0.62, 0.05), T.WOOD)
	for i in 3:
		b.box(Vector3(0.0, 1.62 - 0.16 * i, 0.03), Vector3(1.0 - 0.22 * (i % 2), 0.045, 0.006), T.SOOT)
		b.box(Vector3(0.0, 1.62 - 0.16 * i, -0.03), Vector3(1.0 - 0.22 * (i % 2), 0.045, 0.006), T.SOOT)
	return b.commit()


## Перекладины для крестов, сложенные впрок; из крайней торчит гвоздь.
static func make_cross_beams() -> Mesh:
	var b := _pb()
	for e: Array in [[-0.34, 0.08, 0.02], [-0.1, 0.08, -0.03], [0.14, 0.08, 0.01], [0.38, 0.08, -0.02], [-0.2, 0.23, 0.05], [0.05, 0.23, -0.04], [0.28, 0.23, 0.02]]:
		b.box(Vector3(0.0, e[1], e[0]), Vector3(1.9, 0.14, 0.15), T.WOOD if e[1] > 0.1 else T.WOOD_DARK, Basis(Vector3.UP, e[2]))
	b.box(Vector3(0.7, 0.36, 0.05), Vector3(0.014, 0.12, 0.014), T.IRON)
	b.box(Vector3(-0.72, 0.31, -0.2), Vector3(0.2, 0.012, 0.1), T.BLOOD_DARK)
	return b.commit()


## Туники и пояса, сложенные стопкой, сверху — пряжка.
static func make_tunics_folded() -> Mesh:
	var b := _pb()
	for i in 4:
		b.box(Vector3(0.0, 0.035 + 0.066 * i, 0.0), Vector3(0.42 - 0.02 * (i % 2), 0.06, 0.34), [T.CLOTH_RED, T.CLOTH_FADED, T.CLOTH_RED, T.LINEN][i], Basis(Vector3.UP, 0.03 * (i - 1.5)))
	b.box(Vector3(0.0, 0.29, 0.0), Vector3(0.06, 0.02, 0.36), T.BARK)
	b.box(Vector3(0.0, 0.303, -0.05), Vector3(0.05, 0.01, 0.06), T.COIN)
	return b.commit()


# ─── Конюшня, задворки ───────────────────────────────────────────────────────

static func make_hay_pile() -> Mesh:
	var b := _pb()
	var rng := PropLibrary._rng(45)
	var rings := [[1.05, 0.0], [0.98, 0.3], [0.72, 0.68], [0.36, 0.95]]
	var pts := []
	for r: Array in rings:
		var row := []
		for i in 9:
			var a := TAU * i / 9.0
			var k := float(r[0]) * rng.randf_range(0.84, 1.12)
			row.append(Vector3(cos(a) * k, float(r[1]) + (rng.randf_range(-0.05, 0.06) if r[1] > 0.0 else 0.0), sin(a) * k * 0.8))
		pts.append(row)
	for j in 3:
		for i in 9:
			b.quad(pts[j + 1][(i + 1) % 9], pts[j + 1][i], pts[j][i], pts[j][(i + 1) % 9], T.STRAW)
	for i in 9:
		b.quad(Vector3(0.0, 1.02, 0.0), Vector3(0.001, 1.02, 0.0), pts[3][i], pts[3][(i + 1) % 9], T.STRAW)
	for i in 9:
		var a := rng.randf() * TAU
		var at := Vector3(cos(a) * 1.02, 0.02, sin(a) * 0.84)
		b.box(at, Vector3(0.34, 0.012, 0.02), T.STRAW, Basis(Vector3.UP, rng.randf() * TAU))
	return b.commit()


## Ясли с сеном на козлах.
static func make_manger() -> Mesh:
	var b := _pb()
	for x: float in [-0.6, 0.6]:
		_pole(b, Vector3(x, 0.0, -0.22), Vector3(x, 0.62, 0.2), 0.06, T.WOOD_DARK)
		_pole(b, Vector3(x, 0.0, 0.22), Vector3(x, 0.62, -0.2), 0.06, T.WOOD_DARK)
	b.box(Vector3(0.0, 0.4, 0.0), Vector3(1.4, 0.04, 0.2), T.WOOD)
	b.box(Vector3(0.0, 0.55, 0.19), Vector3(1.4, 0.34, 0.03), T.WOOD, Basis(Vector3.RIGHT, 0.42))
	b.box(Vector3(0.0, 0.55, -0.19), Vector3(1.4, 0.34, 0.03), T.WOOD, Basis(Vector3.RIGHT, -0.42))
	b.box(Vector3(0.05, 0.62, 0.0), Vector3(1.15, 0.16, 0.34), T.STRAW, Basis(Vector3.BACK, 0.05))
	return b.commit()


## Скамья отхожего места: доска с тремя дырами-скважинами.
static func make_latrine_bench() -> Mesh:
	var b := _pb()
	b.box(Vector3(0.0, 0.43, 0.0), Vector3(2.7, 0.06, 0.52), T.WOOD)
	b.box(Vector3(0.0, 0.2, -0.24), Vector3(2.7, 0.4, 0.04), T.WOOD_DARK)
	for i in 3:
		var x := -0.88 + 0.88 * i
		b.lathe([Vector2(0.13, 0.0), Vector2(0.0, 0.0)], 9, T.SOOT, Vector3(x, 0.463, 0.03))
		b.box(Vector3(x, 0.462, -0.14), Vector3(0.09, 0.004, 0.24), T.SOOT)
	return b.commit()


## Губка на палке.
static func make_sponge_stick() -> Mesh:
	var b := _pb()
	_pole(b, Vector3(0.0, 0.0, 0.0), Vector3(0.16, 0.6, 0.05), 0.022, T.WOOD)
	b.box(Vector3(0.18, 0.64, 0.055), Vector3(0.1, 0.11, 0.09), T.CLOTH_SAND, Basis(Vector3.BACK, -0.25))
	return b.commit()
