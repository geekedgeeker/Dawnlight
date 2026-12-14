"""Extract the historical mock scene without its permissive old assertions.

This one-time fixture importer is kept so the fixture's provenance is explicit.
"""
from pathlib import Path
import sys

original = Path(sys.argv[1]).read_text(encoding="utf-8")
scene = original.split("-- Load the stack", 1)[0]
scene = scene.replace('local BASE = "D:/AI/Dawnlight"', "-- BASE is supplied by the test runner")
destination = Path(__file__).parent / "fixtures" / "scene.lua"
destination.parent.mkdir(exist_ok=True)
destination.write_text(
    "-- Historical mock environment; not a renderer or a live-client test.\n" + scene,
    encoding="utf-8",
)
print("Extracted scene only:", destination)
