# Handoff

State of the project and how to keep working on it, for the next agent
(or a later session of the same one). Last updated 2027-01-02.

Read this first, then `docs/00_AGENT_START_HERE.md` for the vision and the
full doc order. `docs/DECISIONS.md` is the running log of every decision,
newest at the bottom: read its last few sections before touching a system.

Fetch current `origin/main` before resuming an older branch. Check the
[master list](#open-work) and [feature audit](docs/09_MVP_ROADMAP.md)
before picking work. Record commit, evidence and remaining work here.

## What this is

A retro-futurist arcade baseball game in **Godot 4.7.2 (GDScript)**:
18 original clubs, 18 parks each built from a reference sheet, a
deterministic rules/physics core (`baseball/`) with presentation on top
(`presentation/`, `ui/`, `app/`). 421 headless tests plus the live rig check.

### Browser playtest

See [the browser guide](docs/web/README.md) for captures, commands and results.
`bash tools/build_web.sh` performs a clean single-threaded export outside
the editor project. Browser presentation lives behind `WebProfile` and
uses the Halo Dome with all 18 clubs. Keep the original desktop assets.
Check the browser export with `tools/web/benchmark.py` as well as the
native tests. ToshiroPlay has a player. Verify its pinned game revision
before comparing results. Use the latest tested manual browser export for site updates.

## Owner's standing rules (do not break these)

- **Branches:** `main` is the line everyone builds on. Start a new session
  from `origin/main`, work on the session's branch and mirror finished,
  tested work to `main` (fast-forward only:
  `git push -q origin HEAD:main`); retry with backoff on a server error.
- **Lead session (since 2026-12-11):** the owner made the session on
  `claude/nifty-hamilton-d0txfh` the lead. Other sessions: pull `main`
  before starting, keep to the task the owner gave you, and don't
  fast-forward `main` over the lead's work (if a push to `main` is
  rejected, merge `origin/main` into your branch, retest, then push).
- **Commits** end with the session's attribution lines (the harness gives
  them); never put model names or IDs in commits, PRs or code.
- **No pull requests** unless the owner asks.
- **Paid generation (Meshy / Artlist):** check the balance, quote the exact
  price, and get an explicit yes before every generation. Log every spend in
  `docs/ARTLIST_CREDITS.md` and every asset in `docs/13_ASSET_MANIFEST.md`.
  Never ask the owner to paste API keys. No AI-generated reference images.
  Meshy balance on 2026-11-02: **4,475 credits** (30 per text-to-3D
  model, 5 per remesh, 5 per rig; the owner also spends from it).
- **Owner's Drive** (`models/` folder) holds their Mixamo clips, Meshy
  models and FX packs. Files over 10 MB don't come through the Drive
  connector: download them with
  `curl -L "https://drive.usercontent.google.com/download?id=<id>&export=download&confirm=t"`.
- **Branding:** take layout and feel from the inspiration games, never their
  names, logos or art.
- **Before calling anything done:** render it and look at the render, and run
  the full test suite. Send the owner the renders.
- The owner reviews visually and is precise: when they point at something,
  render that exact view from several angles before and after.

## Setting up a fresh container

1. Godot 4.7.2 is not installed. Download `Godot_v4.7.2-stable_linux.x86_64`
   (godotengine releases on GitHub) into your scratchpad and set
   `G=<path to it>`.
2. Tests (headless): `GODOT=$G bash tools/run_tests.sh`. Takes a few minutes;
   run it in the background to a log file. It fails on any script error too.
   Don't run it alongside several renders: the container runs out of memory
   (exit 137).
3. After adding a file with a new `class_name`, run
   `$G --headless --path . --import` once before anything else.
4. Renders need a display: `xvfb-run -a $G --path . --resolution WxH -s res://tools/<tool>.gd -- <args>`.
   They use the Compatibility (OpenGL) renderer here; SSAO and other
   Forward+ effects don't show, so the owner's machine looks a bit
   different. Run at most 2-4 renders at once.
5. `tools/swing_path_plot.py` needs matplotlib (`pip install matplotlib`).
6. Park data is generated: edit `tools/generate_parks.gd`, then
   `$G --headless --path . -s res://tools/generate_parks.gd` to rewrite
   `data/stadiums/*.tres` (it prints validation errors; there must be none).

## Render and check tools (`tools/`)

