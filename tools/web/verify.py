"""Check the browser artifact before serving it or uploading it to CI."""

import json
from pathlib import Path
import re
import sys

FILES = {
    "index.html", "index.js", "index.wasm", "index.pck", "index.png",
    "index.audio.worklet.js", "index.audio.position.worklet.js",
    "index.apple-touch-icon.png", "index.icon.png", "licenses.txt",
}


def verify(root):
    found = {p.name for p in root.iterdir()}
    if found != FILES:
        raise ValueError(f"Unexpected or missing files: {found ^ FILES}")
    sizes = {}
    for name in FILES:
        path = root / name
        if path.is_symlink() or not path.is_file() or not path.stat().st_size:
            raise ValueError(f"Invalid file: {name}")
        sizes[name] = path.stat().st_size
    html = (root / "index.html").read_text()
    if "const GODOT_THREADS_ENABLED = false;" not in html:
        raise ValueError("Expected a single-threaded export")
    config = json.loads(re.search(r"const GODOT_CONFIG = (.*);", html)[1])
    for file in ("index.pck", "index.wasm"):
        if config["fileSizes"][file] != sizes[file]:
            raise ValueError(f"Size mismatch for {file}")
    with (root / "index.wasm").open("rb") as wasm:
        if wasm.read(4) != b"\x00asm":
            raise ValueError("Invalid WebAssembly module")
    pack = (root / "index.pck").read_bytes()
    for gear in ("catcher_mask", "chest_protector", "shin_guard", "catcher_mitt"):
        if f"web_generated/{gear}.res".encode() not in pack or f"{gear}.glb.import".encode() in pack:
            raise ValueError(f"Expected only reduced catcher equipment: {gear}")
    for name in (b"presentation/match/binbun_contact.png", b"web_generated/player_moves.res", b"web_generated/player_rig.scn",
                 b"web_generated/body_mesh.res", b"web_generated/shell_mesh.res",
                 b"web_generated/body_far.res", b"web_generated/shell_far.res"):
        if name not in pack:
            raise ValueError(f"Missing match data: {name}")
    for name in (b"assets/third_party/mixamo/", b"assets/generated/meshy/stadium/",
                 b"assets/generated/artlist/", b"assets/Binbun", b"UAL1_Standard.glb.import"):
        if name in pack:
            raise ValueError(f"Unexpected desktop asset: {name}")
    print(f"Game pack {len(pack):,} bytes. Total {sum(sizes.values()):,} bytes.")


if __name__ == "__main__":
    verify(Path(sys.argv[1]))
