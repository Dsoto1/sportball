# Browser pacing · 8e2ae64

[Release commit](https://github.com/Dsoto1/sportball/commit/8e2ae6468bf9c1eed231b7807433bd5cb87f4056) · [Browser artifact](https://github.com/Dsoto1/sportball/actions/runs/50436999597/artifacts/17289176071) · [Tests](https://github.com/Dsoto1/sportball/actions/runs/50437000990)

Godot 4.7.2 single-thread WebGL 2. Chromium 156 on Mesa llvmpipe, 960 × 540, seed 3575. These are comparative software-rendering results. The four runs used the published ZIPs in the order shown, served over loopback in fresh contexts, with F1 closed and adaptive scaling enabled. All used the same batting route for three consecutive innings. Each reproduced the same 20 outcomes, throw destinations, runs and outs, including a groundout and a bases-loaded triple play. The new dive log confirms the airborne catch on pitch 13. One run per cell on a shared host gives limited evidence about small differences or isolated spikes.

## Release assessment

Keep Balanced as the site default pending hardware tests. Try Performance first on low-end Chromium devices. The most promising repeatable scenario to retest is first-pitch delivery after the wall drill. P95 improved from 97.5 to 74.4 ms. Sustained play was mixed. Performance had a shorter worst frame but 54 intervals over 100 ms versus 40 before. Balanced improved P95 but worsened P99. Every measured impact still exceeded 50 ms. The short WebKit test also showed a multi-second cold windup and slower release and contact windows. Neither 30 nor 60 FPS was demonstrated on this host.

## Three innings

| Package | FPS | 1% low | P95 ms | P99 ms | Max ms | Intervals | >33 | >50 | >100 |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| [acc0abb-balanced](acc0abb-balanced.json) | 19.1 | 6.2 | 78.6 | 112.5 | 697.3 | 4155 | 3916 | 1907 | 61 |
| [8e2ae64-balanced](8e2ae64-balanced.json) | 19.5 | 5.9 | 73.7 | 115.9 | 907.1 | 4239 | 3990 | 1869 | 63 |
| [acc0abb-performance](acc0abb-performance.json) | 20.7 | 7.1 | 71.2 | 97.0 | 550.4 | 4478 | 3986 | 1787 | 40 |
| [8e2ae64-performance](8e2ae64-performance.json) | 20.3 | 7.2 | 74.2 | 105.3 | 214.2 | 4403 | 3938 | 1870 | 54 |

| Package | Menu s | Matchup to setup s | End JS heap MiB | Scale changes |
|---|---:|---:|---:|---|
| acc0abb-balanced | 4.73 | 23.69 | 48.4 | 0.9 → 0.8 → 0.7 → 0.6 |
| 8e2ae64-balanced | 4.99 | 22.84 | 51.6 | 0.9 → 0.8 → 0.7 → 0.6 |
| acc0abb-performance | 4.02 | 22.12 | 50.9 | 0.8 → 0.7 → 0.6 |
| 8e2ae64-performance | 4.08 | 21.72 | 45.9 | 0.8 → 0.7 → 0.6 |

The browser heap estimate excludes some native, GPU and audio memory. It is a single end-of-run sample. The scale floor remained 60%. The HUD uses native canvas pixels.

## Bat contact

Medians in milliseconds. For each of 20 hits, five intervals precede the marker, one contains it and 24 follow. The setup timer covers ball-in-play creation and the phase transition. It excludes the subsequent audio and visual feedback. The intended short hit pause and slow motion still run on the existing clocks.

| Package | Before | Setup | Impact | Impact >50 | Following | Following >50 | Following >100 |
|---|---:|---:|---:|---:|---:|---:|---:|
| acc0abb-balanced | 67.80 | 6.50 | 72.30 | 20/20 | 53.35 | 269/480 | 6/480 |
| 8e2ae64-balanced | 64.40 | 5.80 | 72.65 | 20/20 | 52.35 | 255/480 | 10/480 |
| acc0abb-performance | 64.35 | 5.50 | 70.30 | 20/20 | 50.15 | 243/480 | 2/480 |
| 8e2ae64-performance | 62.35 | 6.15 | 68.80 | 20/20 | 52.00 | 264/480 | 4/480 |

## Separate short runs

Performance uses Chromium. WebKit used Balanced on the same Linux host, with a local export of the final source. WebKit masks the renderer. There was no physical GPU. The first two drills on each version allow the ball to clear the fence. The extra two use the harness to jump at the first eligible simulation step.

| Scenario | FPS | 1% low | P95 ms | P99 ms | Max ms | Intervals | >33 | >50 | >100 |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| [acc0abb-drill](acc0abb-drill.json) drill | 16.2 | 2.8 | 97.0 | 182.9 | 497.9 | 263 | 262 | 139 | 10 |
| [acc0abb-drill](acc0abb-drill.json) repeat_drill | 16.6 | 5.2 | 102.5 | 143.8 | 259.7 | 261 | 260 | 131 | 18 |
| [acc0abb-drill](acc0abb-drill.json) first_pitch | 14.6 | 5.1 | 97.5 | 196.8 | 196.8 | 66 | 66 | 66 | 3 |
| [8e2ae64-drill](8e2ae64-drill.json) drill | 16.9 | 5.4 | 100.2 | 179.4 | 194.2 | 265 | 264 | 141 | 14 |
| [8e2ae64-drill](8e2ae64-drill.json) repeat_drill | 18.6 | 7.9 | 82.3 | 119.2 | 134.3 | 290 | 283 | 129 | 5 |
| [8e2ae64-drill](8e2ae64-drill.json) first_pitch | 16.9 | 11.0 | 74.4 | 90.7 | 90.7 | 76 | 76 | 69 | 0 |
| [8e2ae64-catches](8e2ae64-catches.json) drill | 23.2 | 5.6 | 59.5 | 156.0 | 203.8 | 195 | 161 | 33 | 3 |
| [8e2ae64-catches](8e2ae64-catches.json) repeat_drill | 22.9 | 8.3 | 68.0 | 104.1 | 137.9 | 192 | 178 | 31 | 3 |
| [8e2ae64-catches](8e2ae64-catches.json) first_pitch | 15.3 | 6.4 | 92.0 | 157.3 | 157.3 | 69 | 69 | 68 | 3 |
| [acc0abb-webkit](acc0abb-webkit.json) windup | 4.6 | 0.1 | 100 | 8843 | 8843 | 60 | 60 | 59 | 3 |
| [acc0abb-webkit](acc0abb-webkit.json) release | 15.4 | 10.8 | 93 | 93 | 93 | 8 | 8 | 8 | 0 |
| [acc0abb-webkit](acc0abb-webkit.json) contact | 17.8 | 6.5 | 68 | 155 | 155 | 24 | 24 | 13 | 1 |
| [8e2ae64-webkit](8e2ae64-webkit.json) windup | 4.8 | 0.1 | 166 | 7100 | 7100 | 56 | 56 | 56 | 5 |
| [8e2ae64-webkit](8e2ae64-webkit.json) release | 9.1 | 5.3 | 190 | 190 | 190 | 5 | 5 | 5 | 2 |
| [8e2ae64-webkit](8e2ae64-webkit.json) contact | 16.3 | 6.0 | 165 | 167 | 167 | 24 | 24 | 13 | 2 |

## Diagnosis

In a [separate profiled Chromium run](profile.csv) of the corrected local export, setup used a median 257 draws including 94 canvas draws. The earlier deployment screenshot showed about 331 total with F1 on, so those totals are indicative only. Median director work in setup was 0.1 ms, with 2.3 ms viewport CPU submission. Live simulation and the presentation update inside show_play took medians of 0.1 and 0.6 ms. Godot reported no usable GPU timing. Driver waits, animation, skinning and software rasterization are not isolated by the script timers.

The GL trace recorded 291 program links between matchup and first setup, two more before release and two during delivery. There were no new links during the captured hit and camera follow. Buffer allocations continued throughout. The 7.7 ms director update on the impact frame included 1.7 ms of feedback, of which 1.5 ms was audio. These single samples do not establish a universal cause. Inspect program variants on a physical GPU, then compare static stadium and player skinning costs with targeted visibility controls. Keep the existing prewarm until cold pitch and wall traces show a cheaper alternative.

The build caches the scouting and controls panels until they change, skips redundant pitch-list updates, prepares bat sounds, hides shader probes after their first draw and avoids warming an unreachable scale path. Performance also samples idle background defenders at a lower cadence. Live play, ball physics and runner timing are unchanged.

Keep single-thread hosting for now. A separate threaded experiment would need SharedArrayBuffer, a secure context, cross-origin isolation on the top-level page and compatible iframe and asset policies. Verify crossOriginIsolated in both contexts and test third-party embeds and audio. Worker threads may help CPU work, but they cannot remove the cost of drawing the stadium. Require hardware measurements before changing the production wrapper.

[Harness instructions](../../README.md#sustained-benchmark-and-attribution) · [Windup](windup.png) · [Follow-through](contact.png)
