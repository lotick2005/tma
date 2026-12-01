extends RefCounted
## Тела уровня 1, запечённые физикой (tools/models/bake_corpses.gd — не править руками, перезапустить).
## id: "c:N" — CORPSES, "f:N" — затоптанные INTRO.falls, "h:N" — груда DEAD_CELLAR.heap.
## model, pose (data/props.gd POSES), xf — трансформ меша позы (scripts/corpse_placer.gd: pose_mesh).
const BODIES := {
	"c:0": {"model": "townsman", "pose": "curled", "xf": Transform3D(Vector3(0.60171, -0.07131, 0.79553), Vector3(-0.03759, 0.99237, 0.11739), Vector3(-0.79783, -0.10054, 0.59444), Vector3(-4.6879, -7.1329, -39.3337))},
	"c:1": {"model": "townsman", "pose": "supine", "xf": Transform3D(Vector3(-0.14659, -0.06885, 0.98680), Vector3(0.11255, 0.98994, 0.08579), Vector3(-0.98277, 0.12364, -0.13737), Vector3(-16.3656, -8.0475, -26.4539))},
	"c:2": {"model": "townsman", "pose": "doorway", "xf": Transform3D(Vector3(-0.33627, 0.14063, 0.93121), Vector3(0.03842, 0.99001, -0.13563), Vector3(-0.94098, -0.00983, -0.33832), Vector3(-11.5142, -6.0781, -82.4665))},
	"c:3": {"model": "townswoman", "pose": "prone", "xf": Transform3D(Vector3(-0.92938, -0.16398, 0.33070), Vector3(-0.13173, 0.98426, 0.11784), Vector3(-0.34481, 0.06595, -0.93635), Vector3(-16.5006, -6.1279, -100.4807))},
	"c:4": {"model": "hero", "pose": "side", "xf": Transform3D(Vector3(0.67175, -0.02807, -0.74024), Vector3(0.04222, 0.99911, 0.00043), Vector3(0.73957, -0.03154, 0.67234), Vector3(-16.8506, -4.1092, -143.3872))},
	"c:5": {"model": "hero", "pose": "wall_sit", "xf": Transform3D(Vector3(0.10598, -0.11556, -0.98763), Vector3(0.01858, 0.99328, -0.11423), Vector3(0.99419, -0.00625, 0.10741), Vector3(-6.5644, -4.1141, -162.4817))},
	"f:0": {"model": "townswoman", "pose": "prone", "xf": Transform3D(Vector3(-0.94180, -0.15872, -0.29634), Vector3(-0.17277, 0.98472, 0.02166), Vector3(0.28838, 0.07159, -0.95484), Vector3(-5.4131, -8.0285, 14.0132))},
	"f:1": {"model": "townsman", "pose": "supine", "xf": Transform3D(Vector3(0.76097, -0.04310, -0.64736), Vector3(-0.04535, 0.99182, -0.11934), Vector3(0.64720, 0.12017, 0.75279), Vector3(-9.7438, -8.0453, 5.0877))},
	"h:0": {"model": "townsman", "pose": "laid", "xf": Transform3D(Vector3(-0.96857, -0.24862, -0.00723), Vector3(-0.24872, 0.96817, 0.02815), Vector3(0.00000, 0.02906, -0.99958), Vector3(-14.2752, -9.7235, -37.7187))},
	"h:1": {"model": "townswoman", "pose": "sprawled", "xf": Transform3D(Vector3(-0.55425, -0.09284, -0.82715), Vector3(0.21925, 0.94238, -0.25269), Vector3(0.80295, -0.32141, -0.50196), Vector3(-13.6023, -9.6008, -38.0628))},
	"h:10": {"model": "townsman", "pose": "side", "xf": Transform3D(Vector3(-0.49806, -0.55211, -0.66866), Vector3(-0.56780, 0.79046, -0.22975), Vector3(0.65540, 0.26524, -0.70718), Vector3(-13.7853, -8.8932, -36.6159))},
	"h:11": {"model": "townsman", "pose": "prone", "xf": Transform3D(Vector3(-0.32760, -0.08912, -0.94060), Vector3(-0.12492, 0.99089, -0.05038), Vector3(0.93652, 0.10099, -0.33575), Vector3(-13.0573, -8.6346, -37.4905))},
	"h:2": {"model": "townsman", "pose": "curled", "xf": Transform3D(Vector3(0.55828, -0.75487, -0.34423), Vector3(0.67647, 0.65438, -0.33789), Vector3(0.48032, -0.04422, 0.87598), Vector3(-12.8491, -9.5001, -38.0292))},
	"h:3": {"model": "hero", "pose": "supine", "xf": Transform3D(Vector3(0.97824, 0.15940, 0.13284), Vector3(-0.12279, 0.96077, -0.24869), Vector3(-0.16727, 0.22697, 0.95943), Vector3(-12.5538, -9.7424, -36.7764))},
	"h:4": {"model": "townswoman", "pose": "side", "xf": Transform3D(Vector3(0.68441, 0.44291, 0.57914), Vector3(-0.27898, 0.89297, -0.35323), Vector3(-0.67361, 0.08018, 0.73473), Vector3(-13.2905, -9.5757, -36.1626))},
	"h:5": {"model": "townsman", "pose": "prone", "xf": Transform3D(Vector3(0.00605, -0.18823, -0.98211), Vector3(-0.33073, 0.92648, -0.17960), Vector3(0.94371, 0.32590, -0.05665), Vector3(-14.1528, -9.5710, -36.4604))},
	"h:6": {"model": "townswoman", "pose": "laid", "xf": Transform3D(Vector3(-0.23357, -0.29344, -0.92700), Vector3(0.62905, 0.68138, -0.37419), Vector3(0.74145, -0.67053, 0.02544), Vector3(-13.4478, -9.3052, -37.0454))},
	"h:7": {"model": "townsman", "pose": "sprawled", "xf": Transform3D(Vector3(0.57590, 0.11301, -0.80967), Vector3(0.05586, 0.98264, 0.17689), Vector3(0.81561, -0.14710, 0.55959), Vector3(-12.8724, -9.2243, -37.3233))},
	"h:8": {"model": "hero", "pose": "curled", "xf": Transform3D(Vector3(-0.66112, -0.35249, -0.66232), Vector3(-0.41389, 0.90764, -0.06992), Vector3(0.62579, 0.22790, -0.74595), Vector3(-13.9695, -9.4001, -37.3376))},
	"h:9": {"model": "townswoman", "pose": "supine", "xf": Transform3D(Vector3(-0.79666, -0.02013, 0.60410), Vector3(0.23268, 0.91221, 0.33724), Vector3(-0.55785, 0.40923, -0.72203), Vector3(-13.0321, -9.1702, -36.5639))},
}
