"""Build MiniDungeonMapTranslate/Data/Position.lua: what the player position marker needs.

Inside dungeons the game gives addons no position. Sources/../Position.lua works it out from the game's distances
to flight masters (the idea of Forever Dungeon Routes and Dungeon Quest Atlas), and draws it on the maps of the map
addons that show no position of their own (Leatrix Maps, NeedRoll). For that it needs
  - the flight masters' world positions (the game's TaxiNodes table), and
  - for each map picture: the instance and how a world position lands on the picture (u, v = fractions of it).
Both are taken from Forever Dungeon Routes by Checkov23 (MIT license, Data/TaxiNodes.lua, Floors.lua, Pictures.lua,
Dungeons.lua): world rectangles of the game's classic floors (Blizzard's UiMapAssignment) and the frames Checkov23
measured for Santiago Reyes' maps of the new Forever dungeons (the same pictures as Leatrix Maps', checked 2026-12-02).

Keys are the label keys (Data/Labels.lua): game map IDs for classic floors, the Leatrix picture keys (2959, "2959_2",
...) for the new dungeons' pictures.

python tools/build_position.py   (Forever Dungeon Routes from the WoW AddOns folder, or MDMT_FDR_DIR)
"""
import json
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ADDONS = r"D:\Game\BattleNet\World of Warcraft\_forever_\Interface\AddOns"
FDR = os.environ.get("MDMT_FDR_DIR") or os.path.join(ADDONS, "ForeverDungeonRoutes")
OUT = os.path.join(ROOT, "MiniDungeonMapTranslate", "Data", "Position.lua")

NUM = r"-?[\d.]+(?:e-?\d+)?"


def read(path):
    with open(path, encoding="utf-8") as f:
        return f.read()


def nums(s):
    return [float(x) for x in re.findall(NUM, s)]


def fdr_version():
    m = re.search(r"^## Version:\s*(\S+)", read(os.path.join(FDR, "ForeverDungeonRoutes.toc")), re.M)
    return m.group(1) if m else "?"


def taxi_nodes():
    out = {}
    for m in re.finditer(r"^\s*\[(\d+)\] = \{ (" + NUM + r"), (\d), (" + NUM + r"), (" + NUM + r"), (" + NUM + r") \}",
                         read(os.path.join(FDR, "Data", "TaxiNodes.lua")), re.M):
        out[int(m.group(1))] = (int(m.group(3)), m.group(4), m.group(5), m.group(6))  # side, x (north), y (west), z
    return out


def floors():
    """[floor] = {"world": [...]} or {"frame": [...], "image": name}"""
    out = {}
    for m in re.finditer(r"^\s*\[(\d+)\] = \{[^\n]*?world = \{ ([^}]*) \}", read(os.path.join(FDR, "Data", "Floors.lua")), re.M):
        out[int(m.group(1))] = {"world": nums(m.group(2))}
    pics = read(os.path.join(FDR, "Data", "Pictures.lua"))
    for block in re.split(r"(?=^DR\.Floors\[)", pics, flags=re.M):
        m = re.match(r"DR\.Floors\[(\d+)\]", block)
        if not m:
            continue
        frame = re.search(r"frame = \{ ([^}]*) \}", block)
        image = re.search(r'file = "maps\\\\([^"]+)"', block)
        if frame and image:
            out[int(m.group(1))] = {"frame": nums(frame.group(1)), "image": image.group(1).lower()}
    return out


def instances():
    """[floor] = instanceID"""
    out = {}
    for m in re.finditer(r"instanceID = (\d+), floors = \{ ([^}]*) \}", read(os.path.join(FDR, "Data", "Dungeons.lua"))):
        for f in re.findall(r"\d+", m.group(2)):
            out[int(f)] = int(m.group(1))
    return out


def picture_keys():
    """FDR maps\\<name> -> label key, from Sources/ForeverDungeonRoutes.lua PICTURES"""
    src = read(os.path.join(ROOT, "MiniDungeonMapTranslate", "Sources", "ForeverDungeonRoutes.lua"))
    body = re.search(r"local PICTURES = \{(.*?)\n\}", src, re.S).group(1)
    out = {}
    for name, key in re.findall(r"(\w+) = (\d+|\"[^\"]+\")", body):
        key = key.strip('"').removeprefix("old:")  # an older version of the picture: the same place in the world
        out[name] = int(key) if key.isdigit() else key
    return out


def lua_key(k):
    return f"[{k}]" if isinstance(k, int) else f'["{k}"]'


def fmt(x):
    return ("%.9g" % float(x)) if not isinstance(x, str) else x


