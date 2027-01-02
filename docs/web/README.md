# Sportball in the browser

The browser build includes six-inning exhibitions with any two of the 18 clubs, [Batting Cage](../../README.md#batting-cage), [Glove Rush](../../README.md#glove-rush), fielding practice and the wall catch drill. Everyone plays at the Halo Dome. The desktop game keeps its full park selection. Both versions share fitted player headwear, face sculpts and hair.

![The browser menu at dusk](home-screen.png)

## Batting Cage

The third menu tile opens the [setup card](batting-cage.png). Use the
[controls and scoring guide](../../README.md#batting-cage) for the three modes.

```sh
godot --headless --fixed-fps 60 -s tools/cage_check.gd -- --web-playtest --seed=3575
```

This drives a timed swing through the real input path, repeats a mixed
pitch, takes the repeat, completes a ten-pitch set, retries it and leaves
mid-flight. It checks the original exhibition before and after practice.
For stills, run with a display, omit `--headless` and add `--shots` after
the seed. Look in `build/cage/test/`.

Check the exported browser build separately. Choose Mix and an outside
target. Swing, press Q during the result and compare the two `[cage] pitch`
entries in the console. Press F twice to return to the title. In Zone Tour,
check the order of the targets, the edge bonus, the ten scores on the
results card and the same sequence on retry. Test contact in an exhibition
with both reduced flashes and reduced camera shake enabled.

## Fielding footwork

[Charge to first and pivot to second](../fielding/throws.webp)

In Fielding Practice, select **Turn two**. Queue second before the
pickup and first while the ball travels. Repeat with Q / LB and
approach from the other side. Look for the cleat to hold its spot
while the hips and shoulders rotate. The ball should come up with
the glove and leave the bare hand.

These scripted plays use the movement and base buttons. Run them
at 30, 60 and 120 fps. For a close-up, drop `--headless` and add
`--out=build/throws` after the seed. Use `--side` with a second
output folder to see the feet from above.

```sh
godot --headless --fixed-fps 60 -s tools/field_throw_check.gd -- --web-playtest --seed=3575
```

## Pitching and batting

[Delivery from the throwing side](../fielding/delivery.webp) · [Four corners with the same hitter](../fielding/corners.webp)

[Rear elbow during the turn at quarter speed](../fielding/turn.webp) · [Batting grip in slow motion](../fielding/wrists.webp)

Run `godot --headless -s tests/check_player_rig.gd -- --web-playtest`
to compare a middle strike with pitches 23.5 cm inside and outside at
the same height. Watch the belt buckle clear earlier inside. Away, the
front shoulder should reach toward the ball while the lead cleat holds.
The check measures hip turn and shoulder movement relative to the ribs
on both sides of the plate.

The same check compares high and low pitches over the middle and on
both corners. Watch the batter sit into a low pitch while striding and
keep the belt nearly level through contact. On a high pitch the front
leg should straighten without locking and the rear heel should rise.
Both toes and the front heel should stay put through extension.

Check both arms on a middle strike, an inside pitch and all four corners with
`godot --headless -s tests/check_wrist_fit.gd -- --web-playtest`.
The check covers six stances on each side of the plate. It measures
elbow and wrist angles and the gap between each palm and the handle
at contact. From 20% of the drive to contact it also tracks how far
the rear elbow slips back relative to the rotating shoulders. Sample
every 2% of the drive to catch reversals just before contact. A slide
of 6 cm or more fails the check. On a high inside strike, watch for
the rear elbow to keep moving around the ribs as the hips open.
A seventh swing starts at 80% of the approach on a high outside pitch.
Allow the elbow to drop during the unfinished stride and check its travel
from 40% of that drive to contact.

For the comparison swing, use the duel command below with `--side` in place
of `--corners` at 60 fps. Watch the rear elbow pass the ribs and
open through the ball. The arms should hold still during hit stop.

Try a low pitch away, then one high and tight. Look for the front
cleat to stay planted while the hands change height and extension.
Check a miss as well. A hitter who goes too early should finish as
the pitch comes in. Press on green as usual.

With web actors baked, record the mound angle to `build/delivery/side`
and the four synchronized swings to `build/corners`. The left column
shows inside strikes to a left-handed hitter. The four targets are
set in the test fixture only. Both captures use the match rig.

```sh
godot --fixed-fps 30 --resolution 768x432 --rendering-method gl_compatibility -s tools/delivery_check.gd -- --web-playtest --seed=3575
godot --fixed-fps 30 --resolution 640x360 --rendering-method gl_compatibility -s tools/duel_check.gd -- --web-playtest --seed=3575 --corners
```

### Earlier swing and stride comparisons

[Swing from both cameras](../fielding/swing.webp) · [Before and after](../fielding/swing.jpg)

Watch for the heel landing as the timing ring closes. The back heel
turns up at contact. Try letting one go, swinging early and tracking
an edge pitch with two strikes. The stride needs no extra input.

Use `--side` in place of `--film` to see the full body on the final
pitch with the targeting aids hidden. The check covers the change
from windup to flight and the plant before the swing. Run
`godot --headless -s tests/check_player_rig.gd -- --web-playtest`
after the web actor bake to check the browser rig.

[Watch a power release and an edge strike](../fielding/at-bat.webp) · [Four frames](../fielding/at-bat.jpg)

Start the meter with Space or A. Use the same button in white for
command, or K / X inside gold for power. At bat, move toward the
pitch as you swing. With two strikes, J / A protects the plate.

The fixture taps the actual actions on a virtual clock. It sets up a
repeat for the second delivery and places the final pitch at the right
edge to test tracking. The film shows the first delivery and final
swing. The intermediate warning appears in the stills. Repeat with
`--shots` instead of `--film` for individual HUD frames.

```sh
godot --headless -s res://tools/bake_web_actors.gd
for rate in 30 60 120; do
  godot --headless --fixed-fps "$rate" -s res://tools/duel_check.gd -- --web-playtest --seed=3575
done
godot --fixed-fps 30 --resolution 896x504 --rendering-method gl_compatibility -s res://tools/duel_check.gd -- --web-playtest --seed=3575 --film
ffmpeg -framerate 30 -i build/duel/play-%03d.png -filter:v fps=24 -c:v libwebp_anim -quality 77 -loop 0 build/at-bat.webp
```

## Player portraits

[All 18 clubs](../fielding/roster.jpg) · [Haircuts](../fielding/hairstyles.jpg) · [Expressions](../fielding/roster-close.jpg) · [Swing and sprint](../fielding/roster-motion.jpg) · [Batting](../fielding/roster-plate.jpg) · [Scouting](../fielding/roster-scout.jpg) · [Wall catch](../fielding/roster-wall.jpg)

[Change of direction](../fielding/footwork.webp) · [Fielding poses](../fielding/fielding-poses.jpg) · [Cleats before and after](../fielding/cleat-comparison.jpg)

[Ready stance, sprint and throw](../fielding/athletes.webp) · [Body comparison](../fielding/body-comparison.jpg) · [Pitching camera](../fielding/body-pitcher.jpg)

[Neck and collar comparison](../fielding/neck-comparison.jpg) with the
previous build on top and the revised fit below.

The local export after the pitching and batting pass measured **9,923,616 bytes**
for the game pack and **49,882,292 bytes** total. The near body has
6,412 vertices and 10,890 triangles. The compact body has 1,730 vertices
and 2,721 triangles. The game builds the head meshes from profiles and draws
features in the skin shader. The old hair meshes stay out of the export.
The batting and scouting cards show one shared 192×192 cap portrait.
A change of batter or team requests a new frame.

Rebake before using the native web profile. The portrait tool takes the
same switches as below plus `--hair` for nine rear and side views.

```sh
godot --headless -s res://tools/bake_web_actors.gd
godot --fixed-fps 60 --resolution 480x480 -s res://tools/club_portraits.gd -- /tmp/cuts.png --web-playtest --hair
```

[After the play](../fielding/play-reactions.webp) · [Four stills](../fielding/play-reactions.jpg)

The reel shows a frustrated shortstop, a safe runner, teammates celebrating
a catch and a pitcher watching a homer. Each shot runs for one second in
the reel with the HUD hidden. Omit `--film` and add `--headless` before
`-s` to check the director, cameras and actor reset without capturing frames.

```sh
godot --headless -s res://tools/bake_web_actors.gd
godot --fixed-fps 30 --resolution 896x504 --rendering-method gl_compatibility -s res://tools/reaction_check.gd -- --web-playtest --seed=3575 --film
ffmpeg -framerate 30 -i build/reactions/%03d.png -c:v libwebp_anim -quality 78 -loop 0 build/play-reactions.webp
```

[Between pitches](../fielding/between-pitches.webp) shows the defender
reading the delivery, the hitter rocking the bat and the pitcher taking
the sign. [Compare the set](../fielding/set-comparison.jpg) with the
previous build on top and the revised pose below.

```sh
godot --fixed-fps 30 --resolution 1200x480 --rendering-method gl_compatibility -s res://tools/athlete_motion.gd -- "$PWD/build/set" --web-playtest --rhythm
ffmpeg -framerate 30 -i build/set/%03d.png -c:v libwebp_anim -quality 84 -loop 0 build/set.webp
```

[Four hitters on the same called strike](../fielding/strike-reactions.webp).
Left to right, Brightwater is the Technician, Calloway the Sparkplug,
Vandermeer the Enforcer and Who the Showman. Watch the difference in
timing as each hitter steps out and returns to the box.

```sh
godot --fixed-fps 30 --resolution 1536x368 --rendering-method gl_compatibility -s res://tools/athlete_motion.gd -- "$PWD/build/strike" --web-playtest --reactions
ffmpeg -framerate 30 -i build/strike/%03d.png -c:v libwebp_anim -quality 84 -loop 0 build/strike.webp
```

Capture the fielding loop after the same bake. This studio view samples
the actual player animations at fixed intervals. The throw is slowed
down to show the elbow lead, release and mitt clearance.

```sh
godot --fixed-fps 30 --resolution 1200x480 --rendering-method gl_compatibility -s res://tools/athlete_motion.gd -- "$PWD/build/motion" --web-playtest
ffmpeg -framerate 24 -i build/motion/%03d.png -c:v libwebp_anim -quality 82 -loop 0 build/motion.webp
```

For the tracking shot, compare each footfall with the stationary tick
marks. The fielding and cut clips play at 80% speed for inspection.

```sh
godot --fixed-fps 30 --resolution 768x512 --rendering-method gl_compatibility -s res://tools/athlete_motion.gd -- "$PWD/build/cut" --web-playtest --cut
ffmpeg -framerate 24 -i build/cut/%03d.png -c:v libwebp_anim -quality 82 -loop 0 build/cut.webp
```

Check the batting strip on the first pitch, switch to scouting and
back, then check the next batter. The web HUD caches its panels, so
verify the player's photo changes with the name. On the field check
the braid, ponytail and jersey numbers during the wall catch replay.
For Chromium checks use seed 3575 with `--quality balanced --contact`
and `--quality performance --wall-catch`. Software WebGL under CPU
load cannot predict device frame rates.

## Club headwear

[All 18 clubs](../fielding/club-caps.jpg) · [Fit](../fielding/club-portraits.jpg) · [Swing and sprint](../fielding/club-action.jpg) · [Plate](../fielding/club-plate.jpg) · [Replay](../fielding/club-wall.jpg)

The portrait sheets use the actual game rigs in a separate lighting setup.
The plate and wall captures show the match camera and park lighting.
Rebuild local web actors before checking the web profile in a native checkout.

```sh
godot --headless -s res://tools/bake_web_actors.gd
godot --fixed-fps 60 --resolution 560x560 -s res://tools/club_portraits.gd -- /tmp/fit.png --web-playtest
godot --fixed-fps 60 --resolution 560x560 -s res://tools/club_portraits.gd -- /tmp/poses.png --web-playtest --motion
godot --fixed-fps 60 --resolution 360x360 -s res://tools/club_portraits.gd -- /tmp/clubs.png --web-playtest --league
```

The local export measured **9,918,048 bytes** for the game pack and
**49,876,724 bytes** total, up 33,356 bytes from the sunset build.
The existing club and digit atlases supply the graphics. The build
script bakes the skin and uniform data for both levels of detail.

Local Chromium 156, 960×540, seed 3575, Mesa llvmpipe. Both routes
finished with no browser warnings or errors.

| Preset | Entry | Play | Mean frame rate |
|---|---:|---|---:|
| Balanced | 131.2 s | Contact, ball in play and throw | 4.5 FPS at contact |
| Performance | 79.6 s | Two wall catches, back to exhibition | 6.1 and 7.3 FPS in the drills |

These were software-rendered checks with substantial stalls. Other tests
and captures overlapped, especially during Balanced entry. The different
routes and CPU loads prevent a direct comparison. Measure both on the
deployed site with the same hardware and play before drawing conclusions.
The native replay check again logged two 5,460-byte textures at shutdown.

## Halo Dome at sunset

[Batting view](../fielding/halo-plate.jpg) · [Scouting report](../fielding/halo-scout.jpg) · [Catch replay](../fielding/halo-catch.webp) · [At the glove](../fielding/halo-wall.jpg)

These are engine captures from Godot's Compatibility renderer with the web
profile, seed 3575. The replay loop samples the game at 20 frames per second.
Hold **F / LT** at bat to see the pitch mix and expanded player cards.
Let go to clear the view. The pitch continues while the report is open.
On defense F / LT retains its pickoff and fielder-switch functions.

The first Chromium capture exposed an uninitialized cursor and an opening
tip over Calloway's helmet. Set both aiming cursors on entry and mirror
the opening tip with the batter. When checking a new build, look at the
first frame after Play and the first pitch after a side switch.

The local export measured **9,884,692 bytes** for the game pack and
**49,843,368 bytes** uncompressed. The pack grew by 19,396 bytes (0.20%).
The art reuses existing textures and effects. The new meshes and shaders
are procedural.

Chromium 156, 960 × 540, Mesa llvmpipe, seed 3575, adaptive resolution.
Both routes finished with zero browser warnings or errors.

| Preset | Loading card | Result | Mean FPS in measured segment |
|---|---:|---|---:|
| Balanced | 115.0 s | [Opened on Calloway](halo-opening.png), made contact and hit a single | 2.9 at contact |
| Performance | 85.6 s | Caught two wall balls, returned to exhibition | 7.1 first drill, 6.3 repeat |

These software-rendered runs exercised different plays under different
CPU loads. The Balanced run overlapped other checks. Both had severe
frame stalls. Use these numbers to reproduce the checks, and measure
startup and frame times again on the deployed site with a real GPU.

The native wall exercise also completed the robbery, rematch homer
and answering strikeout. As in earlier captures, the native Mesa
Compatibility renderer reported two 5,460-byte textures at shutdown.

## Rivalries and quick rematches

The Dec 31 local export with [rivalries](../../README.md#rivalries-and-rematches)
measured 9,865,296 bytes for the pack and 49,823,972 bytes uncompressed.
Seed 3575 reached contact on Balanced at 960 × 540 in Chromium with Mesa.
On Performance at 840 × 472, we played through a single, waited for the
next batter, reloaded the page and started the same exhibition again.
[The new game remembered Calloway's hit](../fielding/reloaded.png).
Neither run reported a browser warning or error.

The loading card was up for 76 seconds on Balanced and 66 and 69 seconds
on Performance. Software rendering, different viewports and concurrent
tests make these unsuitable for comparing presets or predicting player
hardware. The native scripted check in HANDOFF verifies that Q / LB from
the final card reuses the existing stadium. Reloading the page rebuilds it.
Keep the site origin and browser storage stable for local history.

## Player identity

The same four signature moves and their mirrored versions ship in the
browser animation library. See [Show and Encore](../../README.md#show-in-exhibition).
The local Dec 31 export measured 9,848,820 bytes for the game pack
and 49,807,496 bytes for the uncompressed build.

```sh
python3 tools/web/benchmark.py build/web --width 960 --mesa --quality balanced --seed 3575 --contact --shots build/identity/browser
```

Chromium reached the first pitch and recorded a single with one park build,
no browser errors and no warnings. The loading card was up for 109 seconds
on this software renderer with other tests running. This check exercises
the route and the scouting HUD. Measure cold startup and frame pacing on
hardware separately. The native scripted replay covers Encore timing.

## Glove Rush

```sh
python3 tools/web/benchmark.py build/web --width 960 --seed 3575 --quality balanced --rush --shots build/rush
```

The check selects Glove Rush from the browser menu, starts the card, plays
one grounder, waits for the next ball and leaves for the card. Expect one
park build, one result and two entries into live play. Repeat with
`--quality performance`. Measure frame pacing and cold startup separately
on the device you play on. Software WebGL is useful for checking navigation.

On Dec 31, both presets passed the Glove Rush route in Chromium with Mesa
software WebGL at 960 × 540. Both built one park and recorded no browser
errors. The loading card stayed up for 75 seconds on Balanced and 97 on
Performance. These were separate development exports under CPU contention.
Use the results for route coverage only. The wait was concentrated between
loading stage 2 and the first rendered field. Measure again on player
hardware before tuning defaults.

## Matchup and loading checks

![Team selection at 960 × 540](team-selection.png)

Play Now opens the matchup over the menu artwork. Pick a team before the
game builds the park. The loading card covers park setup and shader warm-up,
including entry from the wall drill shortcut. The first 3D frame can still
block the browser. Measure that wait separately from opening the card.

```sh
python3 tools/web/benchmark.py build/web --width 960 --selectors --shots build/selectors
```

This route clicks the matchup poster, both pairs of arrows, two crests and then Play as Home. It checks the
original matchup returns and that the park builds just once after confirmation.
`play_to_pregame_ms` ends at the game marker, before browser paint.
`loading_ms` records stage 1 (park setup), 2 (warm-up) and 0 (ready) relative
to navigation. With deferred setup, the drill route's `entry_ms` now includes
park setup. Compare full paths when looking at older measurements.

### Cold entry observation · 2026-12-30

One run per version in Chromium 156 with Mesa llvmpipe (CPU rendering),
Balanced, 960×540, seed 3575, no captures. Use `--mesa --wall-catch` in
place of `--selectors --shots build/selectors` above. Host load varied.
These are diagnostic observations, not timings for the live player.

| From matchup marker | [Previous](perf/entry/before.json) | [Deferred setup](perf/entry/tour.json) |
| --- | ---: | ---: |
| First drill begins | 53.25 s | 59.22 s |
| First drill returns to matchup | 75.08 s | 72.97 s |
| Successful wall catches in two attempts | 2 | 2 |

Play Now reached the new pregame marker in 165 ms. After choosing the
drill, setup took 2.38 s before the warm-up stage, then 56.56 s to the
ready marker. Waiting for the entire offscreen camera tour also held
input until 66.91 s after matchup in a separate trial. The game now
waits for the first 3D render and lets the tour finish during play.
The first render is still the main problem. Measure on a GPU before
attributing delays to individual shaders or drawing conclusions about FPS.

## Frame pacing and quality

Append a quality option to the game URL. The default is balanced. Reload to switch presets.

| Option | 3D resolution | Compact players beyond | Crowd |
| --- | --- | --- | --- |
| `?quality=performance` | Adaptive 60–80% | 20 m | Wider seat spacing |
| `?quality=balanced` | Adaptive 60–100% | 30 m | Normal |
| `?quality=quality` | Fixed 100% | 45 m | Normal |

An explicit `scale` parameter overrides adaptive resolution. Keep the HUD at native size. All modes retain impact effects, lights, ankle shadows and full-rate live play. Performance samples the seven background defenders' idle clips during setup at roughly 20 Hz or less. The pitcher, catcher, batter, runners and live actions use the normal animation clock. Use F1 to see the rolling frame statistics, 3D scale, draw calls, engine memory, objects and recent frames over 50 ms. GPU time can be unavailable. Close F1 for benchmarks because the overlay adds work.

See the [contact benchmark and performance report](perf/contact/README.md) for the measured changes, limitations and reproduction commands.

## Arcade graphics pass

- [Waiting stance](arcade/stance.jpg) shows the earlier kit above the new one. [Right-handed view](arcade/right.jpg) shows the opposite grip.
- [Halo Dome comparison](arcade/park.jpg) shows the earlier browser build on the left and updated lighting on the right. The captures use the same cameras at slightly different moments in each play.
- [Adaptive resolution](arcade/adaptive.jpg) shows the final build at 60% 3D scale with the HUD rendered at 960 × 540.
- [Rounding first](arcade/bank.gif) follows a staged run through the bag using the live path and stride logic.
- [Shortstop before the pitch](arcade/shortstop.gif) shows the ready stance from an infield camera.

## Play locally

Build from source below, or use **Run workflow** on the [Browser playtest page](https://github.com/Dsoto1/sportball/actions/workflows/web.yml) and unzip the resulting artifact. Manual runs attach a download visible to signed-in readers of the public repository for 14 days. Pushes to main only build and verify. In the directory containing `index.html`, run

```sh
python3 -m http.server 8090 --bind 127.0.0.1
```

Open [localhost:8090](http://localhost:8090/) in a desktop browser with hardware acceleration and WebGL 2 enabled. Opening the HTML directly from disk prevents the engine from loading its files.

- **Play Now** opens the matchup. Move up or down to pick a side and left or right to change that club. Press **J** to bat first or **K** to pitch first. Open the roster with **P**.
- **Wall Catch Drill** sends a drive to center. Run toward the arrows, hold **Q** and tap **Shift** when the marker reaches gold. Press **Q** on the matchup to try again. The drill leaves the exhibition score untouched.
- [**Controls**](controls.jpg) lists the keyboard and gamepad bindings. During the game, the backtick key toggles the debug display with frame rate and frame time.

![Club selection in the Halo Dome](matchup.jpg)
![Center field during the wall drill](wall.jpg)
![Batting view](batting.jpg)

## Build from source

On Linux x86-64 with Bash, Python 3, curl, unzip and sha512sum, run from the repository root

```sh
bash tools/build_web.sh
python3 -m http.server 8090 --bind 127.0.0.1 --directory build/web
```

The script downloads and verifies Godot 4.7.2 stable and its templates. Allow space for the 1.2 GB template archive. For repeat builds, set `GODOT` to a local 4.7.2 stable executable with its matching Web templates installed.

The export uses GL Compatibility, a single thread and WebGL 2. Staging happens in a temporary directory. Desktop imports, project settings and source models stay untouched. The script bakes the rig, both batting hands and reduced catcher equipment before export, generates `licenses.txt`, checks the pack for excluded assets and verifies the ten files in `build/web/`. A pre-created WebGL context avoids WebKit errors when the final frame is copied into a preserved canvas.

To inspect the presentation in a native checkout after import, run `godot --headless --path . -s res://tools/bake_web_actors.gd`, then `godot --path . --rendering-method gl_compatibility -- --web-playtest`. The cache in `web_generated/` is ignored. The browser build always creates its own fresh cache.

## Sustained benchmark and attribution

Run each command separately, with no build or test job competing for the same CPU. The harness defaults to adaptive resolution, leaves F1 closed and appends the selected preset to the game URL. An explicit positive scale pins resolution.

```sh
python3 tools/web/benchmark.py build/web --mesa --width 960 --seed 3575 --quality balanced --innings 3
python3 tools/web/benchmark.py build/web --mesa --width 960 --seed 3575 --quality performance
python3 tools/web/benchmark.py build/web --mesa --width 960 --seed 3575 --quality performance --wall-catch
python3 tools/web/benchmark.py build/web --mesa --width 960 --seed 3575 --quality balanced --contact --profile
```

Use `--webkit` in place of `--mesa` for WebKit. The innings route uses the existing contact driver, changes sides at three outs and orders advances after the first hitter. Compare play logs for parity. For each contact, `impact_windows` contains five preceding intervals, the interval containing the marker and 24 following intervals in ms. `heap_bytes` is an approximate browser JS heap reading where available. It excludes some engine, GPU and audio allocations. The wall catch option taps jump on the first legal simulation step and checks the catch log on both attempts. This tests presentation with successful catches and does not measure human timing.

Use the profile option only for attribution. WebGL events record link and allocation calls with page timestamps. Each Godot profile row gives phase, director µs, HUD and scoreboard µs, live simulation µs, contact feedback µs, engine physics seconds, viewport CPU and GPU ms, total draws, primitives, canvas draws, live view update µs and contact audio µs. The smaller timers overlap the larger ones. Viewport results can lag by a frame, and zero GPU readings mean unavailable. Browser callbacks include driver waits. Keep screenshots and profiles separate from scoring runs.

## Browser benchmark

Install Playwright in a Python 3.10+ environment. Use the same browser version, viewport and renderer when comparing revisions.

```sh
python3 -m pip install "playwright>=1.59"
python3 -m playwright install chromium webkit
python3 tools/web/benchmark.py build/web --width 960
python3 tools/web/benchmark.py build/web --webkit --width 960
```

On Linux without a GPU, pass `--mesa` to Chromium to select Mesa software EGL. To record screenshots add `--shots build/captures`. That adds an unmeasured third drill and skips the pitch timing sample. Use `--verbose` for the console and `--timeout 300` on slower machines.

The harness serves files over loopback, starts a fresh browser profile, presses real keys and waits for game phase changes. It exits nonzero on engine, JavaScript or HTTP errors, a crash or a timeout. It measures browser animation frame intervals. The first menu frame is the first callback after the game reports its menu. The drill spans the ball entering play through the return to the matchup. The pitch spans setup through the umpire's call.

### Measurements on 2026-12-18

A single run per browser on a shared Linux host with four CPU cores available and no GPU, 960 × 540, unthrottled loopback, no screenshots. Other tests shared the CPU. Both browsers returned from two wall drills and reached the first pitch call without logged errors or warnings. WebKit's renderer string is masked on this host. These numbers describe software rendering only.

| Browser | First menu frame | Menu fps | Drill fps | Repeat fps | Repeat p95 frame interval | First pitch fps |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| [Chromium 156, Mesa llvmpipe](chromium.json) | 5.44 s | 21.6 | 7.1 | 8.3 | 215 ms | 7.7 |
| [Playwright WebKit 26.5, Linux](webkit.json) | 6.02 s | 21.6 | 9.3 | 9.7 | 197 ms | 9.1 |

The stutters are long enough to miss a jump or swing. Chromium's longest first-drill interval was 3.62 s. Before expanding the playtest, repeat the drill on a hardware-accelerated laptop at 1280 × 720, record the GPU and frame times, and check input timing during the first swing and wall jump. Test mobile and physical controllers separately.

### Rendering performance pass

The [performance handoff](../CLAUDE_HANDOFF.md) lists each change, the reproduction commands and the remaining bottlenecks. The benchmark now also reports main-thread time per frame (`main_thread_*_ms`), the time spent inside the engine's animation frame callback. Pass `--scale 0.8` to fix the 3D resolution, or `--scale 0` to let the game adapt it. Native attribution uses `tools/web/profile_frames.gd`.

Back-to-back runs, Chromium 158 with SwiftShader, 960 × 540, 3D scale fixed at 1.0, fresh profiles. Raw data: [before](perf/chromium-swiftshader-before.json) and [after](perf/chromium-swiftshader-after.json).

| Sample | Before | After |
| --- | ---: | ---: |
| First drill fps / longest frame | 6.3 / 1,488 ms | 8.1 / 298 ms |
| Repeat drill fps / main thread per frame | 6.9 / 14.4 ms | 8.4 / 12.5 ms |
| First pitch fps / p95 frame | 6.3 / 225 ms | 8.0 / 138 ms |
| Matchup card to ball in play | 8.7 s | 12.5 s |

The card now takes longer because shaders are compiled there instead of during the first drill. Before is the top half of each comparison image, after is the bottom.

![Batting view before and after](perf/compare-batting.jpg)

### What changed in the export

The baseline is a single-threaded 4.7.2 export at `5e2be47` with the complete game asset tree and no documentation, tests or tools. Sizes count bytes on disk before HTTP compression.

| File set | Full game assets | Browser playtest | Reduction |
| --- | ---: | ---: | ---: |
| Game pack | 1,687,843,716 | 8,549,896 | 99.5% |
| Engine WebAssembly | 39,514,754 | 39,514,754 | 0% |
| Entire export | 1,727,693,086 | 48,508,490 | 97.2% |

Compressing each output file separately with gzip level 6 yielded 18,199,546 bytes in total. Actual transfer depends on server settings. The engine now accounts for most of the export.

- The park uses instanced walls, stands, skyline, lights and palms. The live scoreboard runs at 640 × 360. The reactive crowd is batched by section so spectators outside the camera view can be skipped.
- The player rig and retargeted animations are baked once at build time. Code builds the glove, cap, helmet, cleats, robot faceplate, contact shadows and hit effects. The four catcher accessories use reduced meshes with their original color maps.
- The web menu draws a skyline in 2D with the 3D view disabled. During play, the on-deck batter remains visible and the benches skip animated extras.

The following measurements isolate the field and stadium in native GL Compatibility at 1280 × 720 with the same cameras, without players or HUD. The two columns for each build count draw calls and rendered primitives.

| Camera | Original draws | Original primitives | Web draws | Web primitives |
| --- | ---: | ---: | ---: | ---: |
| Pitcher | 131 | 245,436 | 56 | 71,362 |
| Behind batter | 383 | 1,705,227 | 76 | 69,768 |
| Overhead | 657 | 2,447,449 | 113 | 82,696 |
| Center field | 298 | 1,407,834 | 50 | 49,868 |
| Left field | 426 | 1,313,925 | 46 | 53,412 |

The same view behind the batter shows the desktop park above and the browser park below.

![Two versions of the Halo Dome from behind the batter](park-comparison.jpg)

## ToshiroPlay integration

The site needs a reviewed Sportball commit registered for the baseball channel. Build that commit with `bash tools/build_web.sh` and serve the contents of `build/web/` together over HTTPS, with `application/wasm` for WebAssembly. Include **both** `index.audio.worklet.js` and `index.audio.position.worklet.js` in the site's file allowlist. Check audio after the first click, canvas focus, and any cached file sizes on the actual route. The build workflow does not deploy the game.
