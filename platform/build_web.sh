#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
godot_binary="${GODOT_BIN:-godot}"
mkdir -p build/web
"$godot_binary" --headless --editor --import --quit
"$godot_binary" --headless --export-release "Web Preview" build/web/index.html
cp platform/capture.js build/web/capture.js
python3 - <<'PY'
from pathlib import Path

worker = Path("build/web/index.service.worker.js")
text = worker.read_text()
marker = "const CACHED_FILES = ["
if marker not in text:
    raise RuntimeError("Godot's web service worker format has changed")
text = text.replace(marker, marker + '"capture.js","index.wasm","index.pck",', 1)
lookup = "let cached = await cache.match(event.request);"
if lookup not in text:
    raise RuntimeError("Godot's web service worker cache lookup has changed")
worker.write_text(text.replace(
    lookup,
    "const cacheKey = isNavigate ? new URL('index.html', self.registration.scope).href : event.request;\n"
    "\t\t\tlet cached = await cache.match(cacheKey);",
    1,
))
PY
