"""Build MiniDungeonMapTranslate label data.

Reads tools/labels.json + tools/leatrix_keys.json + LibBabble-SubZone translations (tools/babble.py),
samples only the average background color around each English label from the installed map art
(Leatrix Maps, Dungeon Quest Atlas; no pixels are copied), draws a new text-free "eraser" patch for it,
packs every patch into one atlas and writes:

  MiniDungeonMapTranslate/Textures/Labels.tga   (32-bit RGBA atlas, power of two)
  MiniDungeonMapTranslate/Data/Labels.lua       (patches + translated text per map ID, Leatrix key table)
  reference/preview_<map>_<locale>.png           (private preview only, approximates the in-game text)

The translated text is drawn in game with FontStrings (MiniDungeonMapTranslate/Core.lua STYLES).

Usage (Windows):
  python -m pip install pillow numpy
  python tools/build_labels.py
  python tools/build_labels.py --preview koKR,deDE,ruRU,zhCN
"""
import argparse, json, os, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import babble

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ADDON = "MiniDungeonMapTranslate"
DEFAULT_LEATRIX = r"D:/Game/BattleNet/World of Warcraft/_forever_/Interface/AddOns/Leatrix_Maps"
DEFAULT_DQA = r"D:/Game/BattleNet/World of Warcraft/_forever_/Interface/AddOns/DungeonQuestAtlas/Art/Maps"
DQA_W, DQA_H = 1002, 668  # visible part of Dungeon Quest Atlas' 4x3 tiles of 256
SCALE = 2          # patches are rendered at 2x map pixels (they only hold parchment; text is drawn in game)
ATLAS = 2048       # atlas width (power of two)
PAD = 2
CJK = {"koKR", "zhCN", "zhTW"}

# ---------------------------------------------------------------- patches

def map_slice(leatrix, key, h, cache={}):
    suffix, x, y = key.split(":")
    fn = os.path.join(leatrix, f"Leatrix_Maps_Dungeon_Art{suffix}.blp")
    if fn not in cache:
        cache[fn] = Image.open(fn).convert("RGB")
    return cache[fn].crop((int(x), int(y), int(x) + 1024, int(y) + h))

