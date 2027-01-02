# Sportball

Stylized retro-futurist arcade baseball. **Godot 4.7.2 stable + GDScript.**
The design brief lives in [`docs/`](docs/00_AGENT_START_HERE.md); start there.

Play a **six-inning exhibition** between any two of 18 original clubs.
Each home park has its own walls, air and turf on desktop. The browser
uses the Halo Dome. See the [roadmap audit](docs/09_MVP_ROADMAP.md)
for playable features and open work, the [asset manifest](docs/13_ASSET_MANIFEST.md)
for third-party credits and the [Phase 1 report](docs/PHASE1_REPORT.md)
for the original vertical slice.

![Roxy Vandermeer at bat at sunset in the Halo Dome](docs/fielding/roster-plate.jpg)

[Pitching and batting](docs/fielding/at-bat.webp) · [Release and contact](docs/fielding/at-bat.jpg) · [After the play](docs/fielding/play-reactions.webp) · [Between pitches](docs/fielding/between-pitches.webp) · [Four strike reactions](docs/fielding/strike-reactions.webp) · [Pitcher comparison](docs/fielding/set-comparison.jpg) · [Cut and push-off](docs/fielding/footwork.webp) · [Cleat comparison](docs/fielding/cleat-comparison.jpg) · [Field, run and throw](docs/fielding/athletes.webp) · [Body comparison](docs/fielding/body-comparison.jpg) · [All 18 clubs](docs/fielding/roster.jpg) · [Haircuts](docs/fielding/hairstyles.jpg) · [Close-ups](docs/fielding/roster-close.jpg) · [In motion](docs/fielding/roster-motion.jpg) · [At the wall](docs/fielding/roster-wall.jpg)

Look for the hitter’s cap portrait beside the jersey number. Bring up
[scouting](docs/fielding/roster-scout.jpg) for a larger view. Wren Calloway
wears a copper ponytail and Roxy Vandermeer has a plum braid with gold ties.
Their hair and expressions follow the action on the field and in replay.

[Watch a wall catch in slow motion](docs/fielding/halo-catch.webp) · [See the matchup menu](docs/web/home-screen.png)

## Browser playtest