def marker_textures():
    """Textures/PlayerDot.tga (place without a direction) and PlayerArrow.tga (used only where the client lacks the
    game's minimap arrow), 64 x 64, drawn here (4x supersampled)."""
    from PIL import Image, ImageDraw
    texdir = os.path.join(ROOT, "MiniDungeonMapTranslate", "Textures")
    S, N = 256, 64
    dot = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(dot)
    d.ellipse((8, 8, S - 8, S - 8), fill=(40, 22, 4, 230))          # dark ring
    d.ellipse((40, 40, S - 40, S - 40), fill=(255, 214, 92, 255))   # gold middle
    d.ellipse((76, 64, 150, 124), fill=(255, 238, 170, 255))        # light (drawing replaces pixels: opaque)
    dot.resize((N, N), Image.LANCZOS).save(os.path.join(texdir, "PlayerDot.tga"), compression=None)
    arrow = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(arrow)
    tip, left, notch, right = (128, 12), (40, 236), (128, 184), (216, 236)
    d.polygon([tip, left, notch, right], fill=(40, 22, 4, 230))
    d.polygon([(128, 44), (66, 212), (128, 168), (190, 212)], fill=(255, 214, 92, 255))
    arrow.resize((N, N), Image.LANCZOS).save(os.path.join(texdir, "PlayerArrow.tga"), compression=None)


def main():
    marker_textures()
    if not os.path.isdir(FDR):
        sys.exit(f"Forever Dungeon Routes not found: {FDR} (set MDMT_FDR_DIR)")
    # Forever Dungeon Routes is GPL-3.0 since 1.7.0 (MIT up to 1.6.x): the data here is 1.6.1's, under its MIT license
    lic = re.search(r"^## X-License:\s*(.+)$", read(os.path.join(FDR, "ForeverDungeonRoutes.toc")), re.M)
    if lic and "MIT" not in lic.group(1) and "--any-license" not in sys.argv:
        sys.exit(f"Forever Dungeon Routes {fdr_version()} is {lic.group(1).strip()}, not MIT: build from 1.6.1 "
                 "(MDMT_FDR_DIR = an unpacked 1.6.1) or keep Data/Position.lua as it is")
    nodes, fl, inst, pk = taxi_nodes(), floors(), instances(), picture_keys()
    maps = {}
    for floor, info in fl.items():
        if floor not in inst:
            continue
        if "world" in info:
            maps[floor] = (inst[floor], "r", info["world"])
        elif info.get("image") in pk:
            maps[pk[info["image"]]] = (inst[floor], "f", info["frame"])

    # what the map addons show that has no position data
    leatrix = json.load(open(os.path.join(ROOT, "tools", "leatrix_keys.json"), encoding="utf-8"))
    missing = []
    for e in leatrix:
        key = int(e["map"]) if e["map"].isdigit() else e["map"]
        if key not in maps:
            missing.append(str(key))
        elif maps[key][0] != e["instance"]:
            print(f"! Leatrix {key}: instance {e['instance']} here {maps[key][0]}")

    lines = [
        "-- Generated by tools/build_position.py from Forever Dungeon Routes " + fdr_version() + " by Checkov23. Do not edit.",
        "-- The player position marker (Position.lua) on Leatrix Maps' and NeedRoll's dungeon maps:",
        "--   ns.TaxiNodes[nodeID] = { side (1 Alliance, 2 Horde, 3 both), x (north), y (west), z } in yards: the game's",
        "--     flight masters (TaxiNodes table), whose distances tell where the player stands inside an instance",
        "--   ns.PositionMaps[label key] = { instanceID, r = { minX, minY, maxX, maxY } }: a classic floor's world rectangle",
        "--     (Blizzard's UiMapAssignment), u = (maxY - y) / (maxY - minY), v = (maxX - x) / (maxX - minX)",
        "--   or { instanceID, f = { a, b, c, d, e, f } }: a picture of the new dungeons (Santiago Reyes' maps), measured by",
        "--     Checkov23: u = a * x + b * y + c, v = d * x + e * y + f",
        "--",
        "-- Data from Forever Dungeon Routes (Data/TaxiNodes.lua, Floors.lua, Pictures.lua, Dungeons.lua):",
        "-- MIT License, Copyright (c) 2026 Checkov23",
        "-- Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated",
        "-- documentation files (the \"Software\"), to deal in the Software without restriction, including without limitation",
        "-- the rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to",
        "-- permit persons to whom the Software is furnished to do so, subject to the following conditions:",
        "-- The above copyright notice and this permission notice shall be included in all copies or substantial portions of",
        "-- the Software.",
        "-- THE SOFTWARE IS PROVIDED \"AS IS\", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO",
        "-- THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE",
        "-- AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF",
        "-- CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS",
        "-- IN THE SOFTWARE.",
        "local _, ns = ...",
        "",
        "ns.TaxiNodes = {",
    ]
    for nid in sorted(nodes):
        side, x, y, z = nodes[nid]
        lines.append(f"\t[{nid}] = {{ {side}, {x}, {y}, {z} }},")
    lines += ["}", "", "ns.PositionMaps = {"]

    def order(k):
        return (0, k, "") if isinstance(k, int) else (1, 0, k)

    for key in sorted(maps, key=order):
        i, kind, vals = maps[key]
        lines.append(f"\t{lua_key(key)} = {{ {i}, {kind} = {{ {', '.join(fmt(v) for v in vals)} }} }},")
    lines += ["}", ""]
    with open(OUT, "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(lines))
    print(f"{len(nodes)} flight masters, {len(maps)} maps -> {os.path.relpath(OUT, ROOT)}")
    if missing:
        print("Leatrix maps without position data:", ", ".join(missing))


if __name__ == "__main__":
    main()
