"""Run tests/smoke_test.lua without a system Lua: py -m pip install lupa; python tests/run_smoke_lupa.py"""
import os, sys
from lupa import LuaRuntime
os.chdir(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
lua = LuaRuntime(unpack_returned_tuples=True)
print("runtime:", lua.eval("_VERSION"))
try:
    lua.execute(open("tests/smoke_test.lua", encoding="utf-8").read())
except Exception as e:
    print("FAILED:", e); sys.exit(1)
