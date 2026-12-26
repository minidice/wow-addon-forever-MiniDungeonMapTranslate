"""Check the supported map addons after their updates: one command, only what changed.

  python tools/check_all.py            # what changed since the last accepted check, and does it matter to us
  python tools/check_all.py --accept   # ... and record it as checked (after looking at what it listed)
  python tools/check_all.py --full     # check every addon, changed or not
  python tools/check_all.py --offline  # without asking CurseForge for newer versions

For every addon:
  update    CurseForge has a newer file than the installed one (by upload time: some addons keep their version number)
  files     did any file change since the last accepted check (size and time; not the version number, for the same reason)
            no changed addon, and our own labels and Sources unchanged: done, nothing else is read
  pictures  tools/check_pictures.py, all addons (one addon's labels can be measured on another's pictures)
  code      WATCH below: the functions and lines of each addon our Sources rely on, without comments and indentation, so
            code that only moved is not reported. CODE = changed (the changed lines are shown), LOST = no longer there
  new art   big pictures and 12-tile sets the addon did not have before: a map we do not know may be among them

Nothing here proves that the labels look right in the game, and a listed change is not necessarily a problem.

Exit code: 0 nothing to do, 1 something to look at, 2 the check itself failed (for a scheduled run).
tools/addons.json (in git) holds versions, hashes and file names only. The watched code itself, for showing what changed,
is kept in reference/watch (not in git: it is the addon authors').
"""
import argparse
import difflib
import hashlib
import json
import os
import re
import struct
import sys
import urllib.request
from concurrent.futures import ThreadPoolExecutor
from datetime import datetime, timezone

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build_labels as bl
import check_pictures as cp

LOCK = os.path.join(bl.ROOT, "tools", "addons.json")
WATCHED = os.path.join(bl.ROOT, "reference", "watch")
FILES = os.path.join(WATCHED, "files.json")  # this computer's file sizes and times at the last accepted check
OURS = ["tools/labels.json", "tools/leatrix_keys.json", "tools/build_labels.py", "tools/check_pictures.py", "tools/check_all.py",
        "MiniDungeonMapTranslate/Position.lua", "MiniDungeonMapTranslate/Sources"]
GAME = "1.60"  # WoW Forever's versions on CurseForge
MAX_DIFF = 30

