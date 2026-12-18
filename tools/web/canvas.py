"""Create the WebGL2 context before Godot starts so it reuses this canvas.

Emscripten's explicit swap defaults to a preserved drawing buffer. WebKit
reports an invalid self-blit on every frame in that mode. The game redraws
the entire frame, so no buffer preservation is needed.
"""

from pathlib import Path
import sys

path = Path(sys.argv[1])
html = path.read_text()
start = "engine.startGame({"
if html.count(start) != 1:
    raise ValueError("Unexpected Godot startup template")
context = """document.getElementById('canvas').getContext('webgl2', {
            alpha: false, antialias: false, preserveDrawingBuffer: false
        });
        """
path.write_text(html.replace(start, context + start))
