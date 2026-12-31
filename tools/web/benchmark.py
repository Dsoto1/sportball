#!/usr/bin/env python3
"""Launch the real web export, drive two drills and a pitch, and print JSON.

Use Python 3.10+ with Playwright 1.59+ and Chromium or WebKit. From the repo root, run
    python3 tools/web/benchmark.py build/web --chromium /usr/bin/chromium
    python3 tools/web/benchmark.py build/web --webkit --shots build/browser-captures

Timings use a fresh browser profile on loopback, with no network throttling.
Animation frame intervals measure browser responsiveness. The WebKit renderer
string can be anonymized. Keep viewport, renderer and machine fixed for comparisons.
"""

import argparse
import asyncio
import json
import math
import os
import re
import shutil
import sys
import threading
from contextlib import contextmanager
from functools import partial
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from statistics import median

from playwright.async_api import async_playwright


class Handler(SimpleHTTPRequestHandler):
    extensions_map = {**SimpleHTTPRequestHandler.extensions_map, ".wasm": "application/wasm"}

    def log_message(self, *args):
        pass


@contextmanager
def serve(directory):
    with ThreadingHTTPServer(("127.0.0.1", 0), partial(Handler, directory=directory)) as server:
        thread = threading.Thread(target=server.serve_forever, daemon=True)
        thread.start()
        try:
            yield f"http://127.0.0.1:{server.server_port}/index.html"
        finally:
            server.shutdown()
            thread.join()


def busy_time(busy, start, end):
    samples = sorted(d for t, d in busy if start <= t <= end)
    if not samples:
        return {}
    return {
        "main_thread_mean_ms": round(sum(samples) / len(samples), 1),
        "main_thread_p95_ms": round(samples[math.ceil(0.95 * len(samples)) - 1], 1),
        "main_thread_max_ms": round(samples[-1], 1),
    }


def intervals(ticks, start, end):
    samples = [t for t in ticks if start <= t <= end]
    if len(samples) < 2:
        raise ValueError("Not enough animation frames in sample")
    elapsed = samples[-1] - samples[0]
    gaps = sorted(b - a for a, b in zip(samples, samples[1:]))
    return {
        "intervals": len(gaps),
        "elapsed_ms": round(elapsed),
        "mean_fps": round(len(gaps) * 1000 / elapsed, 1),
        "median_ms": round(median(gaps), 1),
        "p95_ms": round(gaps[math.ceil(0.95 * len(gaps)) - 1], 1),
        "max_ms": round(gaps[-1], 1),
        "p99_ms": round(gaps[math.ceil(0.99 * len(gaps)) - 1], 1),
        "low_1pct_fps": round(1000 / (sum(gaps[-math.ceil(len(gaps) / 100):]) / math.ceil(len(gaps) / 100)), 1),
        "over_33ms": sum(g > 33 for g in gaps),
        "over_100ms": sum(g > 100 for g in gaps),
        "over_50ms": sum(g > 50 for g in gaps),
    }


