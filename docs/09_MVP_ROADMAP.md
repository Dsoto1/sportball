# MVP ROADMAP

Track current work in the [playtest master list](../HANDOFF.md#open-work). The phases below describe longer-term scope.

## Implementation audit · 2026-12-30

The exhibition is playable. Later phases have individual mechanics in the game,
so a single phase number understates progress. The original targets follow this table.

| Phase | Working today | Remaining |
| --- | --- | --- |
| 0 · Foundation | Seeded headless simulation, pitch through runner resolution, debug overlay and tests | Keep testing feel with human players |
| 1 · Exhibition | Six innings, extras, mercy rule, AI, steals, pickoffs, substitutions and full game results | Check arcade defense balance in live play |
| 2 · Identity | Rigged players, swing styles, team uniforms, 18 club marks, matchup poster, broadcast HUD, audio, crowd, replays and park-specific presentation | Polish animation transitions and verify commentary coverage |
| 3 · Show | No-look relay at second, wall robberies, predictive dives, one-knee throws, planted stops, leaping catches, timed power throws, five practice drills plus shortstop, timing feedback and brief crowd reactions | Persistent crowd state, Show rewards, Charisma and a risk/reward collision play |
| 4 · Personality | Situational traits, in-game form, team tendencies and scouting | Persistent rivalries, player-specific AI personalities and signature solo, duo and team celebrations |
| 5 · Franchise | Exhibition rosters, statistics and simulation can supply game results | Playable season, schedule, standings, saved history, training/rest, fame, sponsors, finances and progression |
| 6 · Polish | 18 clubs, 18 desktop parks, Halo Dome on web, browser presets, Rookie assist, motion/flash options and wall drill | Hardware performance checks, guided onboarding, career and creator modes, profile saves and migration, final asset/license review |

Career, Creator Studio and Profiles currently have desktop menu placeholders.
The browser menu offers exhibitions, the wall drill, controls and settings.

### Recommended next playable feature

Build the [Show system](04_SHOW_AND_PERSONALITY_SYSTEMS.md) around plays people
can already attempt. Start with the difference between a routine double play
and a successful no-look turn. Give the crowd a visible level and a short
reaction. Award the bonus once, after both outs are recorded. A mistimed turn,
a failed throw, a replay or a practice drill must never award it. Reset on
a new exhibition. Compare seeded runs with and without presentation to
verify the score, player ratings and random sequence stay identical.

Once the crowd response reads clearly, add Charisma and personal celebrations.
For franchise, first prove a schedule can be saved, resumed and finished with
the same standings before building training, sponsorships or salary systems.

## Baseline

Prototype in Godot 4.7.2 stable + GDScript. Use primitive/CC0 placeholders aggressively. Art acquisition must not block proof of baseball.

## Phase 0 - Foundation + Feel

Minimal Godot structure, semantic inputs, authoritative MatchState, tests/debug overlay and graybox field. Prototype pitch -> contact -> authoritative ball flight -> fielder intercept -> throw -> runner/base resolution -> reset.

Success: contact/defense are repeatedly fun and baseball logic runs without the stadium scene.

## Phase 1 - Baseball Vertical Slice

One graybox/modular stadium, two teams, inning/outs/count/bases, scoring, substitutions, basic AI and 6-inning exhibition. Use free/CC0 placeholders.

Success: complete matches without debug intervention; important outcomes are reproducible from logged state/seeds.

## Phase 2 - Identity

Canonical humanoid rig, import/retarget pipeline, polished core baseball animation set, team identity, broadcast HUD, impact animation, crowd audio and commentary hooks. Normalize free assets through the art pipeline.

Success: footage looks like this project, not an asset pack.

## Phase 3 - Show

Crowd state, Charisma, one Show modifier family, trick throws/catches, one collision interaction and clear risk/reward feedback.

Success: players intentionally choose safe versus spectacular actions.

## Phase 4 - Personality

Traits, archetypes, rivalries, signature celebrations and AI personality weights.

Success: similarly rated players feel meaningfully different.

## Phase 5 - Franchise Skeleton

Roster, calendar, training/rest, fame, sponsor objective, basic economy, season schedule and persistent history.

Success: a short season creates memorable emergent stories.

## Phase 6 - Content & Polish

More modular stadium identities, teams/players, events, career progression, accessibility, performance tiers, save migration, onboarding and final license audit.

## Cut Rules

Cut breadth before feel; stadium count before fielding responsiveness; event quantity before save reliability; cosmetics before readable animation. Use placeholders rather than delaying mechanics. Never hide weak baseball behind spectacle.

## Asset Milestones

Phase 0: primitives/disposable placeholders. Phase 1: readability assets only. Phase 2: prove canonical art/rig/material pipeline. Phase 3+: expand production assets after pipeline stability.
