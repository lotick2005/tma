#!/usr/bin/env python3
"""Склейка кадров в листы с подписями (полировка демо 7, п. 7).

Запуск: python3 tools/tests/contact_sheet.py <папка с кадрами> <куда: префикс листа> [колонок=4] [на лист=12]
Листы — JPEG (<префикс>_01.jpg …): в репозитории легче PNG.
Подпись кадра — из файла <кадр>.txt рядом (если есть), иначе имя файла. Кадры — по алфавиту.
"""
import os
import sys

from PIL import Image, ImageDraw, ImageFont


def font(size):
    for p in ["/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf", "/usr/share/fonts/dejavu/DejaVuSans.ttf"]:
        if os.path.exists(p):
            return ImageFont.truetype(p, size)
    return ImageFont.load_default()


def main():
    src, prefix = sys.argv[1], sys.argv[2]
    cols = int(sys.argv[3]) if len(sys.argv) > 3 else 4
    per = int(sys.argv[4]) if len(sys.argv) > 4 else 12
    files = sorted(f for f in os.listdir(src) if f.endswith(".png"))
    if not files:
        print("нет кадров в", src)
        return
    w, h = Image.open(os.path.join(src, files[0])).size
    tw = 320
    th = int(h * tw / w)
    cap = 34
    f = font(13)
    sheets = []
    for n in range(0, len(files), per):
        chunk = files[n:n + per]
        rows = (len(chunk) + cols - 1) // cols
        sheet = Image.new("RGB", (cols * tw, rows * (th + cap)), (24, 24, 24))
        d = ImageDraw.Draw(sheet)
        for i, name in enumerate(chunk):
            im = Image.open(os.path.join(src, name)).convert("RGB").resize((tw, th), Image.NEAREST)
            x = (i % cols) * tw
            y = (i // cols) * (th + cap)
            sheet.paste(im, (x, y))
            txt_path = os.path.join(src, name[:-4] + ".txt")
            label = open(txt_path, encoding="utf-8").read().strip() if os.path.exists(txt_path) else name[:-4]
            lines = [label[k:k + 44] for k in range(0, len(label), 44)][:2]
            for li, line in enumerate(lines):
                d.text((x + 4, y + th + 2 + li * 15), line, fill=(235, 225, 200), font=f)
        out = "%s_%02d.jpg" % (prefix, n // per + 1)
        sheet.save(out, quality=88, optimize=True)
        sheets.append(out)
    print("\n".join(sheets))


if __name__ == "__main__":
    main()
