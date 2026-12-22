"""Веса длинного покрывала и юбки после rig_glb.py: покрывало на спине держится за голову, спину и таз, а не за руки,
юбка не тянется за кистями, левая и правая половины подола переходят плавно.
blender -b -P robe_weights.py -- <in.blend> <out.blend>   (доли — от роста; спереди −Y)"""
import bpy, sys
import numpy as np
SRC, OUT = sys.argv[sys.argv.index('--') + 1:]
P = 'mixamorig:'
bpy.ops.wm.open_mainfile(filepath=SRC)
o = [x for x in bpy.data.objects if x.type == 'MESH'][0]
arm = [x for x in bpy.data.objects if x.type == 'ARMATURE'][0]
names = [g.name for g in o.vertex_groups]; ix = {n: i for i, n in enumerate(names)}
V = np.array([o.matrix_world @ v.co for v in o.data.vertices]); H = V[:, 2].max()
W = np.zeros((len(V), len(names)))
for v in o.data.vertices:
    for g in v.groups:
        W[v.index, g.group] = g.weight
x, back, h = V[:, 0] / H, V[:, 1] / H, V[:, 2] / H
ss = lambda a, b, t: (lambda u: u * u * (3 - 2 * u))(np.clip((t - a) / (b - a), 0, 1))
J = {b.name[len(P):]: b.head_local.z / H for b in arm.data.bones if b.name.startswith(P)}


def column(chain):
    """Веса по высоте вдоль цепочки костей (снизу вверх): между центрами соседних костей — плавно."""
    out = np.zeros_like(W)
    zs = [c[1] for c in chain]
    for i, (nm, zc) in enumerate(chain):
        w = np.ones(len(V))
        if i > 0: w *= ss(zs[i - 1], zc, h)
        if i < len(chain) - 1: w *= 1 - ss(zc, zs[i + 1], h)
        out[:, ix[P + nm]] = w
    return out / out.sum(1, keepdims=True)


torso = column([('Hips', J['Hips']), ('Spine', J['Spine'] + .02), ('Spine1', J['Spine1'] + .02),
                ('Spine2', J['Spine2'] + .03), ('Neck', J['Neck'] + .02), ('Head', J['Head'] + .03)])
is_arm = np.array([any(k in n for k in ('Arm', 'Hand', 'Shoulder')) for n in names])
is_leg = np.array([any(k in n for k in ('Leg', 'Foot', 'Toe')) for n in names])
# покрывало: сзади, выше своего нижнего края; у плеч — только то, что позади руки
veil = ss(.032, .066, back) * ss(.325, .345, h) * (1 - ss(.86, .92, h))
# корпус и юбка между руками
body = (1 - ss(.135, .15, np.abs(x))) * (1 - ss(.62, .68, h))
# ткань у шеи и на голове за руками не тянется
body = np.maximum(body, ss(.79, .82, h))
W *= 1 - np.where(is_arm[None], body[:, None], 0)
e = W.sum(1); W += torso * (e < .02)[:, None]; W /= W.sum(1, keepdims=True)
W = W * (1 - veil)[:, None] + torso * veil[:, None]
# юбка: смесь таз / бедро / голень по высоте, стороны — плавно по x
hem = h[(np.abs(x) > .11) & (h < .3)].min()
skirt = (h > hem - .012) & (h < J['LeftUpLeg'] + .03) & (np.abs(x) < .175) & ~(veil > .5)
legs = (h < hem + .03) & (np.hypot(np.abs(x) - .06, back + .02) < .036)
skirt &= ~legs
t = np.clip((J['LeftUpLeg'] + .03 - h) / (J['LeftUpLeg'] + .03 - hem), 0, 1)
low = ss(.45, 1.0, t) * .5; hips = 1 - ss(0, .75, t) * .85; up = np.clip(1 - hips - low, 0, 1)
L = ss(-.075, .075, x)
S = np.zeros_like(W); S[:, ix[P + 'Hips']] = hips
for sd, k in (('Left', L), ('Right', 1 - L)):
    S[:, ix[P + sd + 'UpLeg']] = up * k; S[:, ix[P + sd + 'Leg']] = low * k
S /= S.sum(1, keepdims=True)
a = (W[:, is_arm].sum(1) < .2) & skirt
W[a] = S[a]
# запас под покрывалом для локтей: отвести ткань назад на 3 см
inv = o.matrix_world.inverted()
off = .03 * veil * ss(.30, .45, h) * (1 - ss(.68, .80, h))
for v in o.data.vertices:
    co = o.matrix_world @ v.co
    co.y += float(off[v.index])
    v.co = inv @ co
W[W < .02] = 0; W /= W.sum(1, keepdims=True)
allv = list(range(len(V)))
for g in o.vertex_groups: g.remove(allv)
for i, j in zip(*np.nonzero(W)): o.vertex_groups[int(j)].add([int(i)], float(W[i, j]), 'REPLACE')
print('ROBE hem', round(float(hem), 3), 'skirt', int(a.sum()), 'veil', int((veil > .5).sum()))
bpy.ops.wm.save_as_mainfile(filepath=OUT)