def dqa_image(dqa_dir, key, cache={}):
    """Dungeon Quest Atlas map picture <key>_1..12.tga (4x3 tiles of 256), visible 1002 x 668."""
    if key not in cache:
        im = Image.new("RGB", (1024, 768))
        for n in range(1, 13):
            tile = Image.open(os.path.join(dqa_dir, f"{key}_{n}.tga")).convert("RGB")
            im.paste(tile.resize((256, 256)), ((n - 1) % 4 * 256, (n - 1) // 4 * 256))
        cache[key] = im.crop((0, 0, DQA_W, DQA_H))
    return cache[key]

def load_map(key, by_map, leatrix_dir=DEFAULT_LEATRIX, dqa_dir=DEFAULT_DQA):
    """labels.json map key -> (image, width, height, Lua key, comment).
    "<game map ID>" = Leatrix Maps image of that dungeon level, "dqa:<KEY>" = Dungeon Quest Atlas picture."""
    if key.startswith("dqa:"):
        return dqa_image(dqa_dir, key[4:]), DQA_W, DQA_H, lua_str(key), "Dungeon Quest Atlas " + key[4:]
    if key not in by_map:
        sys.exit(f"map {key} is not in tools/leatrix_keys.json")
    e = by_map[key]
    return map_slice(leatrix_dir, e["key"], e["h"]), 1024, e["h"], str(int(key)), f"{e['dungeon']} / {e.get('level') or '-'}"

def sample_color(img, text_box, style, pad=6):
    a = np.asarray(img).astype(float)
    x0, y0, x1, y1 = text_box
    if style == "title":  # banner: mid-tone pixels inside the banner
        px = a[y0 - 2:y1 + 2, x0 - 6:x1 + 6].reshape(-1, 3)
        lum = px.mean(1); lo, hi = np.percentile(lum, [45, 75])
        return np.median(px[(lum > lo) & (lum < hi)], axis=0)
    H, W = a.shape[:2]
    X0, Y0, X1, Y1 = max(0, x0 - pad), max(0, y0 - pad), min(W, x1 + pad), min(H, y1 + pad)
    m = np.ones((Y1 - Y0, X1 - X0), bool); m[y0 - Y0:y1 - Y0, x0 - X0:x1 - X0] = False
    return np.median(a[Y0:Y1, X0:X1][m], axis=0)

def side_colors(img, lab):
    """Average (median) colors of the four strips between text_box and cover_box: left, right, top, bottom.
    Only these averages are taken from the map; a strip that is too thin falls back to the overall average."""
    a = np.asarray(img).astype(float)
    cx0, cy0, cx1, cy1 = lab["cover_box"]; tx0, ty0, tx1, ty1 = lab["text_box"]
    overall = sample_color(img, lab["text_box"], lab["style"])
    def med(x0, y0, x1, y1):
        x0, y0, x1, y1 = max(x0, 0), max(y0, 0), min(x1, a.shape[1]), min(y1, a.shape[0])
        if x1 - x0 < 2 or y1 - y0 < 2:
            return overall
        return np.median(a[y0:y1, x0:x1].reshape(-1, 3), axis=0)
    return overall, med(cx0, cy0, tx0, cy1), med(tx1, cy0, cx1, cy1), med(cx0, cy0, cx1, ty0), med(cx0, ty1, cx1, cy1)

def noise(w, h, cell, rng):
    """Smooth value noise in [-1, 1] with feature size `cell` patch pixels."""
    gw, gh = max(2, int(w / cell) + 2), max(2, int(h / cell) + 2)
    n = Image.fromarray((rng.random((gh, gw)) * 255).astype("uint8")).resize((w, h), Image.BICUBIC)
    return np.asarray(n).astype(float) / 127.5 - 1.0

def parchment(w, h, colors, seed, style):
    """Procedural parchment: a color gradient from the four side averages, mottling at a few scales,
    fine grain, sparse dark specks and a few faint fibres. Dark areas get browner, like aged paper."""
    rng = np.random.default_rng(seed)
    overall, left, right, top, bottom = (np.array(c) for c in colors)
    u = np.linspace(0, 1, w)[None, :, None]; v = np.linspace(0, 1, h)[:, None, None]
    if style == "title":
        base = np.broadcast_to(overall, (h, w, 3)).astype(float)
    else:
        # bilinear-ish blend toward each side's average, strongest at that edge
        base = overall + (u - 0.5) * (right - left) * 0.9 + (v - 0.5) * (bottom - top) * 0.9
    S = SCALE
    f = (0.055 * noise(w, h, 24 * S, rng) + 0.045 * noise(w, h, 9 * S, rng)
         + 0.03 * noise(w, h, 3 * S, rng) + 0.035 * noise(w, h, 0.9 * S, rng))
    # fibres: long thin horizontal streaks
    fib = noise(w, h * 1, 1, rng)
    fib = np.asarray(Image.fromarray(((fib + 1) * 127.5).astype("uint8")).resize((max(2, w // (14 * S)), h), Image.BILINEAR)
                     .resize((w, h), Image.BICUBIC)).astype(float) / 127.5 - 1.0
    f += 0.02 * fib
    # specks: sparse small dark dots
    sp = Image.new("L", (w, h), 0); d = ImageDraw.Draw(sp)
    for _ in range(int(w * h / (S * S) / 35)):
        x, y = rng.random() * w, rng.random() * h; r = (0.3 + rng.random() * 0.8) * S
        d.ellipse((x - r, y - r, x + r, y + r), fill=int(60 + rng.random() * 120))
    sp = np.asarray(sp.filter(ImageFilter.GaussianBlur(0.4 * S))).astype(float) / 255
    f -= 0.16 * sp
    if style == "title":
        # banner plate: lighter in the middle, darker toward top/bottom edges
        t = np.abs(np.linspace(-1, 1, h))[:, None]
        f += 0.06 - 0.16 * t ** 2
    k = 1.0 + f[..., None]
    rgb = base * np.concatenate([k, k ** 1.12, k ** 1.3], axis=2)  # darker -> browner
    return np.clip(rgb, 0, 255)

def eraser_alpha(w, h, lab, edge, rng):
    """Soft, slightly irregular edge; always fully opaque over the English text."""
    m = Image.new("L", (w, h), 0)
    ImageDraw.Draw(m).rounded_rectangle((edge, edge, w - 1 - edge, h - 1 - edge), radius=edge * 2, fill=255)
    m = np.asarray(m.filter(ImageFilter.GaussianBlur(edge / 1.4))).astype(float) / 255
    m = np.clip(m + 0.22 * noise(w, h, 5 * SCALE, rng) * (1 - np.abs(2 * m - 1)), 0, 1)  # wobble only the edge
    cx0, cy0, _, _ = lab["cover_box"]; tx0, ty0, tx1, ty1 = lab["text_box"]
    core = Image.new("L", (w, h), 0)
    ImageDraw.Draw(core).rectangle(((tx0 - cx0) * SCALE, (ty0 - cy0) * SCALE, (tx1 - cx0) * SCALE, (ty1 - cy0) * SCALE), fill=255)
    core = np.asarray(core.filter(ImageFilter.GaussianBlur(SCALE))).astype(float) / 255
    return np.maximum(m, core)

def make_eraser(img, lab, seed):
    """Text-free patch that hides the English label."""
    x0, y0, x1, y1 = lab["cover_box"]
    w, h = (x1 - x0) * SCALE, (y1 - y0) * SCALE
    rgb = parchment(w, h, side_colors(img, lab), seed, lab["style"])
    alpha = eraser_alpha(w, h, lab, (3 if lab["style"] == "title" else 4) * SCALE, np.random.default_rng(seed + 7919))
    out = np.concatenate([rgb, alpha[..., None] * 255], axis=2)
    return Image.fromarray(out.astype("uint8"), "RGBA")

def make_glow():
    """White soft rounded plate (flat middle, long soft edge); tinted in game with SetVertexColor
    and stretched behind label text. A flat middle keeps the text evenly lit instead of a spotlight."""
    w, h = 64 * SCALE // 2, 32 * SCALE // 2
    yy, xx = np.mgrid[0:h, 0:w]
    u, v = np.abs((xx + 0.5) / w * 2 - 1), np.abs((yy + 0.5) / h * 2 - 1)
    d = (u ** 4 + v ** 4) ** 0.25          # squircle distance: 0 centre, 1 edge
    t = np.clip((1.0 - d) / (1.0 - 0.35), 0, 1)
    a = t * t * (3 - 2 * t)                # smoothstep: flat inside d < 0.35, soft fade to the edge
    im = Image.new("RGBA", (w, h), (255, 255, 255, 0))
    im.putalpha(Image.fromarray((np.clip(a, 0, 1) * 255).astype("uint8")))
    return im

def pack(patches):
    """Shelf packer. patches: list of (name, Image). Returns {name: (x, y, w, h)}."""
    order = sorted(patches, key=lambda p: -p[1].height)
    x = y = shelf = 0; pos = {}
    for name, im in order:
        w, h = im.size
        if x + w + PAD > ATLAS:
            x, y, shelf = 0, y + shelf + PAD, 0
        if y + h > ATLAS:
            sys.exit("atlas full: raise ATLAS or split into several atlases")
        pos[name] = (x, y, w, h); x += w + PAD; shelf = max(shelf, h)
    return pos

# ---------------------------------------------------------------- text

def split_lines(text, loc, want):
    """Split a long translation into `want` (1 or 2) lines like the English label."""
    if want < 2:
        return [text]
    if " " in text:
        if len(text) < (6 if loc in CJK else 12):
            return [text]
        spaces = [i for i, c in enumerate(text) if c == " "]
        i = min(spaces, key=lambda i: abs(i - len(text) / 2))
        return [text[:i], text[i + 1:]]
    if loc in ("zhCN", "zhTW") and len(text) >= 6:
        i = (len(text) + 1) // 2
        return [text[:i], text[i:]]
    return [text]

def load_unofficial():
    """tools/unofficial_names.json: {locale: {English: temporary translation}} for names not in the game data."""
    fn = os.path.join(ROOT, "tools", "unofficial_names.json")
    if not os.path.exists(fn):
        return {}
    return {k: v for k, v in json.load(open(fn, encoding="utf-8")).items() if not k.startswith("_")}

def translations(lab, trans, upper_locales, unofficial, missing, used_unofficial):
    """({locale: [lines]} for every locale that needs a patch, {locales using an unofficial name}).
    Order: labels.json "text" override > official name (Babble) > tools/unofficial_names.json."""
    out, temp = {}, set()
    for loc, table in trans.items():
        lines = (lab.get("text") or {}).get(loc)
        if not lines:
            t = table.get(lab["name"])
            if t is None:
                t = unofficial.get(loc, {}).get(lab["name"])
                if t is None:
                    missing.setdefault(loc, []).append(lab["name"])
                    continue
                temp.add(loc)
                used_unofficial.append((loc, lab["name"], t))
            if t.casefold() == lab["name"].casefold():
                continue  # same as the English art: keep the original
            lines = split_lines(t, loc, lab.get("lines", 1))
        if loc in upper_locales:
            lines = [ln.upper() for ln in lines]
        out[loc] = lines
    return out, temp

def lua_str(s):
    return '"' + s.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n") + '"'

# ---------------------------------------------------------------- preview (private, approximate)

# Rough stand-ins for the in-game fonts (2002B, FRIZQT__, ARHei...) and Core.lua STYLES.
PREVIEW_FONTS = {
    "koKR": [r"C:/Windows/Fonts/malgunbd.ttf"],
    "zhCN": [r"C:/Windows/Fonts/msyhbd.ttc"],
    "zhTW": [r"C:/Windows/Fonts/msjhbd.ttc"],
    "*":    [r"C:/Windows/Fonts/georgiab.ttf", r"C:/Windows/Fonts/arialbd.ttf"],
}
# layers: (rgba, "ring", radius, dirs) or (rgba, "off", dx, dy); gradient: main text colors top -> bottom
def _c(*v):
    return tuple(int(round(x * 255)) for x in v)
PREVIEW_STYLES = {
    "title": {"size": 19, "color": _c(0.96, 0.80, 0.33), "glow": None,
              "gradient": [_c(1.00, 0.95, 0.62), _c(0.99, 0.85, 0.40), _c(0.94, 0.71, 0.23), _c(0.82, 0.55, 0.14)],
              "layers": [(_c(0.12, 0.06, 0.00, 0.35), "ring", 2.0, 16), (_c(0.08, 0.04, 0.00, 0.75), "off", 0.7, 1.8),
                         (_c(0.22, 0.11, 0.02, 1.00), "ring", 1.1, 8), (_c(1.00, 0.96, 0.72, 0.55), "off", -0.45, -0.55)]},
    "label": {"size": 12, "color": _c(0.22, 0.14, 0.04), "glow": (_c(0.96, 0.88, 0.55, 0.45), 7, 5),
              "layers": [(_c(1.00, 0.93, 0.60, 0.20), "ring", 2.3, 16), (_c(1.00, 0.93, 0.60, 0.35), "ring", 1.4, 12),
                         (_c(0.99, 0.92, 0.60, 0.55), "ring", 0.7, 8)]},
}

def preview_font(loc, size):
    for path in PREVIEW_FONTS.get(loc, PREVIEW_FONTS["*"]):
        if os.path.exists(path):
            return ImageFont.truetype(path, size)
    return ImageFont.load_default(size)

def preview_text(prev, lab, lines, loc, glow_im):
    st = PREVIEW_STYLES[lab["style"]]
    S = SCALE
    x0, y0, x1, y1 = lab["text_box"]; cx0, cy0, cx1, cy1 = lab["cover_box"]
    M = 24  # work on an enlarged crop around the label only
    rx0, ry0 = max(0, cx0 - M), max(0, cy0 - M)
    rx1, ry1 = min(prev.width, cx1 + M), min(prev.height, cy1 + M)
    big = prev.crop((rx0, ry0, rx1, ry1)).resize(((rx1 - rx0) * S, (ry1 - ry0) * S), Image.LANCZOS)
    cx, cy = ((x0 + x1) / 2 - rx0) * S, ((y0 + y1) / 2 - ry0) * S
    size = st["size"] * lab.get("size", 1.0)
    text = "\n".join(lines)
    f = preview_font(loc, int(size * S))
    d0 = ImageDraw.Draw(big)
    bb = d0.multiline_textbbox((cx, cy), text, font=f, anchor="mm", align="center", spacing=S)
    maxw = (cx1 - cx0) * 0.94 * S
    def fit(t, base):  # same rule as Core.lua Fit/SplitTwo
        fb = preview_font(loc, int(base * S))
        w_ = d0.multiline_textbbox((cx, cy), t, font=fb, anchor="mm", align="center", spacing=S)
        w_ = w_[2] - w_[0]
        return base * maxw / w_ if w_ > maxw else base
    base = size
    size = fit(text, base)
    if size < base * 0.75 and "\n" not in text and " " in text:
        sp = [i for i, c in enumerate(text) if c == " "]
        i = min(sp, key=lambda i: abs(i - len(text) / 2))
        two = text[:i] + "\n" + text[i + 1:]
        if fit(two, base) > size:
            text, size = two, fit(two, base)
    f = preview_font(loc, int(size * S))
    bb = d0.multiline_textbbox((cx, cy), text, font=f, anchor="mm", align="center", spacing=S)
    tw, th = bb[2] - bb[0], bb[3] - bb[1]
    if st["glow"]:
        col, px, py = st["glow"]
        gw, gh = int(tw + 2 * px * S), int(th + 2 * py * S)
        g = glow_im.resize((gw, gh), Image.BICUBIC)
        arr = np.asarray(g).astype(float); arr[..., :3] = col[:3]; arr[..., 3] *= col[3] / 255
        big.alpha_composite(Image.fromarray(arr.astype("uint8"), "RGBA"), (int(cx - gw / 2), int(cy - gh / 2)))
    L = Image.new("RGBA", big.size, (0, 0, 0, 0))
    def draw(dx, dy, col):
        T = Image.new("RGBA", big.size, (0, 0, 0, 0))
        ImageDraw.Draw(T).multiline_text((cx + dx * S, cy + dy * S), text, font=f, fill=col, anchor="mm", align="center", spacing=S)
        L.alpha_composite(T)
    for col, kind, a1, a2 in st["layers"]:
        if kind == "ring":
            offs = [(a1 * np.cos(2 * np.pi * k / a2), a1 * np.sin(2 * np.pi * k / a2)) for k in range(a2)]
        else:
            offs = [(a1, a2)]
        for ox, oy in offs: draw(ox, oy, col)
    if st.get("gradient"):
        # main text filled with a stepped vertical gradient (like the clipped bands in game)
        mask = Image.new("L", big.size, 0)
        ImageDraw.Draw(mask).multiline_text((cx, cy), text, font=f, fill=255, anchor="mm", align="center", spacing=S)
        fill = np.zeros((big.size[1], big.size[0], 4), "uint8")
        n = len(st["gradient"]); top = cy - th / 2
        for yy in range(big.size[1]):
            i = min(n - 1, max(0, int((yy - top) / max(th / n, 1))))
            fill[yy, :, :3] = st["gradient"][i][:3]
        fill[..., 3] = np.asarray(mask)
        L.alpha_composite(Image.fromarray(fill, "RGBA"))
    else:
        draw(0, 0, st["color"][:3] + (255,))
    big.alpha_composite(L)
    prev.paste(big.resize((rx1 - rx0, ry1 - ry0), Image.LANCZOS), (rx0, ry0))
    return prev

# ---------------------------------------------------------------- main

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--leatrix", default=DEFAULT_LEATRIX)
    ap.add_argument("--dqa", default=DEFAULT_DQA)
    ap.add_argument("--babble", default=babble.DEFAULT_DIR)
    ap.add_argument("--preview", default="koKR", help="comma separated locales for reference/ previews ('' for none)")
    args = ap.parse_args()

    cfg = json.load(open(os.path.join(ROOT, "tools", "labels.json"), encoding="utf-8"))
    keys = json.load(open(os.path.join(ROOT, "tools", "leatrix_keys.json"), encoding="utf-8"))
    by_map = {e["map"]: e for e in keys}
    trans = babble.load(args.babble)
    upper = set(cfg.get("uppercase_locales", []))
    unofficial = load_unofficial()
    missing, used_unofficial, temp = {}, [], {}

    patches, slices, texts, info = [], {}, {}, {}
    seed = 0
    for mid, m in cfg["maps"].items():
        img, iw, ih, lkey, comment = load_map(mid, by_map, args.leatrix, args.dqa)
        slices[mid] = img; info[mid] = (iw, ih, lkey, comment)
        for lab in m["labels"]:
            name = f"{mid}|{lab['id']}"
            patches.append((name, make_eraser(img, lab, seed))); seed += 1
            texts[name], temp[name] = translations(lab, trans, upper, unofficial, missing, used_unofficial)
    glow = make_glow()
    patches.append(("_glow", glow))
    pos = pack(patches)
    used = max(y + h for x, y, w, h in pos.values())
    AH = 1
    while AH < used: AH *= 2
    atlas = Image.new("RGBA", (ATLAS, AH), (0, 0, 0, 0))
    for name, im in patches:
        x, y, _, _ = pos[name]; atlas.paste(im, (x, y))
    addon = os.path.join(ROOT, ADDON)
    atlas.save(os.path.join(addon, "Textures", "Labels.tga"), compression=None)

    def tc(name):
        x, y, w, h = pos[name]
        return x / ATLAS, (x + w) / ATLAS, y / AH, (y + h) / AH
    out = ["-- Generated by tools/build_labels.py. Do not edit by hand.", "local _, ns = ...",
           f'ns.AtlasPath = "Interface\\\\AddOns\\\\{ADDON}\\\\Textures\\\\Labels"',
           "ns.Glow = { %.6f, %.6f, %.6f, %.6f }" % tc("_glow"), "",
           "-- [game map ID] = Leatrix Maps image of that level, [\"dqa:<KEY>\"] = Dungeon Quest Atlas picture.",
           "-- iw = image width in pixels (style sizes are in those pixels). x/y/w/h: eraser patch, cx/cy: text",
           "-- center, mw: max text width (fractions of the image), e: eraser texcoords, text: per locale",
           "-- (missing = keep the original)",
           "ns.Maps = {"]
    for mid, m in cfg["maps"].items():
        iw, mh, lkey, comment = info[mid]
        out.append(f"\t[{lkey}] = {{ iw = {iw}, -- {comment}")
        for lab in m["labels"]:
            name = f"{mid}|{lab['id']}"
            cx0, cy0, cx1, cy1 = lab["cover_box"]; tx0, ty0, tx1, ty1 = lab["text_box"]
            extra = ", size = %.3f" % lab["size"] if "size" in lab else ""
            out.append("\t\t{ id = %s, style = %s%s, -- %s" % (lua_str(lab["id"]), lua_str(lab["style"]), extra, lab["name"]))
            out.append("\t\t  x = %.5f, y = %.5f, w = %.5f, h = %.5f, cx = %.5f, cy = %.5f, mw = %.5f," % (
                cx0 / iw, cy0 / mh, (cx1 - cx0) / iw, (cy1 - cy0) / mh,
                (tx0 + tx1) / 2 / iw, (ty0 + ty1) / 2 / mh, (cx1 - cx0) * 0.94 / iw))
            out.append("\t\t  e = { %.6f, %.6f, %.6f, %.6f }," % tc(name))
            out.append("\t\t  text = {")
            for loc, lines in sorted(texts[name].items()):
                mark = " -- UNOFFICIAL: tools/unofficial_names.json" if loc in temp[name] else ""
                out.append(f"\t\t\t{loc} = {lua_str(chr(10).join(lines))},{mark}")
            out.append("\t\t},")
            if temp[name]:  # locales showing a temporary (unofficial) name; see /mdmt dump
                out.append("\t\t  unofficial = { %s }," % ", ".join(f"{loc} = true" for loc in sorted(temp[name])))
            out.append("\t\t},")
        out.append("\t},")
    out.append("}")
    out.append("")
    out.append("-- Leatrix Maps: \"<art suffix>:<x>:<y>\" of the map image -> game map ID (all Leatrix dungeon maps)")
    out.append("ns.LeatrixKeys = {")
    for e in keys:
        out.append(f"\t[{lua_str(e['key'])}] = {int(e['map'])}, -- {e['dungeon']} / {e.get('level') or '-'}")
    out.append("}")
    open(os.path.join(addon, "Data", "Labels.lua"), "w", encoding="utf-8", newline="\n").write("\n".join(out) + "\n")

    os.makedirs(os.path.join(ROOT, "reference"), exist_ok=True)
    pmap = dict(patches)
    for loc in [s for s in args.preview.split(",") if s]:
        for mid, img in slices.items():  # private preview: contains Leatrix map art, never publish
            prev = img.convert("RGBA")
            for lab in cfg["maps"][mid]["labels"]:
                name = f"{mid}|{lab['id']}"
                if loc not in texts[name]: continue
                x0, y0, x1, y1 = lab["cover_box"]
                prev.alpha_composite(pmap[name].resize((x1 - x0, y1 - y0), Image.LANCZOS), (x0, y0))
            for lab in cfg["maps"][mid]["labels"]:
                name = f"{mid}|{lab['id']}"
                if loc in texts[name]:
                    prev = preview_text(prev, lab, texts[name][loc], loc, glow)
            prev.convert("RGB").save(os.path.join(ROOT, "reference", f"preview_{mid.replace(':', '_')}_{loc}.png"))
    n = sum(len(m["labels"]) for m in cfg["maps"].values())
    print(f"{n} labels, {len(cfg['maps'])} maps, {len(trans)} locales -> Labels.tga / Labels.lua")
    if used_unofficial:
        print("UNOFFICIAL (temporary) names in use, from tools/unofficial_names.json:")
        for loc, en, t in sorted(set(used_unofficial)):
            print(f"  {loc}  {en} -> {t}")
    for loc in sorted(missing):
        names = sorted(set(missing[loc]))
        print(f"no translation, English kept: {loc} {len(names)}" + (f": {', '.join(names)}" if loc == "koKR" else ""))

if __name__ == "__main__":
    main()
