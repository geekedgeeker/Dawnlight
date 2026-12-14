"""Run output-state ESP regressions against the recorded mock scene (requires lupa)."""
from pathlib import Path
import json
from lupa import LuaRuntime

root = Path(__file__).resolve().parents[1]
scene = (root / "tests/fixtures/scene.lua").read_text(encoding="utf-8")
test = (root / "tests/esp_regression.lua").read_text(encoding="utf-8")
LuaRuntime().execute(
    "local BASE = " + json.dumps(root.as_posix()) + "\n" + scene + "\n" + test
)
