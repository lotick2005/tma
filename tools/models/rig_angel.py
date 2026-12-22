"""Кости ангела: дописывает скелет и веса прямо в models/angel_*.glb. Сами меши (вершины, грани, UV) не меняет.
python3 tools/models/rig_angel.py [--check <папка для картинок>]    — нужны только numpy (и Pillow для --check)
Повторный запуск безопасен: прежний скин выбрасывается и пишется заново.

Кость — отрезок. Перья висят с крыла вниз, поэтому у костей крыла отрезок продолжен вниз «занавесом» (hang): вес —
по расстоянию до занавеса, и перо целиком идет за тем местом крыла, откуда растет (иначе на сгибе локтя перья мнутся).
Потом веса сглажены по сетке (швы UV слиты). Покой всех костей — без поворота: оси кости = оси модели.
COLOR_0: r — насколько вершина далеко от крыла (0 — у кости, 1 — конец пера), g — фаза дрожания, b — «пальцы».
--check гнёт каждый сустав и печатает, насколько растянулись рёбра сетки; больше 1,6 у 0,5 % рёбер — плохо."""
import json, os, struct, sys
import numpy as np

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'models')
# имя кости: (родитель, начало, конец, длина занавеса вниз)
RIGS = {
    'angel_wing_big': {
        'bones': [
            ('shoulder', None, (0.0, 0.20, 0.0), (-0.62, 0.42, -0.30), 0.95),
            ('elbow', 'shoulder', (-0.62, 0.42, -0.30), (-1.22, 0.85, -0.25), 1.25),
            ('wrist', 'elbow', (-1.22, 0.85, -0.25), (-2.22, 0.25, 0.35), 0.85),
            ('finger1', 'wrist', (-2.20, -0.32, 0.36), (-2.12, -0.80, 0.55), 0.0),
            ('finger2', 'finger1', (-2.12, -0.80, 0.55), (-1.60, -1.33, 0.75), 0.0),
        ], 'eps': 0.20, 'power': 3.0, 'z': 0.35, 'smooth': 14, 'fingers': True},
    'angel_wing_small': {
        'bones': [
            ('root', None, (0.0, 0.15, 0.0), (-0.40, 0.28, -0.05), 0.6),
            ('mid', 'root', (-0.40, 0.28, -0.05), (-0.80, 0.0, -0.05), 0.5),
        ], 'eps': 0.16, 'power': 2.5, 'z': 0.35, 'smooth': 14, 'fingers': False},
    'angel_body': {
        'bones': [
            ('body', None, (0.0, 0.0, 0.0), (0.0, -0.45, -0.02), 0.0),
            ('tail1', 'body', (0.0, -0.50, -0.05), (0.0, -0.82, -0.13), 0.0),
            ('tail2', 'tail1', (0.0, -0.82, -0.13), (0.0, -1.14, -0.21), 0.0),
            ('tail3', 'tail2', (0.0, -1.14, -0.21), (0.0, -1.45, -0.26), 0.0),
            ('tail4', 'tail3', (0.0, -1.45, -0.26), (0.0, -1.76, -0.27), 0.0),
            ('tail5', 'tail4', (0.0, -1.76, -0.27), (0.0, -2.05, -0.24), 0.0),
            ('tail6', 'tail5', (0.0, -2.05, -0.24), (0.0, -2.34, -0.18), 0.0),
        ], 'eps': 0.12, 'power': 3.0, 'z': 0.15, 'x': 0.15, 'smooth': 10, 'fingers': False},
}
SIZE = {5126: 4, 5123: 2, 5125: 4, 5121: 1}
COMP = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4, 'MAT4': 16}
TYPE = {5126: '<f4', 5123: '<u2', 5125: '<u4', 5121: 'u1'}


def read(path):
    b = open(path, 'rb').read()
    n = struct.unpack('<I', b[12:16])[0]
    j = json.loads(b[20:20 + n])
    m = struct.unpack('<I', b[20 + n:24 + n])[0]
    return j, b[28 + n:28 + n + m]


