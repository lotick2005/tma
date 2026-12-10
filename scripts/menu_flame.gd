class_name MenuFlame
extends Control
## Мерцающий огонёк рядом с выбранным пунктом меню (главное меню, пауза, настройки): маленькое пламя светильника,
## рисуется кодом (несколько вытянутых капель), размер и яркость дрожат.

const COLORS := [Color(0.55, 0.16, 0.04), Color(0.95, 0.45, 0.1), Color(1.0, 0.82, 0.45)]

var _t := 0.0
var _k := 1.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(8.0, 12.0)
	process_mode = Node.PROCESS_MODE_ALWAYS


func _process(delta: float) -> void:
	_t += delta
	_k = 0.85 + 0.1 * sin(_t * 13.0) + 0.06 * sin(_t * 29.0 + 1.3) + randf_range(-0.04, 0.04)
	queue_redraw()


func _draw() -> void:
	var base := Vector2(size.x * 0.5, size.y)
	for i in 3:
		var w := (3.6 - i * 1.1) * _k
		var h := (11.0 - i * 3.0) * _k
		var sway := sin(_t * 7.0 + i) * 0.6
		var pts := PackedVector2Array()
		for a in 12:
			var ang := TAU * a / 12.0
			var y := -cos(ang)
			var x := sin(ang) * w * (0.35 + 0.65 * sqrt(clampf((1.0 - y) * 0.5, 0.0, 1.0)))
			pts.append(base + Vector2(x + sway * (1.0 + y) * 0.5, -h * (1.0 + y) * 0.5))
		draw_colored_polygon(pts, COLORS[i])
