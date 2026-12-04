# Orbit Lab Browser Benchmark

The reference run used headless Edge 158 on Windows on an AMD Ryzen 7 9800X3D, at a 1440 × 960 window size with software rendering. Each row records one fresh page load. Timings depend on the device, browser, and scenario.

| Build and preset | Bodies | Start click | First displayed playback frame | Full replay available | Playback frame interval p95 | Replay buffer |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| v0.3.0 asteroid belt | 50 | 62.1 ms | 68.3 ms | 68.3 ms | 16.7 ms | — |
| v0.4.0 asteroid belt | 50 | 1.8 ms | 89.3 ms | 122.3 ms | 16.8 ms | 1.47 MiB |
| v0.4.0 large asteroid belt | 532 | 2.9 ms | 70.3 ms | 1,186.7 ms | 16.7 ms | 15.61 MiB |
| v1.0.0 large asteroid belt | 532 | 9.1 ms | 75.1 ms | 1,224.7 ms | 16.7 ms | 15.61 MiB |

The Start click measurement includes work on the main thread before the click handler returns. The worker version returns control to the browser sooner. On this run, its first visible frame on the small belt arrived later because startup also includes worker initialization and delivery of the first batch.

The large belt's worker spent 1,130.7 ms generating and packing eight years of motion, about 2,584 simulated days per second. The benchmark measures display intervals using animation frame callbacks over three seconds of playback once the replay is ready. The playhead advances at about 30 saved samples per second at 1× speed. Replay buffer size counts stored numeric data only, and excludes the rest of the page, the current sample, and transient worker buffers.

The v1.0.0 run includes live telemetry and collision detection. Its worker spent 1,162.2 ms generating and packing the same eight-year timeline.

## Mobile viewport and CPU throttling

The v1.107.0 measurements used headless Edge 158 on Windows on an AMD Ryzen 7 9800X3D. Each profile ran the 532-body large asteroid belt three times in fresh browser sessions. The runs alternated between profiles. The table reports the median for each metric, including the median of the three per-run playback p95 values.

| Profile | Page CPU throttling | First playback frame | Full replay available | Playback frame interval p95 | Saved frames advanced per second |
| --- | ---: | ---: | ---: | ---: | ---: |
| Desktop 1440 × 960 | 1× | 99.8 ms | 2,063.7 ms | 16.8 ms | 30.2 |
| Emulated mobile 390 × 844 | 1× | 85.8 ms | 1,843.3 ms | 16.7 ms | 30.2 |
| Emulated mobile 390 × 844 | 4× | 386.1 ms | 2,488.1 ms | 150.0 ms | 11.6 |

All nine runs used the Web Worker and reported a 15.61 MiB replay buffer. Under 4× throttling, the three playback p95 values ranged from 133.3 to 216.6 ms. These are desktop browser emulation measurements. A physical phone run will capture device-specific rendering and CPU behavior.

## Canvas layout reads during playback

Orbit Lab v1.109.0 updates the orbit and telemetry canvas sizes through resize notifications. Playback uses those dimensions until a size changes. Browsers without resize notifications continue to read dimensions directly.

The comparison used the same 532-body belt in headless Edge 158 at 390 × 844 CSS pixels with 4× page CPU throttling. Each row reports medians from three fresh sessions. The runs alternated across builds. The test counted `clientWidth` and `clientHeight` reads on the orbit and telemetry canvases and timed those reads during the three-second playback sample.

| Build | Canvas size reads | Time inside size reads | Playback frame interval p95 | Saved frames advanced per second |
| --- | ---: | ---: | ---: | ---: |
| v1.108.0 | 356 | 369.2 ms | 33.3 ms | 29.2 |
| v1.109.0 | 0 | 0 ms | 33.4 ms | 27.8 |

The size reads moved out of steady playback. Both builds reported a median display frame interval p95 around 33 ms. These measurements describe the emulated device profile on the reference desktop.

## Playback under main-thread stalls

Orbit Lab v1.110.0 uses animation frame timestamps to advance the sandbox playhead. A late display frame can advance several saved samples at once. The clock starts fresh after pausing, changing speed, returning to the tab, or reaching the last ready sample while more data is still being calculated.

The comparison used the 532-body belt at 1× in headless Edge 158 at 390 × 844 CSS pixels without CPU throttling. A benchmark variant blocked the main thread for 175 ms every 380 ms during the three-second playback sample. All six runs experienced seven stalls. Each row reports medians from three fresh sessions, with the run order reversed in the middle pair.

| Build | Playback frame interval p95 | Saved frames advanced per second | Playhead changes observed during the sample |
| --- | ---: | ---: | ---: |
| v1.109.0 | 149.9 ms | 19.6 | 59 |
| v1.110.0 | 149.9 ms | 30.5 | 65 |

