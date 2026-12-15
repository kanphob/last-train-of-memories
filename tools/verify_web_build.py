"""Check the actual web artifact before uploading; no third-party dependencies."""
import json
from pathlib import Path

root = Path(__file__).resolve().parents[1]
build = root / "build/web"
required = ("index.html", "index.js", "index.wasm", "index.pck")
for filename in required:
    path = build / filename
    assert path.is_file() and path.stat().st_size > 0, f"Missing artifact: {filename}"
assert (build / "index.wasm").read_bytes()[:4] == b"\x00asm", "Invalid WebAssembly"
assert (build / "index.pck").read_bytes()[:4] == b"GDPC", "Invalid Godot pack"
html = (build / "index.html").read_text(encoding="utf-8")
assert 'index.js' in html and 'index.pck' in html, "Broken relative asset URLs"
javascript = (build / "index.js").read_text(encoding="utf-8")
assert 'loadWasmModuleToAllWorkers' not in javascript, "Threaded template used: Pages cannot supply isolation headers"
assert (build / "index.pck").stat().st_size < 100 * 1024**2, "Web payload unexpectedly exceeds 100 MiB"
assert not list(build.glob("*.var")) and not list(build.glob("*.fbx")), "Source archive leaked into site"
print("WEB_BUILD_VERIFIED", json.dumps({name: (build/name).stat().st_size for name in required}))