F, L = "function", "lines"
# addon -> (CurseForge project, [(file, F = the block from this line to its "end" | L = every line with this, regex)])
WATCH = {
    "Leatrix Maps": ("298842", [
        # (the names container and canvas are used all over the file for other things: only these exact lines)
        ("Leatrix_Maps.lua", L, r"local container = WorldMapFrame\.ScrollContainer\b|local overlay = CreateFrame|local canvas = CreateFrame"),
        ("Leatrix_Maps.lua", L, r"\boverlay\.bg\b"),
        ("Leatrix_Maps.lua", L, r"\bcanvas\.art\b"),
        ("Leatrix_Maps.lua", L, r"\b(artPath|artSizes|bundledArt|usingTiles)\b"),
        ("Leatrix_Maps.lua", L, r"CreateFrame\([^)]*WorldMapFrame\.ScrollContainer"),
    ]),
    "Dungeon Quest Atlas": ("1713716", [
        ("UI/DungeonMap.lua", L, r"^local ART = |viewport\.padMain|local (viewport|canvas) = CreateFrame"),
        ("UI/DungeonMap.lua", L, r"tiles?\[?n?\]?(:SetTexture| = canvas:CreateTexture)"),
        ("UI/DungeonMap.lua", L, r'"DungeonQuestAtlasMiniPlan"'),
        ("UI/MainFrame.lua", L, r'CreateFrame\("Frame", "DungeonQuestAtlasFrame"'),
        ("Core/Locator.lua", F, r"^function Locator\.Get\("),
        ("Core/Locator.lua", F, r"^function Locator\.IsRunning\("),
    ]),
    "DungeonJournal": ("1707971", [
        ("Core/Journal.lua", F, r"^FDJ\.RenderCustomDungeonMap = function"),
        ("Core/Journal.lua", L, r"dungeonMapArtTiles|dungeonMapArtHolder = "),
        ("Core/Bootstrap.lua", L, r"ForeverDungeonJournal_NS"),
    ]),
    "Beester's Dungeon Maps": ("wow/addons/beesters-dungeon-maps", [
        ("DungeonMap.lua", L, r"\bview\.(Left|Art)\b"),
        ("DungeonMap.lua", L, r'"BeestersDungeonMapsView"'),
    ]),
    "Forever Dungeon Routes": ("wow/addons/forever-dungeon-routes", [
        ("MapView.lua", F, r"^function View:UpdateArt\("),
        ("MapView.lua", F, r"^function View:ToCanvas\("),
        ("MapView.lua", F, r"^function View:UpdateMapAlpha\("),
        ("MapView.lua", L, r"self\.(canvas|picture) = |DR\.MapView\b"),
        ("Locator.lua", F, r"^function Locator:Get\("),
        ("Locator.lua", F, r"^function Locator:Busy\("),
        ("Locator.lua", F, r"^function Locator:Wanted\("),
    ]),
    "NeedRoll": ("wow/addons/needroll", [
        ("UI/Overview.lua", L, r"^local ART = "),
        ("UI/Overview.lua", F, r"^local function LoadTiles\("),
        ("UI/Overview.lua", F, r"^local function TileID\("),
        ("UI/Overview.lua", F, r"^local function NewTiles\("),
        ("UI/Overview.lua", F, r"^local function PlaceTiles\("),
        ("UI/Overview.lua", F, r"^function ns\.UI\.CreateMapLayer\("),
        ("UI/Overview.lua", F, r"^function ns\.UI\.PlaceMapArt\("),
        ("UI/WorldMapOverlay.lua", F, r"^local function CreateLayer\("),
        ("UI/Theme.lua", L, r"NeedRoll\w*Frame|\"NeedRoll\""),
        ("Data/Maps.lua", L, r"Media\\\\Maps"),
    ]),
    "OpenMap": ("1735937", [
        ("Map/Dungeons.lua", F, r"^local function LayoutView\(|^function LayoutView\(|^LayoutView = function"),
        ("Map/Dungeons.lua", F, r"^local function ShowFloor\("),
        ("Map/Dungeons.lua", L, r'CreateFrame\("Frame", "OpenMapDungeonView"|view\.(page|tiles|floors)(\[i\])? = '),
        ("Data/Forever/Tiles.lua", L, r"^local P = "),
        ("Data/Forever/DungeonDrawn.lua", L, r"^local P = "),
    ]),
}


def folder_of(addon):
    _, folder, toc, _ = next(a for a in cp.ADDON_LIST if a[0] == addon)
    folder = os.path.normpath(folder)
    return folder, toc


def sha(text):
    return hashlib.sha1(text.encode("utf-8")).hexdigest()[:16]


def load(path):
    return json.load(open(path, encoding="utf-8")) if os.path.exists(path) else {}


def save(path, data):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        json.dump(data, f, indent=1, sort_keys=True, ensure_ascii=False)
        f.write("\n")


# ---------------------------------------------------------------- files

def walk(folder):
    """{ relative path: stat } of an addon's files."""
    out, todo = {}, [folder]
    while todo:
        with os.scandir(todo.pop()) as entries:
            for e in entries:
                if e.is_dir():
                    todo.append(e.path)
                else:
                    out[os.path.relpath(e.path, folder).replace("\\", "/")] = e.stat()
    return out


def files_mark(files):
    return sha("\n".join(f"{n} {s.st_size} {s.st_mtime_ns}" for n, s in sorted(files.items())))