async def play(page, url, shots, report, verbose, scale=0.0):
    # Playwright timestamps console messages at the source. Python receipt times
    # would include the delay of a busy main thread or screenshot capture.
    phases = asyncio.Queue()
    clubs = []

    def error(message):
        errors = report["errors"]
        if len(errors) < 8 and message[:400] not in errors:
            errors.append(message[:400])

    def console(msg):
        text = msg.text.strip()
        if text.startswith("[match] seed="):
            clubs.append(text.split("  ", 1)[-1])
        if text.startswith("[entry] stage "):
            report.setdefault("loading_ms", []).append([int(text.split()[-1]), round(msg.timestamp - origin)])
        if text.startswith("[play]") and '"park":' in text:
            report["park_builds"] = report.get("park_builds", 0) + 1
        if text.startswith("[bench] frame "):
            report.setdefault("profile_frames", []).append(json.loads(text.removeprefix("[bench] frame ")))
        if text.startswith("[bench] diving true"):
            report.setdefault("diving_catches", []).append(len(report["plays"]) + 1)
        if '"wall_jump": true' in text:
            report["wall_catches"] += 1
        if text.startswith("[bench] setup_us "):
            report["play_setup_us"] = int(text.split()[-1])
            report.setdefault("setup_samples_us", []).append(report["play_setup_us"])
        if text.startswith("[web quality]"):
            report["scales"].append(float(text.split()[-1]))
        if text.startswith("[play]") and '"outcome"' in text:
            report["plays"].append(text)
            phases.put_nowait(("outcome", msg.timestamp))
        if verbose:
            print(text[:500], file=sys.stderr, flush=True)
        if "features required to run Godot projects on the Web are missing" in text:
            phases.put_nowait(("unsupported", 0))
        tag = re.search(r"\[sportball\]\s+(\w+)", text)
        if tag:
            phases.put_nowait((tag[1], msg.timestamp))
        # Godot also sends its warnings and backtraces to stderr.
        if text.startswith("WARNING:"):
            if text not in report["warnings"] and len(report["warnings"]) < 8:
                report["warnings"].append(text[:300])
        elif "ERROR:" in text or (msg.type == "error" and not text.startswith("at:")):
            error(text)

    async def phase(target):
        report["waiting_for"] = target
        while True:
            name, timestamp = await phases.get()
            if name == "unsupported":
                raise RuntimeError("Required browser features unavailable")
            if name == "crash":
                raise RuntimeError("Browser tab crashed")
            if report.get("selectors") and target == "pregame" and name == "pre_pitch":
                raise RuntimeError("A menu click selected a side before confirmation")
            if name == target:
                at = timestamp - origin
                report["phases_ms"].append([name, round(at)])
                return at

    async def shot(name):
        if shots:
            # Let the game present the frame containing the new phase.
            await page.evaluate("new Promise(done => requestAnimationFrame(() => requestAnimationFrame(done)))")
            await page.screenshot(path=shots / f"{name}.png")

    page.on("console", console)
    page.on("pageerror", lambda exc: error(str(exc)))
    page.on("crash", lambda _: phases.put_nowait(("crash", 0)))
    page.on("response", lambda r: error(f"HTTP {r.status} {r.url}") if r.status >= 400 else None)
    if report["profile"]:
        # Diagnostic only. WebGL calls record submission, never force a GPU flush.
        await page.add_init_script("""
            window.glEvents = [];
            const proto = WebGL2RenderingContext.prototype;
            for (const name of ["linkProgram", "createTexture", "createBuffer", "createFramebuffer"]) {
                const original = proto[name];
                proto[name] = function(...args) {
                    window.glEvents.push([performance.now(), name]);
                    return original.apply(this, args);
                };
            }
        """)
    # Also time each other animation frame callback: the engine's main loop
    # runs in one. Its duration is main-thread work (game scripts, animation
    # and WebGL command submission) that a faster GPU would not remove.
    await page.add_init_script("""
        window.ticks = [];
        window.busy = [];
        const raf = window.requestAnimationFrame.bind(window);
        raf(function tick() {
            window.ticks.push(performance.now());
            raf(tick);
        });
        window.requestAnimationFrame = cb => raf(t => {
            const start = performance.now();
            try {
                cb(t);
            } finally {
                window.busy.push([start, performance.now() - start]);
            }
        });
    """)
    url += "?quality=" + report["quality"]
    if scale:
        url += f"&scale={scale}"
    if report["seed"] is not None:
        async def seed_game(route):
            response = await route.fetch()
            html = await response.text()
            args = ["--", f"--seed={report['seed']}"]
            if report["contact_run"]:
                args.append("--bench-contact")
            if report["wall"]:
                args.append("--bench-wall")
            if report["profile"]:
                args.append("--bench-profile")
            config = '"args":' + json.dumps(args)
            if '"args":[]' not in html:
                raise RuntimeError("Missing Godot arguments in export")
            await route.fulfill(response=response, body=html.replace('"args":[]', config, 1))
        await page.route("**/index.html*", seed_game)
    await page.goto(url, wait_until="commit")
    origin = await page.evaluate("performance.timeOrigin")
    menu = await phase("menu")
    await page.locator("#canvas").focus()
    report["renderer"] = await page.evaluate("""() => {
        const gl = document.querySelector('#canvas').getContext('webgl2');
        const info = gl.getExtension('WEBGL_debug_renderer_info');
        return gl.getParameter(info ? info.UNMASKED_RENDERER_WEBGL : gl.RENDERER);
    }""")
    # Skip the initial shader compilation in the steady-state sample.
    await page.wait_for_function("start => window.ticks.at(-2) >= start", arg=menu)
    ready = await page.evaluate("start => window.ticks.find(t => t >= start)", menu)
    report["menu_frame_ms"] = round(ready)
    await page.wait_for_function("start => window.ticks.at(-1) >= start + 3000", arg=ready)
    ticks = await page.evaluate("window.ticks")
    report["menu"] = intervals(ticks, ready, ticks[-1])
    await shot("menu")

    # Enter activates the focused Play Now button. A center-field drive missed
    # over the wall always returns to the matchup with the score untouched.
    canvas = page.locator("#canvas")
    box = await canvas.bounding_box()

    async def press(x, y):
        await canvas.click(position={"x": x * box["width"] / 1600, "y": y * box["height"] / 900})

    click = await page.evaluate("performance.now()")
    if report.get("rush"):
        await press(340, 367)
    elif report.get("selectors"):
        await press(1085, 440)  # The matchup poster doubles as Play Now.
    else:
        await page.keyboard.press("Enter")
    matchup = await phase("pregame")
    report["play_to_pregame_ms"] = round(matchup - click)
    await shot("matchup")

    async def settle():
        await page.evaluate("new Promise(done => requestAnimationFrame(() => requestAnimationFrame(done)))")

    if report.get("rush"):
        await settle()
        await page.keyboard.press("j")
        await phase("ball_in_play")
        await settle()
        await shot("rush-ready")
        await page.keyboard.press("Space")
        await settle()
        await page.keyboard.press("1")
        await phase("outcome")
        await phase("pregame")
        await phase("ball_in_play")
        await settle()
        await shot("rush-next")
        await page.keyboard.press("f")
        await phase("pregame")
        await settle()
        await shot("rush-exit")
        if len(report["plays"]) != 1 or report.get("park_builds") != 1:
            raise RuntimeError("Expected one scored play without rebuilding the park")
        report.pop("waiting_for")
        return
    if report.get("practice"):

        await press(790, 142)  # Fielding practice on the matchup header.
        await settle()
        await shot("practice")
        await press(1110, 282)  # Ground balls
        await phase("ball_in_play")
        await settle()
        await shot("ready")
        await page.keyboard.press("Space")
        await settle()
        await page.keyboard.press("1")
        await phase("outcome")
        await page.keyboard.press("j")
        await phase("pregame")
        await settle()
        await shot("result")
        await page.keyboard.press("q")  # Retry the exact ball.
        await phase("ball_in_play")
        await settle()
        await page.keyboard.press("f")  # Leave before the first step.
        await phase("pregame")
        await settle()
        await page.keyboard.press("f")
        await settle()
        await page.keyboard.press("k")
        await phase("pre_pitch")
        if len(report["plays"]) != 1 or report.get("park_builds") != 1:
            raise RuntimeError("Expected one completed rep and no park reload")
        report.pop("waiting_for")
        return
    if report.get("selectors"):
        # Cycle each club forward and back. The app maps a left click to
        # contact too, so every click must return to pregame without loading.
        for x in (722, 370, 1230, 878):
            await press(x, 464)
            await phase("pregame")
        # Home is active. Pick the third and then second crest directly.
        for x in (319, 245):
            await press(x, 789)
            await phase("pregame")
        report["club_changes"] = clubs.copy()
        if (len(clubs) != 7 or clubs[5:] != clubs[3:5] or clubs[0] != clubs[2] or clubs[2] != clubs[4]
                or clubs[0] in (clubs[1], clubs[3]) or report.get("park_builds")):
            raise RuntimeError("Club changes did not round trip without park setup")
        await press(1054, 541)
        await phase("pre_pitch")
        await shot("home")
        if report.get("park_builds") != 1 or [row[0] for row in report.get("loading_ms", [])] != [1, 2, 0]:
            raise RuntimeError("Expected one staged load after confirming Home")
        report.pop("waiting_for")
        return
    if report["contact_run"]:
        await page.keyboard.press("j")
        first = await phase("pre_pitch")
        await shot("windup")
        report["entry_ms"] = round(first - matchup)
        if report["innings"]:
            halves = outs = batter = 0
            impacts = []
            while halves < 2 * report["innings"]:
                await phase("pitch_flight")
                impacts.append(await phase("impact"))
                await phase("ball_in_play")
                if batter:
                    await page.keyboard.press("e")
                await phase("outcome")
                result = report["plays"][-1]
                outs += int(re.search(r'"outs": (\d+)', result)[1])
                batter += 1
                if "home_run" not in result:
                    await page.keyboard.press("j")
                end = await phase("pre_pitch")
                if outs >= 3:
                    outs = batter = 0
                    halves += 1
                    if halves < 2 * report["innings"]:
                        await page.keyboard.press("Tab")
            ticks = await page.evaluate("window.ticks")
            report["sustained"] = intervals(ticks, first, end)
            report["impact_windows"] = []
            for marker in impacts:
                i = max(i for i, t in enumerate(ticks) if t <= marker)
                report["impact_windows"].append([round(ticks[j+1]-ticks[j], 2)
                    for j in range(max(0, i-5), min(i+25, len(ticks)-1))])
            report.pop("waiting_for")
            return
        release = await phase("pitch_flight")
        impact = await phase("impact")
        await phase("ball_in_play")
        end = await phase("follow_through")
        ticks, busy = await page.evaluate("[window.ticks, window.busy]")
        # Include the animation callback that dispatched each marker.
        for label, t, stop in (("windup", first, release), ("release", release, impact), ("contact", impact, end)):
            start = max(x for x in ticks if x <= t)
            sample = intervals(ticks, start, stop)
            sample.update(busy_time(busy, start, stop))
            report[label] = sample
        report["pre_contact_frames"] = [
            round(b - a, 2) for a, b in zip(ticks, ticks[1:]) if b < impact
        ][-5:]
        report["impact_frames"] = [
            [round(a - impact, 1), round(b - a, 1)]
            for a, b in zip(ticks, ticks[1:]) if b >= impact and a < end
        ]
        await shot("contact")
        report.pop("waiting_for")
        return
    for sample in ("drill", "repeat_drill"):
        await page.keyboard.press("q")
        start = await phase("ball_in_play")
        await page.keyboard.down("ArrowUp")
        end = await phase("pregame")
        if sample == "drill":
            report["entry_ms"] = round(start - matchup)
        await page.keyboard.up("ArrowUp")
        report[sample] = intervals(await page.evaluate("window.ticks"), start, end)
        report[sample].update(busy_time(await page.evaluate("window.busy"), start, end))

    if report["wall"] and report["wall_catches"] < 2:
        raise RuntimeError("Expected a catch in both drills")

    # Keep expensive screenshots out of the measured run.
    if shots:
        await page.keyboard.press("q")
        await phase("ball_in_play")
        await page.keyboard.down("ArrowUp")
        await asyncio.sleep(2)
        await shot("wall")
        await page.keyboard.up("ArrowUp")
        await phase("pregame")
    await page.keyboard.press("j")
    start = await phase("pre_pitch")
    await phase("pitch_flight")
    await shot("batting")
    end = await phase("call")
    if not shots:
        report["first_pitch"] = intervals(await page.evaluate("window.ticks"), start, end)
        report["first_pitch"].update(busy_time(await page.evaluate("window.busy"), start, end))
    report.pop("waiting_for")