def view(j, bn, i):
    v = j['bufferViews'][i]
    o = v.get('byteOffset', 0)
    return bn[o:o + v['byteLength']]


def accessor(j, bn, i):
    a = j['accessors'][i]
    v = j['bufferViews'][a['bufferView']]
    c = COMP[a['type']]
    o = v.get('byteOffset', 0) + a.get('byteOffset', 0)
    return np.frombuffer(bn, TYPE[a['componentType']], a['count'] * c, o).reshape(-1, c)


def segment(P, a, b):
    """Ближайшие точки отрезка и расстояния."""
    ab = b - a
    t = np.clip((P - a) @ ab / (ab @ ab), 0, 1)
    return np.linalg.norm(P - (a + t[:, None] * ab), axis=1), t


def curtain(P, a, b, hang, scale):
    """До занавеса: отрезок a–b, протянутый вниз (−Y) на hang."""
    P, a, b = P * scale, a * scale, b * scale
    if hang <= 0:
        return segment(P, a, b)[0]
    ab = b - a
    h = np.array([ab[0], 0.0, ab[2]])
    t = np.clip((P - a) @ h / max(h @ h, 1e-9), 0, 1)
    on = a + t[:, None] * ab
    on[:, 1] = np.clip(P[:, 1], on[:, 1] - hang, on[:, 1])
    return np.linalg.norm(P - on, axis=1)


def weld(P):
    _, inv = np.unique(np.round(P, 5), axis=0, return_inverse=True)
    return inv.reshape(-1)


def smooth(W, inv, F, times):
    n = inv.max() + 1
    X = np.zeros((n, W.shape[1]))
    c = np.zeros(n)
    np.add.at(X, inv, W)
    np.add.at(c, inv, 1)
    X /= c[:, None]
    G = inv[F]
    E = np.unique(np.sort(np.concatenate([G[:, [0, 1]], G[:, [1, 2]], G[:, [2, 0]]]), axis=1), axis=0)
    E = E[E[:, 0] != E[:, 1]]
    deg = np.maximum(np.bincount(E.reshape(-1), minlength=n), 1)
    for _ in range(times):
        S = np.zeros_like(X)
        np.add.at(S, E[:, 0], X[E[:, 1]])
        np.add.at(S, E[:, 1], X[E[:, 0]])
        X = 0.5 * X + 0.5 * S / deg[:, None]
    return X[inv], E


def weights(rig, P, F):
    scale = np.array([rig.get('x', 1.0), 1.0, rig['z']])
    D = np.stack([curtain(P, np.array(b[2]), np.array(b[3]), b[4], scale) for b in rig['bones']], 1)
    W = (rig['eps'] / (D + rig['eps'])) ** rig['power']
    W /= W.sum(1, keepdims=True)
    inv = weld(P)
    W, E = smooth(W, inv, F, rig['smooth'])
    # Четыре самые сильные кости на вершину
    J = np.argsort(-W, axis=1)[:, :4]
    K = np.take_along_axis(W, J, 1)
    K[K < 0.02] = 0
    K /= K.sum(1, keepdims=True)
    if K.shape[1] < 4:
        pad = 4 - K.shape[1]
        J = np.pad(J, ((0, 0), (0, pad)))
        K = np.pad(K, ((0, 0), (0, pad)))
    J[K == 0] = 0
    return J, K, inv, E


def colors(rig, P, J, K):
    names = [b[0] for b in rig['bones']]
    if names[0] == 'body':
        loose = np.clip((-P[:, 1] - 0.5) / 1.8, 0, 1)
        finger = np.zeros(len(P))
    else:
        top = np.full(len(P), -9.0)
        for b in rig['bones']:
            if b[4] > 0:
                a, e = np.array(b[2]), np.array(b[3])
                t = np.clip((P[:, 0] - a[0]) / (e[0] - a[0]), 0, 1)
                y = a[1] + t * (e[1] - a[1])
                inside = (P[:, 0] <= a[0] + 1e-6) if b[1] else np.ones(len(P), bool)
                top = np.where(inside, y, top)
        loose = np.clip((top - P[:, 1]) / (1.5 if rig['fingers'] else 0.75), 0, 1)
        idx = [i for i, n in enumerate(names) if n.startswith('finger')]
        finger = np.where(np.isin(J, idx), K, 0).sum(1) if idx else np.zeros(len(P))
    phase = 0.5 + 0.5 * np.sin(P[:, 0] * 6.0 + P[:, 2] * 5.0)
    return np.stack([loose, phase, finger, np.ones(len(P))], 1)


