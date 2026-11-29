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

if __name__ == "__main__":
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8")
    data = load()
    for name in sys.argv[1:]:
        print(name)
        for loc, d in data.items():
            print(f"  {loc}: {d.get(name, '??')}")
