class_name SceneLog
extends RefCounted
## Учёт «кто что нарисовал» (полировка демо 7, аудит tools/tests/scene_audit.gd): пока enabled, строитель уровня
## (LevelBuilder.add_mesh / add_instance) записывает каждый меш — вид предмета (если это меш PropLibrary),
## трансформ и откуда вызван (стек: файл и функция). В игре выключен — ничего не стоит.

static var enabled := false
## [вид ("" — не предмет), Transform3D, источник "файл:функция", полный стек (строка), меш].
static var entries: Array = []
## Подпись следующего меша не из PropLibrary (тело — PropPlacer.emit_mesh): шестым полем записи.
static var next_label := ""
## Как поставлен (опора on, подпись) — задаёт расстановщик на время emit; седьмым полем записи.
static var context := {}


static func clear() -> void:
	entries.clear()


static func add(mesh: Mesh, xf: Transform3D) -> void:
	var stack := get_stack()
	var src := ""
	var chain := PackedStringArray()
	for fr: Dictionary in stack:
		var file := String(fr.source).get_file().get_basename()
		if file in ["scene_log", "level_builder"]:
			continue
		if src == "":
			src = "%s:%s" % [file, fr.function]
		chain.append("%s:%s" % [file, fr.function])
	entries.append([PropLibrary.kind_of(mesh), xf, src, " < ".join(chain), mesh, next_label, context.duplicate()])
	next_label = ""


## Откуда меш: первый файл стека из этих — «через расстановщик» (prop_placer / corpse_placer).
static func via_placer(chain: String) -> bool:
	return chain.contains("prop_placer:") or chain.contains("corpse_placer:")