async def run(args, url, report):
    async with async_playwright() as pw:
        if args.webkit:
            browser = await pw.webkit.launch(executable_path=pw.webkit.executable_path)
        else:
            flags = ["--use-angle=swiftshader"] if args.swiftshader else []
            env = os.environ.copy()
            if args.mesa:
                # Chromium blocks software EGL by default. Override only for
                # this isolated browser using the local software rasterizer.
                env.update(EGL_PLATFORM="surfaceless", LIBGL_ALWAYS_SOFTWARE="1")
                flags = ["--enable-webgl", "--ignore-gpu-blocklist", "--use-gl=angle", "--use-angle=gl-egl"]
            browser = await pw.chromium.launch(
                executable_path=args.chromium or shutil.which("chromium"), args=flags, env=env
            )
        try:
            report["browser"] = f"{browser.browser_type.name} {browser.version}"
            page = await browser.new_page(viewport=report["viewport"])
            page.set_default_timeout(args.timeout * 1000)
            await play(page, url, args.shots, report, args.verbose, args.scale)
            if args.profile:
                report["gl_events"] = await page.evaluate("window.glEvents")
            report["heap_bytes"] = await page.evaluate("performance.memory?.usedJSHeapSize ?? null")
        finally:
            await browser.close()


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("directory", type=Path, nargs="?", default=Path("build/web"))
    parser.add_argument("--chromium", help="Chromium executable")
    renderer = parser.add_mutually_exclusive_group()
    renderer.add_argument("--webkit", action="store_true", help="Use Playwright WebKit instead of Chromium")
    renderer.add_argument("--swiftshader", action="store_true", help="Use Chromium SwiftShader")
    renderer.add_argument("--mesa", action="store_true", help="Use Chromium with Linux software EGL")
    parser.add_argument("--verbose", action="store_true", help="Echo browser console output to stderr")
    parser.add_argument("--shots", type=Path, help="Optional screenshot directory")
    parser.add_argument("--timeout", type=int, default=180, help="Overall timeout in seconds")
    parser.add_argument("--width", type=int, default=1280, help="16:9 viewport width in pixels")
    parser.add_argument(
        "--scale", type=float, default=0.0,
        help="Fixed 3D render scale (0.6-1.0) passed as ?scale=. Pass 0 to let the game adapt it",
    )
    parser.add_argument("--seed", type=int, help="Pin match seed (contact defaults to 3575)")
    parser.add_argument("--contact", action="store_true", help="Drive a seeded center pitch and contact swing")
    parser.add_argument("--quality", choices=["performance", "balanced", "quality"], default="balanced")
    parser.add_argument("--innings", type=int, choices=range(1, 4), help="Drive consecutive innings with the contact bot")
    parser.add_argument("--wall-catch", action="store_true", help="Trigger a timed jump in each drill")
    parser.add_argument("--profile", action="store_true", help="Log diagnostic Godot frame costs separately")
    parser.add_argument("--rush", action="store_true", help="Start Glove Rush, play one rep and leave the next")
    parser.add_argument("--practice", action="store_true", help="Play a grounder, retry and return to exhibition")
    parser.add_argument("--selectors", action="store_true", help="Click both team selectors, then play as Home")
    args = parser.parse_args()
    if args.rush and (args.practice or args.contact or args.innings or args.wall_catch or args.selectors):
        parser.error("Use --rush on its own")
    if args.practice and (args.contact or args.innings or args.wall_catch or args.selectors):
        parser.error("Use --practice on its own")
    if args.innings:
        args.contact = True
        if args.timeout == 180:
            args.timeout = 180 + 180 * args.innings
    if args.contact and args.wall_catch:
        parser.error("Wall catch requires the drill route")
    if args.webkit and args.chromium:
        parser.error("Choose either WebKit or Chromium flags")
    if not (args.directory / "index.html").is_file():
        parser.error(f"Build the Web export first. No index.html in {args.directory}")
    if args.shots:
        args.shots.mkdir(parents=True, exist_ok=True)
    report = {
        "bytes": sum(p.stat().st_size for p in args.directory.iterdir() if p.is_file()),
        "viewport": {"width": args.width, "height": round(args.width * 9 / 16)},
        "scale": args.scale or "adaptive",
        "seed": 3575 if (args.contact or args.wall_catch or args.profile) and args.seed is None else args.seed,
        "wall": args.wall_catch, "wall_catches": 0, "profile": args.profile,
        "quality": args.quality, "innings": args.innings, "scales": [], "plays": [],
        "contact_run": args.contact, "selectors": args.selectors, "practice": args.practice, "rush": args.rush,
        "phases_ms": [],
        "errors": [],
        "warnings": [],
    }
    with serve(args.directory) as url:
        try:
            asyncio.run(asyncio.wait_for(run(args, url, report), timeout=args.timeout))
        except Exception as exc:
            report["errors"].append(f"{type(exc).__name__} {exc}".strip()[:500])
    print(json.dumps(report, indent=2))
    return int(bool(report["errors"]))


if __name__ == "__main__":
    raise SystemExit(main())