[Run the browser build workflow](https://github.com/Dsoto1/sportball/actions/workflows/web.yml)
or run `bash tools/build_web.sh` on Linux x86-64. Serve the extracted files
or `build/web/` over HTTP. Choose any of the 18 clubs for an exhibition
at the Halo Dome, or go straight to [Batting Cage](#batting-cage), [Glove Rush](#glove-rush) or the wall catch drill.

[Setup, controls, screenshots and performance results](docs/web/README.md)

## Run

Open the folder in Godot 4.7.2 and press Play, or:

```sh
godot --path .                      # random seed (printed to the console)
godot --path . -- --seed=1234       # reproduce a logged match
```

The game opens on the main menu (full screen; F11 or Alt+Enter toggles
it). Run from the editor, Godot 4.4+ embeds the game in its Game tab,
where a game can't go full screen (it would take the editor's window
instead). For full screen, turn off "Embed Game on Next Play" in the Game
tab's ⋮ menu, or run `godot --path .` from a terminal. **Play Now** goes to the matchup card. On the matchup card, ↑ / ↓ chooses a row and ← / → changes it: the away
club, the home club, and the venue (the home club's park unless you change
it). Click the arrows under either club or pick a crest in the strip to change
the highlighted side. Click a club already in the matchup to focus its side. Choose
**Play as Away** (J / A) to bat first or **Play as Home** (K / right-click / X)
to field first. In the browser you can cycle clubs before the stadium loads. Click **Fielding Practice** or press E / RB for the [five drills](#fielding-practice). Press Q / LB on this card to try
the [wall catch drill](#wall-catches-and-home-run-robberies). Tab /
Back switches sides mid-game.

**Arcade rules:** 6 innings, a designated hitter for everyone, the game
ends if a team leads by 10 or more after 4 innings, extra innings start
with a runner on second, and you have 15 s to start each pitch (or it is a
ball). Ratings matter: hard throwers are faster, sluggers hit it farther,
fast runners beat out grounders, good gloves bobble less.

| Action | Keyboard / mouse | Gamepad |
|---|---|---|
| Scout the opponent while batting | Hold F | Hold LT |
| Contact swing | J or left click | A |
| Power swing (harder, smaller window) | K or right click | X |
| Bunt (hold ← / → to push it toward third / first) | B | B |
| Before the pitch: steal (every runner with an open base) / call it off | E / Q | RB / LB |
| ...hold 1 / 2 + steal: send just that runner | 1-2 + E | B / Y + RB |
| Pitching: slide step on/off (quicker delivery, less control) | Shift | RT |
| Pitching, before the pitch: pickoff throw (point → 1st, ↑ 2nd, ← 3rd; none = the likeliest runner) | F (+ WASD) | LT (+ stick) |
| Track a strike, steer left/right, lift or chop | WASD or arrows | Left stick |
| Aim pitch target | WASD or arrows | Left stick / D-pad |
| Pick pitch | Q / E | LB / RB |
| Start the meter, tap again for command | Space, J or left click | A |
| Power release once the meter starts | K or right click | X |
| Run with the fielder (yellow ring) | WASD or arrows | Left stick |
| Sprint while chasing the ball | Hold E or K | Hold R3 |
| Dive | Shift or L | RT |
| Jump at the wall on gold | Hold Q and tap Shift or L | Hold LB and tap RT |
| Practice a diving stop on the matchup card | F | LT |
| Practice a wall catch on the matchup card | Q | LB |
| Fielding Practice on the matchup card | E | RB |
| Switch to the next defender with the best route | F | LT |
| Block a grounder or leap for a liner | Q + Shift | LB + RT |
| Power throw | Hold Q + Space, release Space on gold | Hold LB + RB, release RB on gold |
| Throw: hold toward the base (→ 1st, ↑ 2nd, ← 3rd, ↓ home) and press throw | WASD + Space, J or left click | Left stick + RB |
| ...no direction: throw to the best play | Space, J or left click | RB |
| ...or throw straight to 1st / 2nd / 3rd / home | 1 / 2 / 3 / 4 | B / Y / X / A |
| No-look relay on a force at second | Hold Q and tap 1 on gold | Hold LB and tap B on gold |
| With the ball: run at a runner / to a bag | WASD or arrows | Left stick |
| Batting, ball in play: runners advance / retreat | E / Q | RB / LB |
| ...only the runner on (or heading to) a base: hold that base | 1 / 2 / 3 / 4 | B / Y / X / A |
| Encore during a Player Spotlight | Q on gold | LB on gold |
| Skip the replay or celebration, or move on after a play | J | A |
| Switch team | Tab | Back |
| Debug overlay | ` (backtick) or F1 | R-stick click outside a chase |
| Pause menu (resume, settings, restart, quit to menu) | Esc | Start |
| Rematch from the final screen | Q | LB |
| New match | R or F5 | (pause menu) |
| Rookie assist on/off | T | L-stick click |
| Open or close substitutions and rosters between pitches | P | Y |
| Change tab / select player | ← → / ↑ ↓ | Stick or D-pad |
| Confirm the highlighted substitute | J | A |

**On a MacBook:** click the trackpad to swing (contact); a two-finger click
is a power swing. Use ` and R instead of F1 and F5, which need fn. Click
the game window once if keys don't respond (it needs focus).

While batting, hold **F / LT** to see the pitcher's repertoire, your
ratings and traits, and today's stats. Release to clear the view.
The pitch keeps moving while you scout. F / LT still attempts a pickoff
when you pitch.

**Batting.** Watch the white ring close. Gold means the pitch is almost
there. As the pitcher releases, the hitter gathers on the back leg.
The front foot lands just before the ring closes. Swing on green.
The game judges the button press. You can let the hitter take the
stride automatically. Watch the knees bend on a low pitch. The hitter
clears the hips to turn on an inside pitch and reaches across the
plate to hit an outside pitch deeper in the box.
[Watch one hitter cover all four corners](docs/fielding/corners.webp).
Use **J / A** for contact or **K / X** for power.
Leave the stick centered on a pitch down the middle. For an edge strike,
move the yellow marker toward the ball and hold that direction as you
swing. Matching the pitch helps you drive it. Chasing a ball outside the
zone gets no bonus. With two strikes a contact swing can foul off a
strike you would otherwise just miss. The controls show **Protect**.

The field arrow previews your steering. Up adds lift, down chops, and
left or right steers the ball. Tracking an edge spends some of that
input reaching the pitch. Early swings tend to pull, late swings go the
other way. Toggle Rookie assist with T or a left-stick click to slow
pitches and widen the timing window.

**Pitching.** Aim at the edge, then tap **Space / A** to start. Tap
again on white for command. For a power release, tap **K / X** on
gold instead. Fastballs gain speed and breaking pitches get extra bite.
Miss gold and you risk leaving a flat pitch over the plate or missing
your target. You can keep aiming until you press the second button.
That tap commits the pitch. The pitcher drives off the rubber and
braces the front leg before the arm comes through. There is no third
tap at release. [Watch the delivery](docs/fielding/delivery.webp).

Try a fastball up, then a splitter a little lower. Changing speed near
the previous pitch can get the hitter out in front. The same pitch to
the same spot twice lets the CPU sit on it. The meter previews that
risk. The actual pitches determine what the hitter reads.

**Small ball.** Bunt with B: the timing window is wide, but the ball comes
off soft and on the ground, so runners move up (a sacrifice) or a fast
batter beats it out. Steer it with ← / → and bunt strikes, not high pitches
(they pop up). A foul bunt with two strikes is a strikeout. To steal, press
E / RB before the pitch. Press it before the pitcher's windup for a good
jump; late costs ground. Your runner breaks on the pitch, and the catcher
has to throw him out, with speed and arm deciding the race. If the ball is
put in play he already has a running start (hit-and-run). When you are on
defense, a runner going calls out RUNNER GOING!: throw to his base.

**Pickoffs.** Before the windup the pitcher can throw over (F / LT, aim
with WASD). A runner with a normal lead dives back safely. One leaning to
steal (watch for a runner with a bigger lead) is picked off about two times
in three. Every throw over shrinks that runner's lead for the rest of the
at-bat, which costs him jump on a steal. You get two per batter. The AI
pitcher throws over on you too, and may read your steal if you call it
early, so time it.

**Slide step.** Toggle it with Shift / RT while pitching (the pitch menu
shows it). The quick delivery takes ground away from a base stealer, but
the pitch is wilder and a little slower. The AI pitcher slide-steps against
fast runners and when he reads a lean. You can spot it because his windup
is visibly quicker, so be ready to swing a beat earlier.

Read the pitch by its trail. Each pitch has its own color and length,
longest to shortest:

| Pitch | Trail | What it does |
|---|---|---|
| Fastball | long blue | fastest and straightest |
| Sinker | teal | runs in and down: ground balls |
| Cutter | lilac | late, short break away from a righty |
| Splitter | yellow | looks like a fastball, then falls off the table |
| Slider | orange | hard sideways break |
| Curveball | red, short | slow and drops a lot |
| Changeup | green stub | slow, fades and drops |
| **Junkball** (Gearheads' Otis Hollerith) | a single white dot | slow knuckler that dances on the way in |
| **Showstopper** (Glitterati's Tomorrow) | long gold | hangs in mid-air, then rushes the plate |

Each pitcher throws 2–4 of these, and the pitch menu shows only his. A
left-hander's pitches break the other way. Breaking balls are nastier
against same-handed hitters, and changeups and splitters against
opposite-handed ones.

On a miss or foul the callout explains the swing. On a fair ball a
brief readout shows contact and exit speed. The result adds launch
angle and distance. For a home run, try a
power swing with the stick up and time it on a pitch over the middle.

### Reading contact and the call at first

Binbun3D sparks show where the ball meets the bat. Stronger contact
throws them farther. An amber flare and a brief slowdown mark a barrel.
**Settings → Gameplay → Reduce flashes** turns off the contact effect.

[Watch the contact effect in slow motion](docs/motion/binbun.webp)

![A barreled swing at the Halo Dome](docs/motion/barrel.png)

The batter drives out of the box, runs through first, then reacts after
braking. [Watch the safe and out poses side by side](docs/motion/reactions.webp)
in a slowed animation study. A close-play replay can cut in before the
reaction. These poses have no effect on the umpire's call.

### Player traits and form

Press **P** or **Y** before the windup. Use **← / →** to switch between
substitutions and either club’s roster, then **↑ / ↓** to read a player’s
card. The pitch clock waits while you look. Only the first tab can make a
change. Select a pinch hitter or reliever and press **J** or **A**.

Look for a matchup you can use. With a runner on second, a **Clutch**
batter gets more time to connect. **Glass Cannon** adds power at the
cost of stricter timing. Facing a pitcher with **Wild Streak**? At three
balls their control gets worse.

Form moves through **Cold → Off → Steady → Sharp → Hot**. A hit raises
the batter one step. A strikeout drops the batter and lifts the pitcher.
Walks and runs allowed lower the pitcher’s form. A player in better form
has more time to hit, pitches more accurately and makes fewer fielding
and throwing errors. Each exhibition starts fresh.

| [Scout an opponent](docs/fielding/scouting.jpg) | [Compare pinch hitters](docs/fielding/pinch-hitter.jpg) |
| --- | --- |
| ![Wren Calloway's card shows Wall Climber, Bunt Artist and Two-Strike Eye](docs/fielding/scouting.jpg) | ![Roxy Vandermeer and three possible pinch hitters with their current form](docs/fielding/pinch-hitter.jpg) |

### Fielding and running

Follow the white ball and its short gold trail. The shadow marks the
ground underneath it. On the live map, gold dots are runners, the gold
ring marks your fielder and the white dot tracks the ball. A solid line
follows the throw in progress. The dashed line shows your next throw.

[![Shortstop lining up a grounder with a throw to second queued](docs/fielding/queued.jpg)](docs/fielding/queued.jpg)

On defense, Rookie assist also makes your fielder a little quicker with
more reach, and if you let go of the stick he runs to the ball himself.
The field camera cuts on contact. A dotted line points to the projected
intercept. The gold target turns green when you get within glove reach.
Sprint early and the marker can move up to a catch before the first bounce.
A white ring closes on the marker as the predicted transfer window opens.
Watch the ball too. A short hop or a missed dive can change the play.
Teammates cover bases, line up for a cutoff and back up the chase. If the
ball gets through, control can pass to a defender with a quicker route.
F / LT lets you make that switch yourself.

To throw, point WASD (or the stick)
at the base the way the diamond looks on screen and press Space / J / click
(RB on a gamepad). A green ring shows which base you are aiming at, and a
throw with no direction goes to the best play. Throw any time, even before
the catch. Press another one to have the receiver throw on (for
example 2 then 1 to turn a 6-4-3 double play). Long throws from the
outfield go through a cutoff man. He relays to your base unless you press
a different one while the ball is on its way to him. If you hold the ball for
more than 0.6 s, the AI takes over. Once you have the ball, the stick
moves the fielder holding it: run a runner down in a rundown, or step on
a bag yourself.

**Sprint** while moving to turn the ring cyan. You get 35% more speed
for 0.8 seconds, then 14% more while held. A sharp turn ends the burst.
Ease off for 1.2 seconds to get another burst. Switching players won’t
refill it.

**Dive** with Shift, L or RT. Center the stick to lead a crossing ball,
or aim across its path for a manual stop. Sprint into the dive for another
0.65 m of reach. Once you leave your feet, you’re committed. A miss costs
0.7 seconds of recovery, even if you switch fielders. A clean catch takes
0.4 seconds to recover. AI divers can still drop a fly.

**Block or leap** with Q + Shift (LB + RT). Tap a fraction of a second
before the ball arrives. Your player reads the height, plants and either
drops the glove to stop a hard grounder or reaches above normal catch height.
The glove peaks after 0.17 seconds. Missing leaves you planted until 0.42
seconds after the tap. Use the regular dive to cover a bigger gap.

**Power throws** work on a loose ball or with the ball in hand. Hold Q +
Space (LB + RB), aim and release the throw button on gold. A clean release
at 0.20–0.38 seconds adds 20% speed to the first leg. Early releases throw
normally. Late releases add 8% speed and risk a wild throw. At 0.60 seconds
the throw queues automatically. A direct base button overrides the charge.
Use a regular tap for an immediate throw.

**Cannon** combines the two timing windows. Start charging before pickup.
Aim toward the base and release on gold in the last 0.16 seconds before
the catch. From 45 to 72 meters, a clean, perfect throw goes straight to
the bag with a 32% speed boost. Beyond that range the cutoff still applies.
A centered, automatic throw cannot trigger it.

**Quick throws** reward picking a base before the catch. Aim and throw
or press a base button early for a 0.22-second transfer. Time it within
the last 0.16 seconds before a clean catch for **PERFECT RELEASE**,
a 0.15-second transfer with half the usual wild throw risk. Tapping the
same base again won’t improve the timing. A bobble cancels the bonus
but keeps the throw queued.
Rookie assist halves your fielders’ error chances.

**Fielding on the move** · [Watch two shortstop throws](docs/fielding/throws.webp)

Charge through a grounder toward first and the shortstop carries the
last step into the throw. Throw behind the play and watch the outside
foot brake, the hips turn and the glove foot plant toward the bag.
A short feed comes from a lower arm angle than a deep throw. Try
**Turn two** in Fielding Practice and use Q / LB to play the same
grounder again with a different approach.

When you are batting, runners decide for themselves until you give them
an order. Advance or retreat on its own orders everyone. Hold a base
button first to order just the runner on, heading to, or just off that
base; a yellow ring shows who that is. Runners you have ordered do what
you said, and the rest stay AI-run.

**Tagging up** works even if you press Advance early. On a caught fly,
the runner returns to the original bag before taking off. Watch for
**TAG UP** on the map. Press Retreat to cancel the advance. Breaking
early still gives the defense time to double you off.

**Close plays** get a short half-speed replay. Press J or A to skip it.

| [Stretch at first](docs/fielding/first.jpg) | [Swipe tag at home](docs/fielding/home.jpg) |
| --- | --- |
| ![The first baseman stretches to complete a double play](docs/fielding/first.jpg) | ![The catcher tags a runner sliding into home](docs/fielding/home.jpg) |

#### Batting Cage

Choose **Batting Cage** on the title screen. Start with an 85 mph fastball
down the middle. Then pick an outside strike and try driving it the other
way. Watch for **Reaching** if you leave the marker over the middle. Repeat
the delivery, aim toward the pitch and compare the exit speeds.

[![Batting Cage with an outside target](docs/web/batting-cage.png)](docs/web/batting-cage.png)

Use the arrows or D-pad to pick a club, lineup hitter, pitch family, speed
(60–105 mph) and location. Click the strike grid to jump to a spot. Inside
and outside follow the hitter's stance. Mix changes pitch families and
Random changes targets. You can use both together.

| Action | Keyboard | Controller |
| --- | --- | --- |
| Start or retry a completed set | Space | A |
| Aim at the pitch | WASD or arrows | Left stick |
| Contact / power | J / K | A / X |
| Repeat the last pitch in Free Swings | Q | LB |
| Skip ahead after a swing | E | RB |
| Return to setup, then the menu | F | LT |

- **Free Swings** keeps feeding pitches. Press repeat while the result is
  up to try the exact same speed, spot and movement again.
- **Ten Pitches** gives you ten chances to score 7,000. Retry from the
  results card to face the same sequence.
- **Zone Tour** visits all nine targets and finishes down the middle.
  Time the swing and put the marker on an edge pitch for 250 extra points.

A fair swing earns up to 1,000 points for contact quality. A barrel with
perfect timing starts a streak. Each consecutive perfect barrel adds
another 100 bonus points per swing, up to 500. A take, miss or foul earns
zero and breaks the streak. Challenge bests last until you leave the cage
and are tracked separately by drill, hitter, pitch settings and assist.

The cage uses the exhibition camera, timing and contact rules. It shows
timing, exit speed and launch angle immediately and keeps the camera on
the batter. Practice leaves exhibition stats and series results untouched.

#### Glove Rush

Choose **Glove Rush** from the title menu. To pick your defense first, go
to **Play Now**, change the visiting team, then open **Fielding Practice**
and choose **Glove Rush** (E / RB on the practice board).

[![Glove Rush challenge card](docs/fielding/rush.png)](docs/fielding/rush.png)

Start with Space / A. Each ball waits for your first move or another
Space / A. Let go of movement between plays. The goal and button hints
change each time. Look for a steal on play five, a diving stop on seven,
a chance to end the inning on eight and a robbery at the wall on nine.
Tab / Back leaves the run. F / LT also works before the ball starts.

- Make the play for 800 points, or 400 if a teammate fields it. Standing
  idle scores zero. Each consecutive success adds 100 more, up to 400.
- Style adds 250 for moves like a leaping catch or a perfect transfer.
  Earn 500 for a no-look turn, a throw from one knee, a Cannon or a robbery.
  A miss breaks the streak. Random bobbles and wild throws are off in this mode.
- Bronze starts at 3,000, Silver at 5,500 and Gold at 8,000. Only finished
  runs can set a local record. Records are separate for each matchup and
  park. Using Rookie assist at any point puts the run in the assisted group.
- Choose **Same Nine** (Q / LB) to repeat the feeds and see the cumulative
  difference against your last run with the same assist setting. **New Run**
  deals a fresh card. F / LT takes you to individual drills.

| [Sprint to intercept](docs/fielding/rush-gap.png) | [Results and retry](docs/fielding/rush-results.png) |
| --- | --- |
| ![Right fielder closing on the gap](docs/fielding/rush-gap.png) | ![Nine results with streak and style](docs/fielding/rush-results.png) |

#### Show in exhibition

[![Show after a no-look double play](docs/fielding/show.jpg)](docs/fielding/show.jpg)

The crowd reacts to extra-base hits and completed defensive highlights.
A routine double play starts at 15 Show. Complete both forces on a clean
no-look turn for 35. The player responsible adds up to 20% through
Charisma. The crowd gets louder at 35, 70 and 105. The meter lasts one
exhibition. Show never changes runs, outs or player ratings.

**Encore** is an optional timing challenge after a highlight. Let the replay
finish. During the close-up, tap **Q / LB once** when the marker reaches
gold to earn 10 more Show. An early or late press keeps the original award.
J / A skips ahead. The player with the most Show earns **Fan Favorite**
on the final card. Quick Hands and Power Throw awards keep play moving
without a close-up. Glove Rush has selected celebrations with no Encore
or changes to the run score.

[![Junie Paskett and Tomas Brightwater after a no-look double play](docs/fielding/duo.jpg)](docs/fielding/duo.webp)

**Read the opponent** on the matchup HUD and in the [dugout](docs/fielding/scout.jpg).
The same tendencies follow a player into the next exhibition.
[Watch the four celebrations](docs/fielding/signatures.webp).

| Style | What to watch for | Celebration |
| --- | --- | --- |
| Technician | Lays off pitches outside the zone, works the edges from the mound | Cap Salute |
| Sparkplug | Attacks early strikes, tests your arm on the bases | Fist Pump |
| Enforcer | Swings for power when ahead, favors close plays at the plate | Power Flex |
| Showman | Jumps on the first pitch, likes breaking balls with two strikes | Wings Up |

#### Rivalries and rematches

**Q / LB on the final screen** plays the same clubs again. Keep your
side, stay in the park and follow the series score across games. Each
game starts with fresh lineups, form and Show. R / F5 returns to team
selection and ends the series.

Watch the **Rivals** strip above the plate. Its goal reflects the side
you control. A successful reply earns that player **10 Show**.

| Previous play | How to answer |
| --- | --- |
| Strikeout | Get a hit against that pitcher. |
| Hit | Strike out that hitter. |
| Home run robbed | Get an extra-base hit while the same defender is on the field. |
| Tagged out at home | Score on a ball in play against that defender. |

A runner can earn the plate bonus on a teammate's hit. A player who
answers multiple challenges on one play earns one bonus. A walk or an
ordinary out leaves the pitcher–hitter challenge open.

| [Hitter's rematch](docs/fielding/rematch.jpg) | [Pitcher's reply](docs/fielding/duel.jpg) |
| --- | --- |
| ![Roxy faces the team that robbed her](docs/fielding/rematch.jpg) | ![Otis can answer with a strikeout](docs/fielding/duel.jpg) |

**Double Play Duo.** Finish both forces on a clean throw to second and
relay to first. The two defenders share a [fist bump](docs/fielding/duo.webp)
and one Encore window. Tap Q / LB on gold for the usual 10 Show plus
a partner bonus. The first turn together earns 5 extra, the second
through fourth earn 8, and the fifth onward earn 10. They can swap
positions and keep their count. J / A skips the cut.

Rivalries and pair counts stay on this device across exhibitions where
local saves are available. In a browser they belong to the site's storage.
Practice and Glove Rush leave this history alone.

#### Fielding Practice

From the matchup card choose **Fielding Practice** (E / RB). You take
the visiting defense. Pick a tile with the mouse or use movement and J / A.
**Mixed reps** shuffles all five drills once per rotation.

| Drill | Goal | Try this |
| --- | --- | --- |
| Ground balls | Beat the batter to first | Sprint across the path and queue first just before pickup. |
| Gap shots | Allow at most a single | Get behind the ball and aim for second. |
| Turn two | Get two outs | Throw to second, then queue first in flight. |
| Throw home | Tag the runner from third | Get the throw to the plate before the slide. |
| At the wall | Rob a homer | Plant against the wall and time the jump on gold. |

Move to start or press Space / A to let the ball come to you. F / LT backs
out before contact. Tab / Back ends a rep. After a play, see your streak,
glove time and first release time from contact. Q / LB repeats the same
ball with the same random seed. J / A starts a fresh rep. F / LT returns
to the matchup. Results last for the session and leave your exhibition alone.

| [Practice and scoring](docs/fielding/practice.png) | [Chasing a gap shot](docs/fielding/route.png) |
| --- | --- |
| ![Practice result after a double play](docs/fielding/practice.png) | ![Ball trail and the route to the intercept](docs/fielding/route.png) |

#### Deep in the Hole

Press **F / LT** on the matchup card for a repeatable shortstop play.
Press it again while waiting to back out. The drill leaves the score alone.

1. Hold left and sprint (**E, K / R3**) to start the grounder.
2. Keep moving left. On **DIVE LEFT**, tap **Shift, L / RT**.
3. Tap **1 / B** just before the ball reaches your glove. Press **F / LT**
   on the result card to try again.

In a game or the drill, a clean manual dive with a specific base queued
in the last 160 ms earns a throw **from one knee**. You skip the last
100 ms of standing up. An earlier throw stays queued for a standing
release. Holding a direction during recovery won't slide you toward the bag.
For a predictive dive, you can release sprint and center the stick up to
85 ms before diving if you're still headed toward the interception.

![Shortstop throwing from one knee, from gather to recovery](docs/fielding/knee-throw.png)

#### Wall catches and home run robberies

**Try it now.** Choose **Play Now** and press **Q** or **LB** on the
[matchup card](docs/fielding/wall-drill.jpg). The visiting center fielder
gets a drive just over the fence in the selected park. Each attempt takes
you back to the card with the exhibition untouched. Start with the
Gearheads to try Wren Calloway’s **Wall Climber** trait.

1. Run to the gold chevrons. With Rookie assist on, release the stick
   to let the fielder run there.
2. Hold **Q** and tap **Shift** or **L** on **JUMP NOW**. On a gamepad,
   hold **LB** and tap **RT**. A plain dive still works as usual.
3. On a catch, watch for runners tagging up. You can queue a throw before
   landing. A miss over the fence scores a homer. A ball that hits the
   wall stays live, so chase the rebound.

A regular jump reaches 4.6 m with a 160 ms timing window. A **Wall
Climber** reaches 5.2 m and gets 240 ms. The prompt appears only on a
drive a fielder can reach before it crosses or strikes the wall.

| [Time the jump](docs/fielding/wall-jump.jpg) | [Rob the homer](docs/fielding/robbery.jpg) |
| --- | --- |
| ![The gold jump window under the center fielder](docs/fielding/wall-jump.jpg) | ![Wren Calloway reaching above the Halo Dome fence on replay](docs/fielding/robbery.jpg) |

#### No-look double play

On a grounder with a runner on first and fewer than two outs, press
**2** or **Y** to throw to second. Watch the bar above the map as the ball
travels. Hold **Q** and tap **1** when the marker reaches gold and
**NOW** appears. On a gamepad, hold **LB** and tap **B**.

Hit the last 0.15 seconds before the catch (0.20 for a **Double Play
Artist**) and the infielder gets the throw away 0.10 seconds faster.
Tap too early while the ball is in flight
and the transfer takes an extra 0.20 seconds. You still have to get the
force at second and beat the batter to first. For the usual double play,
just press **2** then **1** or **Y** then **B**.

| [Watch for gold](docs/fielding/no-look-window.jpg) | [On time at second](docs/fielding/no-look.jpg) | [Early tap, safe at first](docs/fielding/no-look-safe.jpg) |
| --- | --- | --- |
| ![Gold timing bar above the map on a throw to second](docs/fielding/no-look-window.jpg) | ![The second baseman starts the throw while looking away](docs/fielding/no-look.jpg) | ![The batter beats the late throw to first](docs/fielding/no-look-safe.jpg) |

Bindings live in `project.godot` as semantic actions. To change them, edit
the table in `tools/generate_input_map.gd` and run
`godot --headless --path . -s res://tools/generate_input_map.gd`.

## Clubs

![The eighteen club marks in table order, left to right](docs/web/club-marks.png)

| Club | Home park | Style |
|---|---|---|
| Rustwater Gearheads | Foundry Field | small ball: steals, bunts, gloves |
| Neon Heights Glitterati | The Halo Dome | power and showboating (Who's on first) |
| Brickhaven Bankers | Ledger Street Park | patient, doubles off the Leviathan |
| Tidewater Gulls | Pier 9 Ballyard | left-handed pull power at the bay |
| Copper Mesa Comets | The Kiln | speed, gappers into triples |
| Frostgate Yetis | The Icebox | contact, sinkers, gloves |
| Atomic Falls Neutrons | Reactor Park | all-or-nothing power, flamethrowers |
| Midtown Lamplighters | The Horseshoe | pull hitters, crafty arms |
| Ironbridge Conductors | Warehouse Row | left-handed line drives |
| Cascade City Swans | Fountain Gardens | pitching and defense |
| Vaultborough Safecrackers | The Vault | turf speed, slaps, steals |
| Silver Blossom Kitsune | Sakura Gate Park | slap contact, speed, illusionist arms |
| Tidal Reign Krakens | Deepwater Park | cannon arms, heat, gap power |
| Skyward Aviators | Cloudreach Stadium | fly-ball power, outfield speed |
| Sandstone Legion | Forum Field | discipline, sinkers, defense |
| Emberpeak Vulcans | Firelight Park | eruption power, fireballers |
| Ironspire Sentinels | Citadel Park | the fortress: gloves, arms, control |
| Crimson Dunes Scorpions | Amber Gate Park | patient contact, steals, breaking balls |

Rosters for the sixteen generated clubs come from `tools/generate_teams.gd` (a lineup
template shifted by each club's style, steady per-player variation,
original names). `tools/league_report.gd` plays a round robin; over 240
games each the clubs land between .425 and .562.

## Ballparks

Each park's walls, wall heights, air and surface are rules: fly balls,
caroms off the walls and grounders play differently. Fielders play deeper
in deeper parks. 60 AI-vs-AI games each (`tools/park_report.gd`), with every
hitter's own swing (bat speed, attack angle, pull) in play:

| Park | Signature | R/G | HR/G | 2B/G | 3B/G |
|---|---|---|---|---|---|
| The Halo Dome | Glitterati home: symmetric, neon halo overhead | 5.42 | 1.30 | 2.40 | 0.38 |
| Foundry Field | Gearheads home: the Boilerplate, a 34 ft iron wall in short right | 4.57 | 1.00 | 2.15 | 0.60 |
| Ledger Street Park | the Leviathan, a 37 ft green wall in short left; deep triangle | 4.82 | 0.72 | 1.78 | 1.17 |
| Pier 9 Ballyard | short porch in right with the bay beyond it | 6.28 | 1.38 | 1.95 | 0.58 |
| The Kiln | thin desert air, canyon-deep outfield, red mesas | 5.58 | 0.90 | 1.47 | 1.78 |
| The Icebox | cold heavy air, ice falls and peaks beyond the wall | 4.60 | 0.77 | 2.00 | 0.43 |
| Reactor Park | night game; odd angles, a 427 ft center-field notch | 5.40 | 1.08 | 1.87 | 1.28 |
| The Horseshoe | night game; 279 / 266 ft lines, a 482 ft center field | 5.47 | 0.45 | 0.98 | 1.40 |
| Warehouse Row | 25 ft brick wall in right, the Roundhouse warehouse beyond it | 5.47 | 1.10 | 2.05 | 0.85 |
| Fountain Gardens | big and fair; garden terraces, fountains and blossoms beyond the wall | 4.85 | 0.85 | 1.18 | 1.32 |
| The Vault | fast turf under searchlights, a giant vault door in left | 5.60 | 0.98 | 2.33 | 0.45 |

### Building a park

The look is built from layers, so a park (or a future stadium designer) only edits data:

- **Field shape:** `FieldShape`, the rules (walls, heights, air, surface).
- **Palette:** the `StadiumDef` colors. `recolored(primary, secondary)` gives a copy in a club's colors.
- **Bowl and crowd:** rows, attendance and fan shares.
- **Setting:** night, turf.
- **Pieces:** `StadiumDef.pieces`, a list of placed `StadiumPiece`s (kind, spray angle, size, mirrored, settings).

The core is always built:

- the bowl, in 1 to 3 decks, with the home club's wordmarks along each deck front;
- the crowd and the batter's eye;
- dugouts (home on first, VISITORS on third);
- the backstop;
- the wall's distances and the home club's emblems. Each piece is a module from `StadiumModules.CATALOG`:

| Module | What it is | Settings |
|---|---|---|
| `centerpiece` | board in straightaway center: club name under its emblem (or a station clock), the batter's card | height, frame (board, gate, arch), clock, crown |
| `scoreboard` | line-score board over the stands | height |
| `slogan_board` | lit sign with the emblem, the park's name and the club's slogan | height, text |
| `wall_scoreboard` | hand-operated board in a wall 6 m or taller | none |
| `light_towers` | six floodlight towers and a pair flanking the centerpiece | height, flank |
| `skyline` | city ring, windows lit at night | height, count |
| `halo` | glowing ring on pylons, hung with sponsor boards | height, radius |
| `bay` | water beyond one side, low stands, boats | boats |
| `warehouse` | long brick building along a line, its name on top | length, height, text |
| `fountains` | pools with cascades and jets beyond the wall | span, basins |
| `arcade` | upper facade on the back of the stands: arches, windows, steel or timber frame, colonnade, glass curtain wall or battlements, with columns, cornice, club banners and optional towers | style, span, height, bay, banners, towers, tower_height, cap (spire, dome, pagoda, flat) |
| `canopy` | roof over the top rows, steel or timber, lit front edge | style, span, depth, height |
| `wall_art` | motifs along the outfield wall: waves, snowflakes, zigzag bolts, blossoms, gears, stars, crossed bars, emblem | motif, every, glow |
| `dome` | sealed roof; the park plays indoors | rise |
| `vault_door` | giant round bank-vault door in a tall wall behind the stands | radius |
| `searchlights` | beams sweeping into the night sky | span, count, length |
| `waterfalls` | waterfall behind the outfield stands, into a pool (or a frozen ice fall) | height, width, frozen |
| `trees` | grove across a span: palms, pines, cacti, round, cypress, blossom | span, count, kind |
| `conservatory` | glass greenhouse dome on a stone drum | radius |
| `smokestacks` | smokestacks with smoke, or cooling towers with steam (tintable) | span, count, height, style, tint |
| `cranes` | lattice gantry cranes | span, count, height |
| `lighthouse` | striped lighthouse on a rock | height |
| `sailboats` | sailboats and a tall ship on the water | span, count |
| `flying_craft` | saucer cars or blimps over the skyline | count, style |
| `flags` | flagpoles along the top of the stands in club colors | span, count |
| `statue` | bronze bull or figure on a pedestal atop the stands | figure |
| `mountains` | snowcapped peaks or red-rock mesas (with a natural arch) | style, span, count, height, distance, arch |
| `rocket` | rocket sculpture on a launch gantry | height |
| `gondola` | ski gondola line with cabins | span |
| `icicles` | snow lips and icicles along deck fronts and the top of the stands | span |
| `pipes` | industrial pipe runs along the top of the stands, the top one lit | span, runs |
| `viaduct` | elevated railway on brick arches with a lit train | span, height, distance, train |
| `lamps` | gas-lamp posts along the top of the stands | span, count |
| `bunting` | half-fan bunting along the deck fronts | span, every, club_colors |
| `water` | a straight river or a moat around the stands (wide for harbor water), optionally glowing | style, distance, width, gap, span, glow |
| `bridge` | arched bridge running out from the park; centers itself on a river there | distance, length |

- **Placing pieces:** `park.add_piece(&"warehouse", -45.0, {"text": "LOFTS"})`.
- **Checking a design:** `park.validate()` lists problems: unknown modules, settings out of range, two of a one-per-park piece, a dome with light towers, a wall scoreboard on a low wall, no scoreboard.
- **Adding a module:** one script under `presentation/stadium/modules/` and one catalog entry.
- **Surfaces:** each park picks a surface for its facade, structure, stands and ground from `StadiumSurfaces`: brick, stone, concrete, steel, wood, rock, snow, marble or sand. These are CC0 ambientCG textures tinted by the park's palette and mapped in world space. Modules ask for `&"structure"` or `&"facade"`, or a surface by name.
- **Models:** `ModelKit` hands out CC0 Kenney models by role (palm, pine, cactus, round, cypress, blossom, rock, tower, building, block), scaled to a height.

## Test

```sh
GODOT=/path/to/godot ./tools/run_tests.sh            # all tests
GODOT=/path/to/godot ./tools/run_tests.sh runner     # files matching "runner"
```

Tests run headless with no stadium loaded. The runner is a small in-repo
script (`tests/run_tests.gd`); `run_tests.sh` also fails on any engine
script error, since a GDScript runtime error does not abort a test.

## Tuning and tools

All feel numbers are in `data/defs/baseball_tuning.gd` (defaults) and
`data/tuning/baseball_tuning.tres` (overrides). Pitch families are
resources in `data/pitches/`.

```sh
godot --headless --path . -s res://tools/sim_report.gd -- 100 1           # AI-vs-AI rates over 100 matches
godot --headless --path . -s res://tools/launch_angle_report.gd           # hit rate by launch angle
godot --headless --path . -s res://tools/pitch_report.gd -- 300 1         # usage and results per pitch type
godot --headless --path . -s res://tools/park_report.gd -- 80             # how each ballpark plays
godot --path . --resolution 1280x720 -s res://tools/stadium_tour.gd -- /tmp/shots [park_id]   # screenshots of a park
godot --path . --resolution 360x420 -s res://tools/pose_gallery.gd -- /tmp/poses [lefty]      # every baked baseball move
godot --path . --resolution 420x420 --fixed-fps 60 -s res://tools/batter_closeup.gd -- /tmp/b [swing <style> [flip]]   # the batter up close, a style's swing
godot --headless --path . -s res://tools/foot_diagram_data.gd | grep '^{' > feet.json && python3 tools/draw_foot_diagram.py feet.json feet.png   # top-down foot placement per style
godot --headless --path . -s res://tools/elbow_check.gd -- [lefty] [verbose <style>]   # how close elbows come to the body, per style
godot --headless --path . -s res://tools/swing_report.gd   # every hitter's swing: style, bat speed, attack angle, direction, tilt
godot --headless --path . -s res://tools/league_report.gd -- 12 0 1   # round robin standings (slice it: -- 12 <k> 4, then -- merge files)
godot --headless --fixed-fps 60 -s res://tools/practice_check.gd -- --web-playtest --seed=3575
godot --path . --resolution 1280x720 --fixed-fps 60 -s res://tools/fielding_shots.gd -- /tmp/fielding  # double play and tag at home
# Append clean or early after /tmp/fielding to compare the no-look relay on the same grounder.
godot --path . --resolution 1280x720 --fixed-fps 60 -s res://tools/wall_shots.gd -- /tmp/wall  # robbery, missed homer and rebound
godot --headless --path . --fixed-fps 60 -s res://tools/playtest_bot.gd -- 900   # drive the real scene with fake input (append `"" home` to field first)
```

`playtest_bot.gd` can also save screenshots when run with a display:
`godot --path . --fixed-fps 60 -s res://tools/playtest_bot.gd -- 120 /tmp/shots`.

## Layout

```
app/           bootstrap (main.tscn) and MatchDirector: input -> intents -> resolvers -> view
baseball/      authoritative rules and math; no scene dependencies
  match_state.gd           inning/half, outs, count, score, bases, lineup, domain events
  pitch/ batting/ ball/    PitchResolver, ContactResolver, BallTrajectory
  fielding/ running/       FieldingResolver, LiveFielding, ThrowModel, RunnerResolver (read), LivePlay, PlayOutcome
  ai/                      AI pitcher and batter (produce the same intents as a human); play AI lives in LivePlay
  sim/auto_match.gd        full AI-vs-AI match with no scene
data/          tuning and pitch definitions (Resources)
presentation/  field, stadiums, match view, players and their baked baseball moves (animation/)
ui/            HUD and debug overlay
tests/         unit and scenario tests
tools/         test runner, input map generator, sim/feel reports, playtest bot
docs/          design brief, decisions, asset manifest, Phase 0 report
```
