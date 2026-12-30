# Sportball handoff for Claude

Start from current `origin/main`. Check the [master list](../HANDOFF.md#open-work)
and [roadmap audit](09_MVP_ROADMAP.md). The original handoff below describes
the December 19 baseline. The December 30 pass implemented the loading card,
deferred browser park setup and both team selectors. Follow the
[browser checks](web/README.md#matchup-and-loading-checks) for the current route.
Measure cold shader stalls on hardware and confirm the ToshiroPlay pin before
closing the performance item. The previous arcade artifact predates these changes.

## Original brief · 2026-12-19

## First session · Play Now feels frozen

The player reports a long silent wait **after pressing Play Now inside the
game**. Reproduce through the site player. Separate the site's Start game →
menu delay from Play Now → first painted feedback → interactive matchup →
first playable pitch. Log elapsed times and the longest frame gap for each.
The [8e2ae64 site report](https://github.com/Dsoto1/toshiroplay/blob/main/docs/performance/sportball-8e2ae64/README.md#cold-and-repeat-startup)
measured a 25.35 s Chromium Balanced entry gap on its **local** route.
That is a lead for profiling. Measure the current live build separately.

1. Trace `app/main.gd::_play` → `app/match_director.gd::start_match` →
   scene setup and shader warm-up. Check when the browser actually paints.
2. Draw a lightweight “Loading matchup…” panel before starting heavy work.
   Use real stage names or an indeterminate indicator. Allow the frame to
   present, split measured blocking work across frames and keep input gated
   until ready. Avoid fake percentages and fixed waits. Check failure recovery.
3. Test fresh and repeat launches at 960×540 and fullscreen. Record before
   and after on the same device, seed and preset. Capture proof that feedback
   paints immediately and stays alive. Check repeated clicks, held confirm,
   wall drill, return to menu and a second match.

## Second session · Make team changes discoverable

The tiny arrows are easy to miss. In `ui/hud/match_hud.gd`, inspect the
nested `MatchupCard` and its mouse filter. Give Away and Home visible
“Change team” controls with high-contrast arrows, generous hit areas,
clear focus and a short input hint. Keep “Play as Away / Home” distinct.

- Preserve ↑/↓ to select a row and ←/→ to cycle, plus controller equivalents.
  Test mouse and touch. A click currently maps to contact and can select
  Away in `_process_pregame`. Consume selector input before confirmation
  and test that one tap changes exactly one club without starting play.
- `_change_card_row` calls `start_match(_seed)` for every club change.
  Measure rapid cycling and avoid redundant heavy rebuilds. Preserve
  distinct teams, correct uniforms and lineups, desktop venue behavior
  and the single web park. Capture the result at small and full sizes.

## Build and playtest handoff

- The [arcade browser artifact](https://github.com/Dsoto1/sportball/actions/runs/50494350484/artifacts/17313205230)
  is for `ba6ccdff1beb1988bd2551ab4e6b69b95497ce45`. CI tests and export passed.
  Check the site's pin first. A newer docs commit does not change this build.
- Run `godot --headless --path . -s res://tests/run_tests.gd`, then
  `bash tools/build_web.sh`. Follow the [browser guide](web/README.md)
  for the benchmark. Keep Balanced as default. Record device, browser,
  viewport, preset, timings and remaining issues.
- After tested game changes reach main, dispatch `gh workflow run web.yml --ref main`
  in Sportball. Only a manual run uploads the ZIP. Pass its run link,
  artifact ID and full game SHA to the site session. Verify the deployed
  version before closing the master list item.
- Fielding controls are in the [README](../README.md). Same 120 seeds
  starting at 3575, previous tuning → arcade tuning, AI vs AI, gave
  2.83 → 2.22 runs/team/game, 117 → 191 double plays and 93 → 11 triples.
  Human timing still needs a playtest. Keep steals and pickoffs on their
  separate arm speed. Check deep hits before further defensive buffs.

---

## Historical browser performance notes

The session on `claude/new-session-c2j0fm` owned browser rendering performance (`presentation/` and its rendering tests). It started from `origin/main` at 8460863, the first browser build. Round 1 through `1afca9a` is integrated in `04fdf91`. Start follow-up work from the current main branch. The actor conflict is resolved. Keep the jersey number on the cloth material shared with the far mesh, and read trim from the kit when creating catcher gear on demand.

## Completed (round 1)

| Change | Where | Effect |
| --- | --- | --- |
| Players' painted body and uniform shell are baked at build time, with index levels of detail. Previously the runtime rebuild threw away the importer's levels of detail. | `uniform_look.gd` (`with_lods`, `WEB_BODY_MESH`), `tools/bake_web_actors.gd` | Batting view: 232k → 130k primitives. No per-vertex GDScript on the first pitch. |
| Distant players swap to compact skinned copies beyond 30 m: body 7,281 → 1,910 vertices, shell 1,983 → 486. Compatibility re-skins every vertex of a visible mesh each frame, whatever level of detail it draws. | `uniform_look.gd` (`compact_lod`, `FAR_FROM`), `actor_view.gd` (`_limit_detail`) | Fielders skin about a quarter of the vertices. |
| Detail ranges: eyes and brows stop at 24 m; hair and cleats at 45 m. Jersey numbers now use the cloth shader. | `actor_view.gd` (`DETAIL_RANGES`) | Fewer draws and less skinning for fielders. |
| Catcher gear is built only for the catcher. Every fielder used to carry four hidden pieces on bone attachments. | `actor_view.gd` (`_build_catcher_gear`) | Four fewer hidden meshes and bone attachments per fielder. Desktop is unchanged. |
| Ball and marker spheres reduced from 64×32 to 24×12 segments. | `match_view.gd` (`_sphere`) | Web only. |
| Shader warm-up behind the matchup card, the first time a park loads (`web_prewarm.gd`). Every material in the match view is drawn once at 1 mm, including the bat, burst ink and home-run effects. An off-screen SubViewport sharing the world then renders the batter, pitcher, field, deep-drive and wall views at 0.8 scale, so the scaled shader variants are compiled too. | `web_prewarm.gd`, `match_view.gd` (`_web_prewarm`) | No GL program links during play in the cold-cache native run. Drill worst frame 2,504 → 310 ms. |
| The burst ink material is kept alive. Freeing the last copy freed its shader, so every pitch recompiled it (100–250 ms). | `web_burst.gd` (`_keep`) | No recompile per pitch. |
| Bowl meshes and crowd seat layout are cached per park on the web. The random stream is replayed exactly, so fans come out identical. `start_match` runs on every club change on the matchup card. | `stadium.gd` (`_bowl_cache`, `_crowd_cache`) | About 450 ms of native GDScript saved per rebuild after the first, from measured costs (bowl 165 ms, seats 280–420 ms). The rebuild itself was not re-timed. |
| Dynamic resolution: the 3D view only, never the HUD; starts from canvas pixels, 0.6–1.0, steps on the median frame time. `?scale=0.8` fixes the scale. | `presentation/web_quality.gd` | Not measurable on this CPU-only host (see below). |
| Tools: `tools/web/profile_frames.gd` gives native per-frame render and CPU split, census, `hide:` / `no3d` / `noui` / `scale:` experiments. `benchmark.py` adds main-thread time per frame and `--scale`. | `tools/web/` | Reproducible attribution. |

## Measurements

The host has 4 shared CPU cores and no GPU, so all numbers are software rendering. Chromium 158 Playwright with SwiftShader, 960×540, a fresh profile (cold WebGL caches), fixed 3D scale 1.0, back-to-back runs of the before and after builds. The JSON files are in `docs/web/perf/`.

| Sample | 8460863 | This branch |
| --- | ---: | ---: |
| First wall drill fps | 6.3 | 8.1 |
| First wall drill worst frame | 1,488 ms | 298 ms |
| First wall drill main-thread ms/frame, mean | 24.5 | 14.4 |
| Repeat drill fps | 6.9 | 8.4 |
| Repeat drill main-thread ms/frame, mean / p95 | 14.4 / 20.2 | 12.5 / 15.9 |
| First pitch fps | 6.3 | 8.0 |
| First pitch p95 / worst frame | 225 / 258 ms | 138 / 153 ms |
| First pitch main-thread p95 | 81 ms | 23.6 ms |
| Matchup card to ball in play | 8.7 s | 12.5 s |

The last row is the cost: the warm-up makes the card take about 3.8 s longer on cold SwiftShader. It happens once per page load. The tradeoff is not yet measured on a GPU, where linking is much faster.

**Main-thread time** is the engine's `requestAnimationFrame` callback: game scripts, animation and WebGL command submission. It is about 10% of each SwiftShader frame; the rest is CPU rasterization, which a real GPU removes. On hardware, then, about 12–16 ms per frame of main-thread work is what decides 60 fps on this CPU. That is an estimate, not a GPU measurement.

**Native Compatibility on llvmpipe, cold shader caches** (1600 × 900 window, `MESA_SHADER_CACHE_DISABLE=true`, Godot shader cache off, `docs/web/perf/native-cold-*.json`):

| Sample | Before | After |
| --- | ---: | ---: |
| Drill worst frame | 2,504 ms | 310 ms |
| Batting worst frame | 336 ms | 90 ms |
| Batting mean frame / primitives | 104 ms / 231k | 54 ms / 125k |
| Drill mean frame / primitives | 90 ms / 120k | 47 ms / 79k |

**Attribution on llvmpipe, warm** (`profile_frames.gd`, behind the batter):

- 3D: about 170 draws.
- Players were 120k of 232k primitives before levels of detail.
- The stadium is about 72 draws and 66k primitives.
- The HUD canvas is about 195 draws and costs about 13 ms/frame on llvmpipe (18 ms with the HUD, 4.5 ms without, 3D off).
- Native GDScript, animation and skeletons: 4.5 ms/frame batting and 8–10 ms in the drill.
- Lowering the 3D scale to 0.6 saved only about 12%, so software rendering here is vertex- and draw-bound, not fill-bound.

**Visual check:** `docs/web/perf/compare-batting.jpg`, `compare-wall.jpg` and `compare-fielders-zoom.jpg` show before (top) and after (bottom) at the same frames. The fielders on compact meshes read the same at game resolution.

## Reproduce

```sh
G=<Godot 4.7.2>; GODOT=$G bash tools/build_web.sh
python3 tools/web/benchmark.py build/web --width 960 --chromium <chrome>   # add --scale 0 to let the game adapt
# Native attribution in the staged project:
python3 tools/web/stage.py /tmp/stage && cd /tmp/stage && $G --headless --path . --import && $G --headless --path . -s res://tools/bake_web_actors.gd
mkdir -p tools/web && cp <repo>/tools/web/profile_frames.gd tools/web/
xvfb-run -a $G --path . --rendering-method gl_compatibility --resolution 960x540 -s res://tools/web/profile_frames.gd -- --web-playtest out.json [tree] [hide:Body|class:Stadium] [no3d] [noui] [scale:0.6]
# Cold caches: add shader_compiler/shader_cache/enabled=false under [rendering] and a custom user dir in the staged project.godot, then run with MESA_SHADER_CACHE_DISABLE=true
GODOT=$G bash tools/run_tests.sh
```

## Outstanding bottlenecks (ranked)

1. **HUD canvas (not in this branch's scope).** About 195 canvas draws per frame in the batting view: 81 visible controls, 38 labels, three fonts with outlines. It costs about 13 ms/frame on llvmpipe and is the largest draw-call source on a GPU. Options:
   - fewer outlined labels, or one font;
   - update label text only when values change;
   - pre-render static panels to a texture.
2. **Main-thread GDScript.** 12–16 ms/frame in the browser.
   - Next step: per-system timers in `MatchDirector` and `MatchView`. There is no profiler in release templates.
   - The suspects are the actor `animate()` calls, foot IK (`FootPlant`), and per-frame HUD text.
3. **First park frame.** A long one-time freeze on the card on cold software GL: 22 s + 8 s on llvmpipe, about 3.8 s extra on SwiftShader. Ideas:
   - Unify StandardMaterial3D feature sets in the stadium modules. There are about 20 combinations at about 5 programs each.
   - Bake the 2D-only menu so the 3D compile starts sooner.
4. **`start_match` GDScript.** About 600 ms native on the first build: crowd seats 280–420 ms, bowl 165 ms (both now cached for repeats). The dugouts, backstop and modules still rebuild on every club change.
5. **Stadium draws.** About 72 in the batting view: emblems, dugout parts, banner Label3Ds, flying craft. These could be merged per material at build time, as `web_halo.gd` already does for trim.
6. **Pack size.** It grew 8.55 → 9.12 MB from the baked body and shell meshes. The source gltf body is still shipped for the eyes, brows and hair, which could also be baked.

## Not verified

- Any hardware GPU, mobile, or WebKit run after these changes.
- Input timing on hardware.
- The dynamic-resolution behaviour on a fill-bound GPU.
- The warm-up's card-time cost on a GPU.

## Commits

- `f54ebf6`: the whole of round 1 (code, tools, tests, docs). Branch `claude/new-session-c2j0fm`, based on `origin/main` 8460863.
