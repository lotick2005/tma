extends RefCounted

# CampTent builds its own hollow collision.
const PROPS := {
	"tent": {"model": "prop_tent", "collide": Vector3.ZERO},
	"tent_closed": {"model": "prop_tent_closed", "collide": Vector3.ZERO},
	"tent_fallen": {"model": "prop_tent_fallen", "collide": Vector3.ZERO},
	"tent_command": {"model": "prop_tent_command", "collide": Vector3.ZERO},
	"cross": {"model": "prop_cross", "collide": Vector3(0.17, 3.1, 0.17)},
	"hammer": {"model": "prop_hammer", "collide": Vector3.ZERO},
	"nail": {"model": "prop_nail", "collide": Vector3.ZERO},
}