def pose(rig, P, J, K, turns):
    """Согнуть: turns — {кость: 3×3}. Вершины после линейного смешивания, как в игре."""
    M = []
    index = {b[0]: i for i, b in enumerate(rig['bones'])}
    for name, parent, a, _, _ in rig['bones']:
        a = np.array(a)
        L = np.eye(4)
        L[:3, :3] = turns.get(name, np.eye(3))
        L[:3, 3] = a - (np.array(rig['bones'][index[parent]][2]) if parent else 0)
        M.append((M[index[parent]] if parent else np.eye(4)) @ L)
    M = [m @ np.block([[np.eye(3), -np.array(b[2])[:, None]], [np.zeros((1, 3)), np.ones((1, 1))]])
         for m, b in zip(M, rig['bones'])]
    H = np.concatenate([P, np.ones((len(P), 1))], 1)
    out = np.zeros((len(P), 3))
    for k in range(4):
        A = np.array(M)[J[:, k]]
        out += K[:, k:k + 1] * np.einsum('nij,nj->ni', A, H)[:, :3]
    return out


def turn(axis, deg):
    c, s = np.cos(np.radians(deg)), np.sin(np.radians(deg))
    return {'x': np.array([[1, 0, 0], [0, c, -s], [0, s, c]]), 'y': np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]]),
            'z': np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]])}[axis]


def write(path, j, bn, J, K, C, rig):
    keep_acc, views, blob = {}, [], bytearray()
    prim = j['meshes'][0]['primitives'][0]
    for k in ('JOINTS_0', 'WEIGHTS_0', 'COLOR_0'):
        prim['attributes'].pop(k, None)

    def add_view(data, target=None):
        while len(blob) % 4:
            blob.append(0)
        v = {'buffer': 0, 'byteOffset': len(blob), 'byteLength': len(data)}
        if target:
            v['target'] = target
        blob.extend(data)
        views.append(v)
        return len(views) - 1

    accs = []

    def copy(i):
        if i not in keep_acc:
            a = dict(j['accessors'][i])
            a['bufferView'] = add_view(accessor(j, bn, i).tobytes(), 34963 if a['type'] == 'SCALAR' else 34962)
            a.pop('byteOffset', None)
            accs.append(a)
            keep_acc[i] = len(accs) - 1
        return keep_acc[i]

    def add(x, ct, typ, target=34962, **extra):
        accs.append({'bufferView': add_view(x.tobytes(), target), 'componentType': ct, 'count': len(x), 'type': typ, **extra})
        return len(accs) - 1

    prim['attributes'] = {k: copy(v) for k, v in prim['attributes'].items()}
    prim['indices'] = copy(prim['indices'])
    for im in j['images']:
        im['bufferView'] = add_view(view(j, bn, im['bufferView']))
    prim['attributes']['COLOR_0'] = add(np.round(C * 255).astype('u1'), 5121, 'VEC4', normalized=True)
    prim['attributes']['JOINTS_0'] = add(J.astype('u1'), 5121, 'VEC4')
    prim['attributes']['WEIGHTS_0'] = add(K.astype('<f4'), 5126, 'VEC4')
    name = j['meshes'][0]['name']
    bones = rig['bones']
    nodes = [{'name': name, 'mesh': 0, 'skin': 0}]
    inv = []
    for i, (n, parent, a, _, _) in enumerate(bones):
        p = next((b[2] for b in bones if b[0] == parent), (0, 0, 0))
        node = {'name': n, 'translation': [round(float(x - y), 6) for x, y in zip(a, p)]}
        kids = [k + 1 for k, b in enumerate(bones) if b[1] == n]
        if kids:
            node['children'] = kids
        nodes.append(node)
        m = np.eye(4, dtype='<f4')
        m[3, :3] = [-x for x in a]          # столбцами: обратная матрица покоя
        inv.append(m.reshape(-1))
    nodes.append({'name': 'Armature', 'children': [0, 1]})
    j['nodes'] = nodes
    j['scenes'][0]['nodes'] = [len(nodes) - 1]
    j['skins'] = [{'name': name, 'joints': list(range(1, len(bones) + 1)), 'skeleton': 1,
                   'inverseBindMatrices': add(np.array(inv, '<f4'), 5126, 'MAT4', None)}]
    j['accessors'], j['bufferViews'] = accs, views
    while len(blob) % 4:
        blob.append(0)
    j['buffers'] = [{'byteLength': len(blob)}]
    s = json.dumps(j, separators=(',', ':'), ensure_ascii=False).encode()
    s += b' ' * (-len(s) % 4)
    with open(path, 'wb') as f:
        f.write(struct.pack('<4sII', b'glTF', 2, 28 + len(s) + len(blob)))
        f.write(struct.pack('<I4s', len(s), b'JSON') + s + struct.pack('<I4s', len(blob), b'BIN\0') + bytes(blob))


