"""Убрать из-под одежды то, чего снаружи не видно (внутренняя стенка подола, ноги под юбкой): после упрощения
они протыкают ткань на каждом шаге. python3 clean_robe.py <in.glb> <out.glb> <рост_м>
Режутся юбка и спина под покрывалом; руки, голова и всё видимое остаются. Нужен trimesh + embreex."""
import sys
import numpy as np, trimesh
SRC, OUT, H = sys.argv[1], sys.argv[2], float(sys.argv[3])
g = list(trimesh.load(SRC).geometry.values())[0]
g.apply_translation([0, -g.bounds[0][1], 0]); g.apply_scale(H / g.extents[1])
c, n = g.triangles_center, g.face_normals
seen = np.zeros(len(c), bool)
for el in (-12, 0, 25):
    for az in range(0, 360, 15):
        e, a = np.radians(el), np.radians(az)
        d = np.array([np.cos(e) * np.sin(a), np.sin(e), np.cos(e) * np.cos(a)])
        idx = np.where(~seen & (n @ d > 0.02))[0]
        if len(idx):
            hit = g.ray.intersects_any(c[idx] + n[idx] * 0.0008, np.tile(d, (len(idx), 1)))
            seen[idx[~hit]] = True
y, z = c[:, 1] / H, c[:, 2] / H
skirt = (y > 0.13) & (y < 0.56) & (np.abs(c[:, 0]) / H < 0.165) & ~((z < -0.055) & (y > 0.30))
# спина под покрывалом: платье и изнанка покрывала между поясом и шеей
skirt |= (y > 0.42) & (y < 0.86) & (z < -0.02) & (np.abs(c[:, 0]) / H < 0.17)
keep = seen | ~skirt
# одиночные «невидимые» треугольники среди видимых (дно складок) оставить, видимые крошки внутри — убрать
adj = g.face_adjacency
for _ in range(4):
    k = np.zeros(len(c)); s = np.zeros(len(c))
    for i, j in ((0, 1), (1, 0)):
        np.add.at(k, adj[:, i], 1); np.add.at(s, adj[:, i], keep[adj[:, j]])
    f = s / np.maximum(k, 1)
    keep = np.where(skirt & (f > 0.6), True, np.where(skirt & (f < 0.35), False, keep))
g.update_faces(keep)
# мелкие островки внутри
g.remove_unreferenced_vertices()
print('убрано', int((~keep).sum()), 'осталось', len(g.faces))
g.export(OUT)
