"""Build MiniDungeonMapTranslate label data.

Reads tools/labels.json + tools/leatrix_keys.json + LibBabble-SubZone translations (tools/babble.py),
samples only the average background color around each English label from the installed map art
(Leatrix Maps, Dungeon Quest Atlas; no pixels are copied), draws a new text-free "eraser" patch for it,
packs every patch into one atlas and writes:

  MiniDungeonMapTranslate/Textures/Labels<N>.tga (32-bit RGBA atlas pages, 2048 wide, power-of-two high)
  MiniDungeonMapTranslate/Textures/Glow.tga
  MiniDungeonMapTranslate/Data/Labels.lua       (patches + translated text per map ID, Leatrix key table)
  reference/preview_<map>_<locale>.png           (private preview only, approximates the in-game text)

The translated text is drawn in game with FontStrings (MiniDungeonMapTranslate/Core.lua STYLES).

Usage (Windows):
  python -m pip install pillow numpy
  python tools/build_labels.py
  python tools/build_labels.py --preview koKR,deDE,ruRU,zhCN
"""
import argparse, json, os, re, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import babble

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ADDON = "MiniDungeonMapTranslate"
DEFAULT_LEATRIX = r"D:/Game/BattleNet/World of Warcraft/_forever_/Interface/AddOns/Leatrix_Maps"
DEFAULT_DQA = r"D:/Game/BattleNet/World of Warcraft/_forever_/Interface/AddOns/DungeonQuestAtlas/Art/Maps"
DQA_W, DQA_H = 1002, 668  # visible part of Dungeon Quest Atlas' 4x3 tiles of 256
# DungeonJournal (Exehn) map pictures; MDMT_DJ_DIR overrides (e.g. an unpacked download when it is not installed)
DEFAULT_DJ = os.environ.get("MDMT_DJ_DIR",
                            r"D:/Game/BattleNet/World of Warcraft/_forever_/Interface/AddOns/ForeverDungeonJournal/Media")

def dj_image(dj_dir, name, cache={}):
    """DungeonJournal picture Media/<name> (1024 x 683 of a 1024 x 1024 texture) or Media/Maps/<name>
    (game-map copies: 1002 x 668 of 1024 x 1024). Returns (image, width, height)."""
    if name not in cache:
        for sub, (w, h) in (("", (1024, 683)), ("Maps", (1002, 668))):
            for ext in (".tga", ".blp"):
                fn = os.path.join(dj_dir, sub, name + ext)
                if os.path.exists(fn):
                    cache[name] = (Image.open(fn).convert("RGB").crop((0, 0, w, h)), w, h)
                    break
            if name in cache:
                break
        else:
            sys.exit(f"DungeonJournal picture {name} not found in {dj_dir} (set MDMT_DJ_DIR)")
    return cache[name]

# Beester's Dungeon Maps (beest_er): pictures of 1536 x 1024 in two files, Media/Maps/<name>a (1024 wide) and <name>b (512)
DEFAULT_BDM = os.environ.get("MDMT_BDM_DIR",
                             r"D:/Game/BattleNet/World of Warcraft/_forever_/Interface/AddOns/BeestersDungeonMaps")
BDM_W, BDM_H = 1536, 1024

def bdm_image(bdm_dir, name, cache={}):
    if name not in cache:
        im = Image.new("RGB", (BDM_W, BDM_H))
        for half, x in (("a", 0), ("b", 1024)):
            fn = os.path.join(bdm_dir, "Media", "Maps", f"{name}{half}.blp")
            if not os.path.exists(fn):
                sys.exit(f"Beester's Dungeon Maps picture {name}{half} not found in {bdm_dir} (set MDMT_BDM_DIR)")
            im.paste(Image.open(fn).convert("RGB"), (x, 0))
        cache[name] = im
    return cache[name]

# Forever Dungeon Routes (Checkov23): its copies of the game's classic map tiles (English, used on every client)
DEFAULT_FDR = os.environ.get("MDMT_FDR_DIR",
                             r"D:/Game/BattleNet/World of Warcraft/_forever_/Interface/AddOns/ForeverDungeonRoutes")

