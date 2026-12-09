extends RefCounted
## Тела уровня 1, запечённые физикой (tools/models/bake_corpses.gd — не править руками, перезапустить).
## id: "c:N" — CORPSES, "f:N" — затоптанные INTRO.falls.
## model, pose (data/props.gd POSES), xf — трансформ меша позы (scripts/corpse_placer.gd: pose_mesh).
const BODIES := {
	"c:0": {"model": "old_man", "pose": "curled", "xf": Transform3D(Vector3(0.59601, -0.21920, 0.77248), Vector3(0.00866, 0.96372, 0.26679), Vector3(-0.80293, -0.15232, 0.57628), Vector3(-4.7105, -7.1530, -39.3613))},
	"c:1": {"model": "townsman", "pose": "supine", "xf": Transform3D(Vector3(-0.14613, -0.13343, 0.98022), Vector3(0.11597, 0.98172, 0.15092), Vector3(-0.98244, 0.13573, -0.12799), Vector3(-16.3657, -8.0448, -26.4665))},
	"c:10": {"model": "soldier", "pose": "side", "xf": Transform3D(Vector3(-0.79541, -0.02598, 0.60551), Vector3(0.02912, 0.99629, 0.08100), Vector3(-0.60537, 0.08206, -0.79170), Vector3(-15.6030, -7.1109, -67.4370))},
	"c:11": {"model": "soldier", "pose": "supine", "xf": Transform3D(Vector3(-0.14383, 0.13498, 0.98035), Vector3(0.37427, 0.92449, -0.07238), Vector3(-0.91610, 0.35650, -0.18349), Vector3(-14.7986, -2.5636, -113.3406))},
	"c:2": {"model": "merchant", "pose": "doorway", "xf": Transform3D(Vector3(-0.30476, 0.00441, 0.95242), Vector3(0.03103, 0.99950, 0.00530), Vector3(-0.95192, 0.03117, -0.30474), Vector3(-11.5256, -6.0614, -82.5344))},
	"c:3": {"model": "townswoman", "pose": "collapse", "xf": Transform3D(Vector3(-0.99558, -0.09056, 0.02500), Vector3(-0.09121, 0.99549, -0.02619), Vector3(-0.02252, -0.02835, -0.99934), Vector3(-16.5238, -6.1313, -100.5148))},
	"c:4": {"model": "soldier", "pose": "side", "xf": Transform3D(Vector3(0.67648, -0.05848, -0.73414), Vector3(-0.01309, 0.99573, -0.09137), Vector3(0.73635, 0.07142, 0.67283), Vector3(-16.8549, -4.1052, -143.4092))},
	"c:5": {"model": "soldier", "pose": "wall_sit", "xf": Transform3D(Vector3(0.07272, -0.02504, -0.99704), Vector3(0.13422, 0.99084, -0.01510), Vector3(0.98828, -0.13272, 0.07541), Vector3(-6.6518, -4.1183, -162.5301))},
	"c:6": {"model": "soldier", "pose": "wall_sit", "xf": Transform3D(Vector3(-0.99613, -0.02895, -0.08294), Vector3(-0.01894, 0.99271, -0.11905), Vector3(0.08578, -0.11702, -0.98942), Vector3(-8.4258, -3.2209, -200.8251))},
	"c:7": {"model": "matron", "pose": "collapse", "xf": Transform3D(Vector3(0.85767, -0.46413, 0.22134), Vector3(0.45537, 0.88551, 0.09229), Vector3(-0.23883, 0.02164, 0.97082), Vector3(-5.9855, -3.2498, -199.0690))},
	"c:8": {"model": "soldier", "pose": "supine", "xf": Transform3D(Vector3(0.43457, 0.30075, 0.84894), Vector3(0.02519, 0.93817, -0.34526), Vector3(-0.90028, 0.17143, 0.40013), Vector3(-11.4917, -3.2654, -193.5209))},
	"c:9": {"model": "hero", "pose": "side", "xf": Transform3D(Vector3(-0.30610, 0.10775, -0.94588), Vector3(0.08987, 0.99241, 0.08396), Vector3(0.94775, -0.05930, -0.31346), Vector3(-3.1139, -3.2061, -194.1336))},
	"f:0": {"model": "matron", "pose": "collapse", "xf": Transform3D(Vector3(-0.73460, -0.49811, -0.46070), Vector3(-0.43628, 0.86679, -0.24152), Vector3(0.51963, 0.02357, -0.85407), Vector3(-5.3574, -8.0496, 14.1037))},
	"f:1": {"model": "old_man", "pose": "supine", "xf": Transform3D(Vector3(0.73069, 0.12982, -0.67025), Vector3(-0.37388, 0.89753, -0.23376), Vector3(0.57123, 0.42140, 0.70436), Vector3(-9.6131, -7.9604, 4.9997))},
}
