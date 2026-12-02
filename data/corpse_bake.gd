extends RefCounted
## Тела уровня 1, запечённые физикой (tools/models/bake_corpses.gd — не править руками, перезапустить).
## id: "c:N" — CORPSES, "f:N" — затоптанные INTRO.falls, "h:N" — груда DEAD_CELLAR.heap.
## model, pose (data/props.gd POSES), xf — трансформ меша позы (scripts/corpse_placer.gd: pose_mesh).
const BODIES := {
	"c:0": {"model": "old_man", "pose": "curled", "xf": Transform3D(Vector3(0.60256, -0.21807, 0.76770), Vector3(0.01129, 0.96418, 0.26502), Vector3(-0.79799, -0.15103, 0.58344), Vector3(-4.7154, -7.1539, -39.3533))},
	"c:1": {"model": "townsman", "pose": "supine", "xf": Transform3D(Vector3(-0.14659, -0.06885, 0.98680), Vector3(0.11255, 0.98994, 0.08579), Vector3(-0.98277, 0.12364, -0.13737), Vector3(-16.3656, -8.0475, -26.4539))},
	"c:2": {"model": "merchant", "pose": "doorway", "xf": Transform3D(Vector3(-0.29916, 0.00798, 0.95417), Vector3(0.04541, 0.99895, 0.00588), Vector3(-0.95312, 0.04509, -0.29921), Vector3(-11.5304, -6.0575, -82.5392))},
	"c:3": {"model": "townswoman", "pose": "prone", "xf": Transform3D(Vector3(-0.92938, -0.16398, 0.33070), Vector3(-0.13173, 0.98426, 0.11784), Vector3(-0.34481, 0.06595, -0.93635), Vector3(-16.5006, -6.1279, -100.4807))},
	"c:4": {"model": "soldier", "pose": "side", "xf": Transform3D(Vector3(0.67648, -0.05848, -0.73414), Vector3(-0.01309, 0.99573, -0.09137), Vector3(0.73635, 0.07142, 0.67283), Vector3(-16.8549, -4.1052, -143.4092))},
	"c:5": {"model": "soldier", "pose": "wall_sit", "xf": Transform3D(Vector3(0.07272, -0.02504, -0.99704), Vector3(0.13422, 0.99084, -0.01510), Vector3(0.98828, -0.13272, 0.07541), Vector3(-6.6518, -4.1183, -162.5301))},
	"c:6": {"model": "soldier", "pose": "wall_sit", "xf": Transform3D(Vector3(-0.99613, -0.02895, -0.08294), Vector3(-0.01894, 0.99271, -0.11905), Vector3(0.08578, -0.11702, -0.98942), Vector3(-8.4258, -3.2209, -200.8251))},
	"c:7": {"model": "matron", "pose": "prone", "xf": Transform3D(Vector3(0.98461, -0.17475, 0.00169), Vector3(0.17475, 0.98458, -0.00756), Vector3(-0.00035, 0.00774, 0.99997), Vector3(-6.0216, -3.2048, -199.0723))},
	"c:8": {"model": "soldier", "pose": "supine", "xf": Transform3D(Vector3(0.46186, 0.38420, 0.79942), Vector3(0.06672, 0.88371, -0.46325), Vector3(-0.88444, 0.26729, 0.38252), Vector3(-11.4974, -3.2446, -193.4924))},
	"c:9": {"model": "hero", "pose": "side", "xf": Transform3D(Vector3(-0.30610, 0.10770, -0.94589), Vector3(0.08985, 0.99241, 0.08393), Vector3(0.94775, -0.05930, -0.31346), Vector3(-3.1139, -3.2061, -194.1336))},
	"f:0": {"model": "townswoman", "pose": "prone", "xf": Transform3D(Vector3(-0.94180, -0.15872, -0.29634), Vector3(-0.17277, 0.98472, 0.02166), Vector3(0.28838, 0.07159, -0.95484), Vector3(-5.4131, -8.0285, 14.0132))},
	"f:1": {"model": "old_man", "pose": "supine", "xf": Transform3D(Vector3(-0.83664, 0.13151, -0.53172), Vector3(-0.13055, 0.89490, 0.42675), Vector3(0.53196, 0.42646, -0.73154), Vector3(-9.4417, -7.9596, 4.8358))},
}