def our_mark():
    """Our labels, tables and tools: changing them calls for a check as well."""
    parts = []
    for p in OURS:
        path = os.path.join(bl.ROOT, p)
        for f in sorted(os.listdir(path)) if os.path.isdir(path) else [""]:
            parts.append(cp.read(path, f) if f else cp.read(path))
    return sha("\n".join(parts))


def width(path):
    with open(path, "rb") as f:
        head = f.read(20)
    if head[:4] == b"BLP2":
        return struct.unpack_from("<I", head, 12)[0]
    return struct.unpack_from("<H", head, 12)[0] if path.lower().endswith(".tga") else 0


def big_pictures(folder, files):
    """Pictures over 1000 pixels wide, and the names of 12-tile sets (a set's 12th tile, without a 13th)."""
    art = {os.path.splitext(n)[0] for n in files if n.lower().endswith((".blp", ".tga"))}
    sets = {n[:-2] for n in art if re.search(r"\D12$", n) and n[:-2] + "11" in art and n[:-2] + "13" not in art}
    wide = {os.path.splitext(n)[0] for n, s in files.items()
            if n.lower().endswith((".blp", ".tga")) and s.st_size > 300_000 and width(os.path.join(folder, n)) >= 1000}
    return sorted(wide | {n + "1..12" for n in sets})


# ---------------------------------------------------------------- CurseForge

def online(project):
    """(file name, upload time) of the newest WoW Forever file; the project's page through cfwidget.com."""
    request = urllib.request.Request(f"https://api.cfwidget.com/{project}", headers={"User-Agent": "map-addon-check/1.0"})
    with urllib.request.urlopen(request, timeout=20) as r:
        files = json.load(r).get("files", [])
    files = [f for f in files if any(v.startswith(GAME) for v in f["versions"])]
    newest = max(files, key=lambda f: f["uploaded_at"])
    return newest["display"], datetime.fromisoformat(newest["uploaded_at"].replace("Z", "+00:00"))


def ask(project):
    try:
        return online(project)
    except Exception as e:  # no network, the site is down, ...: the rest of the check still counts
        return e


# ---------------------------------------------------------------- the code we rely on

def plain(line):
    return re.sub(r"\s+", " ", re.sub(r"(^|\s)--.*$", "", line)).strip()


def watched(folder, file, kind, regex):
    """The watched code, plain lines; None if it is not there."""
    path = os.path.join(folder, file)
    if not os.path.exists(path):
        return None
    lines = cp.read(path).splitlines()
    if kind == L:
        out = [p for p in (plain(l) for l in lines if re.search(regex, l)) if p and re.search(regex, p)]
        return out or None
    for i, line in enumerate(lines):
        if re.search(regex, line):
            indent = re.match(r"\s*", line).group(0)
            if re.search(r"\bend\)?\s*$", line):
                return [plain(line)]
            for j in range(i + 1, len(lines)):
                if re.match(indent + r"end\b", lines[j]):
                    return [p for p in map(plain, lines[i:j + 1]) if p]
    return None


def check_code(addon, folder, old):
    """(findings, { watch: hash }, { watch: lines })"""
    found, hashes, texts = [], {}, {}
    before = load(os.path.join(WATCHED, sha(addon) + ".json"))
    for file, kind, regex in WATCH[addon][1]:
        name = f"{file} {regex}"
        text = watched(folder, file, kind, regex)
        if text is None:
            found.append(f"  LOST      {name}")
            continue
        texts[name], hashes[name] = text, sha("\n".join(text))
        if name not in old or old[name] == hashes[name]:
            continue
        found.append(f"  CODE      {name}")
        if name in before and sha("\n".join(before[name])) == old[name]:
            diff = [d for d in difflib.unified_diff(before[name], text, lineterm="", n=0) if not d.startswith(("---", "+++", "@@"))]
            found += ["              " + d[:200] for d in diff[:MAX_DIFF]]
            if len(diff) > MAX_DIFF:
                found.append(f"              ... {len(diff) - MAX_DIFF} more lines")
        else:
            found.append("              (no copy of the old code here to compare with)")
    return found, hashes, texts


