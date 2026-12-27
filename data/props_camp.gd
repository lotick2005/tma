extends RefCounted

# CampTent builds its own hollow collision.
const PROPS := {
	"tent": {"model": "prop_tent", "collide": Vector3.ZERO},
	"tent_closed": {"model": "prop_tent_closed", "collide": Vector3.ZERO},
	"tent_fallen": {"model": "prop_tent_fallen", "collide": Vector3.ZERO},
	"tent_command": {"model": "prop_tent_command", "collide": Vector3.ZERO},
}
