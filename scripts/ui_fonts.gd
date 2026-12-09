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
