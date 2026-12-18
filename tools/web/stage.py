"""Prepare a small, independent import tree. Never rewrite artist or editor files."""

import re
import shutil
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
# Build-time inputs include the native animation sources. playtest.cfg removes
# those and the baker from the PCK after their retargeted clips are saved.
INPUTS = (
    "app", "baseball", "data", "presentation", "ui/hud", "ui/debug", "ui/menu",
    "tools/bake_web_actors.gd", "tools/web/credits.gd",
    "assets/generated/crowd", "assets/generated/meshy/umpire",
    "assets/generated/meshy/gear",
    "assets/third_party/quaternius", "assets/third_party/mixamo",
    "assets/third_party/ambientcg/Grass004/Grass004_512_Color.jpg",
    "assets/third_party/ambientcg/Ground037/Ground037_512_Color.jpg",
    "assets/third_party/fonts/bebas_neue",
    "assets/third_party/fonts/bungee", "assets/third_party/fonts/montserrat",
    "assets/third_party/kenney/impact-sounds", "assets/third_party/kenney/input-prompts",
    "assets/third_party/kenney/interface-sounds",
)


def stage(destination):
    destination.mkdir(parents=True, exist_ok=True)
    if any(destination.iterdir()):
        raise ValueError("Use an empty directory for the browser project")
    for name in INPUTS:
        src, dst = ROOT / name, destination / name
        dst.parent.mkdir(parents=True, exist_ok=True)
        if src.is_dir():
            if name.endswith("/gear"):
                shutil.copytree(src, dst, ignore=shutil.ignore_patterns("batting_helmet*", "cap*"))
                continue
            shutil.copytree(src, dst, ignore=shutil.ignore_patterns("__pycache__", "*.tmp"))
        else:
            shutil.copy2(src, dst)
            if src.suffix == ".jpg":
                shutil.copy2(str(src) + ".import", str(dst) + ".import")

    # Bound generated maps in the staged copy. Lossy WebP works on both
    # desktop and mobile WebGL without requiring a GPU texture extension.
    for path in (destination / "assets").rglob("*.import"):
        settings = path.read_text()
        if 'importer="texture"' not in settings or "crowd" in path.parts:
            continue
        limit = 256 if "meshy" in path.parts or "ambientcg" in path.parts else 512
        settings = re.sub(r"(?m)^process/size_limit=.*", f"process/size_limit={limit}", settings)
        settings = re.sub(r"(?m)^compress/mode=.*", "compress/mode=1", settings)
        settings = re.sub(r"(?m)^compress/lossy_quality=.*", "compress/lossy_quality=0.82", settings)
        path.write_text(settings)

    shutil.copy2(ROOT / "tools/web/playtest.cfg", destination / "export_presets.cfg")
    project = (ROOT / "project.godot").read_text()
    project = project.replace('"Forward Plus"', '"GL Compatibility"')
    project = project.replace("anti_aliasing/quality/msaa_3d=2", "anti_aliasing/quality/msaa_3d=0")
    if project.count("[rendering]") != 1:
        raise ValueError("Expected one rendering section in project.godot")
    project = project.replace("[rendering]", '[rendering]\nrenderer/rendering_method="gl_compatibility"')
    (destination / "project.godot").write_text(project)


if __name__ == "__main__":
    stage(Path(sys.argv[1]))
