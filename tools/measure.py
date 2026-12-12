"""Helpers for measuring label boxes on a map picture (writes only to reference/, which is git-ignored).

  python tools/measure.py grid 2994                     # whole picture with a 50 px coordinate grid
  python tools/measure.py grid 2994 300 40 700 200 3  # crop x0 y0 x1 y1 at 3x with a 10 px grid
  python tools/measure.py refine 2994 x0 y0 x1 y1   # tight box of the bright lettering inside a rough box
  python tools/measure.py overlay 2994                   # labels.json boxes drawn on the picture
  python tools/measure.py overlay 2994 frag.json    # ... or the boxes of a fragment file

Map keys are the labels.json keys: a game map ID (Leatrix Maps image) or another addon's picture ("dj:<file>", "bdm:<name>", ...).
"""
import json, os, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFont

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build_labels as bl

OUT = os.path.join(bl.ROOT, "reference", "measure")

def image(key):
    keys = json.load(open(os.path.join(bl.ROOT, "tools", "leatrix_keys.json"), encoding="utf-8"))
    return bl.load_map(key, {e["map"]: e for e in keys})[0]

def font(size):
    for path in (r"C:/Windows/Fonts/arialbd.ttf", r"C:/Windows/Fonts/malgunbd.ttf"):
        if os.path.exists(path):
            return ImageFont.truetype(path, size)
    return ImageFont.load_default()

def save(im, name):
    os.makedirs(OUT, exist_ok=True)
    path = os.path.join(OUT, name.replace(":", "_") + ".png")
    im.save(path)
    print(path)

def grid(key, x0=None, y0=None, x1=None, y1=None, scale=1):
    im = image(key)
    if x0 is None:
        x0, y0, x1, y1 = 0, 0, im.width, im.height
    scale, step = int(scale), (10 if int(scale) > 1 else 50)
    c = im.crop((x0, y0, x1, y1)).resize(((x1 - x0) * scale, (y1 - y0) * scale), Image.LANCZOS)
    d = ImageDraw.Draw(c); f = font(11 if scale == 1 else 12)
    for x in range((x0 // step + 1) * step, x1, step):
        major = x % (step * 5) == 0 or step == 50
        d.line([((x - x0) * scale, 0), ((x - x0) * scale, c.height)], fill=(255, 0, 0) if major else (0, 170, 255), width=1)
        if major: d.text(((x - x0) * scale + 2, 2), str(x), font=f, fill=(255, 255, 0), stroke_width=2, stroke_fill=(0, 0, 0))
    for y in range((y0 // step + 1) * step, y1, step):
        major = y % (step * 5) == 0 or step == 50
        d.line([(0, (y - y0) * scale), (c.width, (y - y0) * scale)], fill=(255, 0, 0) if major else (0, 170, 255), width=1)
        if major: d.text((2, (y - y0) * scale + 2), str(y), font=f, fill=(255, 255, 0), stroke_width=2, stroke_fill=(0, 0, 0))
    save(c, f"{key}_grid" + ("" if (x0, y0) == (0, 0) and scale == 1 else f"_{x0}_{y0}"))

def refine(key, x0, y0, x1, y1):
    """Bright lettering (light text with a dark outline) inside the rough box -> tight box."""
    a = np.asarray(image(key).crop((x0, y0, x1, y1))).astype(float)
    lum = a.mean(axis=2)
    med, top = np.median(lum), np.percentile(lum, 99)
    mask = lum > med + 0.55 * (top - med)
    rows, cols = np.where(mask.sum(axis=1) >= 2)[0], np.where(mask.sum(axis=0) >= 2)[0]
    if len(rows) == 0:
        print("nothing found"); return
    tx0, ty0, tx1, ty1 = x0 + cols[0] - 1, y0 + rows[0] - 1, x0 + cols[-1] + 2, y0 + rows[-1] + 2
    print(f'"text_box": [{tx0}, {ty0}, {tx1}, {ty1}], "cover_box": [{tx0 - 8}, {ty0 - 6}, {tx1 + 8}, {ty1 + 6}]')

def overlay(key, fragment=None):
    """Boxes from labels.json, or from a fragment file with the same {"maps": {key: {"labels": [...]}}} shape."""
    cfg = json.load(open(fragment or os.path.join(bl.ROOT, "tools", "labels.json"), encoding="utf-8"))
    cfg = cfg if "maps" in cfg else {"maps": cfg}
    im = image(key).convert("RGB"); d = ImageDraw.Draw(im); f = font(11)
    for lab in cfg["maps"].get(key, {}).get("labels", []):
        d.rectangle(lab["cover_box"], outline=(0, 255, 0))
        d.rectangle(lab["text_box"], outline=(255, 0, 0))
        d.text((lab["cover_box"][0], lab["cover_box"][3] + 1), lab["id"], font=f, fill=(255, 255, 0), stroke_width=2, stroke_fill=(0, 0, 0))
    save(im, f"{key}_overlay")

if __name__ == "__main__":
    cmd, key, *rest = sys.argv[1:]
    if cmd == "overlay":
        overlay(key, *rest)
    else:
        {"grid": grid, "refine": refine}[cmd](key, *[int(v) for v in rest])