def fdr_image(fdr_dir, map_id, cache={}):
    """Forever Dungeon Routes floor <uiMapID>: its 12 tiles (tiles/<file ID>.blp, listed in Data/Floors.lua) -> 1002 x 668.
    Only floors whose entry has a tiles line right after its name line (floors without tiles show minimap pictures)."""
    if "floors" not in cache:
        src = open(os.path.join(fdr_dir, "Data", "Floors.lua"), encoding="utf-8").read()
        cache["floors"] = {m.group(1): [int(x) for x in m.group(2).split(",")]
                           for m in re.finditer(r'\[(\d+)\] = \{ name = [^\n]*\n\s*tiles = \{([^}]*)\}', src)}
    if map_id not in cache:
        ids = cache["floors"].get(map_id)
        if not ids:
            sys.exit(f"Forever Dungeon Routes floor {map_id} has no tiles in {fdr_dir}")
        im = Image.new("RGB", (1024, 768))
        for i, fid in enumerate(ids):
            im.paste(Image.open(os.path.join(fdr_dir, "tiles", f"{fid}.blp")).convert("RGB"), ((i % 4) * 256, (i // 4) * 256))
        cache[map_id] = im.crop((0, 0, DQA_W, DQA_H))
    return cache[map_id]

# NeedRoll (mikebvs): its own pictures Media/Maps/<Name>_1..12.tga (4x3 tiles of 256), visible 1002 x 668
DEFAULT_NR = os.environ.get("MDMT_NR_DIR",
                            r"D:/Game/BattleNet/World of Warcraft/_forever_/Interface/AddOns/NeedRoll")

def tiles_image(folder, name, addon, cache={}):
    """A picture in 4x3 tiles of 256, <folder>/<name>_1..12.tga, visible 1002 x 668."""
    if (folder, name) not in cache:
        im = Image.new("RGB", (1024, 768))
        for n in range(1, 13):
            fn = os.path.join(folder, f"{name}_{n}.tga")
            if not os.path.exists(fn):
                sys.exit(f"{addon} picture {name}_{n} not found in {folder}")
            im.paste(Image.open(fn).convert("RGB").resize((256, 256)), ((n - 1) % 4 * 256, (n - 1) // 4 * 256))
        cache[folder, name] = im.crop((0, 0, DQA_W, DQA_H))
    return cache[folder, name]

def nr_image(nr_dir, name):
    return tiles_image(os.path.join(nr_dir, "Media", "Maps"), name, "NeedRoll (MDMT_NR_DIR)")

# OpenMap: pictures of the new dungeons Media/Textures/Forever/MapDungeonDrawn/<name>_1..12.tga, and English copies of the
# game's classic dungeon maps, MapTile/<file ID>.blp, a floor's 12 tiles listed in Data/Forever/DungeonMaps.lua
DEFAULT_OM = os.environ.get("MDMT_OM_DIR",
                            r"D:/Game/BattleNet/World of Warcraft/_forever_/Interface/AddOns/OpenMap")

def om_image(om_dir, name):
    return tiles_image(os.path.join(om_dir, "Media", "Textures", "Forever", "MapDungeonDrawn"), name, "OpenMap (MDMT_OM_DIR)")

def om_floors(om_dir):
    """{ first tile's file ID: the floor's 12 file IDs } of OpenMap's classic dungeon maps."""
    src = open(os.path.join(om_dir, "Data", "Forever", "DungeonMaps.lua"), encoding="utf-8").read()
    floors = [[x.strip() for x in m.split(",")] for m in re.findall(r"tiles = \{ ([\d, ]+) \}", src)]
    return {ids[0]: ids for ids in floors}

def om_floor_image(om_dir, first, cache={}):
    if first not in cache:
        im = Image.new("RGB", (1024, 768))
        for i, fid in enumerate(om_floors(om_dir)[first]):
            tile = Image.open(os.path.join(om_dir, "Media", "Textures", "Forever", "MapTile", fid + ".blp")).convert("RGB")
            im.paste(tile.resize((256, 256)), (i % 4 * 256, i // 4 * 256))
        cache[first] = im.crop((0, 0, DQA_W, DQA_H))
    return cache[first]

# "old:<key>": older versions of Santiago Reyes' pictures (place names elsewhere than on Leatrix Maps 1.60.39's picture
# <key>) that other map addons still ship, and the addon file the boxes were measured on (1024 x 683 of 1024 x 1024).
# tools/check_pictures.py tells which addon has which version.
OLD = {
    "2959": ("dj", "DalaranCityMap"), "2970": ("fdr", "drownedcity"), "2974": ("dj", "BlackmawHoldGroveMap"),
    "2999": ("dj", "RuinsOfLordaeronMap"), "3001": ("dj", "ShapersTerraceMap"),
}

def fdr_picture(fdr_dir, name):
    return Image.open(os.path.join(fdr_dir, "maps", name + ".blp")).convert("RGB").crop((0, 0, 1024, 683))

def lua_key(m):
    """labels.json map key -> Lua table key: game map IDs stay numbers, "2959_2" / "dqa:X" / "dj:X" are strings."""
    return m if m.isdigit() else lua_str(m)

SCALE = 2         # patches are rendered at 2x map pixels (they only hold parchment; text is drawn in game)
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
            path = os.path.join(dqa_dir, f"{key}_{n}.tga")
            if not os.path.exists(path):
                path = path[:-4] + ".blp"  # its copies of game maps
            tile = Image.open(path).convert("RGB")
            im.paste(tile.resize((256, 256)), ((n - 1) % 4 * 256, (n - 1) // 4 * 256))
        cache[key] = im.crop((0, 0, DQA_W, DQA_H))
    return cache[key]

def load_map(key, by_map, leatrix_dir=DEFAULT_LEATRIX, dqa_dir=DEFAULT_DQA, dj_dir=DEFAULT_DJ, bdm_dir=DEFAULT_BDM,
             fdr_dir=DEFAULT_FDR, nr_dir=DEFAULT_NR, om_dir=DEFAULT_OM):
    """labels.json map key -> (image, width, height, Lua key, comment).
    "<game map ID>" = Leatrix Maps image of that dungeon level, "dqa:<KEY>" = Dungeon Quest Atlas picture,
    "dj:<name>" = DungeonJournal picture (only those that are not the same as a Leatrix picture),
    "bdm:<name>" = Beester's Dungeon Maps picture, "fdr:<uiMapID>" = Forever Dungeon Routes classic floor
    (the game map where Leatrix changed its copy), "fdr:<picture>" = Forever Dungeon Routes' own drawing (maps/<picture>.blp),
    "nr:<Name>" = NeedRoll picture,
    "om:<file ID>" = OpenMap's copy of a game map (its first tile), "old:<key>" = an older version of picture <key> (OLD)."""
    if key.startswith("fdr:") and not key[4:].isdigit():  # "fdr:<picture>": its own drawings (raids, 1.7.0)
        return fdr_picture(fdr_dir, key[4:]), 1024, 683, lua_str(key), "Forever Dungeon Routes picture " + key[4:]
    if key.startswith("fdr:"):
        return fdr_image(fdr_dir, key[4:]), DQA_W, DQA_H, lua_str(key), "Forever Dungeon Routes floor " + key[4:]
    if key.startswith("nr:"):
        return nr_image(nr_dir, key[3:]), DQA_W, DQA_H, lua_str(key), "NeedRoll " + key[3:]
    if key.startswith("om:"):
        return om_floor_image(om_dir, key[3:]), DQA_W, DQA_H, lua_str(key), "OpenMap game map copy " + key[3:]
    if key.startswith("old:"):
        addon, name = OLD[key[4:]]
        img = dj_image(dj_dir, name)[0] if addon == "dj" else fdr_picture(fdr_dir, name)
        return img, 1024, 683, lua_str(key), f"older picture of {key[4:]} ({addon} {name})"
    if key.startswith("dqa:"):
        return dqa_image(dqa_dir, key[4:]), DQA_W, DQA_H, lua_str(key), "Dungeon Quest Atlas " + key[4:]
    if key.startswith("dj:"):
        img, w, h = dj_image(dj_dir, key[3:])
        return img, w, h, lua_str(key), "DungeonJournal " + key[3:]
    if key.startswith("bdm:"):
        return bdm_image(bdm_dir, key[4:]), BDM_W, BDM_H, lua_str(key), "Beester's Dungeon Maps " + key[4:]
    if key not in by_map:
        sys.exit(f"map {key} is not in tools/leatrix_keys.json")
    e = by_map[key]
    return map_slice(leatrix_dir, e["key"], e["h"]), 1024, e["h"], lua_key(key), f"{e['dungeon']} / {e.get('level') or '-'}"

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

def pack_pages(groups):
    """Shelf packer over atlas pages of ATLAS x ATLAS. groups: list of (map key, [(name, Image)]);
    one map's patches always share a page (the game then loads one page per map on screen).
    Returns ({name: (page, x, y, w, h)}, {map key: page}, [used height per page]); pages count from 1."""
    def place(patches):
        """Whole page, tallest first. None if it does not fit."""
        x = y = shelf = 0; out = {}
        for name, im in sorted(patches, key=lambda p: -p[1].height):
            w, h = im.size
            if w > ATLAS:
                sys.exit(f"patch {name} wider than the atlas")
            if x + w + PAD > ATLAS:
                x, y, shelf = 0, y + shelf + PAD, 0
            if y + h > ATLAS:
                return None
            out[name] = (x, y, w, h); x += w + PAD; shelf = max(shelf, h)
        return out

    pages = []  # [(map keys, patches, placement)]
    for key, patches in groups:
        if pages:
            keys_, cur, _ = pages[-1]
            got = place(cur + patches)
            if got is not None:
                pages[-1] = (keys_ + [key], cur + patches, got)
                continue
        got = place(patches)
        if got is None:
            sys.exit(f"map {key} does not fit one atlas page")
        pages.append(([key], list(patches), got))
    pos, page_of, used = {}, {}, []
    for p, (keys_, _, got) in enumerate(pages, 1):
        for key in keys_:
            page_of[key] = p
        used.append(max(y + h for x, y, w, h in got.values()))
        for name, (x, y, w, h) in got.items():
            pos[name] = (p, x, y, w, h)
    return pos, page_of, used

# ---------------------------------------------------------------- text

def split_lines(text, loc, want):
    """Split a long translation into `want` (1 or 2) lines like the English label."""
    if "\n" in text:  # line break chosen by hand (tools/unofficial_names.json)
        return text.split("\n")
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
    k = max(1.0, prev.width / 1024)  # pictures wider than 1024 (Beester's 1536): same size on the map, like in game
    size = st["size"] * lab.get("size", 1.0) * k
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
        px, py = px * k, py * k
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
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8")  # translations in the report (Windows console default is cp949)
    ap = argparse.ArgumentParser()
    ap.add_argument("--leatrix", default=DEFAULT_LEATRIX)
    ap.add_argument("--dqa", default=DEFAULT_DQA)
    ap.add_argument("--dj", default=DEFAULT_DJ)
    ap.add_argument("--bdm", default=DEFAULT_BDM)
    ap.add_argument("--fdr", default=DEFAULT_FDR)
    ap.add_argument("--nr", default=DEFAULT_NR)
    ap.add_argument("--babble", default=babble.DEFAULT_DIR)
    ap.add_argument("--preview", default="koKR", help="comma separated locales for reference/ previews ('' for none)")
    args = ap.parse_args()

    cfg = json.load(open(os.path.join(ROOT, "tools", "labels.json"), encoding="utf-8"))
    keys = json.load(open(os.path.join(ROOT, "tools", "leatrix_keys.json"), encoding="utf-8"))
    by_map = {e["map"]: e for e in keys}
    trans = babble.load(args.babble)
    areas = babble.load_area_ids(args.babble)  # English name -> AreaTable IDs of the Forever client
    upper = set(cfg.get("uppercase_locales", []))
    unofficial = load_unofficial()
    missing, used_unofficial, temp = {}, [], {}

    patches, slices, texts, info, groups = [], {}, {}, {}, []
    seed = 0
    for mid, m in cfg["maps"].items():
        img, iw, ih, lkey, comment = load_map(mid, by_map, args.leatrix, args.dqa, args.dj, args.bdm, args.fdr, args.nr)
        slices[mid] = img; info[mid] = (iw, ih, lkey, comment)
        group = []
        for lab in m["labels"]:
            name = f"{mid}|{lab['id']}"
            group.append((name, make_eraser(img, lab, seed))); seed += 1
            texts[name], temp[name] = translations(lab, trans, upper, unofficial, missing, used_unofficial)
        patches += group
        if group:
            groups.append((mid, group))
    glow = make_glow()
    pos, page_of, used = pack_pages(groups)
    heights = []
    addon = os.path.join(ROOT, ADDON)
    texdir = os.path.join(addon, "Textures")
    for old in os.listdir(texdir):  # stale pages of an earlier build
        if old.lower().startswith("labels") and old.lower().endswith(".tga"):
            os.remove(os.path.join(texdir, old))
    for p, u in enumerate(used, 1):
        AH = 1
        while AH < u: AH *= 2
        heights.append(AH)
        atlas = Image.new("RGBA", (ATLAS, AH), (0, 0, 0, 0))
        for name, im in patches:
            if pos[name][0] == p:
                atlas.paste(im, pos[name][1:3])
        atlas.save(os.path.join(texdir, f"Labels{p}.tga"), compression=None)
    glow.save(os.path.join(texdir, "Glow.tga"), compression=None)

    def tc(name):
        p, x, y, w, h = pos[name]
        AH = heights[p - 1]
        return x / ATLAS, (x + w) / ATLAS, y / AH, (y + h) / AH
    tex = f"Interface\\\\AddOns\\\\{ADDON}\\\\Textures\\\\"
    out = ["-- Generated by tools/build_labels.py. Do not edit by hand.", "local _, ns = ...",
           "-- eraser atlas pages (one map's patches are on one page: map entry 'page')",
           "ns.AtlasPages = { %s }" % ", ".join(f'"{tex}Labels{p}"' for p in range(1, len(used) + 1)),
           f'ns.GlowPath = "{tex}Glow"',
           "ns.Glow = { 0, 1, 0, 1 }",
           "-- names from the game (area IDs) are written in capitals in these languages, like the map art",
           "ns.UpperLocales = { %s }" % ", ".join(f"{loc} = true" for loc in sorted(upper)), "",
           "-- [game map ID] = Leatrix Maps image of that level (Dungeon Quest Atlas draws the same pictures).",
           "-- iw = image width in pixels (style sizes are in those pixels). x/y/w/h: eraser patch, cx/cy: text",
           "-- center, mw: max text width (fractions of the image), e: eraser texcoords, text: per locale",
           "-- (missing = keep the original). en/area: English name and AreaTable IDs; in game the client's own name",
           "-- (C_Map.GetAreaInfo) is used first when the label language is the client language.",
           "ns.Maps = {"]
    n_area = 0
    for mid, m in cfg["maps"].items():
        iw, mh, lkey, comment = info[mid]
        page = f", page = {page_of[mid]}" if mid in page_of else ""
        # iw only scales the STYLES sizes (made for 1024-wide pictures); a picture drawn at a higher resolution
        # of the same 3:2 map (Beester's 1536 x 1024) uses 1024 so its text has the same size on the map
        style_iw = 1024 if iw > 1024 else iw
        out.append(f"\t[{lkey}] = {{ iw = {style_iw}{page}, -- {comment}")
        for lab in m["labels"]:
            name = f"{mid}|{lab['id']}"
            cx0, cy0, cx1, cy1 = lab["cover_box"]; tx0, ty0, tx1, ty1 = lab["text_box"]
            extra = ", size = %.3f" % lab["size"] if "size" in lab else ""
            if lab.get("lines", 1) > 1:
                extra += ", lines = %d" % lab["lines"]
            # game name first (client language), the texts below are the fallback; not with a text override
            # labels.json "area": IDs the Babble index lacks (newer Forever areas, e.g. Hyjal Summit 1.60.1.71346)
            ids = (lab.get("area") or areas.get(lab["name"])) if not lab.get("text") else None
            if ids:
                extra += ", en = %s, area = { %s }" % (lua_str(lab["name"]), ", ".join(map(str, ids)))
                n_area += 1
            out.append("\t\t{ id = %s, style = %s%s, -- %s" % (lua_str(lab["id"]), lua_str(lab["style"]), extra, lab["name"]))
            out.append("\t\t  x = %.5f, y = %.5f, w = %.5f, h = %.5f, cx = %.5f, cy = %.5f, mw = %.5f," % (
                cx0 / iw, cy0 / mh, (cx1 - cx0) / iw, (cy1 - cy0) / mh,
                (tx0 + tx1) / 2 / iw, (ty0 + ty1) / 2 / mh, (cx1 - cx0) * 0.94 / iw))
            out.append("\t\t  e = { %.6f, %.6f, %.6f, %.6f }," % tc(name))
            # the English as written on the map (capitals), drawn upright where a map addon turns the picture
            # (Forever Dungeon Routes); labels.json "src" overrides when the art's wording differs from "name"
            src = lab.get("src") or split_lines(lab["name"].upper(), "enUS", lab.get("lines", 1))
            if isinstance(src, str):
                src = [src]
            out.append("\t\t  src = %s," % lua_str(chr(10).join(src)))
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
        out.append(f"\t[{lua_str(e['key'])}] = {lua_key(e['map'])}, -- {e['dungeon']} / {e.get('level') or '-'}")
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
    print(f"{n} labels, {len(cfg['maps'])} maps, {len(trans)} locales -> {len(used)} atlas page(s) "
          f"({', '.join(f'2048x{h}' for h in heights)}), Glow.tga, Labels.lua")
    print(f"{n_area} of {n} labels have game area IDs (name from the client in game, Babble text as fallback)")
    if used_unofficial:
        print("UNOFFICIAL (temporary) names in use, from tools/unofficial_names.json:")
        for loc, en, t in sorted(set(used_unofficial)):
            print(f"  {loc}  {en} -> {t}".replace(chr(10), " / "))
    for loc in sorted(missing):
        names = sorted(set(missing[loc]))
        print(f"no translation, English kept: {loc} {len(names)}" + (f": {', '.join(names)}" if loc == "koKR" else ""))

if __name__ == "__main__":
    main()
