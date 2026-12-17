import pathlib
import sys

from lupa import luajit21

root = pathlib.Path(sys.argv[1])
lua = luajit21.LuaRuntime()
load = lua.eval("function(src, name) local f, err = loadstring(src, name); return err end")
bad = 0
for f in sorted(root.rglob("*.lua")):
    err = load(f.read_text(encoding="utf-8"), "@" + f.name)
    print(("FAIL " if err else "ok   ") + str(f.relative_to(root)) + (f"  {err}" if err else ""))
    bad += bool(err)
sys.exit(1 if bad else 0)
