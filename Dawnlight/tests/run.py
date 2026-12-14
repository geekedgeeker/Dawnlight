"""Run strict controller/asset regressions in the official Luau interpreter.

Usage: py tests/run.py path/to/luau.exe
This does not simulate Roblox rendering or prove REAL compatibility.
"""
import pathlib
import subprocess
import sys
import tempfile

root = pathlib.Path(__file__).resolve().parents[1]
test = (root / "tests" / "regression.luau").read_text(encoding="utf-8")
modules = {
    "UI": "DawnlightUI",
    "Core": "DawnlightCore",
    "Assets": "DawnlightAssets",
    "Plugins": "DawnlightPlugins",
    "Catalog": "DawnlightAssetCatalog",
    "ESPControls": "DawnlightESPControls",
}
for name, filename in modules.items():
    source = (root / "src" / (filename + ".luau")).read_text(encoding="utf-8")
    test = test.replace(f"-- MODULE:{name}", f"local {name} = (function()\n{source}\nend)()")
esp_source = (root / "src" / "DawnlightESP.luau").read_text(encoding="utf-8")
settings_source = esp_source.split("local Settings = {", 1)[1].split("\n}", 1)[0]
test = test.replace("-- SETTINGS", "settings = {" + settings_source + "\n}")
with tempfile.TemporaryDirectory(prefix="dawnlight-tests-") as temporary:
    script = pathlib.Path(temporary) / "regression.luau"
    script.write_text(test, encoding="utf-8")
    subprocess.run([sys.argv[1], str(script)], check=True)