# ---------------------------------------------------------------- all of it

def main():
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8")
    ap = argparse.ArgumentParser()
    ap.add_argument("--accept", action="store_true", help="record what was found as checked")
    ap.add_argument("--full", action="store_true", help="check every addon, changed or not")
    ap.add_argument("--offline", action="store_true", help="do not ask CurseForge for newer versions")
    args = ap.parse_args()

    lock, marks = load(LOCK), load(FILES)
    new_lock, new_marks, problems = dict(lock), dict(marks), 0
    new_marks["ours"] = our_mark()
    ours_changed = new_marks["ours"] != marks.get("ours")

    addons = {}
    with ThreadPoolExecutor(len(WATCH)) as pool:
        news = {a: None if args.offline else pool.submit(ask, WATCH[a][0]) for a in WATCH}
        for addon in WATCH:
            folder, toc = folder_of(addon)
            if os.path.exists(os.path.join(folder, toc + ".toc")):
                addons[addon] = (folder, toc, walk(folder))
        news = {a: f and f.result() for a, f in news.items()}

    changed = []
    print("== versions")
    for addon in WATCH:
        if addon not in addons:
            print(f"{addon}: not installed, not checked")
            continue
        folder, toc, files = addons[addon]
        ver, old = cp.version(folder, toc), lock.get(addon, {}).get("version")
        new_marks[addon] = files_mark(files)
        note = ver if old in (None, ver) else f"{old} -> {ver}"
        if new_marks[addon] != marks.get(addon):
            changed.append(addon)
            note += ", files changed"
        latest = news[addon]
        if isinstance(latest, Exception):
            note += f"  (CurseForge not checked: {latest})"
        elif latest and latest[1] > datetime.fromtimestamp(files[toc + ".toc"].st_mtime, timezone.utc):
            note += f"  UPDATE on CurseForge: {latest[0]}, {latest[1].astimezone():%Y-%m-%d %H:%M}"
            problems += 1
        print(f"{addon}: {note}")

    todo = [a for a in addons if args.full or ours_changed or a in changed]
    if not todo:
        print("No installed map addon changed since the last accepted check: nothing to check.")
        return 1 if problems else 0
    if ours_changed:
        print("Our own labels, Sources or tools changed: checking every addon.")

    print("== code and new art")
    texts = {}
    for addon in todo:
        folder, toc, files = addons[addon]
        old = lock.get(addon, {})
        found, hashes, texts[addon] = check_code(addon, folder, old.get("code", {}))
        art = big_pictures(folder, files)
        if "art" in old:
            found += [f"  NEW ART   {n}" for n in sorted(set(art) - set(old["art"]))]
        new_lock[addon] = {"version": cp.version(folder, toc), "code": hashes, "art": art}
        problems += sum(not f.startswith("   ") for f in found)
        state = "look at" if found else "the same" if "code" in old else "recorded for the first time"
        print("\n".join([f"{addon}: {state}"] + found))

    print("== pictures")
    pictures = cp.check_all(list(addons))
    for summary, found, _ in pictures.values():
        print("\n".join([summary.split("  (was")[0]] + found))
        problems += len(found)

    if args.accept:
        cp.accept(pictures)
        save(LOCK, new_lock)
        for addon, text in texts.items():
            save(os.path.join(WATCHED, sha(addon) + ".json"), text)
        save(FILES, new_marks)
        print("\nRecorded in tools/addons.json and tools/pictures.json.")
    elif problems:
        print(f"\n{problems} to look at. Once looked at: python tools/check_all.py --accept")
    else:
        print("\nNothing to do: the updates do not touch our labels. Record it: python tools/check_all.py --accept")
    return 1 if problems else 0


if __name__ == "__main__":
    try:
        code = main()
    except Exception:
        import traceback
        traceback.print_exc()
        code = 2
    sys.exit(code)
