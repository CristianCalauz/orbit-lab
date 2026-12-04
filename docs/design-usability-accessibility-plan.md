# Orbit Lab design, usability, and accessibility plan

Build on the dark palette, mint accent, and large orbit plot. Make the first run easy to start, keep playback and the selected body in view, and give detailed analysis enough space to read and operate.

## Current scope

Desktop is the current release target. Release verification covers keyboard and pointer use, desktop layouts and zoom, NVDA, offline and shared setups, and playback performance. The owner’s first-use review follows the engineering handoff. Mobile-specific refinements and physical-phone acceptance are deferred.

## Where to start

In the v1.188.0 Sandbox, **Start simulation** sits below the first screen at 390 × 844 CSS pixels. In the 1440 × 900 desktop check, it took 13 Tab presses from the top of a fresh page to reach it. In Nacre’s inspector, **Best modelled lengths** sits six disclosures deep. At 320 pixels, its timeline is 128 pixels wide even though the page itself fits. These are the first three things to improve.

## Sandbox and playback

- Put preset selection and **Start simulation** together above or beside the orbit view. Keep **Play/Pause**, elapsed time, and scrubbing in one transport with a stable layout across setup, playback, and pause. Move camera and frame settings into a secondary group so they take less space on phones.
- On a wide, tall screen, try a sticky orbit view and transport alongside the inspector. On narrow screens, use one page scroll and keep the transport nearby. Test sticky controls at short heights and high zoom so they leave keyboard focus visible. [W3C guidance on focus visibility](https://www.w3.org/WAI/WCAG22/Understanding/focus-not-obscured-minimum.html)
- Add a **Skip to simulation controls** link. Make the scrubber’s hit area more generous and keep elapsed time and units in its accessible value. Pair it with **Step** and a direct time control so someone can seek with a keyboard or a tap. Announce changes such as replay ready or run failed without announcing every frame. [W3C slider pattern](https://www.w3.org/WAI/ARIA/apg/patterns/slider/)
- Give the first screen a stronger visual hierarchy. Use distinct page, panel, and active-control surfaces, fewer nested borders, a consistent spacing scale, and more readable labels. Reserve the mint accent for the main action and active selections. Use aligned numerals and consistent units for live readouts. Keep transitions brief and respect the user’s reduced-motion preference.

**Desktop acceptance** means a new visitor can see the primary action, run Sun & Earth, pause it, seek a frame, and select Earth using the keyboard or a pointer. Tab order follows the visible controls and focus remains visible while scrolling.

## Body inspector and analysis

- Lead the inspector with the selected body, its current frame, and the most useful readings. Group orbit, materials, rotation, and analysis by task. Put **Add body** and **Edit body** where users see the current system. Group placement inputs by starting position and velocity, put validation next to the relevant field, and support placement through form controls as well as the canvas. Return focus to the trigger or edited body after closing the form.
- Give the tidal comparison a wider analysis area. Place response settings, the forecast cursor, interval endpoints, and the measurement summary together. Keep the best interval bands and their jump controls close to the chart, with sampled results and downloads easy to locate. Use Nacre as the first example before applying the pattern to other labs.
- Give interactive charts an equivalent text view with the selected values, units, and meaningful events or extrema. Provide labelled buttons, native sliders, or a table for the actions available on the plot. Distinguish series with labels, line styles, or marker shapes as well as colour. [W3C guidance on text alternatives and colour](https://www.w3.org/TR/WCAG22/#perceivable)

**Done when** a user can find Nacre’s heat comparison directly from the inspector, choose a best interval, jump to its endpoint, and export it through both pointer and keyboard workflows. Opening an existing shared setup still restores its body, frame, and interval.

## Consistency and release checks

- Apply the Sandbox patterns to Compare runs, Transfer lab, Transit lab, and Accuracy lab. Give repeated actions consistent labels, placement, and selected states. Check loading, empty, error, and invalid-input states as part of each view.
- Use WCAG 2.2 AA as the accessibility target. Check ordinary text at 4.5:1 and essential controls and graphics at 3:1 against adjacent colours where applicable. Aim for 44 × 44 CSS pixels on primary touch controls and check dense controls against the AA target-size and spacing criteria. Verify reflow at 320 CSS pixels and text resize at 200%. [WCAG 2.2](https://www.w3.org/TR/WCAG22/)
- Run an automated accessibility scan alongside manual keyboard and NVDA checks. Test play and pause, finding a body, changing a field, seeking a chart value, and exporting a report. Check that Windows high contrast preserves focus indicators and chart controls.
- Compare the Sandbox prototype with the current desktop build. Rerun shared-link and offline scenarios and compare startup and playback timing using the [browser benchmark](browser-benchmark.md). Record the exact source revision of both builds.

## Accuracy acceptance

Every release that adds or changes a numerical model, scientific claim, or displayed calculation needs a second pass before it is ready for review.

- Record the primary source or derivation, units, reference frame or composition scope, and the assumptions that affect the result.
- Compare the actual calculation against independent reference values. State the tolerance and exercise the range, including boundaries, extrema, and known failure cases. Put useful cases in the automated suite so later changes repeat the checks.
- Check the values and labels in the running interface, including any associated chart and export. Open cited links to verify they reach the supporting source. Repeat saved-setup and offline playback checks when the change affects reproducibility.
- Record the largest observed differences, which cases were checked, and any verification still outstanding. [Solar System validation example](solar-system-model.md#full-replay-audit)

## v1.189.0 verification

- At 390 × 844, **Start simulation** moved from 860 to 319 CSS pixels down the page. The play button and scrubber each have 44-pixel hit areas. The first Tab reaches **Skip to simulation controls**. After activating it, one Tab reaches **Start simulation**.
- Chrome and Edge verified play, pause, stepping the scrubber, seeking by elapsed time, selecting Earth, and returning focus after opening and closing **Add body** and **Edit body**. An emulated touch tap filled in the position fields on the map. The browser accessibility tree exposes the timeline’s name and physical time. Forced colours preserved the focus indicator, and the primary action remained visible with text at 200%. The orbit map stays alongside the inspector on tall desktop screens and scrolls with the page on short ones.
- **Compare tidal heat** opens Nacre’s interval controls. At 320 pixels, the timeline grew from 128 to 231 pixels wide with no horizontal page scroll. All four labs also reflowed at 320 pixels. Keyboard and pointer checks covered the interval buttons and jumps. A saved setup restored its reference, response comparison, cursor, and exact CSV offline. The existing Transit export and Accuracy force-budget checks also passed. Two older fixtures, for the merger label and a Transfer control, failed at the same assertions on both builds.
- Axe-core 4.14.0 found zero automated WCAG A/AA violations in the Sandbox, Nacre analysis, four labs, and Project page at 390 and 1440 pixels. Follow-up inspection checked the native recipe dialog, the populated Accuracy budget table, and gradient backgrounds flagged for review. The select text has a 16.17:1 contrast ratio against its background, and the shared control border has at least 3.49:1 against the adjacent raised surface. [Axe-core releases](https://github.com/dequelabs/axe-core/releases)

The table compares median timings from three fresh Edge runs per build on Windows with a Ryzen 7 9800X3D. Each run used the 532-body Large asteroid belt at 1× speed and no page CPU throttling. The worker used 16,367,752 replay bytes on both builds.

| Viewport | Build | First playback frame | Full replay ready | p95 display frame interval |
| --- | --- | ---: | ---: | ---: |
| 1440 × 960 | v1.188.0 | 94.2 ms | 1,086.1 ms | 16.7 ms |
| 1440 × 960 | v1.189.0 | 84.9 ms | 935.7 ms | 16.8 ms |
| 390 × 844 (emulated) | v1.188.0 | 88.7 ms | 1,073.7 ms | 16.8 ms |
| 390 × 844 (emulated) | v1.189.0 | 79.4 ms | 928.9 ms | 16.8 ms |

At 4× CPU throttling in the emulated phone viewport, seven runs per build produced the same median p95 display interval of 16.7 ms. Median time to the first frame rose from 139.7 to 156.5 ms, while median time to the full replay fell from 1,048.5 to 1,011.0 ms. One v1.189.0 run stalled, with a 199.9 ms p95 display interval. These observations cover desktop hardware at phone dimensions.

## v1.189.1 desktop screen-reader verification

The NVDA 2026.3 speech capture on Windows 11 and Chrome verified the skip link, replay readiness, playback controls, invalid seek feedback, Earth selection, the Edit body dialog and mass field, and focus return after saving. The test also opened Nacre’s analysis from the stock preset, selected an interval, jumped to its endpoint, heard the chart cursor in years, and downloaded its CSV.

NVDA read the Sandbox time twice in v1.189.0. The five playback sliders now provide their formatted time through `aria-valuetext`, and the neighbouring clocks remain visible. NVDA read the elapsed value once on Sandbox focus and arrow-key changes, and once on focus in each of the four labs. [W3C media seek slider example](https://www.w3.org/WAI/ARIA/apg/patterns/slider/examples/slider-seek/)

## v1.189.2 recovery checks

Chrome and Edge verified that Sandbox, Compare, and Transfer show progress and announce a calculation error after a simulated worker failure. The Sandbox keeps focus on **Start simulation**. Compare and Transfer move focus to the timeline when **Retry calculation** disappears during the retry. When the result is ready, the next Tab reaches **Play**.

NVDA in Chrome announced the errors in Compare and Transfer, the retry buttons, the timeline after retry, and **Play** on the next Tab.

The labs restored usable defaults from invalid saved options. Transit explained that a flat light curve has no radius estimate. Accuracy marked an invalid force budget, explained when no run fit a valid budget, and offered a replay after a correction.

## Desktop browser zoom

Chrome and Edge passed the keyboard check at their native 200% browser zoom. The desktop viewport went from 1426 × 873 to 713 × 436 CSS pixels. The Sandbox orbit map was sticky at normal zoom with room to spare, and scrolled with the page at 200% and in a short desktop window. The Sandbox transport, Nacre’s interval selection and export controls, and all four lab transports kept visible, unobscured focus. Each checked page fit horizontally.

## v1.189.3 forced-colours verification

Playback scrubbers and select menus use the browser’s native tracks and arrows in forced-colours mode. The current view has an underline. Nacre’s selected interval has a visible outline in addition to the keyboard focus on a band, and the legend matches the solid, dashed, and dotted band patterns. The orbit and chart canvases retain dark backgrounds behind their drawn labels and traces. [W3C forced-colours adjustments](https://www.w3.org/TR/css-color-adjust-1/#forced-colors-mode)

Chrome and Edge passed keyboard playback, scrubbing, and Nacre’s endpoint and CSV workflows with both light and dark forced-colour emulation. Screenshots confirmed that the range tracks, selection outline, and canvas labels remain visible in both palettes.

## v1.190.0 desktop release recheck

Chrome and Edge repeated the Sandbox keyboard and pointer controls, body selection and editing, Nacre’s interval jumps and CSV, the four lab transports, 320-pixel reflow, 200% text, and forced colours. With network access disabled in an open tab, importing the downloaded Nacre setup restored the selected body, exact interval endpoints, and saved cursor. The regenerated interval CSV matched byte for byte. Compare and Transfer also restored saved frames and measurements from local files. Worker failure and recovery checks passed in Sandbox, Compare, and Transfer.

NVDA captured Sandbox playback, time seeking, Earth editing, and Nacre’s interval export on the current build across several runs. A Windows Tab into each of the five timelines produced one announcement with the slider’s name and elapsed time. In the Sandbox, Tab announced **Simulation time, 2.00 yr**. ArrowRight moved to the next sample, and the earlier browser-driven capture recorded **2.01 yr** once. The Windows-input run confirmed the frame change but did not consistently capture its speech. Windows sometimes repeated the document’s unfocused browse context when the test window was reactivated. The earlier desktop screen-reader verification above records the last end-to-end pass. [NVDA browse and focus modes](https://api.nvaccess.org/documentation/userGuide.html#BrowseMode)

Three fresh Edge runs per build at 1440 × 960 on the reference Windows desktop used the 532-body Large asteroid belt at 1×. The run order alternated between the pre-redesign build and the current release. Both used the worker and the same 16,367,752-byte replay buffer.

| Build | Median time to first playback frame | Median time to full replay | Median p95 display frame interval |
| --- | ---: | ---: | ---: |
| v1.188.0 | 111.3 ms | 1,276.9 ms | 16.7 ms |
| v1.190.0 | 86.9 ms | 1,171.2 ms | 16.7 ms |

## v1.190.1 validation and focus

Playback speed shows 1×, 2×, and 4×. Negative and empty seeks show the same associated error and return focus to the time input. Returning to initial conditions moves focus to **System**. **Add body** places mass, radius, spin, and magnetic-field errors next to the inputs. An invalid submission focuses the first invalid field, opening the magnetic-field controls when needed. **Edit body** exposes its invalid values and descriptions to assistive technology. Corrections remove the old descriptions from the accessibility tree.

Chrome and Edge verified adding a body after correcting its values, returning to setup, and restoring shared and offline scenarios. The focused axe scan found zero automated violations in the Add body form, Edit body dialog, and time controls at 1440 and 320 CSS pixels. A visual check confirmed that the edit error fits inside the narrow dialog.

The legacy impact and Transfer checks also passed after their test fixtures used the current **Impact remnant** label and arrival-burn controls. They checked the impact timeline, remnant mass and spin, mass-weighted composition, the Transfer burn and coast solutions, and matching worker and offline results.

NVDA announced the invalid mass field and its correction after a Windows Tab. Chrome and Edge also repeated the native 200% zoom check for Sandbox playback, Nacre’s interval controls, and all four lab transports. Three alternating desktop benchmark runs per build kept the same replay buffer and nearly identical median display intervals, from 16.8 ms in v1.190.0 to 16.7 ms in v1.190.1. Median time to the first playback frame was 113.4 ms before the patch and 105.9 ms after it.

## v1.191.1 orbital controls and accuracy

Chrome and Edge verified the Sun & Earth Inspector and the Solar System map controls at native 200% browser zoom. Keyboard focus stayed visible during the switch between **All planets** and **Inner planets**, and the paused frame stayed the same. **Inspect selected body** moved focus to the Inspector heading. Both emulated forced-colour palettes kept the distance marker distinct from its track.

On Windows 11, NVDA 2026.3 in Chrome named both view controls and announced **All planets** as selected on entry. After activating **Inspect selected body**, it read Earth’s perihelion, aphelion, current distance, and eccentricity of `0.0167` in browse mode. Browser checks also verified that the Sun & Earth replay reaches the displayed aphelion and that the Solar System’s saved frame restores with the same coordinates offline. The model notes record the independent JPL comparison across 7,688 projected positions and the limits of the 2D model. [Solar System model and validation](solar-system-model.md)

Site version 206 served the JavaScript, stylesheet, and solver worker verified locally. The site access list contained only the owner, and an unauthenticated request returned HTTP 401.

## v1.191.2 playback focus at timeline boundaries

When **Step** becomes unavailable at the last saved frame, focus moves to the timeline at that time. This also works if playback reaches the final frame while **Step** has focus. **Restart** returns to the first frame and moves focus to **Play**. Chrome and Edge reproduced the lost focus before the fix and verified both transfers after it. In Chrome, NVDA announced **Simulation time, 8.00 yr** after the final Step and **Play** after Restart.

The desktop checks repeated all four lab transports, Nacre’s offline interval import and exact CSV, and the 32 Solar System browser checkpoints and exact offline restoration. Chrome also verified that reduced motion keeps scrolling immediate and that advancing frames leave the live replay status unchanged.

### Playback timing with verified release builds

The initial three-run comparison used cached v1.190.1 assets as its baseline. The repeat used Git archives from v1.191.1 and v1.191.2 and checked the assets against both tags. HTML, CSS, and the worker matched between the tags. Each row gives medians from eight fresh headless Edge sessions on the reference Windows desktop at 1440 × 960 without CPU throttling. Build order reversed between pairs.

| Preset | Build | First playback frame | Full replay available | Playback frame interval p95 |
| --- | --- | ---: | ---: | ---: |
| Large asteroid belt | v1.191.1 | 91.3 ms | 1,052.0 ms | 16.8 ms |
| Large asteroid belt | v1.191.2 | 82.2 ms | 1,018.2 ms | 16.7 ms |
| Sun & Earth | v1.191.1 | 80.7 ms | 80.8 ms | 16.7 ms |
| Sun & Earth | v1.191.2 | 83.1 ms | 83.2 ms | 16.8 ms |

The median paired first-frame change was 4.3 ms faster for the belt and 1.8 ms slower for Sun & Earth. Individual pairs varied in both directions for each preset. All runs used the worker, with 16,367,752 replay bytes for the belt and 69,192 for Sun & Earth. [Benchmark instructions](browser-benchmark.md#reproduce-the-benchmark-with-nodejs)

## v1.191.3 chart slider announcements

Nacre’s forecast time and interval length, Transit’s trial angle, Transfer’s arrival burn strength, and Accuracy’s turnaround time each give the slider a formatted value with its units. The adjacent text stays visible without a live announcement. Chrome and Edge verified that arrow-key changes keep the slider value and text in sync. In Chrome on Windows, NVDA announced a change to **194.7 d** twice on v1.191.2 and once on v1.191.3. It also announced the updated Transfer burn strength of **99%** once.

The chart checks exercised the two Nacre heat readings and interval endpoint, Transit’s two fit errors in ppm, and Compare’s largest separation and its time. The Nacre setup still restored its selected interval and exact CSV offline. The Edge axe scan reported zero automated WCAG A/AA violations in the Sandbox, Nacre analysis, four labs, and Project at 1440 CSS pixels.

## v1.191.4 share and import feedback

Empty copy and import messages stay available to assistive technology and take no space in the layout. In Chrome on Windows, NVDA announced **Link copied** on the first attempt, the manual copy instructions when clipboard access was rejected, and **Setup opened** after an offline Nacre import. Chrome and Edge exposed empty status regions for the four lab share panels, the Sandbox share panel, and the Sandbox importer. The Edge axe scan at 320 CSS pixels reported zero automated WCAG A/AA violations in all seven tested views.

Chrome and Edge verified keyboard sharing in all four labs. With an accepting clipboard test double, **Copy link** sent the complete URL, confirmed the copy, and kept focus on the button. With a rejecting test double, it selected the complete URL, moved focus to the link field, and displayed the manual copy instructions.

Each generated query reopened the local build with browser networking disabled. Compare restored the largest separation at frame 418. Transfer restored the inward coast with no arrival burn at frame 528. Transit restored the trial angle, overlay, noise and timing settings at frame 226. Accuracy restored both tolerance tracks and the half-step comparison at frame 155. Displayed readings matched before and after reopening. Transit’s photometry CSV and Accuracy’s crossings CSV matched byte for byte.

## v1.191.5 chart line patterns

Transfer uses four line patterns for the starting orbit, target orbit, predicted arrival orbit, and probe path. Accuracy uses dashed selected-step and solid half-step lines in its orbit, error, and turnaround charts. Its Kepler reference and convergence guides are dotted. Leapfrog stays solid and RK4 stays dashed in the convergence and eccentricity views, whichever solver is selected.

Chrome and Edge checked the drawn patterns and matching legends. Grayscale screenshots showed the distinctions in both labs. Transfer’s legend kept all four patterns in light and dark forced-colour emulation. Both adjusted views fit at 320 CSS pixels. The keyboard chart readings and saved replay checks also passed.

### Chart playback performance

The chart benchmark compared verified archives of v1.191.4 and v1.191.5 in headless Edge on Windows at 1440 × 960. Each lab ran six pairs of fresh browser sessions, reversing build order between pairs. Transfer used a 1.52 AU target and 65% arrival burn starting at frame 360. Accuracy used RK4 at eccentricity 0.8 with 120 steps per orbit over four orbits, starting at frame 30.

Each run sampled three seconds of playback with the plots visible. Display intervals came from animation-frame callbacks. Update times measured main-thread playback callbacks that redrew the plots. The table reports the median of each build’s per-run 95th percentiles.

| Lab | Display interval v1.191.4 | Display interval v1.191.5 | Update time v1.191.4 | Update time v1.191.5 |
| --- | ---: | ---: | ---: | ---: |
| Transfer | 16.8 ms | 16.7 ms | 2.50 ms | 2.50 ms |
| Accuracy | 16.8 ms | 16.7 ms | 2.95 ms | 3.00 ms |

Every run recorded 91 or 92 playback updates, and the initial measurements matched between builds for each fixture.

### Owner-only desktop release verification

Authenticated Chrome and Edge sessions ran the same workflows against the local build and Site version 210. The first Tab reached the skip link, and the next Tab after activating it reached **Start simulation**. The Sandbox ran in its web worker, paused, and sought to **0.50 yr**. The keyboard path reached Earth’s Inspector, which showed **152.1 million km** and an eccentricity of `0.0167` in both builds.

Starting from Tidal locking, the same keyboard sequence opened Nacre’s analysis, selected the primary modelled interval, jumped to its end, and downloaded a byte-identical 318-byte CSV in both environments. Transfer also ran in its worker and showed the same reading and forecast at frame 528. The browser’s default tab icon request returned HTTP 404. The app and worker requests succeeded.

The deployed source revision also passed the native tests and browser compilation on GitHub. [Build and test run](https://github.com/CristianCalauz/orbit-lab/actions/runs/47323174492)

## First-use follow-up

On the owner-only desktop site, try running Sun & Earth, finding Earth’s inspector, and finding and exporting a measured Nacre interval. Note any step that takes a second attempt or needs more explanation. This review follows release verification.

### Deferred phone checks

Record the device, browser, assistive technology, and any action that requires backtracking when phone work resumes. Use the existing owner-only site while signed in.

1. On a phone in portrait, open the Sandbox and run **Sun & Earth**. Pause, drag the timeline, and use **Playback options** to go to 2 years. Select Earth. Return to setup and add a body using **Pick position on map**. Repeat one placement using the numeric fields.
2. Choose **Tidal locking**. With Nacre selected, open **Compare tidal heat**, choose an interval under **Best modelled lengths**, jump to its end, and download its CSV. Use **Share setup** to download the setup file. Keep the tab open, disconnect from the network, and use **Open setup file** to import it. Check that Nacre and the interval endpoints restore.
3. Repeat the playback, selection, editing, and interval checks with VoiceOver or TalkBack. Check the announced control names, time and units, replay status, invalid time feedback, and where focus returns after closing **Edit body**. Listen for unwanted announcements during playback.
4. Reconnect and open **Run the browser benchmark** from the Project page on the same phone. Run it three times in fresh page loads and save the CSVs. [Browser benchmark instructions](browser-benchmark.md)
