"""Check every supported map addon's pictures against the pictures our labels were measured on.
(tools/check_all.py runs this, and checks versions and the code we hook, too: start there.)

  python tools/check_pictures.py            # check the installed map addons (about a minute)
  python tools/check_pictures.py --accept   # ... and record what was found as checked (tools/pictures.json)

Run it whenever a map addon was updated. For every picture an addon draws:
  ok        unchanged since it was last accepted, or (changed but) the same picture as its labels'
  LABELS    not the same picture as the one its labels were measured on, and the lettering under some label differs:
            its labels are most likely wrong
  DIFFERENT not the same picture, but the lettering under its labels is the same (often boss skulls, which only some
            addons erased): make sure the rest of the picture has no name without a label
            both: look at reference/measure/check_*.png (left the labels' picture, right the addon's, red = differs)
  NEW       a picture without labels in our tables (no lettering is fine: accept it)
  GONE      a picture our tables name that the addon no longer has
  UNCHECKED the picture its labels were measured on is in an addon that is not installed
and for every addon whether its version changed since then (then check the code our Sources hook, too).

tools/pictures.json holds only hashes and names, no map art.
"""
import argparse
import hashlib
import json
import os
import re
import sys
from concurrent.futures import ProcessPoolExecutor

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build_labels as bl

ADDONS = r"D:/Game/BattleNet/World of Warcraft/_forever_/Interface/AddOns"
SOURCES = os.path.join(bl.ROOT, "MiniDungeonMapTranslate", "Sources")
LOCK = os.path.join(bl.ROOT, "tools", "pictures.json")
OUT = os.path.join(bl.ROOT, "reference", "measure")
W, H = 1002, 668
PIXEL, CELL, LIMIT = 40, 40, 100  # a cell of CELL x CELL with over LIMIT pixels that differ by over PIXEL: not the same
LETTER, LABEL = 25, 0.08          # a label whose box has over this part of pixels that differ by over LETTER: it is elsewhere


def read(*path):
    with open(os.path.join(*path), encoding="utf-8", errors="replace") as f:
        return f.read()


def version(folder, name):
    m = re.search(r"^## Version:\s*(\S+)", read(folder, name + ".toc"), re.M)
    return m.group(1) if m else "?"


def lua_table(source, name):
    """{ picture: label key } of a table in one of our Sources files."""
    body = re.search(r"local " + name + r" = \{(.*?)\n\}", read(SOURCES, source), re.S).group(1)
    body = re.sub(r"--[^\n]*", "", body)
    return {a or b: k.strip('"') for a, b, k in re.findall(r'(?:(\w+)|\["([^"]+)"\]) = (\d+|"[^"]+")', body)}


def game_map_key(labels, map_id):
    """ns.GameMapKey: the labels of an English copy of the game's map."""
    if f"fdr:{map_id}" in labels:
        return f"fdr:{map_id}"
    return map_id if map_id in labels and map_id != "279" else None


# ---------------------------------------------------------------- what each addon draws: name -> (label key, image loader)

def leatrix(labels, by_map):
    """The pictures of Leatrix Maps' dungeonArt table (map, level name, nil, x, y, nil, height, file)."""
    src = read(bl.DEFAULT_LEATRIX, "Leatrix_Maps.lua")
    table = re.search(r"local dungeonArt = \{(.*?)\n\t*\}\n", src, re.S).group(1)
    known, out = {e["key"]: e["map"] for e in by_map.values()}, {}
    for m in re.finditer(r'\{"?(\w+)"?, (?:nil|L\["[^"]*"\]|"[^"]*"), nil, (\d+), (\d+)(?:, nil, (\d+))?(?:, "(\w+)")?', table):
        key = f"{m.group(5) or ''}:{m.group(2)}:{m.group(3)}"
        name = known.get(key)
        h = by_map[name]["h"] if name else int(m.group(4) or 683)
        out[f"{m.group(1)} {key}"] = (name, lambda key=key, h=h: bl.map_slice(bl.DEFAULT_LEATRIX, key, h))
    for key, name in known.items():
        if not any(n.endswith(" " + key) for n in out):
            out[f"{name} {key}"] = (name, None)
    return out


