# Contact and frame pacing

## Reproduce the measurements

Use Godot 4.7.2 and the single-threaded WebGL 2 build. The browser driver serves files on loopback and creates a fresh profile. Run from the project root.

```sh
bash tools/build_web.sh
python3 tools/web/benchmark.py build/web --width 960 --mesa --seed 3575 --timeout 450
python3 tools/web/benchmark.py build/web --width 960 --mesa --seed 3575 --contact --shots build/hit --timeout 450
godot --headless --path . --fixed-fps 60 -s res://tools/web/profile_events.gd -- 600 "" away --web-playtest --seed=3575
```

For the comparison use Chromium 156 on Mesa llvmpipe at 960 × 540 and fixed 1.0 scale. We pinned the browser to logical CPUs 0–2 on a shared Linux host, with headless checks on other cores. The host has a four-core CPU quota. Each result is one cold run. The numbers can vary with scheduling and shader caches. A hardware playtest is still needed. On a laptop omit `--mesa` and pass `--scale 0` to enable adaptive rendering.

The standard route starts at the menu, misses two wall drills and takes the first pitch. The contact route adds `--bench-contact` to the local export's launch arguments. It centers pitch one and supplies a contact swing with zero timing error and a fixed lift input. It uses the real resolver, animation, audio, camera, defense and runners. It does not test human input latency. A screenshot is taken only after the 24 measured intervals. The baseline for the standard route is the original a0d6360 web export. The contact baseline uses that revision plus only the deterministic driver and timing markers (apply [baseline.patch](baseline.patch) with `git apply --unidiff-zero` on a0d6360, then use this revision’s browser driver). Ordinary play never enables them.

The browser JSON reports frame intervals, counts over 50 ms, 1% low (1000 divided by the mean of the slowest 1% of intervals, rounded up to whole frames), and elapsed time inside animation callbacks. The latter includes driver waits. The first item in `impact_frames` brackets impact. Each pair gives frame start relative to impact and duration in milliseconds. Short windows make the 1% low and p99 reflect just one frame. `play_setup_us` times the synchronous transition into live play, including the impact marker, excluding the subsequent render.

## What changed

- A sweet hit used to spend 50 ms of simulation time at 0.3 speed, holding the ball about 167 ms plus tick rounding. The hold now consumes 50 ms of real time and solid contact uses 30 ms. Any unused frame time advances the play. The flash, camera punch, slow-motion duration, swing judgment, fixed-step physics and throw rules stay intact.
- The HUD updates on domain events, layout changes, side and roster changes and live-field transitions. The stadium board skips unchanged event revisions. The clock changes only at displayed seconds. Hidden F1 sections no longer copy or sort fielder candidates or build a trajectory mesh. Three native runs of 1,000 static HUD, board and debug updates went from 57–71 to 4–6 microseconds per update. Canvas drawing still costs time. Removing text outlines across the board would compromise contrast.
- Retain the same batter and runners between pitches. Reuse team materials and web burst meshes and ink. The sound bank and voice pool already load at startup, and spectators share a reaction shader. The browser stadium already batches trim, lamps, walls, seats and fans. Keep the existing batching and cut duplicate shader stand-ins and off-screen warm-up resolution. Flat ground outside the mound skips unnecessary leg solving while keeping ankle shadows. Pinned feet and sloped ground still use the full solver.
- The second stage removes impossible collision checks. The nearest fence radius bounds the expensive wall lookup. Bags and mound normals have cheap rejection tests. Shared bounds for 32-sample blocks let each defender skip unreachable sections. The remaining samples use the original catch, dive and tie ordering.
- A paired headless check ran 64 combinations in each of 18 parks. For index i from 0 to 63, speed was 8 + (13i mod 46), launch was (19i mod 83) − 20 and spray was (7i mod 101) − 50. All 1,152 original and updated time arrays, points, home-run tail points, results, candidates and fielding dictionaries matched. Aggregate trajectory time fell from 8.28 to 3.65 s and interception from 9.26 to 1.12 s. These are CPU timings under load, separate from browser frame times.

[Stage one event profile](stage-one-events.txt) follows 600 simulated seconds before the collision changes. It includes 74 releases, 17 fouls, 24 fair contacts, five half-inning transitions, throws, a dive and a home run. Groups overlap. A headless interval includes all work on the frame and excludes GPU rendering. The wall drill covers a missed jump. Successful wall grabs are covered by the logic tests. GPU time, audio mixing and shader compilation were not individually isolated.

## Matched browser runs with concurrent tests

| Route | a0d6360 | HUD, rendering and impact changes | Plus collision changes |
| --- | ---: | ---: | ---: |
| Play setup, ms | 23.6 | 14.6 | 11.5 |
| Contact window, FPS | 14.1 | 14.8 | 12.9 |
| Contact p95, ms | 94.3 | 98.8 | 116.5 |
| Contact maximum, ms | 112.2 | 128.6 | 129.7 |
| First drill, FPS | 11.7 | 11.1 | 10.6 |
| Repeat drill, FPS | 12.0 | 11.2 | 11.4 |
| First pitch, FPS | 10.8 | 11.8 | 11.7 |
| First drill maximum, ms | 436.3 | 620.0 | 780.3 |
| Matchup to first drill, s | 23.2 | 24.4 | 26.2 |

See the JSON files named old, new and final for the three stages, with hit and game identifying the routes. The wall camera and initial warm-up are still expensive. The first-drill maximum regressed on this run. Do not infer an across-the-board FPS improvement. Different pitch families, hardware and host loads also make older site runs unsuitable as a controlled baseline.

The [final event profile](final-events.txt) had identical play logs and a median 6.47 ms fair-contact interval versus 12.89 ms at stage one. Release and foul frames had isolated 255.5 and 282.0 ms outliers on the shared host. No GPU was involved in that profile. It cannot distinguish host scheduling from engine stalls. WebKit 26.5 also completed the browser drills and pitch without logged errors or warnings.

[Matchup](matchup.jpg) · [Ball in play](contact.jpg) · [F1 during play](stats.jpg). The performance preset smoke test used adaptive rendering with a 0.8 ceiling, wider seat spacing and earlier player detail transitions. Its capture reached 0.6. Text stays at canvas resolution. The in-game memory counter is engine static allocation, not total browser memory. A zero value on a release export means the counter is unavailable. The software renderer did not provide GPU timestamps.

For the next test record two warm games on integrated graphics at 1080p, then repeat with the performance preset. Compare >50 ms frames around pitch release, fouls and first wall-camera use. Capture a GPU trace before trading off the crowd shader, UI outlines, shadows, particles or animation frequency. Do not assume 60 or 30 FPS from these results.

## Contact rerun without concurrent tests

Using the same seed, 960 × 540, Chromium 156, Mesa and CPU affinity, with screenshots disabled, we ran [the instrumented baseline](solo-old.json) and [the final build](quiet-final.json) sequentially. The synchronous setup time fell 44%. In both samples the longest interval contained the impact. The small change in average FPS is within the variation seen under load.

| Metric | Baseline | Final |
| --- | ---: | ---: |
| Play setup | 14.5 ms | 8.1 ms |
| Impact frame | 112.8 ms | 102.3 ms |
| Contact window | 15.2 FPS | 15.6 FPS |
| 1% low | 8.9 FPS | 9.8 FPS |
| p95 | 83.6 ms | 86.0 ms |
| Frames over 50 ms | 24/24 | 21/24 |
