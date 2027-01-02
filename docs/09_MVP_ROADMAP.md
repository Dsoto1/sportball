# MVP ROADMAP

Track current work in the [playtest master list](../HANDOFF.md#open-work). The phases below describe longer-term scope.

## Implementation audit · 2026-12-31

The exhibition is playable. Later phases have individual mechanics in the game,
so a single phase number understates progress. The original targets follow this table.

| Phase | Working today | Remaining |
| --- | --- | --- |
| 0 · Foundation | Seeded headless simulation, pitch through runner resolution, debug overlay and tests | Keep testing feel with human players |
| 1 · Exhibition | Six innings, extras, mercy rule, AI, steals, pickoffs, substitutions and full game results | Check arcade defense balance in live play |
| 2 · Identity | Rigged players, swing styles, team uniforms, 18 club marks, matchup poster, broadcast HUD, audio, crowd, replays and park-specific presentation | Polish animation transitions and verify commentary coverage |
| 3 · Show | No-look relay at second, wall robberies, predictive dives, one-knee throws, planted stops, leaping catches, timed power throws, Cannon throws, five practice drills plus shortstop, [Glove Rush](../README.md#glove-rush), [exhibition Show, Charisma, Encore and Fan Favorite](../README.md#show-in-exhibition) | Risk/reward collision play and more Show sources |
| 4 · Personality | Situational traits, in-game form, team tendencies, four player styles with solo celebrations, player-specific AI decisions, scouting, [local rivalries and double-play duos](../README.md#rivalries-and-rematches) | Club rivalries, team celebrations and longer-term history |
| 5 · Franchise | Quick rematches, session series scores, exhibition rosters and statistics | Playable season, schedule, standings, saved history, training/rest, fame, sponsors, finances and progression |
| 6 · Polish | 18 clubs, 18 desktop parks, Halo Dome on web, browser presets, Rookie assist, motion/flash options and wall drill | Hardware performance checks, guided onboarding, career and creator modes, profile saves and migration, final asset/license review |

Career, Creator Studio and Profiles currently have desktop menu placeholders.
The browser menu offers exhibitions, [Batting Cage](../README.md#batting-cage),
Glove Rush, fielding drills, controls and settings. Batting Cage includes
repeatable deliveries, Ten Pitches and Zone Tour. Check the pacing and score
target with first-time and returning hitters on keyboard and controller.

### Recommended next playable feature

Turn the rematch loop into a short season. Give one club a schedule,
standings and a playoff race with the existing opponents. Save between
games and verify that a resumed season produces the same standings.
Carry individual rivalries into postseason meetings. Keep financing,
training and salary management for a later milestone.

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