def dqa(labels, by_map):
    same = lua_table("DungeonQuestAtlas.lua", "PICTURES")
    names = {m.group(1) for f in os.listdir(bl.DEFAULT_DQA) if (m := re.match(r"(\w+)_1\.(?:tga|blp)$", f))}
    for n in names:
        if n.isdigit():  # its English copy of a game map
            same[n] = f"dqa:{n}" if f"dqa:{n}" in labels else game_map_key(labels, n)
    return {n: (same.get(n), (lambda n=n: bl.dqa_image(bl.DEFAULT_DQA, n)) if n in names else None)
            for n in sorted(names | set(same))}


def dungeon_journal(labels, by_map):
    same = lua_table("DungeonJournal.lua", "SAME_AS")
    journal = read(bl.DEFAULT_DJ, "..", "Core", "Journal.lua")
    drawn = set(re.findall(r'[{ ]texture = "Interface\\\\AddOns\\\\ForeverDungeonJournal\\\\Media\\\\(?:Maps\\\\)?(\w+)(?:\.blp)?"', journal))
    drawn -= {"SerpentStatue"}  # no map
    out = {}
    for n in sorted(drawn | set(same) | {k[3:] for k in labels if k.startswith("dj:")}):
        key = same.get(n) or (f"dj:{n}" if f"dj:{n}" in labels else None)
        out[n] = (key, (lambda n=n: bl.dj_image(bl.DEFAULT_DJ, n)[0]) if n in drawn else None)
    return out


def beesters(labels, by_map):
    same = lua_table("BeestersDungeonMaps.lua", "SAME_AS")
    folder = os.path.join(bl.DEFAULT_BDM, "Media", "Maps")
    drawn = {f[:-5] for f in os.listdir(folder) if f.endswith("a.blp") and os.path.exists(os.path.join(folder, f[:-5] + "b.blp"))}
    return {n: (same.get(n), (lambda n=n: bl.bdm_image(bl.DEFAULT_BDM, n)) if n in drawn else None)
            for n in sorted(drawn | set(same))}


def forever_dungeon_routes(labels, by_map):
    pics = lua_table("ForeverDungeonRoutes.lua", "PICTURES")
    drawn = {n.lower() for n in re.findall(r'file = "maps\\\\(\w+)"', read(bl.DEFAULT_FDR, "Data", "Pictures.lua"))}
    out = {n: (pics.get(n), (lambda n=n: bl.fdr_picture(bl.DEFAULT_FDR, n)) if n in drawn else None)
           for n in sorted(drawn | set(pics))}
    floors = read(bl.DEFAULT_FDR, "Data", "Floors.lua")
    for m in re.finditer(r"\[(\d+)\] = \{ name = [^\n]*\n\s*tiles = \{", floors):
        out["floor " + m.group(1)] = (game_map_key(labels, m.group(1)), lambda i=m.group(1): bl.fdr_image(bl.DEFAULT_FDR, i))
    return out