# Самые сильные сгибы, какие бывают в игре (scripts/angel_rig.gd, POSES)
BENDS = {
    'angel_wing_big': {'elbow_y60': {'elbow': turn('y', 60)}, 'elbow_y-35': {'elbow': turn('y', -35)},
                       'elbow_z25': {'elbow': turn('z', 25)}, 'wrist_y55': {'wrist': turn('y', 55)},
                       'wrist_z-25': {'wrist': turn('z', -25)},
                       'fingers': {'finger1': turn('z', -40), 'finger2': turn('z', -30)}},
    'angel_wing_small': {'mid_y45': {'mid': turn('y', 45)}, 'mid_y-45': {'mid': turn('y', -45)}},
    'angel_body': {'curl_x': {f'tail{i}': turn('x', 18) for i in range(1, 7)},
                   'curl_z': {f'tail{i}': turn('z', 15) for i in range(1, 7)}},
}


def main():
    check = sys.argv[sys.argv.index('--check') + 1] if '--check' in sys.argv else None
    for name, rig in RIGS.items():
        path = os.path.join(ROOT, name + '.glb')
        j, bn = read(path)
        prim = j['meshes'][0]['primitives'][0]
        P = accessor(j, bn, prim['attributes']['POSITION']).astype(float)
        F = accessor(j, bn, prim['indices']).reshape(-1, 3).astype(int)
        U = accessor(j, bn, prim['attributes']['TEXCOORD_0']).astype(float)
        J, K, inv, E = weights(rig, P, F)
        C = colors(rig, P, J, K)
        first = np.zeros(inv.max() + 1, int)
        first[inv] = np.arange(len(P))
        L = np.linalg.norm(P[first[E[:, 0]]] - P[first[E[:, 1]]], axis=1)
        print(f'{name}: вершин {len(P)}, треугольников {len(F)}, костей {len(rig["bones"])}')
        for bend, turns in BENDS[name].items():
            Q = pose(rig, P, J, K, turns)
            l = np.linalg.norm(Q[first[E[:, 0]]] - Q[first[E[:, 1]]], axis=1)
            r = (l / np.maximum(L, 1e-4))[L > 0.004]
            bad = np.percentile(r, 99.5)
            thin = np.percentile(r, 0.5)
            print(f'   {bend:11s} растяжение 99,5 %: {bad:.2f}, сжатие 0,5 %: {thin:.2f}  {"OK" if bad < 1.6 and thin > 0.45 else "ПЛОХО"}')
            if check:
                np.savez(os.path.join(check, f'{name}__{bend}.npz'), P=Q, F=F, U=U)
        write(path, j, bn, J, K, C, rig)


if __name__ == '__main__':
    main()