The saved-frame advance rate measures how far the playhead moved per second. Each observed playhead change can advance several saved frames during catch-up. The equivalent pace without stalls is about 30.3 saved frames per second at 1×.

## Orbit grid reuse

Orbit Lab v1.111.0 keeps the grid and scale bar on their own canvas behind the moving bodies and trails. A change to the canvas dimensions, device pixel ratio, or view scale redraws the grid. The browser composites the two layers.

The 532-body comparison used headless Edge 158 at 390 × 844 CSS pixels with 4× page CPU throttling. Each row reports medians from five fresh sessions. The order within each pair of builds alternated. During each three-second sample, the test counted scale bar draws and observed playhead changes. It also recorded the duration of animation callbacks that moved the playhead.

| Build | Grid paints | Playhead changes | Playback frame interval p95 | Saved frames advanced per second | Median animation callback |
| --- | ---: | ---: | ---: | ---: | ---: |
| v1.110.0 | 75 | 74 | 66.7 ms | 30.2 | 8.0 ms |
| v1.111.0 | 0 | 89 | 33.4 ms | 30.5 | 7.6 ms |

The cached grid uses one additional canvas sized to the orbit view. Per-run display p95 values ranged from 16.8 to 83.3 ms in v1.110.0 and 33.3 to 133.3 ms in v1.111.0. A physical phone run is still pending.

## Offscreen telemetry drawing

Orbit Lab v1.112.0 defers the telemetry canvas draws until the chart intersects the viewport. The sampled readings, pins, and CSV are available throughout playback. When you scroll to the chart, it draws the current metric and playhead. Browsers without intersection observation draw immediately.

The 532-body comparison used headless Edge 158 at 390 × 844 CSS pixels and 4× page CPU throttling. Each row reports medians from five fresh sessions with alternating order within each pair. The chart was offscreen throughout the three-second sample. The test counted canvas clears for the chart's cursor and trace layers.

| Build | Cursor paints | Trace paints | Playback frame interval p95 | Saved frames advanced per second |
| --- | ---: | ---: | ---: | ---: |
| v1.111.0 | 81 | 0 | 66.6 ms | 30.3 |
| v1.112.0 | 0 | 0 | 33.3 ms | 30.5 |

The trace was already cached by the time the old build started measuring. Individual display p95 values ranged from 16.8 to 100.0 ms in v1.111.0 and 16.7 to 83.4 ms in v1.112.0. These are emulated phone measurements.

## Late replay with the following camera

Orbit Lab v1.113.0 reads each trail's saved positions across the body's lifetime in one pass. The following camera's saved positions serve as the shared origin for all visible trails. The followed body's trail collapses to a point at the center. Rotating views use their saved bases, and the trail restarts after a frame where the camera basis is unavailable.

The 532-body comparison used headless Edge 158 at 390 × 844 CSS pixels and 4× page CPU throttling. After the replay was ready, the test sought to frame 600, followed Giant, and measured three seconds of playback with trails enabled. Each row reports medians from five fresh sessions, with alternating order within each pair.

| Build | Playback frame interval p95 | Saved frames advanced per second | Median animation callback |
| --- | ---: | ---: | ---: |
| v1.112.0 | 33.4 ms | 30.2 | 6.0 ms |
| v1.113.0 | 16.8 ms | 30.2 | 6.0 ms |

Per-run p95 values ranged from 16.8 to 83.3 ms in v1.112.0 and 16.7 to 33.4 ms in v1.113.0. The callback measurement covers callbacks that moved the playhead. The timing comparison uses an emulated phone viewport.

At frame 600, the following view issued 600 trail line segments in v1.112.0 and 300 in v1.113.0. The composed orbit canvas pixels matched across 17 checked views, covering fixed, following, and rotating cameras, a merger, the full flyby trail, and phone-sized resizes.

## Tracer list setup and search

Orbit Lab v1.115.0 indexes every name and creates tracer rows when the group opens or a search matches them. Mounted rows are reused until the set of bodies is rebuilt. Opening the whole group for the first time creates any remaining rows.

The comparison used headless Edge 158 at 390 × 844 CSS pixels with 4× page CPU throttling. Each row reports medians from five fresh sessions, with alternating order within each pair. The test switched from Sun & Earth to the 532-body Large asteroid belt with the tracer group collapsed. It measured the synchronous preset change and then the input handler for **Belt 500**.

| Build | Preset change | Tracer rows after setup | Search input | Tracer rows after search |
| --- | ---: | ---: | ---: | ---: |
| v1.114.0 | 118.3 ms | 500 | 6.5 ms | 500 |
| v1.115.0 | 78.8 ms | 0 | 1.6 ms | 1 |

These timings cover the handlers on an emulated phone viewport. The preset change also updates the editor and draws the starting orbits.

## Magnetic probe and pinned comparison

