@tool
extends MeshInstance3D
## Один предмет из библиотеки PropLibrary — для ручной расстановки в редакторе.
## Брось res://scenes/props/prop.tscn в сцену и выбери kind. Уровни из кода ставят предметы сами (QuarterProps).

@export var kind := "jug_large":
	set(value):
		kind = value
		_rebuild()


func _ready() -> void:
	_rebuild()


func _validate_property(property: Dictionary) -> void:
	if property.name == "kind":
		property.hint = PROPERTY_HINT_ENUM
		property.hint_string = ",".join(PropLibrary.kinds())


func _rebuild() -> void:
	if not PropLibrary.has(kind):
		mesh = null
		return
	mesh = PropLibrary.mesh(kind)
	material_override = PropLibrary.material_for(kind)
