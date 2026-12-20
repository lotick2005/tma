class_name UIFonts
extends RefCounted
## Шрифты игры — одно место (CLAUDE.md §7). Общая тема fonts/ui_theme.tres (Public Pixel, 8 px) стоит в настройках
## проекта (gui/theme/custom): все Label, кнопки и подписи берут шрифт из неё сами, размер задавать не нужно.
## Public Pixel — только кратно 8 px (TEXT — текст, HEAD — заголовки), без сглаживания и хинтинга (настройки импорта).
## Prata — только название игры (TITLE_FONT, конец демо).

const TEXT := 8
const HEAD := 16
const PIXEL: FontFile = preload("res://fonts/PublicPixel.ttf")
const TITLE_FONT: FontFile = preload("res://fonts/Prata-Regular.ttf")
## Размер названия игры Prata, пикселей экрана 320×240, и цвет кости.
const TITLE_SIZE := 22
const BONE := Color(0.86, 0.82, 0.70)
## Название игры (решение 21.12.2026; рабочее было «Тьма по всей земле») и подзаголовок — латынь, как в Символе веры:
## «descendit ad inferos» — «сошёл во ад».
const GAME_TITLE := "DESCENSUS"
const GAME_SUBTITLE := "ad Inferos"
const SUBTITLE_SIZE := 13


## Подзаголовок под названием: ребёнок метки названия (гаснет и появляется вместе с ним), Prata мельче и темнее.
static func add_subtitle(title: Label) -> Label:
	var sub := Label.new()
	sub.text = GAME_SUBTITLE
	sub.add_theme_font_override("font", TITLE_FONT)
	sub.add_theme_font_size_override("font_size", SUBTITLE_SIZE)
	sub.add_theme_color_override("font_color", BONE.darkened(0.3))
	sub.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	sub.add_theme_constant_override("outline_size", 2)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.position = Vector2(0.0, 27.0)
	sub.size = Vector2(title.size.x, 18.0)
	sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.add_child(sub)
	return sub