| Tool | What it does |
|---|---|
| `stadium_tour.gd -- <out_dir> <park_id> [cam:x,y,z,tx,ty,tz] [fov:N] [orbit] [mound] [cheer:0..1] [nocrowd]` | Park shots. `cam:` for one exact view, `orbit` for 8 drone shots, `mound` for a first-person turn from the rubber. |
| `batter_closeup.gd -- <out_dir> [style:<name>] [righty\|lefty] [hands]` | Batter stills from the pitcher, chest side, back side and high behind (catcher and umpire hidden). `swing <style> [slowmo\|pitcher\|flip]` for a swing sequence. The default match batter bats **left**. |
| `swing_path.gd -- out.json <style> [righty\|lefty] [savant:tilt,attack,dir,mph] [at:x,height]` + `swing_path_plot.py out.png a.json [b.json ...]` | Records the bat's sweet spot through a real swing and measures it the way Baseball Savant does (tilt, attack angle, attack direction, contact depth), with 3 views. |
| `pitch_view_shot.gd`, `pitch_motion_shot.gd`, `grip_test.gd`, `flight_shots.gd`, `board_shots.gd`, `model_sheet.gd` | Pitching camera + HUD, pitcher feet on the mound, grip close-ups, ball flights, scoreboards, a sheet of GLB models. |
| `pitch_view_shot.gd -- out.png [batting\|card\|final\|callout]` | The match HUD: pitching (default), batting, the matchup card, the final card, a callout. |
| `body_check.gd -- out.png [robot] [side]`, `glb_turn.gd -- res://model.glb out.png` | A worn body in six poses beside a person; any GLB from four sides. |
| `stadium_tour.gd -- <dir> <park> wall` + `wall_strip.py <dir> <park> out.png sheet.jpg` | The outfield wall unrolled pole to pole under the sheet's wall strip. |
| `menu_shots.gd -- <out_dir>` | Every menu screen, the matchup card and the pause menu (windowed). |
| `generate_parks.gd`, `generate_teams.gd` | Write the park and club data. |
| `repack_glb.py`, `cull_back.py`, `regrade_glb.py` | Shrink and clean generated models (pipeline in DECISIONS: weld, cull_back, simplify, repack). |

