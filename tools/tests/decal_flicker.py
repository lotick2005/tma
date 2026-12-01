#!/usr/bin/env python3
"""Мерцание плоских пятен с полом (полировка демо 8, п. 2): считает по кадрам tools/tests/decal_flicker.gd.

Запуск: python3 tools/tests/decal_flicker.py <папка кадров> [<куда сохранить 3 кадра на место и проход>]
Мерцающий пиксель — в трёх кадрах подряд A, B, C: A ≈ C (разница < 14), а B отличается от обоих больше чем на 36
(сумма по RGB) — туда-сюда-обратно за два кадра; камера едет на 3 мм за кадр, честные изменения плавные.
Считаются только пиксели крови (красноватые в любом из трёх кадров). Печатает таблицу: место, проход, мерцающих
пикселей на кадр (среднее и максимум).
"""
import os
import sys

import numpy as np
from PIL import Image


def main():
    src = sys.argv[1]
    keep = sys.argv[2] if len(sys.argv) > 2 else ""
    groups = {}
    for f in sorted(os.listdir(src)):
        if not f.endswith(".png"):
            continue
        lbl = open(os.path.join(src, f[:-4] + ".txt"), encoding="utf-8").read().split("|")
        key = (int(lbl[0]), lbl[1], lbl[2])
        groups.setdefault(key, []).append((int(lbl[3]), os.path.join(src, f)))
    print("| место | проход | мерцающих пикселей на кадр (среднее / макс.) |")
    print("|---|---|---|")
    for key in sorted(groups):
        frames = [np.asarray(Image.open(p).convert("RGB"), dtype=np.int32) for _, p in sorted(groups[key])]
        counts = []
        for a, b, c in zip(frames, frames[1:], frames[2:]):
            red = np.zeros(a.shape[:2], bool)
            for x in (a, b, c):
                red |= (x[..., 0] > 25) & (x[..., 0] > x[..., 1] * 2.5) & (x[..., 0] > x[..., 2] * 2.0)
            ac = np.abs(a - c).sum(-1)
            ab = np.abs(a - b).sum(-1)
            bc = np.abs(b - c).sum(-1)
            counts.append(int(((ac < 14) & (ab > 36) & (bc > 36) & red).sum()))
        print("| %s | %s | %.1f / %d |" % (key[1], key[2], float(np.mean(counts)), max(counts)))
        if keep:
            os.makedirs(keep, exist_ok=True)
            for i in (0, len(frames) // 2, len(frames) - 1):
                p = sorted(groups[key])[i][1]
                base = "%d_%s_%02d" % (key[0], "a" if key[2].startswith("без") else "b", i)
                Image.open(p).save(os.path.join(keep, base + ".png"))
                with open(os.path.join(keep, base + ".txt"), "w", encoding="utf-8") as fo:
                    fo.write("%s, %s, кадр %d" % (key[1], key[2], i))


if __name__ == "__main__":
    main()
