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
	"signum": {"model": "prop_signum", "collide": Vector3(0.1, 2.5, 0.1)},
	"camp_altar": {"model": "prop_camp_altar", "collide": Vector3(0.5, 1, 0.5)},
	"anvil": {"model": "prop_anvil", "collide": Vector3(0.44, 0.78, 0.44)},
}