Pitching camera view for comparisons: `cam:-0.9,2.35,-25.8,0.35,1,0 fov:23`.
Wide mound view: `cam:0.6,2.6,-21,0,6,0 fov:62`. Reference sheets are in
`docs/stadium_refs/` (panel 3 is the pitcher's view, panel 4 the home dugout).

More tools added 2026-11-02..04:

| Tool | What it does |
|---|---|
| `mocap_check.gd -- out.png <Mixamo clip> [frames] [from to] [yaw:<deg>] [hands]` | A Mixamo clip baked onto a player, raw (no bat or grip). |
| `batter_closeup.gd ... swing <style> [chest\|rear\|pitcher] [hands] [bunt\|strike\|walkup\|umpire\|sideline [dugouts]]` | The batter's swing close-ups, plus bunt, called-strike step-out, walk-up, umpire and on-deck/dugout views. `GRIP_PROBE=1` prints grip offsets. |
| `playtest_bot.gd -- <secs> [shot_dir] [home] [windup] [fx]` | Plays a match; `windup` shoots the user's first pitch, `fx` the meter press/flash and every call. `RELEASE_PROBE=1` logs ball-vs-hand at release. `contact` (with `home`) renders three met swings slowed from the pitcher's side (bat seen full length), through the follow-through, and logs each frame's bat angle (`CONTACT ... deg from level`); `broadcast` (with `home`) records three balls in play at game speed from the game's cameras, from the pitch to the end of the play (bc_<n>_<frame>.png, every 2nd frame: `ffmpeg -framerate 30 -i bc_1_%04d.png`; only the pitches are drawn, so a play takes ~10-25 min); `SYNC_PROBE=1` logs bat-vs-ball timing; `STEER_OFF=1` shows the unsteered capture. |
| `wall_shots.gd -- <dir> [catch\|miss\|carom]` | Use `--fixed-fps 60`. Checks a two-run robbery, the same drive with an early jump and a live rebound. Omit the directory in headless mode. |
| `fielding_shots.gd -- <dir> [double\|home\|clean\|early]` | Use `--fixed-fps 60`. Defaults to a 6-4-3 and a tag at home. Clean and early compare no-look relays. Headless checks the plays without images. |
| `pose_strip.gd -- out.png <Move> t1,t2,... [front]` | One actor per time, a baked move frozen at each (time reads left to right). |
| `headwear_fit.gd -- out.png` | Helmet and cap close up, front, side, behind. Append `--web-playtest helmet-only` for the browser shell. |
| `club_portraits.gd -- out.png --web-playtest` | Use `--resolution 560x560 --fixed-fps 60`. Append `--motion` for action, `--league` for all clubs or `--hair` for all nine cuts. |
| `pitch_motion_shot.gd -- out.png [lefty] [windup]` | The delivery from the side; `windup` = bases-empty windup. |
| `bat_from_meshy.py in.glb out.glb [faces] [length]` | A Meshy bat into the game's bat (welded, simplified, along -Z). |
| `glb_shrink_textures.py`, `umpire_shirt.py` | Shrink a Meshy GLB's textures; recolour the umpire's shirt. |
| `arcade_fx_shot.gd -- <dir> [trails] [k] [flames] [barrel] [only:slider,...]` | Every pitch's trail from both cameras, the K stamp, the streak flames, the barrel moment (prints the game speed per frame). Run with `--fixed-fps 30`. |

## Where things live

- `baseball/`: rules and physics, deterministic, tested. Ball flight
  `ball/ball_trajectory.gd` (now bounces off the mound and the bags);
  field geometry `field_layout.gd` (`ground_height`, `ground_normal`,
  `base_contact`, rulebook dimensions).
- `presentation/stadium/`: `stadium.gd` builds the bowl procedurally
  (profile, decks, dugouts, behind-home design, back facade, crowd);
  `graybox_field.gd` the field and lighting; `modules/` per-park pieces;
  `model_kit.gd` the model roles.
- `presentation/match/`: `match_view.gd` (cameras, ball, bat, swing),
  `actor_view.gd` (players, gear, cloth uniform), `bat_grip.gd` and
  `foot_plant.gd` (IK).
- `presentation/animation/`: `baseball_moves.gd` and `batting_styles.gd`
  (baked poses per style), `swing_path.gd` (the Savant-shaped arc into
  contact), `pose_baker.gd`.
- `ui/hud/match_hud.gd`: broadcast HUD. `app/match_director.gd`: the match loop.

## Recent work (newest first; details in DECISIONS.md)

- **[Batting Cage](README.md#batting-cage) and contact feedback** · New third
  menu tile on web and desktop. Free Swings can repeat an exact delivery.
  Ten Pitches and Zone Tour score fair swings and perfect streaks. Results
  stay in the cage. Both exhibitions and batting practice now show and
  sound different on a jam, reach, pop-up, topped ball or barrel. Keep
  the follow-through adjustments after contact. Run the [cage check](docs/web/README.md#batting-cage)
  and try an immediate repeat after a barrel.

- **Leg drive for high and low pitches** · Building on `d97dd4e`, bend into
  low pitches before planting and drive up from the back cleat for high
  ones. The slap swing gets its own lift because the capture sinks during
  the turn. The [rig check](docs/web/README.md#pitching-and-batting)
  covers knee extension and both cleats on the corners and at two heights
  over the middle. Review late breaks and early presses on a controller.

- **High inside pitches** · On top of `27e0080`, hold the rear shoulder
  back while the hips open, then let it follow the hands after contact.
  The [wrist check](docs/web/README.md#pitching-and-batting) now samples
  every 2% of the drive. The largest backward slip relative to the
  shoulders fell from 8.4 to 4.6 cm. Review the high inside corner on
  a controller, especially when starting the swing early.

- **Inside turn and outside reach** · See the [batting checks](docs/web/README.md#pitching-and-batting).
  FootPlant varies hip rotation as the stride lands. The front shoulder
  reaches across the plate on a pitch away, then the back shoulder follows.
  BatGrip eases the arms into extension just after impact. Keep the front
  toe and contact checks when editing either. Review early swings and late
  break on hardware with a controller.

- **Rear elbow during the turn** · [Same inside pitch at quarter speed](docs/fielding/turn.webp).
  See `9874a4c`. The hands turn around the rear elbow and the arm
  keeps some bend through extension. The [grip check](docs/web/README.md#pitching-and-batting)
  measures backward travel relative to the turning chest. The largest
  slide fell from 22.6 cm to 6.9 cm. Still review on hardware at game
  speed with a controller, especially high inside pitches and low ones away.

- **Rear elbow through contact** · [Same swing before and after](docs/fielding/elbow.webp).
  See `56c34f9`. SwingPath keeps the knob close to its contact path
  and BatGrip guides the rear elbow down beside the ribs. Start the
  play clock at fair contact or the arms can rewind on hit stop.
  Keep the inside pitch in the [grip and duel checks](docs/web/README.md#pitching-and-batting).
  Review inside swings on hardware with the normal game camera.

- **Fielding footwork and batting grip** · [Two throws](docs/fielding/throws.webp) · [Grip close-up](docs/fielding/wrists.webp).
  See `8940d63`. FieldMotion tracks the approach on the play clock.
  Keep its plant and release in world space and reset it each pitch.
  Check both ends of an early throw with the [shortstop fixture](docs/web/README.md#fielding-footwork).
  BatGrip fits the palm with forearm roll. The wrist check measures
  the final hand pose after all modifiers. Try quick releases and
  reversals with a controller on hardware at 30 and 60 Hz.

- **Drive and pitch location** · [Pitcher](docs/fielding/delivery.webp) · [All four corners](docs/fielding/corners.webp).
  See `28f0856` and `03a8799`. The meter stop commits the stride.
  MatchView samples the release hand and uses a separate clock for
  the barrel. The live ball and any hit stop must share the contact
  frame. Keep pitch judgment on the input clock. Recheck both hands,
  both pitching starts, all six batting styles and the feet on the
  [rig and duel checks](docs/web/README.md#pitching-and-batting).
  Remaining feel check on hardware includes early misses, breaking
  pitches and a controller at 30 and 60 Hz.

- **Swing and stride** · [Both angles](docs/fielding/swing.webp) · [Before and after](docs/fielding/swing.jpg).
  Start at `8b78be3`. MatchView drives the stride with the pitch.
  ActorView keeps a single clock across the captured clips. FootPlant
  anchors both cleats and BatGrip handles the top hand coming off.
  Test all six styles on both sides with `tests/check_player_rig.gd`,
  then run the [duel](docs/web/README.md#pitching-and-batting). Check
  feel with a real controller, especially early swings and takes.

- **Pitching and batting** · [Duel](docs/fielding/at-bat.webp) · [Stills](docs/fielding/at-bat.jpg).
  Start at `be0bcf0`. The second tap is command or power. PitchDuel
  remembers only the previous pitch in the matchup. Tracking and
  protection are opt-in on the human swing intent. Keep ball calls,
  reach limits and bunt rules separate. [Controls](README.md) and
  [scripted duel](docs/web/README.md#pitching-and-batting). Check the
  release and the edge strike at 30, 60 and 120 FPS. Real controller
  vibration and the feel on a high-refresh display need a hardware pass.

- **After the play** · [Motion](docs/fielding/play-reactions.webp) · [Four shots](docs/fielding/play-reactions.jpg).
  Start at `e69dca0`. Check the final safe call, a bobble, a spectacular
  catch and a homer. Run [reaction_check](docs/web/README.md#player-portraits)
  with the baked actors. It stages the first three results and hits a real
  homer. Also check a skipped replay and a quick rematch in the game.
  Keep the cutaways out of live ball handling and the drill clock.

- **Between pitches** · [Motion](docs/fielding/between-pitches.webp) · [Before and after](docs/fielding/set-comparison.jpg) · [Mound](docs/fielding/body-pitcher.jpg).
  Start at `661739d`. Check both sides of the plate, a [called strike](docs/fielding/strike-reactions.webp),
  a pitcher in the stretch and a fielder going from a hard stop straight
  into a throw. The motion follows PlayerIdentity. Keep replay samples
  in sync with the gesture and glove position. See the [capture
  commands](docs/web/README.md#player-portraits).

- **Footwork** · [Cut](docs/fielding/footwork.webp) · [Cleats before and after](docs/fielding/cleat-comparison.jpg) · [Six poses](docs/fielding/fielding-poses.jpg).
  Start with `d5bfec3` and keep the following airborne ankle keys.
  Run `godot --headless -s res://tools/bake_web_actors.gd` before
  [capturing motion](docs/web/README.md#player-portraits). Check a cut
  against the turf markings, the rear heel during a throw and both
  ankles on the wall replay. The straight jog test isolates push-off.
  It doesn't measure slide during turns or sudden stops.

- **Athletic movement** · [Loop](docs/fielding/athletes.webp) · [Before and after](docs/fielding/body-comparison.jpg) · [Mound](docs/fielding/body-pitcher.jpg).
  Start with `7185b0c` for the new arms and stride. Keep the subsequent
  shoulder closure and mitt clearance fixes with it. Build both uniform
  layers from the original rest mesh. Rebake local web actors before
  comparing with the previous live build (`2bf0290`). Check the back of
  the pitching arm from the mound, the mitt during follow-through and
  the overhead [wall grab](docs/fielding/roster-wall.jpg). See the
  [motion capture instructions](docs/web/README.md#player-portraits).
  Real-device frame pacing still needs a hardware browser.

- **Neck and collar fit** · [Before and after](docs/fielding/neck-comparison.jpg).
  The new head sits lower and farther back. `UniformLook` builds a tapered
  neck and rolled collar into the skinned body. Keep the top inside the
  skull and the bottom on the torso when changing these proportions.
  Rebake the local browser actors after pulling, as below.

- **Player faces and hair** · [League](docs/fielding/roster.jpg) ·
  [Cuts](docs/fielding/hairstyles.jpg) · [Scout card](docs/fielding/roster-scout.jpg).
  The head now follows the skull on both platforms. Tune named players in
  `presentation/match/roster_look.gd`. The portrait on the batting strip
  and scouting card shares the field meshes. To compare with the previous
  live build use `5bea15c`. **Rebake local browser actors** after pulling
  with `godot --headless -s res://tools/bake_web_actors.gd` to remove the
  old head. The release workflow does this automatically.
  See [browser checks](docs/web/README.md#player-portraits).

- **Club headwear and player builds** · [Fit](docs/fielding/club-portraits.jpg) ·
  [Moving poses](docs/fielding/club-action.jpg) · [All clubs](docs/fielding/club-caps.jpg).
  Both renderers use the same cap and helmet meshes. Their crest and
  chest patch use the menu atlas. The number comes from the player.
  The original imported hats stay on disk. Rebuild local web actors
  with `godot --headless -s res://tools/bake_web_actors.gd` after pulling
  to pick up the new vertex data on the body, uniform and far copies.
  See [browser checks](docs/web/README.md#club-headwear).

- **Halo Dome afterglow** · [Plate](docs/fielding/halo-plate.jpg) ·
  [Catch replay](docs/fielding/halo-catch.webp) · [Web checks](docs/web/README.md#halo-dome-at-sunset).
  The browser dome has a procedural sky, glass towers, palm fronds, occupied
  loges and lit spillways. Shared batting, uniforms and wall replays changed
  too. The controls panel expands with F / LT while batting. Run
  `tools/wall_shots.gd` with `catch --web-playtest --seed=3575 --rematch`
  to check the jump, catch replay, rematch at bat and pitcher's view.
  Use the manual browser artifact from the same revision for ToshiroPlay.

- **2026-12-18 · [Browser performance](docs/CLAUDE_HANDOFF.md)**. Players
  carry levels of detail and compact far copies on the web, shaders
  compile behind the matchup card, park rebuilds reuse cached crowd and
  bowl meshes, and the 3D resolution adapts. On SwiftShader the first
  drill's longest frame fell from 1.49 s to 0.30 s. Profile with
  `tools/web/profile_frames.gd`.
- **2026-12-18 · [Traits and form](README.md#player-traits-and-form) and
  [wall catches](README.md#wall-catches-and-home-run-robberies)**.
  Scout either roster with P / Y between pitches. `PlayerTraits` defines
  20 abilities and flaws. `MatchRoster` tracks five levels of form from
  the seed and match events. Practice with Q / LB on the matchup card.
  On a deep drive, run to the chevrons, hold Q and tap Shift or L on
  gold (LB + RT). The drill uses the visiting center fielder and the
  selected park. A missed homer scores normally. Chase a live rebound.

- **2026-12-18 · [No-look double play](README.md#no-look-double-play)**
  Hold Q and tap 1 (LB and B) on gold during a direct feed to second.
  The timing changes the transfer after a force. Close replays show
  the turn at second and the call at first.

- **2026-12-18 · Live fielding and close plays** — The live map shows
  runner orders, defenders and throws. Dives use the stick and timing.
  Short taps survive a paused frame and a caught fly forces the retouch.
  Close calls get a skippable replay. See the [screens](README.md#fielding-and-running)
  and `tools/fielding_shots.gd` for the two repeatable plays.

- **2026-12-12: relays and the throw camera**: the cutoff man catches,
  pivots and throws in one motion; the camera frames where a throw is
  going (see DECISIONS).

- **2026-12-12: fielding passes 2-3**: no snapping back after throws,
  crow hop on long throws, a real dive, scoop to the dirt, receivers
  show a glove, no jump at the catch (see DECISIONS).

- **2026-12-12: fielding pass 1** (owner: "improve fielding immensely"):
  swing held on the broadcast camera, closer field camera, fielders run
  facing where they go, AI fielders sprint and settle, covers at real
  speed, chest catches, throws synced to the release (see DECISIONS).

- **2026-12-12: wrists held in range; power swing stands further off the
  plate** (see DECISIONS).
- **2026-12-11: bat steered onto the ball, bat and ball in sync, batter
  swings through before he runs** (see Open work 3).

- **2026-12-09: swing vs pitch location from Savant, captured swings'
  contact frames fixed, barrel slow motion rendered** (see Open work 3).
- **2026-11-16: Meshy field pieces:** cleats on every player, the
  pitcher's rubber and the bags swapped for Meshy models at rulebook size,
  the game ball is the owner's community Meshy baseball (110 credits).
  Home plate stays procedural (the Meshy one came out an ornate octagon).
  `tools/meshy_prop.py` welds, simplifies and repacks a Meshy prop.
- **2026-11-04..05: arcade FX second set** (pitch-type trails, strikeout
  K, hit-streak flames) and **Play from the editor opens the game in its
  own window** so full screen and F11 work.

- **2026-11-02..04: motion capture, playtest fixes, arcade feedback.**
  - Every player moves from the owner's 18 Mixamo clips
    (`assets/third_party/mixamo/`, baked by `MixamoRetarget` in
    `BaseballMoves.library()`): stance, three swings by style, bunt,
    windup and stretch, catcher's squat, fielders' hands-on-knees, walk-up,
    called-strike step-out, on-deck warm-up, dugout milling, umpire.
  - **Batter = raw capture.** After many grip/stance layers that each
    patched the last, the batter was stripped back to the capture. What
    stays: wrists placed relative to the shoulders on transfer (our
    shoulders are wider), forearm takes the hand's roll, bottom hand turned
    onto the grip, then at runtime each wrist moves the few cm onto the bat
    and the fingers close (`BatGrip._fit_to_hands`). Don't add stance or
    elbow corrections on top again; if hands look wrong, check the raw clip
    first (`mocap_check.gd ... hands`).
  - Owner's Meshy assets in game: umpire (powder-blue shirt), futuristic
    bat (`assets/generated/meshy/bat/`), robot player.
  - Pitcher holds the ball in his palm and releases it on the capture's
    release frame; your pitch winds up with the meter.
  - Arcade feedback: meter glow and release flash, release burst, EARLY /
    PERFECT! / LATE, speed popup at the mitt, Binbun3D sparks + slow motion.
  - Helmet and cap fitted to the head (`HELMET_*`, `CAP_*` in
    `actor_view.gd`; helmet tilt is positive = front down, about the back
    of its rim).
  - Log cleaned: freed-lambda errors (MatchFx timer) and VFX-pack UID
    warnings fixed.

- **Alley distances** on every wall (five real numbers: poles, alleys, center), art moved out
  of the alleys, and nothing (landmarks, gates) standing in front of any wall.

- **Outfield walls checked against every sheet's wall strip** (`stadium_tour.gd ... wall` +
  `tools/wall_strip.py`): bigger art, signs that fit, new motifs (waterfall, swan,
  scorpion, shark, garden), denser layouts, and nothing standing on the warning track.

- **The owner's robot player** (Meshy-rigged) is the Sentinels' #25: it
  rides the player skeleton through `BodyDouble`, so every animation and
  IK works. The owner's other T-pose characters are on hold (owner: no more for now).
  Mini field top right redrawn.

- **HUD, matchup card and final card restyled** to the owner's UI
  reference (`docs/ui_reference.jpg`): `MatchHud.skin()` panels,
  drawn `ScoreBug`, `MatchupCard`, `FinalCard`.

- **Per-park skies** from the owner's Binbun3D skies pack
  (`StadiumDef.sky_preset`, `GrayboxField.sky_material()`), blended by
  the park's time of day; the haze and ambient follow the sky.

- **Owner's VFX packs** (Binbun3D, from their Drive `models/fx`): contact
  sparks by tier and home-run fireworks. Slide and dive dust is procedural.
  Use the pack’s particles for contact. Avoid comic outlines and drawn stars.
  `tools/bake_contact_fx.gd` renders the two takes shared by desktop and web.
  Unused packs (battle, status, etc.) remain in the Drive.

- **Main menu, settings, pause, full screen** per the owner's UI/UX
  reference (navy/gold, Bebas Neue + Montserrat): `ui/menu/`,
  `app/game_settings.gd`, `app/menu_backdrop.gd`. The game boots to the
  menu only when `main.tscn` is the current scene; tools still get a
  match. Career and Creator Studio are "coming soon" tiles. Renders: `tools/menu_shots.gd`.

- **Swing mapped to Savant bat tracking.** `SwingPath` drives the sweet spot
  into contact on an arc in the hitter's tilted plane at his attack angle,
  direction and bat speed; contact at the pitch, per-hitter depth fit to the
  leaderboard. Verified with the swing-path tool against real hitters.
- **Flush field + solid mound and bags.** Field layers within 1.6 cm of the
  ground, ordered by a shader depth pull; ball bounces off the mound, rolls
  on it, ricochets off the bags (`hit_base`).
- **Batting stance per style:** hands ride with the shoulders, lead arm in
  front of the chest, knees over the feet.
- **Cloth uniforms** (a skinned shell over the body) and **sculpted gear**
  (cap, helmet, full catcher's gear), dugout props, waterfalls at Sakura Gate
  and Fountain Gardens (11 Meshy models).
- **Per-park behind-home designs, lighting pass, outer facade, smooth
  backstop, Sakura Gate rework** (Fuji, hills, blossoms, kitsune behind the
  stands).

## Open work

### Master list for the next playtest

- [x] **Batting practice and contact feedback.** Free Swings, Ten Pitches
  and Zone Tour with hitter selection, timing, exit speed and launch.
- [ ] **Check cage pacing on hardware.** Compare repeat and skip on pad and
  keyboard. Try the 7,000 target with both a fixed pitch and a mix.
- [x] **Roster identities.** Seven face profiles, nine cuts with separate
  helmet fits, animated eyes, beards, eye black, freckles, tape and team
  paint. The batting strip and scouting card show the current hitter.
- [x] **Caps, helmets and faces.** Fitted bills, separate finishes,
  all 18 crests and player numbers, expression changes, eye black,
  four player builds and clearance for tied hair and the web faceplate.
- [x] **Halo Dome visual pass.** New plate and replay framing, cloth and
  helmet lighting, directional contact shadows, the sprint-to-wall pose,
  glove spark and a compact batting HUD. No change to the catch window.
- [ ] **Visual review on hardware.** Try both batter sides, a robot, a steal
  and a held scout report on gamepad. Check that the field stays legible
  during a full-speed jump, a miss and the close replay. Look for shimmer
  at the chalk, glass and cap edges with dynamic resolution engaged.

- [x] **Matchup entry.** Web Play Now opens a 2D matchup before building
  the park. Choosing a side or the drill shows loading stages during setup
  and shader warm-up. Repeated starts and pause are gated during loading.
- [x] **Team selection.** Both sides have large change arrows and separate
  Play buttons. Select a crest to change the highlighted side directly.
  The [browser check](docs/web/README.md#matchup-and-loading-checks)
  exercises all four arrows, the crest strip and checks for a single park build.
- [ ] **P0 · Shorten cold 3D startup.** Compare cold and repeat loads through
  the first playable pitch on real GPUs. The loading card communicates the
  wait, but WebGL can still block on the first render. Trace the long frame
  before changing shader warm-up. Verify fullscreen, touch and gamepad.
- [ ] **P1 · ToshiroPlay verification.** Give the site session the tested artifact
  and commit. Confirm the live revision and compare Balanced and Performance
  on hardware, including fullscreen, startup, contact, fouls and the wall drill.
- [x] **Contact and running animation.** [Bat impact and calls](README.md#reading-contact-and-the-call-at-first).
  Spot-check a solid hit, a barrel and Reduce flashes. Check first-base
  reactions on plays without a close replay. The replay takes priority.
- [x] **Shortstop drill and one-knee throws.** F / LT from the card.
  [Controls and timing](README.md#deep-in-the-hole). Run
  `godot --headless --fixed-fps 60 -s res://tools/dive_check.gd -- --web-playtest --seed=3575`.
  Rebuild local web actors after changing clips with
  `godot --headless -s res://tools/bake_web_actors.gd`. An old cache lacks KneeThrow.
- [x] **[Fielding Practice](README.md#fielding-practice) and live defense.**
  E / RB or the matchup header opens five drills with mixed rotation, exact
  retries and session results. Human defense uses early coverage, route-based
  switching and an immediate tracking camera. Q + Shift blocks or leaps.
  Q + Space charges a throw. The original dive and wall shortcuts remain.
  Run `godot --headless --fixed-fps 60 -s res://tools/practice_check.gd -- --web-playtest --seed=3575`
  and `python3 tools/web/benchmark.py build/web --practice --seed 3575`.
  For a balance baseline, run `godot --headless -s res://tools/practice_sweep.gd`.
  Across 18 parks with projected pickups, clean power releases and errors off,
  90/90 each of grounders, double plays and tags converted. Gap shots held
  63/90 hitters to a single or less. All 90 wall feeds were reachable. Actual
  player success rates and controller feel still need human playtesting.
- [ ] **P2 · Fielding feel.** Playtest sprint → dive → timed throw, missed dives,
  relays, late power releases, planted stops and deep hits with keyboard and controller. Check whether triples
  and scoring are now too scarce before changing any speeds.
- [x] **Arcade defense** shipped to game main at `ba6ccdf`. All 344 tests passed,
  including steals and pickoffs. Browser export and wall drill passed locally.
  Live deployment of this revision remains unconfirmed.

- [x] **[Glove Rush](README.md#glove-rush) and exhibition Show.** Nine
  scored situations, exact retries, local records, a sprint-aware intercept,
  Cannon throws and persistent crowd reaction within a game. Compare clean
  and early no-look turns with `tools/fielding_shots.gd`. Only the clean
  double play earns a base 35 Show before Charisma and Encore. Run the card with a disposable data directory
  so the bot cannot set a player's record.
  ```sh
  XDG_DATA_HOME="$PWD/build/rush-test" godot --headless --fixed-fps 60 -s res://tools/rush_check.gd -- --web-playtest --seed=3575
  ```
  Seed 3575 with eight-way input and assist off made 9/9 for 11,150 points,
  including one backup. Append `--idle` for the zero-input control, which
  scored zero. [Browser check](docs/web/README.md#glove-rush).
  Run `godot --headless -s res://tools/rush_sweep.gd` to check all 18 clubs
  and parks. The scripted defense made 156 of 162 plays. The six misses
  were gap shots. Every card finished. Use this as a regression check,
  with human difficulty and medal thresholds still open for playtesting.
- [x] **[Player identity](README.md#show-in-exhibition).** Four styles
  affect AI, ready rhythm and signature moves. Scout the current opponent
  on the HUD or open the roster for habits, Charisma and move names.
  Exhibition tracks individual Show and names the Fan Favorite at the end.
  After a highlight, tap Q / LB on gold for an Encore or skip with J / A.
  Glove Rush retains its own scoring and record.
  Rebuild cached browser actors after pulling the new clips. A fresh
  browser export handles this automatically. Two reproducible checks follow.
  ```sh
  godot --headless -s res://tools/bake_web_actors.gd
  godot --headless --fixed-fps 60 -s res://tools/spotlight_check.gd -- --web-playtest --seed=3575
  godot --headless --fixed-fps 60 -s res://tools/fielding_shots.gd -- build/turn clean --web-playtest --encore
  ```
  The first check stages four players and checks tap grading, camera
  cleanup and a scored runner. For renders, drop `--headless` and append
  `--shots`. The second runs a real 6-4-3, watches the replay, taps Encore
  and checks that the next batter and two outs come through exactly once.
  [Live result](docs/fielding/duo.webp) · [Scouting](docs/fielding/scout.jpg).
- [x] **[Rivalries, duos and quick rematches](README.md#rivalries-and-rematches).**
  Q / LB on the final card starts another game in the loaded park and
  carries the series tally. Fresh team selection ends that series.
  Player history lives separately in `user://sportball-rivals-v1.cfg`.
  Capture scripts use memory only. Rebuild the local web actors for
  the new Bump clip. The live no-look check above now checks both
  players, fielding caps and personal Show.
  ```sh
  godot --headless --fixed-fps 60 -s res://tools/wall_shots.gd -- build/wall catch --web-playtest --seed=3575 --rematch
  ```
  Covers a wall catch, a new exhibition with a home run, the pitcher's
  answer and a final-screen rematch with the same stadium instance.
  The harness stages the final score to check the transition. Remove
  `--headless` for renders. [Hitter](docs/fielding/rematch.jpg) ·
  [Pitcher](docs/fielding/duel.jpg) · [Double play](docs/fielding/duo.webp).
- [ ] **Proposed next gameplay milestone · Short season.** Combine a
  schedule, standings, playoffs and save/resume in one playable update.

### Earlier gameplay and art follow-ups

0. **Arcade FX second set is in (2026-11-04):** pitch-type trails, the
   strikeout K stamp + slow beat, hit-streak flames (see DECISIONS). Built
   from in-repo packs; the Drive's other FX packs weren't reachable from
   the cloud session. Owner to playtest how they feel at speed. The barrel
   slow motion has now been rendered and measured (works as designed).
   Owner to playtest: walk-up (~2.4 s) and step-out (~3.6 s) pacing, the
   swing height (the capture's, steered onto the ball only for the last
   stretch into contact), the bat angle per style (no longer per style).

1. **Atmosphere:** skies are in; fog and post-processing per park still
   need a screenshot from the owner's machine (Forward+ renders differently).
2. **Outfield walls:** done against all 18 sheets (rusted Foundry plates, Icebox icicles and
   Warehouse Row murals included).
3. **Swing (2026-12-09, see DECISIONS):** pitch location now moves the
   swing (fit to Savant pitch-by-pitch data); the captured swings'
   contact frames were moved to where the bat really meets the ball.
   2026-12-11: the bat is now steered onto the ball at contact (turn up to
   35 deg, hands slide at most 8 cm; see DECISIONS) and the batter swings
   through before he runs. 2026-12-12: wrists held within a real wrist's
   range (the captures bent them 60-90 deg); Leg Kick and Bat Wrap stand
   0.2 m further off the plate so the ball still meets the barrel. Owner's
   call pending: 102-108 mph bat speed, pulls more than Savant.
4. Sakura's waterfall is partly hidden by the towers from low angles.
5. Dugout props read small from wide shots.
6. Couldn't confirm in this environment that the flattened field layers
   never shimmer at long range; ask the owner if they see any.

## Gotchas learned the hard way

- A spatial shader that writes `POSITION` anywhere (even inside an `if`)
  loses Godot's own projection for every material using it: always write it.
- Godot's front faces wind **clockwise**; a mesh wound the other way is lit
  from inside (this made every mountain dark until `Scenery.lathe` was fixed).
- Vertex colors are used as linear: convert with `srgb_to_linear()`.
- Tests build stadiums outside the scene tree: use local `transform`, never
  `global_transform`, in build code.
- Pose hand targets are absolute body space; the pelvis `drop` lowers the
  shoulders under them (BattingStyles compensates).
- `get_bone_global_pose` during `_process` reads the animation's pose, not
  the IK-modified one.
- A first screenshot taken the same frame a camera moves shows the old view.
- Baseball Savant: the pages and `?csv=true` exports download with `curl`
  through the proxy; the fetch agent's DNS fails, and `mlbstatic.com`
  scripts (its visualizations) are blocked.
- `pkill -f <pattern>` can match and kill your own shell command.
- Mixamo batting clips face ~87 deg off our convention (`BAT_YAW`);
  pitching/catching clips don't. Pelvis keys are in the root bone's Z-up frame.
- A Meshy GLB split at UV seams opens holes when simplified: weld first
  (`bat_from_meshy.py`).
- After editing a `.uid` file by hand, delete `.godot/uid_cache.bin` and
  `.godot/editor/filesystem_cache*`, then re-import.
- Running from the editor used to embed the game in the Game tab, where
  full screen only enlarged the editor (owner: "Godot goes full screen but
  the game does not; F11 does nothing"). `project.godot` now sets
  `window/size/mode.editor_hint=3`: only the editor sees "starts full
  screen", so it won't embed and Play opens the game in its own window
  (GameSettings then applies the saved full screen; F11 / Alt+Enter
  toggle). Tools and exports don't have `editor_hint`, so renders keep
  their `--resolution`. Don't set `window/size/mode` itself: under xvfb
  the renders come out at the screen's size.
- Renders of short effects (flashes) can miss them: this container renders
  only a few frames a second.