def needroll_classic(folder, name):
    im = Image.new("RGB", (1024, 768))
    for n in range(1, 13):
        sep = "_" if os.path.exists(os.path.join(folder, f"{name}_1.blp")) else ""
        im.paste(Image.open(os.path.join(folder, f"{name}{sep}{n}.blp")).convert("RGB"), ((n - 1) % 4 * 256, (n - 1) // 4 * 256))
    return im.crop((0, 0, W, H))


def needroll(labels, by_map):
    pics, classic = lua_table("NeedRoll.lua", "PICTURES"), lua_table("NeedRoll.lua", "CLASSIC")
    folder = os.path.join(bl.DEFAULT_NR, "Media", "Maps")
    drawn = {f[:-6].lower(): f[:-6] for f in os.listdir(folder) if f.endswith("_1.tga")}
    out = {n: (pics.get(n), (lambda n=n: bl.nr_image(bl.DEFAULT_NR, drawn[n])) if n in drawn else None)
           for n in sorted(set(drawn) | set(pics))}
    for sub in sorted(os.listdir(os.path.join(folder, "Classic"))):
        path = os.path.join(folder, "Classic", sub)
        files = [f.lower() for f in os.listdir(path)]
        names = {f[:-6] for f in files if f.endswith("_1.blp")} or {f[:-5] for f in files if re.match(r"[a-z]+1\.blp$", f)}
        for n in sorted(names):
            out["classic " + n] = (game_map_key(labels, classic[n]) if n in classic else None,
                                   lambda n=n, path=path: needroll_classic(path, n))
    return out


def openmap(labels, by_map):
    pics = lua_table("OpenMap.lua", "PICTURES")
    folder = os.path.join(bl.DEFAULT_OM, "Media", "Textures", "Forever", "MapDungeonDrawn")
    drawn = {f[:-6] for f in os.listdir(folder) if f.endswith("_1.tga")}
    out = {n: (pics.get(n), (lambda n=n: bl.om_image(bl.DEFAULT_OM, n)) if n in drawn else None)
           for n in sorted(drawn | set(pics))}
    # classic dungeons: English copies of the game's tiles (Data/Forever/Tiles.lua), by the floor's first file ID
    body = re.search(r"local CLASSIC = \{(.*?)\n\}", read(SOURCES, "OpenMap.lua"), re.S).group(1)
    classic = dict(re.findall(r"\[(\d+)\] = (\d+)", body))
    floors = bl.om_floors(bl.DEFAULT_OM)
    for first in sorted(set(floors) | set(classic) | {k[3:] for k in labels if k.startswith("om:")}):
        key = f"om:{first}" if f"om:{first}" in labels else game_map_key(labels, classic.get(first))
        out["floor " + first] = (key, (lambda i=first: bl.om_floor_image(bl.DEFAULT_OM, i)) if first in floors else None)
    return out


ADDON_LIST = [  # name, folder, .toc, pictures
    ("Leatrix Maps", bl.DEFAULT_LEATRIX, "Leatrix_Maps", leatrix),
    ("Dungeon Quest Atlas", os.path.join(ADDONS, "DungeonQuestAtlas"), "DungeonQuestAtlas", dqa),
    ("DungeonJournal", os.path.join(bl.DEFAULT_DJ, ".."), "ForeverDungeonJournal", dungeon_journal),
    ("Beester's Dungeon Maps", bl.DEFAULT_BDM, "BeestersDungeonMaps", beesters),
    ("Forever Dungeon Routes", bl.DEFAULT_FDR, "ForeverDungeonRoutes", forever_dungeon_routes),
    ("NeedRoll", bl.DEFAULT_NR, "NeedRoll", needroll),
    ("OpenMap", bl.DEFAULT_OM, "OpenMap", openmap),
]

# ---------------------------------------------------------------- comparing

def pixel_hash(img):
    return hashlib.sha1(img.tobytes()).hexdigest()[:16]


def prepared(img):
    img = img.convert("RGB").resize((W, H), Image.LANCZOS).filter(ImageFilter.GaussianBlur(1))
    return np.asarray(img, np.int16)


def differing_cells(a, b):
    m = np.abs(prepared(a) - prepared(b)).max(axis=2) > PIXEL
    return [(x, y) for y in range(0, H, CELL) for x in range(0, W, CELL) if m[y:y + CELL, x:x + CELL].sum() > LIMIT]


def labels_off(a, b, key, labels):
    """Labels of `key` whose lettering (text_box) is not there, or not the same, in the other picture."""
    m = np.abs(prepared(a) - prepared(b)).max(axis=2) > LETTER
    fx, fy, off = W / a.width, H / a.height, []
    for label in labels[key]["labels"]:
        x0, y0, x1, y1 = label["text_box"]
        part = m[int(y0 * fy):int(y1 * fy) + 1, int(x0 * fx):int(x1 * fx) + 1]
        if part.mean() > LABEL:
            off.append(label["name"])
    return off


def save_comparison(name, ref, img, cells):
    out = Image.new("RGB", (2 * W, H))
    out.paste(ref.convert("RGB").resize((W, H), Image.LANCZOS), (0, 0))
    out.paste(img.convert("RGB").resize((W, H), Image.LANCZOS), (W, 0))
    d = ImageDraw.Draw(out)
    for x, y in cells:
        for o in (0, W):
            d.rectangle((x + o, y, x + o + CELL - 1, y + CELL - 1), outline=(255, 0, 0))
    os.makedirs(OUT, exist_ok=True)
    path = os.path.join(OUT, "check_" + re.sub(r"\W+", "_", name) + ".png")
    out.save(path)
    return os.path.relpath(path, bl.ROOT)


def load_tables():
    labels = json.load(open(os.path.join(bl.ROOT, "tools", "labels.json"), encoding="utf-8"))["maps"]
    by_map = {e["map"]: e for e in json.load(open(os.path.join(bl.ROOT, "tools", "leatrix_keys.json"), encoding="utf-8"))}
    lock = json.load(open(LOCK, encoding="utf-8")) if os.path.exists(LOCK) else {}
    return labels, by_map, lock


def check_addon(addon):
    """One addon of ADDON_LIST: (summary line, findings, its new pictures.json entry)."""
    _, folder, toc, pictures = next(a for a in ADDON_LIST if a[0] == addon)
    labels, by_map, lock = load_tables()
    refs = {}  # label key -> (image, hash)

    def reference(key):
        if key not in refs:
            img = bl.load_map(key, by_map)[0]
            refs[key] = (img, pixel_hash(img))
        return refs[key]

    if not os.path.exists(os.path.join(folder, toc + ".toc")):
        return f"{addon}: not installed, not checked", [], lock.get(addon)
    ver, old = version(folder, toc), lock.get(addon, {})
    changed = "" if old.get("version") in (None, ver) else f"  (was {old['version']}: check the code our source hooks)"
    pics, count, shown = {}, 0, []
    for name, (key, load) in pictures(labels, by_map).items():
        count += 1
        if load is None:
            shown.append(f"  GONE      {name} (labels {key})")
            continue
        img = load()
        entry = {"key": key, "hash": pixel_hash(img)}
        if key is None:
            pics[name] = entry
            if old.get("pictures", {}).get(name) != entry:
                shown.append(f"  NEW       {name}: no labels")
            continue
        # a Leatrix picture is its own labels' picture: nothing to compare it with but its last accepted state
        try:
            ref, ref_hash = (img, entry["hash"]) if addon == "Leatrix Maps" else reference(key)
        except (SystemExit, OSError) as e:
            shown.append(f"  UNCHECKED {name}: the picture of labels {key} is not here ({e})")
            if name in old.get("pictures", {}):
                pics[name] = old["pictures"][name]
            continue
        entry["labels"] = ref_hash
        pics[name] = entry
        if old.get("pictures", {}).get(name) == entry:
            continue
        if entry["hash"] == ref_hash and key.split(":")[0] not in ("dqa", "dj", "bdm", "fdr", "nr", "om", "old") and addon != "Leatrix Maps":
            continue
        if ref is img or entry["hash"] == ref_hash:
            before = old.get("pictures", {}).get(name)
            if before and before["hash"] != entry["hash"]:
                shown.append(f"  DIFFERENT {name}: the labels of {key} were measured on an earlier picture")
            elif not before:
                shown.append(f"  (first)   {name}: labels {key}, taken as measured on this picture")
            continue
        cells = differing_cells(ref, img)
        off = labels_off(ref, img, key, labels)
        if cells or off:
            path = save_comparison(f"{addon}_{name}", ref, img, cells)
            shown.append(f"  {'LABELS   ' if off else 'DIFFERENT'} {name}: not the picture of labels {key}, {len(cells)} places differ"
                         + (f", labels {', '.join(off)}" if off else "") + f": {path}")
    found = [s for s in shown if not s.startswith("  (first)")]
    first = len(shown) - len(found)
    summary = (f"{addon} {ver}: {count} pictures, {len(found)} to look at" + (f", {first} recorded for the first time" if first else "") + changed)
    return summary, found, {"version": ver, "pictures": pics}


def check_all(addons=None):
    """{ addon: check_addon } of the addons (default all), several at a time."""
    addons = addons or [a[0] for a in ADDON_LIST]
    with ProcessPoolExecutor(max_workers=max(1, min(len(addons), (os.cpu_count() or 2) // 2))) as pool:
        return dict(zip(addons, pool.map(check_addon, addons)))


def accept(results):
    """Record results of check_all in tools/pictures.json (other addons keep theirs)."""
    lock = load_tables()[2]
    lock.update({addon: entry for addon, (_, _, entry) in results.items() if entry})
    with open(LOCK, "w", encoding="utf-8", newline="\n") as f:
        json.dump(lock, f, indent=1, sort_keys=True)
        f.write("\n")


def main():
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8")
    ap = argparse.ArgumentParser()
    ap.add_argument("--accept", action="store_true", help="record what was found as checked")
    args = ap.parse_args()

    results, problems = check_all(), 0
    for summary, found, _ in results.values():
        print("\n".join([summary] + found))
        problems += len(found)
    if args.accept:
        accept(results)
        print("recorded in", os.path.relpath(LOCK, bl.ROOT))
    elif problems:
        print(f"{problems} to look at; once checked: python tools/check_pictures.py --accept")
    return 1 if problems and not args.accept else 0


if __name__ == "__main__":
    sys.exit(main())
