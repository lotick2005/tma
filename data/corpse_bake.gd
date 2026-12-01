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
	"c:6": {"model": "hero", "pose": "wall_sit", "xf": Transform3D(Vector3(-0.98660, -0.11513, -0.11562), Vector3(-0.11370, 0.99333, -0.01897), Vector3(0.11703, -0.00557, -0.99311), Vector3(-8.3818, -3.2144, -200.9105))},
	"c:7": {"model": "townsman", "pose": "prone", "xf": Transform3D(Vector3(0.97849, 0.20619, -0.00648), Vector3(-0.20109, 0.94636, -0.25290), Vector3(-0.04601, 0.24877, 0.96747), Vector3(-5.9707, -3.1586, -199.0154))},
	"c:8": {"model": "hero", "pose": "supine", "xf": Transform3D(Vector3(0.45189, 0.09598, 0.88689), Vector3(0.13803, 0.97470, -0.17581), Vector3(-0.88133, 0.20186, 0.42721), Vector3(-11.4978, -3.2491, -193.4875))},
	"c:9": {"model": "hero", "pose": "side", "xf": Transform3D(Vector3(-0.30610, 0.10770, -0.94589), Vector3(0.08985, 0.99241, 0.08393), Vector3(0.94775, -0.05930, -0.31346), Vector3(-3.1139, -3.2061, -194.1336))},
	"f:0": {"model": "townswoman", "pose": "prone", "xf": Transform3D(Vector3(-0.94180, -0.15872, -0.29634), Vector3(-0.17277, 0.98472, 0.02166), Vector3(0.28838, 0.07159, -0.95484), Vector3(-5.4131, -8.0285, 14.0132))},
	"f:1": {"model": "townsman", "pose": "supine", "xf": Transform3D(Vector3(0.79616, 0.17665, -0.57873), Vector3(0.02578, 0.94567, 0.32412), Vector3(0.60454, -0.27297, 0.74835), Vector3(-9.7791, -7.9182, 5.0057))},
	"h:0": {"model": "townsman", "pose": "laid", "xf": Transform3D(Vector3(-0.96857, -0.24862, -0.00723), Vector3(-0.24872, 0.96817, 0.02815), Vector3(0.00000, 0.02906, -0.99958), Vector3(-14.2752, -9.7235, -37.7187))},
	"h:1": {"model": "townswoman", "pose": "sprawled", "xf": Transform3D(Vector3(-0.55425, -0.09284, -0.82715), Vector3(0.21925, 0.94238, -0.25269), Vector3(0.80295, -0.32141, -0.50196), Vector3(-13.6023, -9.6008, -38.0628))},
	"h:10": {"model": "townsman", "pose": "side", "xf": Transform3D(Vector3(-0.49193, -0.56827, -0.65961), Vector3(-0.58034, 0.77878, -0.23813), Vector3(0.64901, 0.26565, -0.71289), Vector3(-13.7801, -8.8905, -36.6129))},
	"h:11": {"model": "townsman", "pose": "prone", "xf": Transform3D(Vector3(-0.35900, -0.09910, -0.92806), Vector3(-0.13451, 0.98946, -0.05362), Vector3(0.92360, 0.10559, -0.36854), Vector3(-13.0600, -8.6187, -37.4907))},
	"h:2": {"model": "townsman", "pose": "curled", "xf": Transform3D(Vector3(0.55828, -0.75487, -0.34423), Vector3(0.67647, 0.65438, -0.33789), Vector3(0.48032, -0.04422, 0.87598), Vector3(-12.8491, -9.5001, -38.0292))},
	"h:3": {"model": "hero", "pose": "supine", "xf": Transform3D(Vector3(0.97824, 0.15940, 0.13284), Vector3(-0.12279, 0.96077, -0.24869), Vector3(-0.16727, 0.22697, 0.95943), Vector3(-12.5538, -9.7424, -36.7764))},
	"h:4": {"model": "townswoman", "pose": "side", "xf": Transform3D(Vector3(0.68441, 0.44291, 0.57914), Vector3(-0.27898, 0.89297, -0.35323), Vector3(-0.67361, 0.08018, 0.73473), Vector3(-13.2905, -9.5757, -36.1626))},
	"h:5": {"model": "townsman", "pose": "prone", "xf": Transform3D(Vector3(0.00605, -0.18823, -0.98211), Vector3(-0.33073, 0.92648, -0.17960), Vector3(0.94371, 0.32590, -0.05665), Vector3(-14.1528, -9.5710, -36.4604))},
	"h:6": {"model": "townswoman", "pose": "laid", "xf": Transform3D(Vector3(-0.23358, -0.29345, -0.92700), Vector3(0.62906, 0.68137, -0.37420), Vector3(0.74144, -0.67054, 0.02545), Vector3(-13.4478, -9.3052, -37.0454))},
	"h:7": {"model": "townsman", "pose": "sprawled", "xf": Transform3D(Vector3(0.57589, 0.11301, -0.80968), Vector3(0.05587, 0.98264, 0.17689), Vector3(0.81561, -0.14711, 0.55958), Vector3(-12.8724, -9.2243, -37.3233))},
	"h:8": {"model": "hero", "pose": "curled", "xf": Transform3D(Vector3(-0.66116, -0.35244, -0.66231), Vector3(-0.41384, 0.90766, -0.06989), Vector3(0.62579, 0.22788, -0.74596), Vector3(-13.9695, -9.4001, -37.3376))},
	"h:9": {"model": "townswoman", "pose": "supine", "xf": Transform3D(Vector3(-0.79666, -0.02018, 0.60409), Vector3(0.23263, 0.91222, 0.33726), Vector3(-0.55787, 0.40921, -0.72203), Vector3(-13.0321, -9.1702, -36.5639))},
}
