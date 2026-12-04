extends RefCounted
## Тела уровня 1, запечённые физикой (tools/models/bake_corpses.gd — не править руками, перезапустить).
## id: "c:N" — CORPSES, "f:N" — затоптанные INTRO.falls.
## model, pose (data/props.gd POSES), xf — трансформ меша позы (scripts/corpse_placer.gd: pose_mesh).
const BODIES := {
	"c:0": {"model": "old_man", "pose": "curled", "xf": Transform3D(Vector3(0.60256, -0.21807, 0.76770), Vector3(0.01129, 0.96418, 0.26502), Vector3(-0.79799, -0.15103, 0.58344), Vector3(-4.7154, -7.1539, -39.3533))},
	"c:1": {"model": "townsman", "pose": "supine", "xf": Transform3D(Vector3(-0.14659, -0.06885, 0.98680), Vector3(0.11255, 0.98994, 0.08579), Vector3(-0.98277, 0.12364, -0.13737), Vector3(-16.3656, -8.0475, -26.4539))},
	"c:2": {"model": "merchant", "pose": "doorway", "xf": Transform3D(Vector3(-0.29916, 0.00798, 0.95417), Vector3(0.04541, 0.99895, 0.00588), Vector3(-0.95312, 0.04509, -0.29921), Vector3(-11.5304, -6.0575, -82.5392))},
	"c:3": {"model": "townswoman", "pose": "collapse", "xf": Transform3D(Vector3(-0.99558, -0.09056, 0.02500), Vector3(-0.09121, 0.99549, -0.02619), Vector3(-0.02252, -0.02835, -0.99934), Vector3(-16.5238, -6.1313, -100.5148))},
	"c:4": {"model": "soldier", "pose": "side", "xf": Transform3D(Vector3(0.67648, -0.05848, -0.73414), Vector3(-0.01309, 0.99573, -0.09137), Vector3(0.73635, 0.07142, 0.67283), Vector3(-16.8549, -4.1052, -143.4092))},
	"c:5": {"model": "soldier", "pose": "wall_sit", "xf": Transform3D(Vector3(0.07272, -0.02504, -0.99704), Vector3(0.13422, 0.99084, -0.01510), Vector3(0.98828, -0.13272, 0.07541), Vector3(-6.6518, -4.1183, -162.5301))},
	"c:6": {"model": "soldier", "pose": "wall_sit", "xf": Transform3D(Vector3(-0.99613, -0.02895, -0.08294), Vector3(-0.01894, 0.99271, -0.11905), Vector3(0.08578, -0.11702, -0.98942), Vector3(-8.4258, -3.2209, -200.8251))},
	"c:7": {"model": "matron", "pose": "collapse", "xf": Transform3D(Vector3(0.83751, -0.50317, 0.21305), Vector3(0.49358, 0.86392, 0.10010), Vector3(-0.23442, 0.02132, 0.97190), Vector3(-5.9944, -3.2502, -199.0726))},
	"c:8": {"model": "soldier", "pose": "supine", "xf": Transform3D(Vector3(0.43487, 0.30041, 0.84891), Vector3(0.02598, 0.93813, -0.34529), Vector3(-0.90012, 0.17221, 0.40016), Vector3(-11.4917, -3.2654, -193.5208))},
	"c:9": {"model": "hero", "pose": "side", "xf": Transform3D(Vector3(-0.30610, 0.10770, -0.94589), Vector3(0.08985, 0.99241, 0.08393), Vector3(0.94775, -0.05930, -0.31346), Vector3(-3.1139, -3.2061, -194.1336))},
	"f:0": {"model": "matron", "pose": "collapse", "xf": Transform3D(Vector3(-0.64305, -0.61169, -0.46079), Vector3(-0.55665, 0.78656, -0.26732), Vector3(0.52596, 0.08460, -0.84629), Vector3(-5.3160, -8.0283, 14.1072))},
	"f:1": {"model": "old_man", "pose": "supine", "xf": Transform3D(Vector3(0.73069, 0.12982, -0.67025), Vector3(-0.37388, 0.89753, -0.23376), Vector3(0.57123, 0.42140, 0.70436), Vector3(-9.6131, -7.9604, 4.9997))},
}