The v1.144.0 benchmark used headless Edge 158 on Windows on an AMD Ryzen 7 9800X3D. It used a 390 × 844 emulated viewport and 4× page CPU throttling. Each build ran in five fresh sessions, with the build order and the open versus closed order alternating. Both builds used the worker on the 532-body Large asteroid belt with a 25 µT illustrative field added to Giant.

Each run pinned two body radii and set the live probe to three. Steady playback started at saved frame 600 and ran for three seconds at 1× with the latitude comparison either open in view or collapsed. A separate paused test stepped latitude from −90° to +90° in 3° increments and timed the slider handler.

| Build | Comparison | Playback frame interval p95 | Saved frames advanced per second | Median playback callback | Median latitude handler |
| --- | --- | ---: | ---: | ---: | ---: |
| v1.143.0 | Closed | 16.8 ms | 30.2 | 4.3 ms | 0.9 ms |
| v1.143.0 | Open | 16.8 ms | 30.2 | 4.3 ms | 2.0 ms |
| v1.144.0 | Closed | 16.8 ms | 30.2 | 4.4 ms | 1.1 ms |
| v1.144.0 | Open | 16.8 ms | 30.2 | 4.3 ms | 2.0 ms |

Each cell reports the median of the five per-run measurements. Both builds recorded zero clears of the cutaway, strength chart, and inclination chart during steady playback. With the comparison open, the latitude-handler medians ranged from 1.6 to 3.1 ms for v1.143.0 and from 1.6 to 2.9 ms for v1.144.0.

v1.144.0 computes the fixed cutaway curves once and reuses the two latitude sweeps while each distance and field strength are fixed. Counting sine calls separately across five warm latitude updates gave 617 per update before and seven after. Canvas checksums agreed for the cutaway and both charts at five probe positions across all runs.

## v1.145.0 throttled release check

Three fresh headless Chrome 158 sessions ran the tagged release on Windows on an AMD Ryzen 7 9800X3D. Each session ran the 532-body Large asteroid belt at a 390 × 844 CSS-pixel viewport with 4× DevTools page CPU throttling.

| Metric | Median | Range |
| --- | ---: | ---: |
| First playback frame | 219.4 ms | 167.5–240.7 ms |
| Full replay available | 1,467.6 ms | 1,391.3–1,797.8 ms |
| Playback frame interval p95 | 33.4 ms | 33.3–50.0 ms |
| Saved frames advanced per second | 30.5 | 30.5–30.5 |

All three runs used the Web Worker and recorded a 15.61 MiB replay buffer. These are desktop measurements with an emulated viewport and page slowdown. Physical-device measurements are pending.

## Run on a phone

Open **Run the browser benchmark** from the site's Project page, or open `index.html?benchmark=1` in a local build. Press **Run benchmark** to start a fresh 532-body Large asteroid belt replay at 1× speed with trails enabled. Keep the tab visible and leave the replay controls alone until the run finishes.

The results include time to the first playback frame, time to the full replay, the 95th-percentile display frame interval over three seconds of playback, and how many saved frames the playhead advanced per second. **Download benchmark CSV** saves those timings along with the viewport, browser, replay buffer size, and solver path and duration when available.

For a cold-start comparison, run the benchmark three times, reopening the page before each run. Save each CSV and compare the median of each metric. Keep the browser, orientation, and power mode consistent within a set of runs.

## Reproduce the benchmark with Node.js

To repeat the measurement, build the static assets, then run the benchmark with Node.js 22 or later and a local Chromium or Edge executable.

```sh
node tools/benchmark.mjs "/path/to/chromium" dist belt
node tools/benchmark.mjs "/path/to/chromium" dist large-belt
node tools/benchmark.mjs "/path/to/chromium" dist large-belt mobile 1
node tools/benchmark.mjs "/path/to/chromium" dist large-belt mobile 4
```

The `mobile` profile uses a 390 × 844 CSS-pixel viewport at device scale factor 1. The last argument sets the DevTools page CPU throttling rate. The default is 1× with a 1440 × 960 desktop window.

The Node benchmark checks the playhead when the click returns and at subsequent animation-frame callbacks. The first-frame timing includes the wait until it observes the playhead advance.

For a release comparison, export each build from its Git tag into a separate directory. For example, these commands run the v1.191.1 reference build with the large belt.

```sh
orbit_tag=v1.191.1
orbit_benchmark_dir=".qa/benchmark-$orbit_tag"
mkdir -p "$orbit_benchmark_dir"
git archive "$orbit_tag" dist | tar -xf - -C "$orbit_benchmark_dir"
node tools/benchmark.mjs "/path/to/chromium" "$orbit_benchmark_dir/dist" large-belt
```

Record both tags and alternate the run order within pairs. The script runs a temporary loopback server and creates a fresh browser profile under `.qa` for each run.
