"""Read official place-name translations from LibBabble-SubZone-3.0 (bundled in the installed Atlas addon).

  python tools/babble.py "The Hall of Gears" "Stratholme"     # print every locale
"""
import os, re, sys

DEFAULT_DIR = r"D:/Game/BattleNet/World of Warcraft/_forever_/Interface/AddOns/Atlas/Libs/LibBabble-SubZone-3.0/Locale"
LOCALES = ["deDE", "esES", "esMX", "frFR", "itIT", "koKR", "ptBR", "ruRU", "zhCN", "zhTW"]
_ENTRY = re.compile(r'^\s*\["((?:[^"\\]|\\.)*)"\]\s*=\s*"((?:[^"\\]|\\.)*)"', re.M)

def _unescape(s):
    return re.sub(r'\\(.)', r'\1', s)

def load(babble_dir=DEFAULT_DIR):
    """{locale: {english: translated}} for every locale file found."""
    out = {}
    for loc in LOCALES:
        fn = os.path.join(babble_dir, loc + ".lua")
        if os.path.exists(fn):
            text = open(fn, encoding="utf-8").read()
            out[loc] = {_unescape(k): _unescape(v) for k, v in _ENTRY.findall(text)}
    return out

_IDS = re.compile(r'^\s*\["((?:[^"\\]|\\.)*)"\]\s*=\s*\{([\d,\s]*)\}', re.M)

def load_area_ids(babble_dir=DEFAULT_DIR, flavor="ClassicForever"):
    """{english: [AreaTable IDs]} of the WoW Forever client (Babble's Data/LocalizedNameIndexes_<flavor>.lua,
    generated from the client's CSV exports). In game C_Map.GetAreaInfo(id) gives the name in the client language."""
    fn = os.path.join(os.path.dirname(os.path.normpath(babble_dir)), "Data", f"LocalizedNameIndexes_{flavor}.lua")
    if not os.path.exists(fn):
        return {}
    text = open(fn, encoding="utf-8").read()
    end = text.find("MapData.UiMapNameToIDs")  # only the AreaTable part
    text = text[:end] if end > 0 else text
    return {_unescape(k): [int(v) for v in ids.replace(" ", "").split(",") if v]
            for k, ids in _IDS.findall(text)}

if __name__ == "__main__":
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8")
    data = load()
    areas = load_area_ids()
    for name in sys.argv[1:]:
        print(name, "  area IDs:", areas.get(name, "none"))
        for loc, d in data.items():
            print(f"  {loc}: {d.get(name, '??')}")
