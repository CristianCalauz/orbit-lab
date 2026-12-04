# Orbit Lab Development Journal

The first release, `v0.1.0`, established a browser sandbox for mutual gravity and a timeline that can replay the same orbit. Composition, close moon orbits, and asteroid tracers are now part of that sandbox. The [roadmap](../README.md#development-roadmap) records the scope and completion checks for each version.

## Keeping the journal current

Add a dated entry when a milestone is completed or a decision changes the direction of the project. Put the newest entry first. Record what changed, the reasoning or tradeoff worth remembering, what we verified, and what comes next. Add a commit or tag reference when it helps a reader find the work. Update the roadmap when scope, order, or completion criteria change.

## 2026-12-04 Distinguish orbit and solver traces by line pattern

In `v1.191.5`, Transfer’s four orbit and probe traces and Accuracy’s selected-step and half-step traces have distinct patterns with matching legends. Chrome and Edge checked the drawn curves and narrow layouts. Grayscale review confirmed that each pattern can be matched to its label. [Chart pattern verification](design-usability-accessibility-plan.md#v11915-chart-line-patterns)

## 2026-12-04 Announce copy and offline import feedback

In `v1.191.4`, the share and import status regions are available before their first message. NVDA announced the copy confirmation, manual copy instructions, and an offline setup import. Chrome and Edge also reopened all four lab links from disk with networking disabled and regenerated the same Transit and Accuracy exports. [Share and import verification](design-usability-accessibility-plan.md#v11914-share-and-import-feedback)

## 2026-12-04 Read chart slider values once

In `v1.191.3`, five analysis sliders keep their visual readouts and announce changes through the slider’s value. NVDA read Nacre’s change from the keyboard once after the fix. Chrome and Edge also verified that the values and units match the visible readings. [Chart slider verification](design-usability-accessibility-plan.md#v11913-chart-slider-announcements)

## 2026-12-04 Keep keyboard focus at the ends of playback

In `v1.191.2`, the Sandbox gives focus to the timeline when **Step** reaches the last saved frame and to **Play** when **Restart** returns to the first frame. Chrome and Edge confirmed the focus transfers. NVDA read the final time and the Play button. The desktop regression checks also covered the Solar System and Nacre offline replays. [Playback verification](design-usability-accessibility-plan.md#v11912-playback-focus-at-timeline-boundaries)

The first timing comparison used an older cached build. A repeat from the exact v1.191.1 and v1.191.2 tags ran eight pairs for each of two presets. Desktop playback frame intervals stayed between 16.7 and 16.8 ms at p95. [Paired timing results](design-usability-accessibility-plan.md#playback-timing-with-verified-release-builds)

## 2026-12-04 Verify every saved Solar System frame

The design plan now requires a second-pass accuracy check for numerical models and displayed scientific claims. Chrome and Edge matched all 7,688 Solar System positions to independent Horizons samples within the documented limits. The largest error was 0.754% for Mercury at frame 864. The native suite now covers the newly identified peak frames. We also verified the NASA Earth and Moon orbital figures and checked the three composition profiles against their source tables. In `v1.191.1`, the Earth Inspector links to the accessible Australian National University copy of McDonough’s paper. [Accuracy acceptance](design-usability-accessibility-plan.md#accuracy-acceptance) · [Full replay audit](solar-system-model.md#full-replay-audit)

## 2026-12-04 Show Earth's ellipse and model the Solar System

In `v1.191.0`, the **Sun & Earth** map marks perihelion and aphelion and the Inspector tracks the change in distance. Earth's eccentricity is 0.0167, so the minor axis is about 0.014% shorter than the major axis. The new **Solar System** preset starts from 1 January 2026 TDB and lets the Sun and all eight planetary systems perturb one another. The default view fits all planets. **Inner planets** zooms in on Mercury, Venus, Earth, and Mars.

Native tests, Chrome, and Edge checked the calculated positions against 32 independent Horizons checkpoints across five years. Mercury had the largest discrepancy at 0.657% of the projected distance from the Sun. The exact compact replay restored offline. [Solar System model and validation](solar-system-model.md)

## 2026-12-03 Put validation beside the affected control

In `v1.190.1`, invalid mass, radius, spin, or dipole strength appears beside its field when adding a body. The error is available as the field’s accessible description and clears after correction. The Add body form focuses the first invalid field on submission. Playback uses the same inline feedback for negative and empty seeks, and **Edit initial conditions** returns focus to **System**. Chrome and Edge verified correction, focus, playback, sharing, and offline restoration. The owner’s first-use review follows the desktop release checks. [Design, usability, and accessibility plan](design-usability-accessibility-plan.md#v11901-validation-and-focus)

## 2026-12-03 Calibrate the Earth presets

In `v1.190.0`, **Sun & Earth** and **Earth & Moon** start at their closest approach in planar two-body models. The Inspector measures the distance to the companion body and the markers are enlarged so both bodies are visible. Native tests and desktop browser replays checked the near and far distances. Old compact links and the versioned mass comparison preserve their original starting conditions. [NASA Earth fact sheet](https://nssdc.gsfc.nasa.gov/planetary/factsheet/earthfact.html) · [NASA Moon fact sheet](https://nssdc.gsfc.nasa.gov/planetary/factsheet/moonfact.html)

Elemental breakdown shows Earth’s bulk estimate, the Sun’s photospheric mass shares, and a lunar estimate for the crust and mantle. Whole-body CSV exports and simulated impacts can use Earth’s bulk shares. The two regional estimates are shown with their scope in the Inspector. [McDonough’s bulk Earth model](https://www.mso.anu.edu.au/PSI/PSI_Meetings/Entries/2007/6/27_The_bulk_composition_of_the_Earth_%282%29_files/Treatise%20on%20Geochemistry%202003%20McDonough.pdf) · [Asplund et al. on solar abundances](https://arxiv.org/abs/2105.01661) · [Charlier et al., Table 1](https://orbi.uliege.be/bitstream/2268/240256/1/Charlier%20et%20al%202018%20LMO.pdf#page=3)

## 2026-12-03 Keep timeline and chart details visible in forced colours

In `v1.189.3`, the Sandbox and lab playheads use native tracks and select menus use native arrows in forced colours. The canvas plots keep dark drawing surfaces so their labels remain readable with a light surrounding palette. Nacre’s selection outline stays visible when focus moves to another band, and the interval legend uses the same line patterns as its bands. Chrome and Edge verified both forced-colour palettes. [Design, usability, and accessibility plan](design-usability-accessibility-plan.md#v11893-forced-colours-verification)

## 2026-12-03 Defer phone acceptance

The interface plan now prioritises desktop. The phone checklist preserves the touch workflow, VoiceOver or TalkBack, and on-device benchmark for a later pass. First-use feedback can be gathered on the owner-only desktop release. [Design, usability, and accessibility plan](design-usability-accessibility-plan.md)

## 2026-12-03 Preserve keyboard focus after retrying a calculation

In Compare and Transfer, retrying a failed calculation used to hide the focused button and drop focus to the page. In `v1.189.2`, focus moves to the timeline. Chrome and Edge verified that a forced worker failure shows an alert and a retry action, the retry restores playback, and one Tab from the timeline reaches **Play**. The same pass checked a flat light curve in Transit and invalid and empty force budgets in Accuracy.

## 2026-12-03 Verify timeline speech with NVDA

NVDA 2026.3 identified a duplicated elapsed-time announcement on the Sandbox timeline. In `v1.189.1`, the five playback sliders use their formatted accessible values. The Windows and Chrome speech capture verified one elapsed value per Sandbox adjustment, one on focus across each lab, and announcements for body editing, invalid seek, and Nacre’s interval and CSV controls. The [acceptance checklist](design-usability-accessibility-plan.md#hands-on-acceptance) records the remaining phone and observer checks.

## 2026-12-03 Bring playback and body analysis forward

In `v1.189.0`, the Sandbox puts the preset, transport, and clock above the orbit map. The first Tab reaches a skip link that takes keyboard users to playback. The timeline supports arrow keys, single steps, and seeking by elapsed time. People can add a body with numerical inputs or tap the map to fill in the starting position. The inspector links directly to tidal analysis and replay telemetry. Compare, Transfer, Transit, and Accuracy put their playback actions before the plots.

At 390 × 844 CSS pixels, **Start simulation** starts 319 pixels from the top. At 320 pixels, Nacre’s best-interval timeline is 231 pixels wide, up from 128. Chrome and Edge verified keyboard playback, direct time entry, body placement and editing, exact interval jumps and CSV exports, and saved-setup restoration from a local file. The three-run large-belt benchmark kept median p95 display intervals within 0.1 ms of the previous build. The verification details and the remaining physical-phone and screen-reader checks are in the [design, usability, and accessibility plan](design-usability-accessibility-plan.md).

## 2026-12-03 Jump to measured endpoints from the timeline

In `v1.188.0`, the shared timeline adds **Jump to start** and **Jump to end** for the current measurement. They use the same preview expansion and nearest-sample logic as the interval inspector. Expanding the preview can change the best modelled intervals, so the timeline shows the measured endpoints on a separate band whenever they differ from both optima. Chrome and Edge verified that jumping to Nacre’s year-142.50 endpoint expands the preview from five to ten relaxation times, keeps the interval CSV byte-identical, and restores the cursor and measurement offline.

## 2026-12-03 Compare the best intervals on one timeline

In `v1.187.0`, the two best modelled intervals share a timeline with the forecast cursor. Its scale extends as far as the later interval end when that end is beyond the forecast preview. A dashed marker then shows where the preview ends. Selecting an interval band applies its exact measurement and highlights it on the timeline. Chrome and Edge verified the band positions against the CSV, the moving cursor, exact keyboard and pointer selection, and restoration of the cursor and selected interval offline.

## 2026-12-03 Compare and export the best modelled intervals

In `v1.186.0`, the best modelled intervals show their start, end, duration, and both responses’ heat totals. A combined CSV records every available optimum with its leading response and signed heat difference. It uses the same interval measurement as the individual CSV, so each row can be checked by applying that interval. Chrome and Edge verified both rows against their individual exports, the single-row report when only one response leads, and a byte-identical offline export.

## 2026-12-03 Solve for the best interval lengths

In `v1.185.0`, **Best modelled lengths** finds the strongest heat leads over both start time and interval length. The faster response’s largest lead starts at zero and ends at the heating-power crossing or the preview horizon, whichever comes first. For the slower response, extending an interval that already leads improves its lead, so the solver uses the longest length and finds its best start. **Use interval** sends the calculated endpoints to the measurement, interval CSV, and saved setup. Chrome and Edge verified the exact CSV in both response orders and restored the measurement offline. In Nacre’s default preview, the 4-second response reaches its largest lead at a length of 9.237 years and the 2-second response at a length of 133.26 years.

## 2026-12-03 Jump to the best sampled lengths

In `v1.184.0`, the duration chart marks the strongest lead for each response across the 101 sampled lengths. The readouts and **Jump** buttons use the same sampled rows as the CSV. If two lengths tie, the shorter length gets the marker. A response gets a marker only if it leads at one of the sampled lengths. Chrome and Edge verified the chart markers, keyboard jumps, and exact offline interval restoration. In Nacre’s default preview, the best sampled lengths are 133.26 years for the 2-second response and 9.33 years for the 4-second response.

## 2026-12-03 Compare heat leads by interval length

In `v1.183.0`, **Heat leads by interval length** samples 101 durations from zero to the forecast horizon. Each point uses the analytic turning point and the preview boundaries to find the strongest lead for each response. The chart and length CSV use the same samples. Either lead can set the exact measurement endpoints for the interval report and saved setup. The sweep is calculated when the panel is open and reused while the forecast span and responses stay the same. Chrome and Edge verified both curves, exact interval selection, a 320-pixel viewport, and byte-identical offline exports. In Nacre’s default preview, the 4-second response has its biggest sampled lead at a length of 9.33 years.

## 2026-12-03 Find the strongest heat leads between samples

In `v1.182.0`, **Strongest modelled leads** checks the preview boundaries and the turning point of the heat difference. Each interval heat decreases exponentially as the start moves later. Differentiating multiplies each heat by its decay rate, so the turning point is the equal-heat start plus the heating-power crossing time. Nacre’s five-year primary lead peaks at about year 16.21 with responses of 2 and 4 seconds. **Use interval** selects the calculated endpoints for measurement, export, and sharing. Native tests checked both signs, limiting the preview, and unavailable peaks. Chrome and Edge verified the off-grid interval against the 501-point sweep and restored its exact endpoints offline.

## 2026-12-03 Find the largest sampled heat leads

In `v1.181.0`, the interval chart marks the largest heat lead each response reaches on the current sample grid. The readout names the response and gives its start time and advantage in joules. Each jump selects that exact sampled interval, so its measurement can be checked against the curve CSV. Native tests cover the earliest tied sample and identical responses. Chrome and Edge checked the plotted markers, exact CSV values after each jump, keyboard activation, and offline restoration. For Nacre with five-year intervals and responses of 2 and 4 seconds, the strongest sampled lead for the 2-second response starts at year 16.26. The strongest sampled lead for the 4-second response starts at year zero.

## 2026-12-03 Export the heat difference curve

In `v1.180.0`, **Download curve CSV** records all 501 sampled interval starts. The chart and CSV use the same sweep through the forecast, so a chart selection can be compared directly with its exported row. The file includes the response settings, exact endpoints, interval length, both heat totals, and the signed difference.

Native tests checked every row and the blank measurements for intervals too short to move to a later sample. Edge and Chrome verified keyboard downloads, range and length changes, the individual CSV at a clicked start, and identical offline curve exports.

## 2026-12-03 Plot the heat difference by interval start

In `v1.179.0`, the interval chart plots the heat generated by the second response minus the primary response as the interval moves across the preview. Each point uses the same comparison as the interval CSV. The chart marks the selected start and the analytic equal-heat time. Selecting a new start moves the interval and forecast cursor to that sample.

Edge and Chrome matched plotted points on both sides of zero against Nacre’s five-year forecast, then matched the clicked sample to the CSV. They also verified that extending the preview rescales the chart, that equal responses draw a zero line, and that the saved interval restores offline at phone width.

## 2026-12-03 Find an interval with equal heat

In `v1.178.0`, **Move to equal heat** finds the start time where both tidal responses generate the same modeled heat across the current interval length. It solves the ratio of the two exponential heating curves. The chart, CSV, and share links use the resulting endpoints.

Nacre’s five-year interval balances from about 6.97 to 11.97 years, with each response generating \(9.665\times10^{26}\) J. Native tests checked the leads on either side, close responses, long intervals, and the short-interval limit. Edge and Chrome verified the action, numerical ties, chart shading, and identical offline exports. The CSV retains the computed signed differences, including any rounding residual.

## 2026-12-03 Move a heat interval to the cursor

In `v1.177.0`, **Start interval at cursor** places the current measurement at the selected forecast sample while keeping its length. The new endpoints update the shaded range and heat totals and travel with the CSV and shared setup.

Moving Nacre’s five-year interval to the sample at 26.65 years reverses the lead. The 2 s response generates about \(1.703\times10^{26}\) J more during the moved interval. Native tests checked length, overflow, and rounding that would erase a positive duration. Edge and Chrome verified keyboard activation, chart shading, CSV values, and offline restore at phone width.

## 2026-12-03 Jump to heat interval endpoints

In `v1.176.0`, **Jump to start** and **Jump to end** move the forecast cursor to the closest sample. If the endpoint is outside the current preview, the jump expands to the smallest span that contains it. The interval retains its exact endpoints, so changing the cursor or sampled span preserves its heat totals and CSV.

In Nacre’s comparison, a 160-year endpoint extends the preview from five to ten relaxation times and selects the sample at 159.92 years. Edge and Chrome verified exact and rounded jumps, keyboard activation, endpoints beyond the longest preview, the phone-width controls, and offline restoration.

## 2026-12-03 Compare the heat difference within an interval

In `v1.175.0`, the interval readout identifies which response generates more heat and shows the difference in joules. The calculation uses the full-precision interval totals before display rounding. The CSV appends the signed difference, calculated as the second response’s heat minus the primary response’s heat.

For Nacre, the 4 s response generates about \(1.121\times10^{27}\) J more in the first five years. The 2 s response generates about \(5.971\times10^{26}\) J more between years 26.65 and 79.96. Native tests checked both signs and ties. Edge and Chrome verified the displayed lead, CSV values, phone-width layout, and offline restore.

## 2026-12-03 Export a measured heat interval

In `v1.174.0`, **Download interval CSV** saves the body IDs, response settings, exact endpoints, and heat generated by each response in one row. The download uses the same interval calculation as the inspector, so it preserves late or short measurements beyond the sampled preview.

Native tests checked precision, late residuals, and empty cells for unavailable heat. Edge and Chrome verified the mobile control, captured and edited intervals, and identical CSV bytes from a saved setup opened offline.

## 2026-12-03 Set heat interval endpoints from the cursor

In `v1.173.0`, **Use cursor** takes the exact elapsed time from the current forecast sample and places it in the start or end field. The interval panel shows the cursor time while the inputs retain the precision needed to reproduce the measurement. The saved setup stores the captured times through the existing interval fields.

Edge and Chrome matched captures to the CSV sample times, checked keyboard activation and chart clicks, and restored a captured interval offline. In Nacre’s example, the samples at about 26.65 and 79.96 years bound an interval that generates \(6.925\times10^{26}\) J at a 2 s response and \(9.544\times10^{25}\) J at 4 s.

## 2026-12-03 Compare heat generated in an interval

In `v1.172.0`, **Heat in an interval** measures how much each response heats the body between two elapsed times. It multiplies the remaining heat at the start by the fraction dissipated during the interval. This keeps late, short intervals measurable even when both accumulated totals round to the same value. The chart shades the visible part of the interval, and the setup stores both times.

From year 10 to year 50, Nacre generates about \(2.339\times10^{27}\) J at a 2 s response and \(1.159\times10^{27}\) J at 4 s. Native tests checked precision, invalid endpoints, and archive round trips. Edge and Chrome verified chart shading, results beyond the preview, the 320 px layout, and offline restoration.

## 2026-12-03 Track the heat left to generate

In `v1.171.0`, **Heating and torque** and the response comparison show the heat the forecast can generate after the selected time. The model evaluates the remaining spin energy directly as \(E_0\exp(-2t/\tau)\). This preserves small amounts after the generated heat rounds to its limit. Both CSVs append the remaining joules to the existing sample columns.

At 26.65 years, Nacre has about \(7.054\times10^{26}\) J left at a 2 s response and \(9.547\times10^{25}\) J at 4 s. Native tests checked the shared budget, very small residuals, and exact synchrony. Edge and Chrome verified the readings and both CSVs across all 501 samples, including offline restoration and the 320 px layout.

## 2026-12-03 Plan a heat target in joules

In `v1.170.0`, the tidal planner accepts accumulated heat directly in joules. It displays the modeled heat limit and calculates the equivalent share, which lets the estimate use the same heat model as the comparison. Applying it copies the response and share, so existing setup links and CSVs can reproduce the heat target.

For Nacre, `4e27` J is about 76.74% of the available heat. A 50-year deadline calls for a response of about 0.7774 s. Native tests checked the forward forecast and heat limits. Edge and Chrome verified scientific notation, 320 px layout, comparison export, and offline restoration.

## 2026-12-03 Export the heat target with both responses

In `v1.169.0`, the tidal comparison CSV appends the selected heat share, target joules, and both exact crossing times to each of the 501 rows. The crossing times stay available when they fall beyond the selected span, so the export can reproduce the comparison even when the chart cannot show both events. The original columns keep their order.

Native tests compared the new values with the heat model and checked invalid percentages, synchronous starts, and unavailable heating. Edge and Chrome confirmed that editing the target updates the export and that reopening a saved setup offline produces the same CSV.

## 2026-12-03 Compare the time to a heat target

In `v1.168.0`, the accumulated heat comparison calculates when both responses reach a chosen share of their common energy limit. Each crossing is marked on the chart when it falls within the preview. The jump buttons use the first sample that reaches the target and extend the preview when necessary. Applying a heat plan fills the target automatically. The comparison saves the percentage with the setup.

For Nacre, generating 90% of the eventual heat takes about 30.7 years at a response of 2 s and 15.3 years at 4 s. The forecast calculates these times from the decay of spin energy, so each heat target takes half as long as the same percentage of spin reduction.

Native tests checked the first qualifying sample and setup archives. Edge and Chrome verified both crossings against the CSV, along with late targets, planner integration, offline setup links, and the 320 px layout.

## 2026-12-03 Plan a response for accumulated heat

In `v1.167.0`, the response planner accepts a share of the eventual heat and a deadline. In Nacre’s saved comparison, generating 90% of the eventual heat in 50 years takes a response of about 1.227 s, and the target is about \(4.69\times10^{27}\) J. The estimate can be applied as the second response and inspected on the heat chart.

Native tests checked the fraction at the requested time and the available energy limit. Browser checks verified the two planner modes, applied values, invalid inputs, and offline sharing.

## 2026-12-02 Plan a response for a spin target

In `v1.166.0`, **Plan a tidal response** estimates the response that reaches the selected reduction at an entered time. The fixed-orbit model makes time to target inversely proportional to the response. Applying the estimate fills the second response. In Nacre’s saved comparison, a 95% reduction at 50 years requires about 3.194 s.

Native tests checked that a calculated response reproduces the requested time, including changes to the primary response used in the calculation. Browser checks verified the planner, invalid inputs, and sharing the applied comparison.

## 2026-12-02 Seek a forecast by elapsed time

In `v1.165.0`, **Go to time** seeks the closest forecast sample to an entered elapsed time in years. It fits a longer span when needed. Both responses and all charts use the selected sample, and the slider shows that sample's elapsed time. A shared setup captures the selected span and cursor.

Native tests checked the nearest sample and both endpoints. Browser checks verified keyboard submission, invalid and out-of-range times, comparisons and CSV values after a seek, and offline restoration.

## 2026-12-02 Extend the forecast to a target or peak

In `v1.164.0`, the jump controls can extend the forecast when a target or peak falls outside the current span. They choose the smallest supported span that contains the event. For example, a 99.99% spin reduction needs about 9.21 relaxation times. Starting from a five-relaxation-time preview, the jump extends it to ten and selects the first sample that reaches the target.

Native tests checked span selection and its limits. Browser checks verified all three jump actions, the calculated times beyond the largest span, ordinary jumps within range, and sharing an extended forecast.

## 2026-12-02 Seek the second response’s spin target

In `v1.163.0`, colored dots mark where both spin curves meet the target. **Jump to second target** uses the primary time grid. In Nacre’s saved comparison, the second response reaches a 95% reduction at about 39.92 years, and the jump selects step 150. A late second target keeps its calculated time in the table.

Native checks verified the first qualifying sample and a slower response that becomes reachable with a longer span. Browser checks verified both marks, both jump controls, and restoration of a shared sample from an offline link.

## 2026-12-02 Change the tidal forecast span

In `v1.162.0`, the forecast supports spans of 1, 5, 10, 20, or 50 primary relaxation times. The slider and both CSVs still have 501 samples. Changing the span moves the cursor to the nearest sample at the current elapsed time or clamps it at the end of a shorter preview. Older links continue to open at five relaxation times.

Native checks covered target jumps, export sampling, and saved settings. Browser checks extended the preview to reveal a late spin target and heat peak, then restored the selected span from setup files, offline links, and paused replays.

## 2026-12-02 Find the largest accumulated heat difference

In `v1.161.0`, the accumulated heat comparison shows the largest difference and which response leads. The gap peaks at the heating power crossing. In Nacre’s saved example, the 4 s response leads by about \(1.30\times10^{27}\) J at 9.24 years. The marker shows the continuous forecast time, and **Jump to peak difference** moves to the nearest slider position.

Native checks covered reversed and nearly equal responses, synchronous starts, and peaks outside the preview. Browser checks verified the marker, jump, values, and restoration from a saved setup link.

## 2026-12-02 Compare accumulated tidal heat

In `v1.160.0`, the tidal response comparison plots accumulated heat in joules. In Nacre’s example, the 4 s response generates about \(5.12\times10^{27}\) J by 26.65 years, compared with about \(4.51\times10^{27}\) J for the 2 s response. Both approach the same limit of about \(5.21\times10^{27}\) J.

Native tests checked the shared energy limit, exact synchrony, and unavailable limits. Browser checks verified the curves and the shared cursor, including offline comparisons and phone widths.

## 2026-12-02 Compare tidal heating power

In `v1.159.0`, the tidal response comparison plots heating power in watts on the same elapsed-time axis as the spin curves. For Nacre's saved 2 s and 4 s responses, the 4 s response starts at twice the power. Their powers cross at about 9.24 years, after which the 2 s response produces more power.

Native tests checked the crossing time against the model before, at, and after the crossing. Browser checks verified the curves, the crossing marker, and shared slider navigation at phone widths and from an offline setup link.

## 2026-12-02 Export both tidal responses

In `v1.158.0`, **Download comparison CSV** writes one row per position on the primary forecast slider. Both responses use the row's elapsed time. Each row records the body IDs, response assumptions, target, signed spin and torque, remaining spin difference, power, and generated heat. The two times to reach the target are included when available.

Native tests checked all 501 rows against the direct model, including a synchronous start and unavailable heating values. Browser checks compared the CSV with the table and reopened exports from offline links and paused replays.

## 2026-12-02 Plot spin curves for both responses

In `v1.157.0`, the comparison plots spin difference remaining against the shared elapsed-time axis. A horizontal line marks the chosen reduction threshold. Clicking the graph moves the forecast slider and updates both columns. The saved Nacre comparison shows the 4 s response crossing the 95% reduction threshold at about 39.92 years and the 2 s response crossing at about 79.84 years.

Browser checks verified both curves against the tabulated model, the target line, the shared cursor, resizing, and offline restoration. An already synchronous start keeps both columns available.

## 2026-12-02 Compare tidal responses at the same elapsed time

In `v1.156.0`, **Compare tidal responses** evaluates two assumptions at the primary forecast's elapsed time. In the saved Nacre example, the 95% reduction takes 79.84 years with a 2 s response and 39.92 years with a 4 s response. At 26.65 years, 36.79% and 13.53% of the starting spin difference remain, respectively.

Native tests checked spin and heating at a shared elapsed time. Edge and Chrome checked the readings, mobile layout, and preservation of the second response in offline setup files and paused replays. A forecast link without a comparison still opens with the panel closed.

## 2026-12-02 Set a tidal locking target

In `v1.155.0`, **Reduce spin difference (%)** gives the elapsed time needed to reach a chosen reduction from the starting spin offset. The dashed chart marker shows the calculated time and **Jump to target** moves to the first slider sample that reaches it. At a 2 s response, Nacre reaches the saved 95% target in about 79.84 years.

Native tests checked small reductions, targets near 100%, response scaling, and exact synchrony. Browser checks verified the marker, jump, out-of-range target, and restoration of a custom target from an offline link or paused replay. Previous forecast links open with the 90% default.

## 2026-12-02 Share a tidal locking forecast

In `v1.154.0`, setup links and files can carry an open tidal locking forecast. The saved view records the reference body, response, slider position, and open panels. A paused replay restores the forecast once its saved frame becomes available. Ordinary setups keep the existing compact format.

Native tests checked legacy archives, both archive formats, and invalid values. Edge restored forecasts from files and offline links, verified that changing a control refreshes sharing, and opened the new example from the Project page.

## 2026-12-02 Plot and export the locking forecast

In `v1.153.0`, **Forecast curves** compares the remaining spin difference, remaining heating power, and accumulated heat over five relaxation times. Clicking the plot updates the forecast slider and its readouts. The chart rescales elapsed time when the response changes. The CSV preserves signed and absolute quantities at every slider position, with body IDs and the assumed response on each row.

Native tests checked normalized endpoints and the 501-row CSV against the direct model. Edge verified chart navigation, elapsed-time rescaling, resizing, and agreement between the downloaded power and the readout. A synchronous start shows the status message and keeps CSV export available.

## 2026-12-02 Read tidal heating and torque

In `v1.152.0`, **Heating and torque** follows the spin offset in the fixed-orbit forecast. Torque falls with the signed spin offset, power falls with its square, and heat rises toward the available co-rotating spin energy. Doubling the assumed response increases power at the same spin offset while leaving the accumulated heat at that offset equal. [Forecast model](../README.md#tidal-locking-forecast)

Native tests checked SI conversions, torque direction, exact synchrony, the heat limit, and small elapsed times. Edge checked the values along the slider, response changes, and the layout at 320 px. In the demo, initial power is about 6.20 × 10¹⁸ W and total heat approaches 5.21 × 10²⁷ J.

## 2026-12-02 Forecast circular tidal locking

In `v1.151.0`, the **Tidal locking forecast** follows a body's spin under a constant time lag on a fixed, nearly circular orbit. The model uses a uniform spherical body and a user-entered Love number times lag. In the example, a response of 1 s reduces the spin difference by 90% in about 123 years as Nacre approaches its 18.69-hour orbital period. [Forecast model](../README.md#tidal-locking-forecast)

Native tests checked signed convergence, sixth-power separation scaling, inverse lag scaling, and invalid orbits. Edge checked the time slider, doubling the response, invalid inputs, and the layout at 320 px. Chrome checked the new link among all 20 Project links.

## 2026-12-02 Share tidal investigations

In `v1.150.0`, sharing a replay with **Near-side tide** selected also saves the reference body, frame pin, and open Roche panel. The view waits for the replay to regenerate so a pin ahead of the playhead and a reference created by an impact can both be restored. Project links to the saved passage at frame 426 with frame 800 pinned.

Native tests checked compact and full archives, legacy links, and invalid metadata. Edge restored the chart on file import and from an offline link at 320 px. It also recovered debris as the reference after fragmentation and confirmed that opening or closing the Roche panel refreshes the next share snapshot.

## 2026-12-02 Find fluid Roche passages

In `v1.149.0`, **Fluid Roche passages** in tidal telemetry shades saved intervals below or at the fluid estimate. It uses separation divided by the Roche distance, so the chart keeps its acceleration scale while the pass list can report the minimum ratio. The Tidal encounter demo enters at about 4.32 hours, exits at about 6.34 hours, and reaches 0.7334 times the fluid distance at frame 426.

Native tests checked interpolation, incomplete passes, gaps, and an ineligible reference. Edge verified the chart band, the jump to frame 426, both estimated times, and the existing manual distance finder at 320 px. The Earth & Moon preset produced no passes.

## 2026-12-02 Plot tidal acceleration across replay

In `v1.148.0`, **Near-side tide** in replay telemetry plots acceleration from a chosen massive reference. The demo peaks at 0.699338 m/s² on frame 426. The chart can jump to that frame, compare it with a pin, and export the series with body IDs and units. Replay reads the two exact body identities from each saved frame, so an impact leaves a gap when either one is retired.

Native tests compared the stream with the Inspector calculation and checked missing frames, overlap, and both breakup products. Edge verified the peak, pin, 961-frame CSV, and mobile-sized layout. It also checked that switching to tides preserves the reference chosen for body separation.

## 2026-12-02 Measure tides during a close pass

In `v1.147.0`, **Tidal forces** in the Orbit estimate compares the pull at the near and far surfaces with the pull at the center. The arrows show the difference in strength and direction. The **Tidal encounter** preset takes Nacre from about 1.96 times the fluid Roche distance to about 0.73 times that distance. The near-side tide rises roughly 22-fold between the start and the closest saved pass. [Tidal model](../README.md#tidal-forces)

Native tests checked the acceleration formulas, distant references, invalid pairs, and the Roche crossing. Edge checked the live readings at 320 px, swapping which body is inspected, and reopening frame 426 from a shared setup. Chrome verified the 18 Project links and the existing planet editor.

## 2026-12-02 Replay high-speed fragmentation

In `v1.146.0`, **High-speed impact** demonstrates an impact that creates a large remnant and a single debris body. The collision keeps both replay slots and gives both products fresh identities. The body list follows those identities across the event even when the body count stays the same. The impact list records how much mass goes into debris. [Impact model](../README.md#impact-outcomes)

Native tests verified mass, linear and angular momentum, material inventory, energy accounting, slow-impact mergers, and saved layouts. Edge verified the worker replay, controls at 320 px, and reopening the selected debris in the offline solver. Chrome checked all 17 Project links and the existing magnetic estimator.

## 2026-12-02 Estimate the magnetic field from a layered core

In `v1.145.0`, **Estimate from the core** uses the core's reference density, its radius fraction, and user-supplied assumptions about convection and dipole strength. The preview shows the internal RMS field and the planet's surface equatorial field. Copy the result when ready and save the body through the existing dipole settings. The trajectory solver continues to use gravity, maneuvers, and collisions. [Calculation and example](../README.md#estimate-a-dipole-from-the-core)

The Windows build passed the native tests and compiled both browser bundles. Edge verified the Project images and 16 demo links, the add and edit flows at 320 px, validation, cancel, and setup-link reload. The 532-body benchmark exported a CSV in worker and offline modes. The compact worker run recorded 16.8 ms playback p95 on desktop Edge with a mobile viewport.

The tagged commit also passed the native tests and browser build on Ubuntu. Chrome passed the demo links and the same narrow-layout estimator checks. Three desktop Chrome runs of the 532-body belt with a mobile viewport and 4× CPU throttling recorded a median playback p95 of 33.4 ms. [Ubuntu CI](https://github.com/CristianCalauz/orbit-lab/actions/runs/46948787808) · [Release benchmark](browser-benchmark.md#v11450-throttled-release-check)

The portfolio site stays private. The remaining device check needs a physical phone and can use the benchmark already on the Project page. [Phone benchmark steps](browser-benchmark.md#run-on-a-phone)

## 2026-12-01 Reuse magnetic probe curves

In `v1.144.0`, the cutaway builds its field lines once and the latitude chart reuses sampled strengths for the live and pinned distances. In the 532-body belt, an open comparison recorded zero magnetic canvas clears during steady playback. Moving the probe latitude still draws its marker, with seven sine calls per update compared with 617 previously.

The five-run medians for the open comparison were 16.8 ms for the playback frame interval p95 and 2.0 ms for the slider handler on both builds. All five sampled views had matching canvas checksums. [Browser benchmark](browser-benchmark.md#magnetic-probe-and-pinned-comparison)

## 2026-12-01 Export the pinned comparison

In `v1.143.0`, **Download comparison CSV** saves the current and pinned sweep in one file. Each of the 181 rows includes both distances, strengths, and the same current-to-pinned ratio calculation the Inspector uses. The file records the frame and marks the probe latitude. Missing strengths and unavailable ratios leave their own cells blank.

Native tests compared the row data with the dipole equation and checked a partial polar overflow. Edge verified keyboard and touch downloads at 320 px, the ratio against the Inspector, and export access from a saved setup link. The large-belt preset provides a basis for measuring playback with a magnetic comparison open.

## 2026-12-01 Share the magnetic probe and comparison

In `v1.142.0`, setup links and files capture the probe distance, latitude, cutaway side, pinned distance, and open latitude panel. The optional metadata leaves default links compact and supplies defaults for earlier setups. Changing the probe or pin closes an already captured share panel so opening it again captures the new comparison.

Native tests covered both formats, legacy defaults, and invalid distances and latitudes. Edge restored the left-side probe, pin, ratio, and open panel at replay frame 417 from a file and a link. It checked worker and offline replay, malformed pins, and the large-system file fallback.

## 2026-12-01 Quantify the pinned field comparison

In `v1.141.0`, **Current ÷ pinned strength** uses the two local samples before display rounding. It shows 1× at equal distances and 0.2963× when the pin is at two radii and the probe is at three. Both samples use the selected latitude. A valid local reading can still contribute when its full sweep exceeds the numeric range.

Edge checked the ratio at 320 px during pin replacement, keyboard and touch input, and replay. It also verified both directions of polar overflow and readings that rounded to zero. Saving the probe coordinates and pin in a shared setup would let users reopen the same comparison.

## 2026-12-01 Pin a magnetic strength sweep

In `v1.140.0`, **Pin current distance** adds a dashed gold sweep to the latitude chart. The pin is a distance in body radii, so both curves use the selected body's field. A shared linear microtesla axis spans both sweeps, and the gold marker and readout follow the probe latitude. A sweep with finite readings stays visible if the other one exceeds the numeric range.

Edge checked both curves and markers on the same scale, keyboard replacement and clearing at 320 px, and pin retention during body selection and replay. It also checked both cases where only one sweep could be plotted. A strength ratio at the probe latitude would quantify the separation between the two curves.

## 2026-12-01 Chart magnetic inclination by latitude

In `v1.139.0`, **Field by latitude** places the inclination curve below the strength sweep on the same latitude axis. The signed angle runs from −90° at the south pole through horizontal at the equator to +90° at the north pole. The ideal curve depends only on latitude. It remains visible when strength overflows, and the marker follows samples with an available reading. [MIT OpenCourseWare dipole model](https://ocw.mit.edu/courses/8-02-physics-ii-electricity-and-magnetism-spring-2007/378f66ab154c54f34f58ab72fbcf9414_ch9sourc_b_field.pdf#page=25) · [NOAA inclination convention](https://www.ncei.noaa.gov/products/geomagnetism-frequently-asked-questions)

Native tests checked the sampled angles at both poles, the equator, and midlatitudes and rejected invalid latitudes. Edge verified exact marker positions, keyboard and touch at 320 px, drawing reuse across distance and replay changes, and marker recovery after a polar overflow. A pinned strength sweep on a common scale would let users compare two distances in the Inspector.

## 2026-12-01 Export the magnetic latitude sweep

In `v1.138.0`, **Download latitude sweep CSV** saves 181 readings from 90° S to 90° N at the current probe distance. The two magnetic exports share a CSV writer, so their units, precision, and handling of unavailable readings match. The filename records the fixed distance and the file marks the current probe latitude.

Native tests checked every degree and both signs of the inclination. Edge downloaded a sweep by keyboard at 320 px and after a touch adjustment in replay. It verified that both exports produce the same row where they intersect and that an extreme surface field still exports the finite latitudes. An inclination chart would show the transition from outward through horizontal to inward across the same sweep.

## 2026-12-01 Chart the magnetic field by latitude

In `v1.137.0`, **Field strength by latitude** holds the probe distance fixed and plots strength from 90° S to 90° N. It uses a linear strength axis across the equator-to-pole range. The probe marker shows the exact selected latitude, and the chart gives the equatorial and polar strengths in text.

Edge checked the full curve, keyboard and touch input, both charts open at 320 px, and drawing reuse across replay frames. At two radii, Strata showed 3.125 µT at the equator and 6.25 µT at either pole. When a polar value exceeded the numeric range, the chart recovered after the probe moved farther out. A latitude CSV would let users compare full sweeps at multiple distances.

## 2026-12-01 Export the magnetic field profile

In `v1.136.0`, **Download field profile CSV** saves all 61 slider distances at the selected body's magnetic latitude. Each row carries the replay frame, physical distance, strength, and signed inclination. The file marks the current probe position and keeps blank readings when a sample exceeds the numeric range.

Native tests verified the distance and inclination calculations, CSV quoting, and blank samples. Edge downloaded profiles from setup and after a touch drag during replay at 320 px. It also verified that a polar surface overflow still allows valid samples farther out to be downloaded. A latitude sweep at a fixed distance would show how the field varies from pole to pole.

## 2026-12-01 Chart the magnetic field by distance

In `v1.135.0`, **Field strength by distance** graphs the dipole at the selected magnetic latitude. The logarithmic strength axis keeps the full 64-fold change readable while the labels show microteslas. The mint dot follows the probe from one to four body radii. The caption lists both endpoints in text, and the browser reuses the chart drawing when replay leaves its inputs unchanged. [MIT OpenCourseWare dipole model](https://ocw.mit.edu/courses/8-02-physics-ii-electricity-and-magnetism-spring-2007/378f66ab154c54f34f58ab72fbcf9414_ch9sourc_b_field.pdf#page=25)

Edge checked the curve, axis labels, and marker at 320 px with keyboard and touch input. The chart showed Strata's equatorial endpoints of 25 µT and 0.3906 µT, updated at both poles and 45° N, and handled an input whose surface field overflowed at the pole. A profile CSV would let users compare those readings outside the browser.

## 2026-12-01 Move the magnetic probe on the cutaway

In `v1.134.0`, pointing at either side of the cutaway sets the probe's distance and latitude. The range inputs keep their existing increments and limits. The drawing mirrors the field arrow on the left, and the keyboard sliders keep the chosen side. Pointer capture keeps a drag active when it leaves the canvas. [W3C Pointer Events](https://www.w3.org/TR/pointerevents3/#pointer-capture)

Edge verified clicks in replay, a mouse drag beyond the canvas, clamping at the surface and four radii, keyboard adjustment after a drag, and touch drag and cancellation at 320 px. A distance profile at the chosen latitude would let users compare the falloff across the probe's range.

## 2026-12-01 Show the local magnetic field direction

In `v1.133.0`, the probe draws a fixed-length arrow for the local field direction and reports inclination from the local horizontal. We chose the illustrated polarity with an inward field at the north pole and an outward field at the south pole. [MIT OpenCourseWare dipole model](https://ocw.mit.edu/courses/8-02-physics-ii-electricity-and-magnetism-spring-2007/378f66ab154c54f34f58ab72fbcf9414_ch9sourc_b_field.pdf#page=25) · [NOAA inclination convention](https://www.ncei.noaa.gov/products/geomagnetism-frequently-asked-questions)

Native tests checked the direction and inclination at the equator, poles, and 45° N. Edge verified the drawn arrow at four radii, keyboard access at 320 px, and the inclination during replay.

## 2026-12-01 Sample the field at magnetic latitudes

In `v1.132.0`, the Inspector has separate sliders for magnetic latitude and distance. The probe uses the magnitude of the ideal dipole and keeps a fixed diagram scale at every slider position. The taller cutaway fits both poles at the full four-radius range. [MIT OpenCourseWare dipole model](https://ocw.mit.edu/courses/8-02-physics-ii-electricity-and-magnetism-spring-2007/378f66ab154c54f34f58ab72fbcf9414_ch9sourc_b_field.pdf#page=25)

Native tests checked equatorial, polar, and intermediate magnitudes, symmetry, and out-of-range results. Edge verified both polar marker positions and keyboard slider endpoints at 320 px. The selected latitude carried through body selection and replay.

## 2026-12-01 Probe the equatorial field

In `v1.131.0`, the Inspector samples the illustrative dipole from one to four body radii. The probe marker runs along the equator of the cutaway and the readout includes physical distance. It starts at two radii and keeps the chosen distance across body selection and replay.

Edge verified Strata's 25 µT surface reading, 3.125 µT at two radii, and 0.3906 µT at four. The checks covered keyboard range endpoints, the marker position, the 320 px layout, replay, and a manually sized body with a dipole.

## 2026-12-01 Edit magnetic field settings

In `v1.130.0`, **Edit body → Magnetic field** loads the saved illustrative dipole and previews the strength at two radii. A layered draft also shows which dynamo inputs are present based on the core checkboxes and spin. Choosing **Unspecified** clears the dipole while retaining the layered core assumptions.

Native tests checked field validation, cancel, adding and clearing a dipole on a manually sized body, and saving layered assumptions. Edge verified the 320 px layout, Strata's 64 µT surface field and 8 µT preview, the CSV output, and setup-file reload.

## 2026-12-01 Set a body's starting orientation

In `v1.129.0`, **Starting orientation** in **Edit body** previews the surface marker and saves its starting angle. The Inspector reads the angle at the current frame in simulation coordinates. A stationary body displays the marker when selected or when it has a saved nonzero orientation.

Native tests checked negative angles, full-turn wrapping, untouched imported phases, and setup-file round trips. Edge checked the preview at 320 px, measured the stationary marker above Strata's center at 90°, and verified clockwise motion in the replay readout.

## 2026-12-01 Edit an existing body's rotation

In `v1.128.0`, **Edit body** includes spin period and direction in setup. A period of zero stops the spin. The editor preserves the exact stored angular speed when reversing a saved period and keeps the starting orientation as the initial phase.

Native tests covered invalid periods, saved slow rates, cancellation, and merger dynamics. Edge verified clockwise rotation and stopping, the 320 px layout, and a setup-file round trip. Editing Ferrum's starting spin changed the remnant's rotation at the same merger frame.

## 2026-12-01 Edit an existing body's mass

In `v1.127.0`, **Edit sizing** accepts a new mass for a body in setup. The manual mode previews mean density at the entered radius. Mixed and layered recipes use the new mass to estimate radius. The solver starts from the saved positions and velocities with an updated timeline. Planned maneuvers keep their frame indices.

Native tests verified short-period step selection, the changed lunar acceleration, and overlap rejection when a recipe expands. Edge doubled Earth's mass at its manual radius and checked the resulting density. Increasing Strata's mass eightfold doubled its estimated radius. The new recipe radius and mass survived setup export, reimport, and replay.

## 2026-12-01 Set an existing body's radius

In `v1.126.0`, **Edit sizing** opens a body's current sizing mode and lets users switch among **Set radius**, **Mixed recipe**, and **Core + mantle**. The manual input starts with the exact current radius and previews the mean density. Saving a manual radius clears the recipe and layer-specific dynamo assumptions while retaining any configured illustrative field.

Native tests checked exact radius prefill, draft switching, radius bounds, and starting overlaps. Edge verified the manual estimate and cancel workflow at 320 px, then resized Strata and reopened its saved setup. Its mass, starting coordinates, spin, and 25 µT field carried through the change. The CSV reported mean density and an unknown composition.

## 2026-12-01 Assign composition to a manually sized body

In `v1.125.0`, **Set composition** opens the recipe editor for a massive body with a manually set radius. A new mix starts with blank ingredient shares, and a new layered recipe asks for a core mass share. The editor displays the current radius alongside the recipe estimate. Saving applies the new radius to the existing body and exposes the recipe in the Inspector and CSV.

Native tests verified blank inputs, a first layered recipe, and assignment in a 532-body system. Edge checked cancellation, both radius readouts at 320 px, and Earth's first mixed recipe through the Inspector, CSV, and a setup-file round trip. The revised Earth kept its starting mass, position, velocity, and spin.

## 2026-12-01 Switch between mixed and layered recipes

In `v1.124.0`, **Recipe format** converts layers to their material shares and seeds exact two-material layers with the denser ingredient in the core. A single-material recipe starts with the same material on both sides of an equal mass split. For mixtures with more than two ingredients, the editor suggests the two largest ingredients and leaves the core share for the user to set. Both drafts stay available until the dialog closes.

Native tests checked the initial shares, invalid edits, and field settings after conversion. Edge checked CSV and radius parity for Strata, reopen through a setup file, and an explicit core share for a three-material mix. Flattening Strata kept its 25 µT illustrative field and cleared the dynamo assumptions that applied to its core.

## 2026-12-01 Edit a body's saved composition

In `v1.123.0`, **Edit composition** opens a setup dialog with the selected body's saved recipe and a live radius and density estimate. Saving updates the recipe and radius at the body's current mass and starting trajectory. The placement check uses the new radius against neighboring bodies. The next run starts with the new radius for collision detection.

Native tests checked the body ID, trajectory, magnetic settings, planned maneuvers, and overlap rejection. Edge verified Escape and focus return at 320 px, saving with another Add body draft open, correcting a rejected mixed edit, and round-tripping the revised Strata recipe and radius through a setup file.

## 2026-12-01 Reuse an existing body's material recipe

In `v1.122.0`, **Use recipe in Add body** fills the draft from a selected body's starting recipe. Mixed recipes restore each ingredient, including zeros for unused ingredients. Layered recipes restore the two materials and core mass share. The draft remains the source for the new body's orbit, spin, and magnetic settings.

Native tests covered hundredths of a percent, both recipe formats, and limits in full systems, replay, and tracer drafts. Edge exercised keyboard focus at 320 px, placed an edited quartz recipe while retaining the original body, and checked the layered copy against the preview, Inspector, and CSV.

## 2026-12-01 Preview elemental composition while building a body

In `v1.121.0`, **Elemental preview** in **Add body** updates as a mixed or layered recipe changes. The form and Inspector share the composition bar and labels. The preview uses a unit mass because the ratios depend on the recipe, so users can compare mixtures before setting the body's mass.

Edge checked a 50% iron and 50% quartz mix and a nickel core with a forsterite mantle. Both recipes produced the same displayed shares after placement and the same fractions in the CSV. The preview hid old values during invalid edits, stayed stable when only mass changed, and opened by keyboard at 320 px.

## 2026-12-01 Show elemental composition in the Inspector

In `v1.120.0`, **Elemental breakdown** shows a proportional bar and labeled percentages for the selected massive body. The Inspector keeps the material recipe alongside the elemental view. Both the breakdown and the CSV use the same material inventory and elemental masses. The panel keeps its rendered rows while replay frames have the same composition.

Edge opened the panel with the keyboard at 320 px and checked Strata's displayed shares against its CSV. Seeking across contact in both directions switched between the precursor and remnant. The unknown share appeared as 39.02% in the partial merger, a body with no recipe showed 100% unknown, and tracers hid the panel. The offline solver showed the same complete remnant breakdown.

## 2026-12-01 Export elemental composition at the playhead

In `v1.119.0`, the body CSV exports known elemental fractions and the unknown share of each massive body. The conversion uses ideal mineral formulas and abridged atomic weights. Each share uses the full mass as its denominator, so a remnant preserves how much mass came from precursors with missing recipes. [CIAAW atomic weights](https://ciaaw.org/abridged-atomic-weights.htm)

The native tests checked a layered iron and forsterite recipe and a quartz blend in a partly known remnant. Edge verified all 26 fields, the complete merger on both browser solvers, and a replay in which Silica had no recipe. The exported unknown fraction matched the Inspector's 39.02% display.

## 2026-12-01 Include body properties in the system CSV

In `v1.118.0`, the body CSV appends density and its basis, spin period and direction, and illustrative surface field strength and model. These readings share the Inspector's physical property calculations. Composition recipes supply estimated density. Manual bodies and merger remnants use their saved mass and radius.

Edge checked Strata's modeled density, 24-hour rotation, and 25 µT illustrative field. The impact test exported recipe densities, both spin directions, and Ferrum's configured 40 µT field before contact. The remnant exported its own density and rotation with an unspecified field. The tests also checked blank tracer fields and byte-identical offline output.

## 2026-12-01 Export system bodies at the playhead

In `v1.117.0`, **Download bodies CSV** captures the current simulation frame and applies the System panel's name and type filters. The export reads the saved physical state, including matches in a collapsed tracer group. The preset and frame appear in the filename, with units in the column names. CSV names are quoted, with a text prefix for formula-like names.

Edge checked all 532 bodies in a collapsed initial system, a single tracer at frame 600, export during playback, and the mass and identity of the remnant at frame 128. The offline solver reproduced the same remnant CSV. Native tests checked the column order, numeric values, and names with commas, quotes, and Unicode.

## 2026-12-01 Filter the sandbox by body type

In `v1.116.0`, **Body type** combines with the name field in **System**. The list and Inspector share one classification for stars, planets, moons, asteroids, tracers, experiment probes, and merger remnants. **Clear** resets both filters and restores the previous tracer expansion.

**Asteroids** finds the 30 massive asteroids in the large belt. **Tracers** finds its 500 massless bodies. A selected **Merger remnants** filter stays active as the playhead crosses the impact that creates Remnant 1. Edge checked the empty result before a merger, the new row at the merger frame, elastic rebound, lazy tracer rows, and offline browsing at phone widths.

## 2026-12-01 Build tracer rows on demand

In `v1.115.0`, the System panel indexes tracer names at setup and creates their buttons as they match a search or the group is expanded. The list reuses these buttons and maintains body order. Selecting a body updates the previous and current rows. A restored tracer selection highlights when its row first appears.

Across five Edge sessions per build at 4× page CPU throttling, switching to the 532-body belt with tracers collapsed took a median 78.8 ms, down from 118.3 ms. The new build starts with zero tracer rows and creates one for **Belt 500**. Edge checked full expansion, cached rows, shared selection, keyboard use, and offline search. [Body-list benchmark](browser-benchmark.md#tracer-list-setup-and-search)

## 2026-12-01 Find a body by name in the sandbox

In `v1.114.0`, **Find body by name** filters the System list as you type. It matches partial names with case ignored and opens the tracer group when it contains matches. Clearing the field restores the group's previous expansion.

The query stays active while you edit the system, change presets, or scrub through a replay. Searching for **Ferrum** in the impact demo finds it before the merger. Searching for **Remnant** finds the new body from the merger frame onward. Edge verified **Belt 500** selection by keyboard, composed and decomposed Unicode names, empty results, local playback, and the layout at 320 and 390 CSS pixels.

## 2026-12-01 Reduce trail work in the following camera

In `v1.113.0`, trail drawing reads positions in frame order after resolving a body's saved slot and lifetime. The following camera shares one set of saved origins across trails and skips the followed body's collapsed trail. The path drawing code opens a fresh segment when a valid camera basis returns.

Five 532-body Edge runs per build started from frame 600 with the camera following Giant. At 4× page CPU throttling, the median display frame interval p95 fell from 33.4 to 16.8 ms. The median playhead callback was 6.0 ms in both builds. At frame 600, the browser drew 300 trail segments, down from 600. Native tests checked lifetime bounds across a merger. Edge matched the pixels across 17 views and verified rotating camera links and offline replay. [Late-replay benchmark](browser-benchmark.md#late-replay-with-the-following-camera)

## 2026-12-01 Draw telemetry when the chart is in view

In `v1.112.0`, viewport observation defers telemetry canvas drawing until the chart comes into view. Live values, pins, and CSV data continue to track the replay. The chart renders the current frame and metric when it appears, including during paused replay.

Across five 532-body Edge runs per build at 4× page CPU throttling, median offscreen cursor paints during the three-second sample fell from 81 to zero. The median display frame interval p95 fell from 66.6 to 33.3 ms, with wide variation across runs. Edge verified scrolling in and out, offscreen metric updates and CSV, paused and resized charts, chart seeking, and the browser fallback. [Telemetry benchmark](browser-benchmark.md#offscreen-telemetry-drawing)

## 2026-12-01 Cache the orbit grid during replay

In `v1.111.0`, the orbit renderer keeps the grid and scale bar on their own canvas until the dimensions, pixel ratio, or view scale change. An early version copied a cached bitmap into each playback frame. The separate layer lets the browser composite the grid, bodies, and trails directly.

Across five 532-body Edge runs per build at 4× page CPU throttling, median grid paints during the three-second sample fell from 75 to zero. Median display frame interval p95 fell from 66.7 to 33.4 ms, with substantial variation across individual runs.

Edge verified layer alignment across 12 setup, replay, camera, zoom, and resize states, including fractional pixel ratios. In the composited comparisons, fewer than 0.4% of pixels changed in any state and the largest color channel change was 3 out of 255. The tests also covered body selection, the rotating camera after mergers, shared replay links, and the offline solver. [Grid benchmark](browser-benchmark.md#orbit-grid-reuse)

## 2026-12-01 Keep replay time under browser load

In `v1.110.0`, the sandbox advances its timeline using elapsed foreground time in 33 ms steps. The playhead can catch up in one display frame after a brief stall. Waiting for solver data, pausing, and leaving the tab reset the clock so the timeline starts fresh when playback can resume.

With seven injected 175 ms main-thread stalls during each 532-body replay sample, median advance rose from 19.6 to 30.5 saved frames per second. The median display interval p95 stayed at 149.9 ms. Native checks covered all three speeds, the available frame limit, and the final frame. Edge checked catch-up, pause, tab visibility, and offline replay. [Playback benchmark](browser-benchmark.md#playback-under-main-thread-stalls)

## 2026-12-01 Reduce browser layout work during replay

In `v1.109.0`, playback uses the orbit and telemetry canvas dimensions supplied by resize notifications. When the CSS size changes, both plots redraw even with playback paused. The view also skips setting attributes, visibility flags, and select values that already match the current state.

Across three 532-body runs per build with 4× page CPU throttling, the median number of canvas size reads during the three-second sample fell from 356 to zero. Median display frame interval p95 was about 33 ms on both builds. Edge checked body selection and telemetry seeking after CSS-only resizing, window resizing without `ResizeObserver`, and the offline benchmark. Physical phone measurements are still pending. [Layout benchmark results](browser-benchmark.md#canvas-layout-reads-during-playback)

## 2026-12-01 Run the browser benchmark on a device

In `v1.108.0`, **Run the browser benchmark** opens the 532-body preset from the Project page. The panel measures startup and three seconds of playback after the replay is ready. Each CSV records the viewport, browser, solver timing when available, and replay buffer size with the measured results.

Edge checked the exported metrics at 320 and 390 CSS pixels, along with cancellation, backgrounding, replay control changes, and the offline solver. The 320-pixel check exposed a grid overflow during playback. Bounding the simulation column to its available width kept the viewport stable across repeat runs. The next performance check is to collect repeat runs on a physical phone and compare startup and playback frame intervals with the emulated profiles. [Device benchmark guide](browser-benchmark.md#run-on-a-phone)

## 2026-12-01 Show stacked tolerance outcomes by solver

In `v1.107.0`, each tolerance in the solver comparison has a stacked bar for **Both within**, **Disagree**, and **Both above**. The segment widths use the measured interval counts. The table shows the exact counts and the number of saved intervals.

In the four-orbit example, the 120/240-step RK4 bar at the 2 million km tolerance shows 31 intervals within for both, 244 where they disagree, and 205 above for both. Edge verified all 12 bars against the raw replays, including zero-length segments, an all-within run, and an edited run length. It also checked mobile layout, offline links, and CSV exports.

The large-belt benchmark now accepts a mobile viewport and a CPU throttling rate. Across three fresh runs per profile, the emulated mobile viewport's median first playback frame rose from 85.8 ms at 1× to 386.1 ms at 4×. Its median p95 display frame interval rose from 16.7 ms to 150.0 ms. The next performance check is to measure playback on a physical phone. [Benchmark results](browser-benchmark.md#mobile-viewport-and-cpu-throttling)

## 2026-12-01 Count intervals where both replays meet tolerance

In `v1.106.0`, **Both within** shows the number of saved intervals where both replays meet each tolerance. These counts complete the interval totals alongside **Both above** and disagreement. The solver CSV appends the two new counts after its existing fields.

In the four-orbit example, both 480/960-step RK4 replays meet both tolerances in all 480 intervals. Their work is 7,680 and 15,360 evaluations against a cap of 3,840. Native tests checked the counts directly from the raw replays, including an error exactly equal to the tolerance. Edge verified all six pairs, the CSV totals, offline links, and mobile layout. A follow-up could show all three outcomes together in a stacked bar.

## 2026-12-01 Count shared tolerance exceedances

In `v1.105.0`, each solver pair shows how many saved intervals both runs spend above each tolerance. The combined solver CSV appends these two counts after the existing fields. The calculation uses each run's measured exposure and the intervals where their tolerance outcomes differ.

For the four-orbit 120/240 pair at the 2 million km tolerance, both Leapfrog replays are above for 465 of 480 intervals. Both RK4 replays are above for 205. Native tests counted the shared intervals directly from the raw replays. Edge checked both tolerances for all six pairs, edited limits, offline re-exports, and mobile layout. A follow-up could show how many intervals both runs stay within each tolerance.

## 2026-12-01 Export the replay solver comparison

In `v1.104.0`, **Download solver CSV** saves the three resolution pairs for each solver under the same tolerances and force cap. Each row includes work, disagreement counts, and a link back to that solver and pair at the saved playhead. The combined report uses the existing resolution CSV fields.

Native tests checked the shared header, cap values, and links for both solvers. Edge matched all six rows against the raw replays and reproduced identical reports from every exported link offline. It also checked the maximum 64-bit cap and zero-disagreement rows at the final frame with the cap cleared. A follow-up could show how many intervals both runs spend above each tolerance.

## 2026-12-01 Compare replay work and disagreement by solver

In `v1.103.0`, the replay shows Leapfrog and RK4 side by side at the same eccentricity, horizon, error component, tolerances, and force cap. The table reuses both solver sweeps already in memory. Selecting a pair opens its detailed tolerance tracks at the current frame.

At a cap of 3,840 evaluations in the four-orbit example, both replays fit in two Leapfrog pairs and one RK4 pair. The 960-step Leapfrog replay uses 3,841 evaluations, including the initial force evaluation. Edge checked all six cells against raw replay counts, verified cap equality and edits, and reopened the selected solver pair offline. A follow-up could export all six rows in a single report.

## 2026-12-01 Export the replay resolution comparison

In `v1.102.0`, **Download resolution CSV** records one row for each of the three pairs with both tolerance counts, both force-evaluation totals, and cap status. Each row has a replay link that restores its pair at the saved frame. The table and export use the same cap classification and measured counts.

Native tests checked both solvers, exact cap fits, the maximum 64-bit cap, and zero-disagreement rows with no cap. Edge matched the three rows to the raw replay data, checked edited tolerances and solver settings, and reproduced the same file from each exported link offline. A follow-up could compare how the two solvers trade work for agreement at the same cap.

## 2026-12-01 Mark resolution pairs against the force cap

In `v1.101.0`, the resolution table marks how many replays in each pair fit the current force cap. A replay that uses exactly the cap fits. Editing the cap updates the labels in place and keeps the current pair, playhead, and measured windows.

At 3,840 evaluations in the four-orbit RK4 example, both 120/240 replays fit, only the 240-step replay fits in the 240/480 pair, and both 480/960 replays are over. Edge checked equality, cleared and invalid caps, the cap curve control, Leapfrog's initial evaluation, and an edited cap reopened offline. A follow-up could export the resolution table with its work and cap status.

## 2026-12-01 Show force evaluations for each resolution pair

In `v1.100.0`, the resolution table lists the force evaluations for each trajectory alongside its disagreement totals. It uses the same counts as the replay readout for the selected solver and run length.

In the four-orbit RK4 example, the 120/240 pair uses 1,920 and 3,840 evaluations, respectively. The 480/960 pair shows zero disagreements at both tolerances and uses 7,680 and 15,360 evaluations. Edge checked both solvers, run-length changes, the replay readout, and five-digit counts at 320 px. A follow-up could mark which replays fit the current force cap.

## 2026-12-01 Compare tolerance disagreements by resolution

In `v1.99.0`, the replay shows the number and share of saved intervals where each step-size pair disagrees. It measures the existing four trajectories once per tolerance change and reuses the counts when selecting a pair. The selected pair opens at the current playhead with the same tolerances.

In the four-orbit RK4 example, the 120/240, 240/480, and 480/960 pairs disagree on 244, 207, and 0 of 480 intervals at 2 million km. At 1 million km, the counts are 169, 295, and 0. Native tests counted differences directly from replay samples for both solvers. Edge checked every row against the raw CSV, plus keyboard selection, edited settings, offline links, and the mobile layout. A follow-up could pair the interval counts with the force evaluations each resolution needs.

## 2026-12-01 Export replay tolerance disagreements

In `v1.98.0`, **Download disagreements CSV** exports one row per highlighted window. Each row records both tolerance values, both step counts, which run alone exceeded the limit, and the duration in intervals and days. The start and exclusive end each have a link that restores the comparison at the saved frame.

The four-orbit RK4 example exports nine primary windows and seven comparison windows. Native tests checked the durations and boundary links, including a window ending at the final frame. Edge verified all rows against the raw replay export and reproduced identical files from the exported links offline. It also checked edited tolerances, agreeing tracks, and the mobile layout. A follow-up could compare how disagreement changes as the selected resolution increases.

## 2026-12-01 Highlight tolerance disagreements between replay steps

In `v1.97.0`, purple bands on the aligned replay charts mark intervals when only one trajectory is above tolerance. The summary counts these intervals for each limit. A boundary table identifies the run above tolerance and lets readers jump to either end of each window. The final saved frame can close a window. A crossing at that frame alone contributes zero intervals.

The four-orbit RK4 replay disagrees on 244 of 480 intervals at 2 million km and 169 at 1 million km. At 2 million km, the half-step trajectory alone is above for two of those intervals. At 1 million km, it is alone above for one. Native tests and Edge checked the windows against the raw replay. Edge also checked the chart bands, keyboard navigation, offline links, and layout at 320 px. A follow-up could export the windows and their boundary links.

## 2026-12-01 Compare crossings at the selected and half step

In `v1.96.0`, **Compare half-step replay** shows the same two tolerances on the finer trajectory. Both charts share the elapsed-time axis and playhead. With the comparison open, the CSV includes both trajectories and identifies each row by its step count. Replay and CSV links restore the comparison and exact frame.

In the four-orbit RK4 example, increasing from 120 to 240 steps per orbit reduces the time above 2 million km from 447 to 207 of 480 saved intervals. Time above 1 million km falls from 462 to 295. Native tests checked each trajectory's exact events and export. Edge matched both tracks against the raw replay, reopened a combined CSV link offline, and checked mobile layout. A follow-up could highlight the intervals where the two trajectories disagree about a tolerance.

## 2026-12-01 Export both replay crossing tracks

In `v1.95.0`, **Download crossings CSV** records each excursion on the selected-step replay. The report includes both tolerances, duration in intervals and days, and the signed errors and setup links for each crossing and return. Open excursions keep their return fields blank.

The saved four-orbit RK4 replay exports five primary and three comparison excursions. Two remain above their tolerance at the last frame. Native tests checked the exact data and setup URLs for every event. Edge verified edited settings, one-track and empty states, mobile layout, and a return link that reproduced the same CSV offline. A follow-up could compare these excursions between the selected and half-step trajectories.

## 2026-12-01 Show both tolerance crossings on a replay

In `v1.94.0`, selecting a changed case opens **Replay tolerance crossings**. The tracks use the same selected-step trajectory and playhead. Each crossing or return can jump to its saved frame, and shared links carry both limits and the playhead.

For the four-orbit RK4 example at 120 steps per orbit, the 1 million km radial tolerance is first crossed at frame 15 and the 2 million km tolerance at frame 25. The replay spends 462 and 447 of 480 intervals above those limits respectively. Native tests checked exact crossing and return frames against the saved trajectory. Edge matched both tracks to the replay CSV and verified keyboard jumps, offline links, edited settings, and mobile layout. A follow-up could export the crossing and return rows from both tracks.

## 2026-12-01 Export cases that change cap status

In `v1.93.0`, **Download changed cases CSV** records the rows visible at the shared work cap. Each row includes both tolerances, their cap statuses, and the exact evaluations for available fits. Its setup query selects the case and preserves the comparison. For shorter runs, the query clips the current playhead to the last frame.

The saved radial example downloads three rows at 3,840 evaluations. The case that loses its fit has a blank comparison work cell. At the largest supported cap, that is the only remaining change. Native tests checked both work counts and setup queries against the standalone comparisons. Edge verified swapped tolerances, fractional limits, offline downloads, empty states, and mobile layout. A follow-up could show both tolerance crossings on the selected case's replay.

## 2026-12-01 Identify cases that change cap status

In `v1.92.0`, **Cases that change cap status** pairs results by solver, eccentricity, and run length. It lists the cases that move between within cap, over cap, and no tested fit when the tolerance changes. The list updates with the common cap. Selecting a solver opens that case at the primary tolerance and retains the comparison settings.

At 3,840 evaluations, tightening the radial tolerance from 2 million to 1 million km changes three cases. Four-orbit Leapfrog at eccentricity 0.6 rises from 1,921 to 3,841 evaluations, and four-orbit RK4 at 0.8 rises from 3,840 to 7,680. One-orbit Leapfrog at 0.8 loses its tested fit. Native tests paired reordered cases and checked cap boundaries against both standalone reports. Edge verified the status list, keyboard inspection, offline links, and mobile layout. A follow-up could export the changed cases with both tolerances and work counts.

## 2026-12-01 Compare work-cap curves across two tolerances

In `v1.91.0`, **Comparison tolerance** adds a second curve to **Fits within each work cap**. Both curves use the same component, share targets, and work cap. Either exact-cap table can update the linked planners. Setup links and primary threshold CSV queries preserve both tolerances.

In the radial example at 3,840 evaluations, 20 of 24 cases are within cap at a 2 million km tolerance and 17 are within cap at 1 million km. At 15,360 the totals reach 22 and 21 respectively. Native tests checked inclusive thresholds and the tighter tolerance's counts. Edge compared both tables with standalone CSV exports and checked keyboard controls, offline replays, empty curves, and mobile layout. A follow-up could identify the individual cases that change cap status between tolerances.

## 2026-12-01 Export the exact cap thresholds

In `v1.90.0`, **Download thresholds CSV** writes one row per step in **Fits within each work cap**. The row records the per-solver counts, cases over the cap, and cases without a tested fit, together with the comparison settings. The `comparison_force_cap` column keeps the cap at export. The `setup_query` applies the row's threshold while retaining the experiment and replay frame.

The radial example exports 11 thresholds, with separate rows at 3,840 and 3,841 evaluations. Native tests compared each row and setup query against the model, including blank and full-range caps. Edge checked the visible table and complete report, fractional inputs, offline setup links, and the disabled download when no tested fit exists. A follow-up could compare how the thresholds shift across two error tolerances.

## 2026-12-01 Chart how fits accumulate across work caps

In `v1.89.0`, **Fits within each work cap** steps up at each distinct minimum cost for the stricter target. A single step includes all fits at the same cost. **Exact caps** shows each solver's cumulative count and the number of fits still over the cap. Selecting a cap updates the linked planners and preserves the replay frame.

The radial example has 11 distinct thresholds. At 3,840 evaluations, 20 of 24 cases are within cap. One more evaluation admits a Leapfrog fit. At 15,360, all 22 available fits are within cap and two cases have no tested fit. Native tests checked each exact threshold and the evaluation immediately below it. Edge matched the table against the full CSV and checked linked controls, offline links, empty states, and mobile layout. A follow-up could export the exact cap thresholds with the active comparison settings.

## 2026-12-01 Export the cases behind cap totals

In `v1.88.0`, **Download cases CSV** exports each case in the open work-cap list. The table and export use the same selection across all eccentricities and run lengths. The CSV keeps the full report's columns, and replay links for available fits restore the list's cap status, solver scope, and comparison cap.

At 3,840 evaluations the over-cap export includes the Leapfrog margin of −1 and the RK4 margin of −11,520. At 3,841, only RK4 remains in that download, with a margin of −11,519. The missing-fit list can export with a blank cap. Edge checked the eight available count downloads against the full CSV and verified exact replay frames, offline exports, and empty lists. A follow-up could plot how the overall totals change at each cap where a stricter fit becomes affordable.

## 2026-12-01 Open the cases behind cap totals

In `v1.87.0`, each positive work-cap count opens the matching solver cases across the full grid. The list shows the run length, eccentricity, stricter work, and cap margin. Each case opens its baseline and stricter comparison with the existing cap and targets. The list updates with the cap and has its own saved setup link.

At a cap of 3,840 evaluations, the over-cap list shows two eight-orbit fits. Leapfrog at eccentricity 0.6 needs one more evaluation, and RK4 at 0.8 needs 11,520 more. At 3,841 only RK4 remains. Edge compared all eight available count actions with the full CSV and checked keyboard focus, cap edits, chart controls, offline links, and mobile layout. A follow-up could export the cases behind the selected count.

## 2026-12-01 Summarize cap status across all runs

In `v1.86.0`, **Work cap across all runs** summarizes the full 24-case grid. It counts stricter fits within the cap, fits over the cap, and cases with no tested fit for each solver. Exact-cap matches count as within the cap. With the cap cleared, the summary still reports missing fits. Changing the chart slice, filter, or measure leaves the overall counts intact.

For the radial comparison from 100% to 50%, a cap of 3,840 evaluations puts 20 results within the cap, two above it, and two without a stricter fit. Leapfrog accounts for nine, one, and two respectively, while RK4 accounts for eleven, one, and zero. Increasing the cap to 3,841 moves one Leapfrog result within it. Native tests checked individual counts at five cap settings. Edge checked the summary against the full CSV, linked cap inputs, saved links, offline behavior, and mobile layout. A follow-up could link each total to the matching cases across all runs.

## 2026-12-01 Export visible solver results

In `v1.85.0`, **Download visible results CSV** exports exactly the matching solver cells in the current comparison view. It carries the cap report's columns, with blank cap and margin fields when the missing-fit filter runs without a cap. Replay links restore the selected view, measure, filter, and cap. The original exports retain their scopes.

The eight-orbit over-cap example at 3,840 evaluations exports two rows, with margins of −1 for Leapfrog at eccentricity 0.6 and −11,520 for RK4 at 0.8. At 3,841 the export contains only the RK4 row. Native tests checked the selected solver cells and blank-cap replay. Edge verified seven filtered replay links, both views, empty results, the complete downloads, and mobile and offline behavior. A follow-up could summarize cap status across the whole grid.

## 2026-12-01 Filter solver results by the stricter work cap

In `v1.84.0`, **Stricter fit** filters the overview chart and table per solver. Equality counts as within the cap. Cases with no tested fit can be shown without a cap. Selecting a row with one matching solver opens that solver's detailed comparison. Saved links retain the filter, and exports continue to cover their named scopes.

At a cap of 3,840 evaluations and a stricter target of 50%, the eight-orbit overview has two over-cap fits. Leapfrog at eccentricity 0.6 needs one more evaluation, while RK4 at eccentricity 0.8 needs 11,520 more. Raising the cap to 3,841 removes the Leapfrog result from the over-cap view. Native tests checked the classification boundaries. Edge verified mixed rows, no matches, blank caps, saved links, and offline downloads. A follow-up could offer a CSV of the visible results for targeted analysis.

## 2026-12-01 Export the work-cap comparison

In `v1.83.0`, a valid cap enables **Download cap comparison CSV**. The report retains all 24 decisions and adds the cap, the signed stricter margin, and its status. A report replay restores the comparison cap, so an over-cap trajectory still shows its original shortfall when opened. The ordinary exports continue to record their measured replay caps.

At a cap of 3,840 evaluations, the eight-orbit RK4 fit at eccentricity 0.8 exports a margin of −11,520. Leapfrog at eccentricity 0.6 exports −1, which becomes zero at a cap of 3,841. A missing stricter fit leaves the margin cell empty. Native tests checked every value at three caps, including the largest supported integer. Edge reopened all 46 available replays, checked both views, and verified the offline report and mobile controls. A follow-up could filter the comparison by cap status.

## 2026-12-01 Compare stricter fits against the work cap

In `v1.82.0`, the share-cost planner shows the current cap minus the stricter fit's required evaluations. The detailed comparison and both overview tables display the same exact margin. The local cap input is linked to the other work planners, and clicking a replay updates all three inputs. The CSV keeps the measured fits and replay caps.

With a cap of 3,840 evaluations and targets of 100% and 50%, the eccentricity 0.8 RK4 run is exactly at the cap for four orbits and 11,520 evaluations short for eight. Over eight orbits at eccentricity 0.6, Leapfrog needs 3,841 evaluations, a shortfall of one. Native tests checked signed margins and the largest supported cap. Edge verified linked inputs, blank and invalid caps, exact replays, the offline CSV, and the mobile layout. A follow-up could offer a cap-specific export for these margins.

## 2026-12-01 Export percentage increases in solver work

In `v1.81.0`, each share-cost CSV adds `force_evaluation_increase_percent` after the replay fields. The exporter uses the same baseline denominator as the chart and writes enough digits to recover the calculated value. Equal work produces a numeric zero. When either fit is missing, the percentage cell is empty.

In the 100% to 50% radial example at eccentricity 0.8, the Leapfrog one-orbit row carries the unrounded value of `100 × 840 / 121`, which the chart displays as 694.21%. The RK4 eight-orbit row exports 300, and the two longer Leapfrog rows leave the percentage empty. Native tests verified the schema, values, and consistent slices. Edge checked all four exports, 46 replay links, and the offline download. A follow-up could show how each stricter fit compares with the current work cap.

## 2026-12-01 Chart percentage increases for every comparison

In `v1.80.0`, **Measure** switches the comparison chart and table between extra evaluations and percentage increase. It stays in sync with **Rank by** in the highlights. Both dimensions use the same baseline denominator. The chart and table distinguish zero from a missing fit, and saved chart links keep the measure and dimension. CSVs retain the exact evaluation counts.

At eccentricity 0.8 and a 2 million km radial tolerance, tightening from 100% to 50% increases RK4's work by 100% over one and four orbits and 300% over eight. Leapfrog's one-orbit increase is about 694.21%, with the stricter fit missing over four and eight orbits. Native tests checked the denominator, zero, and missing fit. Edge checked both chart views against the full CSV, saved links, offline behavior, and mobile layout. A follow-up could include the calculated percentage directly in the exports.

## 2026-12-01 Rank work increases relative to baseline

In `v1.79.0`, **Rank by** switches the highlights between added evaluations and percentage increase. The percentage uses the baseline work as its denominator. The ranking compares integer ratios before rounding the displayed percentage, so exact ties retain every case. Each relative result shows both evaluation counts, and the saved link restores the ranking.

With a 2 million km radial tolerance and targets of 100% and 50%, Leapfrog's largest percentage increase is about 694.21% at eccentricity 0.8 over one orbit, from 121 to 961 evaluations. Its largest absolute increase is 2,880 evaluations at eccentricity 0.6 over eight orbits. RK4's relative maximum is 300%, from 3,840 to 15,360 evaluations at eccentricity 0.8 over eight orbits. Native tests covered equal ratios with different work counts. Edge checked both rankings against the CSV and verified saved links, detailed replays, offline behavior, and mobile layout. A follow-up could show the percentage increase for every row in the comparison chart.

## 2026-12-01 Highlight the largest increases and missing fits

In `v1.78.0`, the Accuracy lab summarizes all 24 decisions for the current target pair. Each solver lists its largest positive increase and any ties. The summary also distinguishes a baseline-only fit from a case where both targets miss. Selecting a highlight opens its shape, run length, and solver in the detailed comparison, with the target pair and current cap preserved.

With a 2 million km radial tolerance and targets of 100% and 50%, the largest Leapfrog increase is 2,880 evaluations at eccentricity 0.6 over eight orbits. RK4's largest increase is 11,520 at eccentricity 0.8 over eight orbits. Leapfrog misses the stricter target at eccentricity 0.8 over four and eight orbits. Native tests covered ties, zero work, and missing fits. Edge matched the highlights to the full CSV and verified the detailed comparisons, offline behavior, and mobile layout. A follow-up could compare increases relative to the baseline work.

## 2026-12-01 Export the complete share-cost comparison

In `v1.77.0`, either added-work view can export all 24 eccentricity, run-length, and solver decisions for the same target pair. The export uses the measured decisions already shown in the tables and orders them by orbit count, eccentricity, and solver. Selecting an orbit count, shape, or replay leaves the complete export unchanged. Available fits retain the sampled interval counts and link directly to their detailed comparison.

With a 2 million km radial tolerance and targets of 100% and 50%, 22 of the 24 rows have both fits. Leapfrog at eccentricity 0.8 over four and eight orbits has a baseline fit only. Native tests matched the complete export to the individual run-length groups, including at the exact 11-of-960 threshold. Edge checked all 46 available replay links, repeated the export offline, and verified the mobile layout. A follow-up could surface the largest work increases and the missing fits for a chosen pair.

## 2026-12-01 Compare the added work across run lengths

In `v1.76.0`, **Compare by** switches the added-work chart and table between eccentricity and run length. Both views and the detailed comparison use the same measured decisions. Selecting an orbit count opens its detail and clamps the playhead if the shorter run ends before the current frame. The run-length CSV captures both solvers at all three lengths and keeps the selected eccentricity and target pair.

At eccentricity 0.8 with a 2 million km radial tolerance, tightening the target from 100% to 50% adds 480 RK4 evaluations after one orbit, 1,920 after four, and 11,520 after eight. Leapfrog needs 840 extra evaluations over one orbit and has no tested fit at the stricter target for the longer runs. Native tests checked the decisions and exact exported replays against the detailed comparison. Edge verified both views, all ten available replay links in the example, offline export, and the narrow layout. A follow-up could combine all tested eccentricities and run lengths in one export.

## 2026-12-01 Compare the added work across eccentricities

In `v1.75.0`, the Accuracy lab compares the cost of tightening the same share target across all four tested eccentricities. Each solver gets a bar for extra work, a dot for zero, or a dash for a missing fit. Both tables use the same measured runs and target decisions. Selecting an eccentricity opens its detailed comparison at the same replay time, and the run-length selector updates both views.

Over eight orbits with a 2 million km radial tolerance, tightening from 100% to 50% adds no work for either solver at eccentricities 0 and 0.3. At 0.6, Leapfrog needs 2,880 extra evaluations. At 0.8, RK4 needs 11,520 extra evaluations and Leapfrog has no tested fit for the stricter target. Native tests matched the sweep to the single-target planner at all three run lengths. Edge checked the eight export rows, all 15 available replay links in the example, offline export, and the narrow layout. A follow-up could compare the added work across the three run lengths in one view.

## 2026-12-01 Compare the cost of tightening a share target

In `v1.74.0`, the Accuracy lab compares a baseline share target with a stricter one. Both use the same eccentricity, run length, component, and tolerance. It selects the least tested work at each target and subtracts the two work counts when both qualify. Selecting a fit applies its target and cap to the replay while preserving the pair. CSV links carry the exact targets, saved interval counts, and replay settings.

Over eight orbits at eccentricity 0.8 with a 2 million km radial tolerance, tightening the target from 50% to 1% raises RK4's required work from 15,360 to 30,720 evaluations. Leapfrog has no tested fit at either target. Changing the baseline to 100% makes a 961-evaluation Leapfrog run available. Native tests checked missing fits, equal targets, and the exact 11-of-960 interval boundary. Edge checked both replay columns, saved links, offline CSV, and the narrow layout. A follow-up could compare the added work across eccentricities.

## 2026-12-01 Chart required work by share target

In `v1.73.0`, **Compare by** switches the work and share chart between a force cap and a share target. The share-target view orders the same strict improvements from the strictest tested target to the most permissive. Every step includes its exact sampled threshold. The current-target summary shows the required work or when no tested fit exists, and each table button applies the threshold and cap before opening the replay. Setup and CSV links retain the view.

Over eight orbits at eccentricity 0.8 with a 2 million km radial tolerance, RK4 meets a 50% share target in 15,360 evaluations. That run spends 11 of 960 intervals above tolerance, so a target just below that fraction requires 30,720 evaluations. Leapfrog's strictest tested fit uses 7,681 evaluations and spends 817 of 960 intervals above tolerance. Native tests checked both sides of the thresholds at all tested shapes and lengths. Edge verified both chart views, exact replay links, offline CSV, and the narrow layout. A follow-up could compare the extra work between two chosen share targets.

## 2026-12-01 Compare required caps across eccentricities

In `v1.72.0`, the Kepler planner shows how eccentricity changes the minimum tested work for the same share target and error tolerance. The run-length selector updates the replay and both work charts together. Both charts reuse the same measured runs and required-cap decisions. The CSV includes all 24 results and restores each row's eccentricity, run length, cap, and replay frame.

Over eight orbits with a 2 million km radial tolerance and a 50% share target, RK4 needs 3,840 evaluations for eccentricities 0, 0.3, and 0.6. At 0.8 it needs 15,360. Leapfrog needs 3,841 evaluations at 0.6, one more than the example cap, and has no tested fit at 0.8. Native tests matched the new comparison to the single-length planner at four share targets. Edge opened all 24 replays and verified the offline export and narrow layout. A follow-up could trace the exact share thresholds where required work changes for each solver.

## 2026-12-01 Find required caps across run lengths

In `v1.71.0`, the Kepler planner finds the minimum tested force cap that meets the selected share target at one, four, and eight orbits. The chart marks the current cap when it is in range. Each qualifying result applies its required cap and opens its first crossing or peak error. When all tested resolutions miss the target, the diagnostic uses the smallest measured share, with ties favoring less work, and keeps the current cap. The CSV preserves the exact interval counts and replay settings.

At eccentricity 0.8 with a 2 million km radial tolerance and a 50% target, RK4 needs 960, 3,840, and 15,360 evaluations. Leapfrog meets the target only at one orbit. At eight orbits, RK4's 15,360-evaluation run spends 11 of 960 intervals above tolerance. Setting the target just below that fraction raises the required cap to 30,720. Native tests checked every resolution against standalone runs. Edge verified the replay links, offline CSV, and narrow layout. A follow-up could compare required caps across eccentricities at each run length.

## 2026-12-01 Chart minimum share across work caps

In `v1.70.0`, the Kepler planner shows how each solver's smallest measured share above tolerance changes as the force cap grows. For each tested run length, it retains the first affordable run and each strict improvement, with ties favoring less work. The chart displays the selected share target and cap. Each row applies the exact pair of values and opens its replay, and its CSV retains the sampled interval count.

At eccentricity 0.8 over eight orbits with a 2 million km radial tolerance, RK4 spends 918 of 960 intervals above tolerance at 3,840 evaluations, 11 at 15,360, and zero at 30,720. Leapfrog's smallest tested share is 817 of 960 intervals at 7,681 evaluations. Native tests compared the curves to exhaustive scans at and around the tested work counts. Edge verified both limits, both replay columns, the linked run-length selector, and the offline CSV. A follow-up could show the first cap meeting a share target for all three run lengths together.

## 2026-12-01 Chart longest fits across share targets

In `v1.69.0`, the Kepler planner finds the smallest affordable share for each tested run length. It keeps a threshold only if that length becomes the longest fit at that percentage. The chart and table reuse the detailed planner's measured shares. Each button and CSV link applies the exact percentage and opens the least-work fit at that transition.

At eccentricity 0.8 with a 2 million km radial tolerance and a cap of 3,840 evaluations, RK4 reaches four orbits at 43.125% and eight at 95.625%. Leapfrog reaches four at 91.250% and eight at about 97.917%. Native tests checked the exact boundaries and plateaus across the four eccentricities, including tied zero-share transitions. Edge restored every replay, reproduced the CSV offline, and verified the narrow layout. A follow-up could show how these thresholds move as the force cap changes.

## 2026-12-01 Compare longest share fits across eccentricities

In `v1.68.0`, the Kepler planner applies the same error tolerance, percentage target, and force cap to every tested eccentricity. The overview and detailed table share the same decisions. The measured trajectories and shares are reused when the cap, target, or active eccentricity changes. Each bar uses the longest qualifying run and opens its first crossing or peak from the table. The CSV retains the exact measured intervals and distinguishes a missing fit.

With a 2 million km radial tolerance, a 50% target, and a 3,840-evaluation cap, both solvers fit eight orbits at eccentricities 0 and 0.3. At 0.6 the longest fits are four orbits for leapfrog and eight for RK4. At 0.8 they are one and four. Native tests compared each fit to the detailed decisions and checked the exact cap and share boundaries. Edge restored every replay and reproduced the export offline. A follow-up could compare how those longest fits change as the share target becomes stricter.

## 2026-12-01 Compare run lengths under a share target and work cap

In `v1.67.0`, the Kepler planner compares 1, 4, and 8 orbits under one percentage target, error tolerance, and force cap. For each solver and length it selects the cheapest tested run meeting both limits. When every affordable run misses the target, it shows the smallest share it found under the cap. When the cap covers no candidate, it shows the cheapest tested run with an explicit work-cap label. The chart marks the share target and omits bars for runs above the work cap.

At eccentricity 0.8 with a 2 million km radial tolerance, a 50% target, and a cap of 3,840 evaluations, leapfrog fits one orbit and RK4 fits four. RK4 spends 207 of 480 intervals above tolerance on the four-orbit fit. Reducing the cap to 3,839 cuts RK4's longest fit to one orbit. Native tests checked all four resolutions across the three lengths. Edge verified the cap and share boundaries, both replay columns, and offline export. A follow-up could compare the longest fits across eccentricities for the same limits.

## 2026-12-01 Plan the cheapest run for a share target

In `v1.66.0`, the Kepler planner measures every tested resolution at the selected error tolerance and run length. For each solver and eccentricity, it selects the least work at or below the maximum share above tolerance. If all runs miss the target, it shows the smallest measured share and favors less work on a tie. The optional force cap flags choices whose work exceeds it. The saved link and CSV carry the percentage target, exact interval counts, and replay frame.

At eccentricity 0.8 over four orbits with a 2 million km radial tolerance, RK4 meets a 50% target at 3,840 evaluations with 207 of 480 intervals above tolerance. Its 43.125% share also meets that exact target. At 43.124%, the recommendation moves to 7,680 evaluations. Leapfrog's closest tested result uses 3,841 evaluations and spends 362 intervals above tolerance. Native tests checked the choices against all four standalone resolutions. Edge tested both replay columns, fractional threshold changes, the cap indicator, and offline export. A follow-up could compare which tested run lengths can meet a shared percentage target and work cap.

## 2026-12-01 Compare time above tolerance across work caps

In `v1.65.0`, the Kepler planner traces the share of each selected run above tolerance as the work cap increases. It tests the exact evaluation counts of the available resolutions and keeps a breakpoint whenever the planner's selection changes. Between breakpoints, the same run and its measured duration apply. Each table button and CSV link applies the inclusive cap and opens the first crossing or the peak error.

At eccentricity 0.8 over four orbits with a 2 million km radial tolerance, RK4 spends 447 of 480 intervals above tolerance at 1,920 evaluations, 207 at 3,840, and zero at 7,680. Leapfrog switches from 240 to 480 steps per orbit at exactly 1,921 evaluations, and its finest tested run still spends 362 intervals above tolerance. Native tests checked the breakpoints and the counts immediately around them. Edge reproduced every row from standalone replays and verified the offline CSV. A follow-up could find the cheapest tested run that meets a chosen maximum share above tolerance.

## 2026-12-01 Compare time above tolerance across eccentricities

In `v1.64.0`, the Kepler planner compares all four eccentricities over the same selected run length, component tolerance, and force cap. It reuses the detailed planner's run selection and counts the saved intervals above tolerance. The chart separates measured zero from a candidate above the work cap. Each measured result opens the first crossing, or the peak when all samples fit. The share CSV preserves the exact numerator and denominator, the selected work, and the replay link.

With four orbits, a 2 million km radial tolerance, and a cap of 1,920 evaluations, both solvers spend zero intervals above the tolerance at eccentricities 0 and 0.3. At 0.6, leapfrog spends 340 of 480 intervals above it and RK4 spends zero. At 0.8, leapfrog spends 466 intervals above it and RK4 spends 447. Native tests and Edge checked the counts and replay targets against direct trajectory scans. A follow-up could compare how those shares change as the work cap increases.

## 2026-12-01 Measure time above tolerance

In `v1.63.0`, the Kepler planner shows every sampled excursion above the tolerance, the first recovery, the total time above, and the final state. The cache keeps signed errors at the saved frames so tolerance edits can rescan the selected runs without reintegrating them. An excursion ends at the next saved sample at or below the limit or at the end of the run. The new CSV links to each crossing and recovery and records exact sample counts alongside days.

At eccentricity 0.6 with a 2 million km radial tolerance and a cap of 1,920 evaluations, the four-orbit leapfrog candidate first recovers at frame 118, about day 359.2. It spends 340 intervals, or 1,034.9 days, above tolerance across seven excursions and ends above the limit. RK4 stays within tolerance at every saved sample. Native tests and Edge compared the interval counts, recovery frames, signed errors, and exports with direct replay scans. A follow-up could compare the fraction of time above tolerance across eccentricities under the same work cap.

## 2026-11-30 Find the first saved tolerance crossing

In `v1.62.0`, the matched Kepler view plots the first sampled error above the tolerance for each affordable run chosen by the shared planner. The cache keeps each component's successive absolute-error records, so a binary search can find the earliest qualifying frame when the tolerance changes. The table and CSV preserve the signed sample, reference angle, and evaluations through that frame. The definition uses the saved frames, which are spaced at 120 intervals per reference orbit.

At eccentricity 0.6 with a 2 million km radial tolerance and a cap of 1,920 evaluations, the four-orbit leapfrog candidate first crosses at frame 70, about day 213.1. It is 2.021 million km outward after 141 evaluations. The four-orbit RK4 run stays within tolerance through its last saved frame. Native tests compared crossings and exact equality cases with direct scans. Edge verified both replay columns, offline CSV reproduction, and the layout down to 320 px. A follow-up could measure how long the error remains above tolerance after the first crossing.

## 2026-11-30 Compare longest fits across eccentricities

In `v1.61.0`, the matched Kepler view compares the longest qualifying horizon for both solvers at eccentricities 0, 0.3, 0.6, and 0.8. The overview and detailed planners share a cache keyed by eccentricity and horizon. Changing a limit reuses the measured peaks and force evaluations. The table opens each qualifying run at its peak, and the CSV records all eight decisions with exact counts and replay links for the fits.

At a 2 million km radial tolerance and 1,920 force evaluations, leapfrog fits 8, 4, and 1 orbits across eccentricities 0, 0.3, and 0.6. It has no tested fit at 0.8. RK4 fits 4, 4, 4, and 1 orbits across the same cases. Native tests checked the overview against the detailed plans and verified the exact cap boundary. Edge reproduced each peak link and the CSV offline, and checked the chart and table down to 320 px. A follow-up could show where in an orbit each run first crosses the tolerance.

## 2026-11-30 Plan run length under error and work limits

In `v1.60.0`, the matched Kepler view compares 1, 4, and 8 reference orbits at a shared component tolerance and force evaluation cap. For each solver and run length, the planner chooses the cheapest tested fit. When a solver misses the tolerance at every affordable step count, it reports the closest affordable run. When the cheapest tested run exceeds the cap, it reports that run and identifies the work limit. The CSV records the status, both limits, and the exact replay frame.

At eccentricity 0.6 with a 2 million km radial tolerance and a cap of 1,920 force evaluations, leapfrog fits one orbit and RK4 fits four. The four-orbit RK4 run uses exactly 1,920 evaluations. Reducing the cap to 1,919 leaves one orbit as RK4’s longest tested fit. Leapfrog’s closest four-orbit result under the original cap is 20.711 million km inward. Native tests checked both fallback cases and the inclusive cap against standalone runs. Edge verified the synchronized inputs, all six peak links, and offline CSV reproduction. A follow-up could compare the longest fit across eccentricities under the same limits.

## 2026-11-30 Chart work across error tolerances

In `v1.59.0`, the work curve reuses the tolerance planner’s measured peaks. It adds a step only when a more expensive run lowers the smallest error magnitude seen so far. Reading the curve from tighter to looser tolerances shows when cheaper runs become eligible. The table exposes every exact threshold and opens the corresponding peak. The curve CSV preserves the signed measurement, work, and replay column.

For four orbits at eccentricity 0.6, RK4 uses 1,920 force evaluations at a 2 million km radial tolerance and 15,360 at 1,000 km. Its tightest tested threshold is about 69.6 km. Leapfrog’s tightest tested threshold is about 1.273 million km. Native tests checked the inclusive thresholds and the constant work between them. Edge verified the drawn staircases, all peak links for the example, and byte-for-byte offline reproduction. A follow-up could show which tested horizons fit a tolerance and a work limit simultaneously.

## 2026-11-30 Plan solver work for an error tolerance

In `v1.58.0`, the component tolerance planner measures both solvers at all four tested step counts and eccentricities. It keeps the measured peaks for the selected horizon so editing the tolerance or switching components reuses the same runs. The planner chooses the first work count whose largest sampled absolute error is at or under the tolerance. If all tested resolutions exceed it, the table labels the smallest measured magnitude **Closest tested**. A 960-step result opens the half-step column in the 480/960 replay.

At eccentricity 0.6 over four orbits, a radial tolerance of 2 million km needs 960 leapfrog steps per orbit and 3,841 force evaluations. RK4 meets it at 120 steps per orbit and 1,920 evaluations. At eccentricity 0.8, RK4 needs 480 steps per orbit and 7,680 evaluations. Leapfrog’s closest tested peak is 58.343 million km inward. Native tests checked the inclusive boundary and the least-work result against exhaustive comparisons. Edge followed all eight peak links, reconstructed their signed errors, and reproduced the tolerance CSV offline. A follow-up could show how required work changes across several tolerances.

## 2026-11-30 Sweep eccentricity at matched work

In `v1.57.0`, the matched Kepler view compares peak total distance, radial error, and transverse error across all four supported eccentricities. It computes one trajectory per solver and eccentricity, then reuses the three peaks when the selected component changes. The chart uses a linear scale near zero and a logarithmic scale beyond 1,000 km in magnitude to show small and large signed errors together. Every table peak and CSV query opens its measured eccentricity, solver, and frame.

For four reference orbits, leapfrog uses 1,921 force evaluations and RK4 uses 1,920 at every eccentricity. Leapfrog’s largest radial error is 4.814 million km outward at eccentricity 0.6 and 171.363 million km inward at 0.8. RK4’s corresponding peaks are 938,353 km and 290.139 million km inward. Native tests matched each component’s peak to its forward replay. Edge checked all eight radial links, the synchronized selectors, and byte-for-byte offline CSV reproduction. A follow-up could find the least work that stays within a signed error tolerance at each eccentricity.

## 2026-11-30 Match radial and transverse error by phase

In `v1.56.0`, the matched Kepler comparison reuses the forward replay’s two signed position projections. Both solvers share a symmetric vertical scale for the selected component. The table selects the largest absolute error in each orbit and retains its sign. The replay chart, peak links, and CSV use the same selected component.

In the fourth orbit at eccentricity 0.6, leapfrog’s largest radial error is 4.814 million km outward at 262.2°. RK4’s is 938,353 km inward at 267.4°. At the closing periapsis, the transverse peaks are 13.962 million km behind for leapfrog and 2.477 million km ahead for RK4. The pair uses 1,921 and 1,920 force evaluations. Native tests verified every signed point against the forward samples. Edge independently reconstructed the projections from the exported reference and simulated vectors, then verified both shared scales, peak jumps, and offline exports. A follow-up could compare the signed peaks across eccentricities at fixed work.

## 2026-11-30 Match one-way Kepler error by phase

In `v1.55.0`, **Matched Kepler error** compares the full forward trajectories of leapfrog at 480 steps per orbit and RK4 at 120. The plots share one kilometer scale and use the same angles from periapsis. A shared periapsis closes one curve at 360° and starts the next at 0°. Selecting a peak loads its solver, step count, and forward frame. For a comparison with the round-trip diagnostic, set its turnaround to the end of the same horizon.

For eccentricity 0.6 over four orbits, the largest sampled one-way errors are 14.001 million km for leapfrog at 1,921 force evaluations and 2.477 million km for RK4 at 1,920. In this example, both solvers peak at the closing periapsis of each orbit. Native tests checked every plotted point against the saved forward state. Edge verified the actual chart scales, reconstructed each peak independently from its solver’s CSV, and reproduced the comparison offline. A follow-up could project the one-way errors into radial and transverse components at the same angles.

## 2026-11-30 Match solver work in the phase comparison

In `v1.54.0`, the phase comparison pairs leapfrog at 480 steps per orbit with RK4 at 120. They use the same turnaround, elapsed intervals, and Kepler angles, with one additional force evaluation per pass for leapfrog’s initialization. The charts have independent vertical scales so both curves are visible. Each peak link opens that solver and resolution at the measured return frame. The matched peaks CSV records both rates, angles, and force counts.

In the eccentricity 0.6 replay with a three-orbit turnaround, leapfrog uses 1,441 evaluations per pass and RK4 uses 1,440. In return order, RK4 peaks at 53.5° in all three orbits. Leapfrog’s measured peak angles are 63.6°, 63.6°, and 144.7°, with rates below 0.11 mm/day. The leapfrog rates are small enough that floating-point rounding affects the measured peaks. Native tests compared both curves to the standalone runs and checked exact counts for a partial orbit. Edge followed the peak links, matched exported rates and angles to the individual CSVs, and reproduced the comparison offline. A follow-up could compare one-way Kepler error at the same phases and force counts.

## 2026-11-30 Compare error growth by orbital phase

In `v1.53.0`, the growth view overlays one curve per forward reference orbit. Each interval is assigned to the orbit of its matched forward frame and plotted at its Kepler angle from periapsis. Using the same angle axis makes the curves comparable even when a turnaround includes a partial orbit. The chart reuses the sampled rates, and the table seeks to each orbit’s highest rate. The phase chart’s integration step is included in share and CSV setup links.

In the eccentricity 0.6 RK4 replay with a three-orbit turnaround, the highest rate occurs at 53.5° in each of the three matched orbits. At 120 steps per orbit the return encounters those peaks in the order 3,208, 12,603, and 28,201 km/day. The half-step peaks are 98.46, 392.9, and 884.7 km/day. Native tests covered the orbit boundary, partial cycles, and the tie rule. Edge checked both sets of peaks against the exported samples and verified the keyboard and offline replay. A follow-up could compare peak angles across the two solvers at similar force evaluation counts.

## 2026-11-30 Round-trip error growth

In `v1.52.0`, the growth view divides the change in position mismatch by the time between adjacent saved frames. Each signed reading belongs to the end of its interval. Both peak buttons use the matching forward sample to locate the reference orbit at that instant. The return CSV in this view adds the signed rate and the reference angle from periapsis.

In the RK4 example at eccentricity 0.6, the return starts after two reference orbits. At 120 steps per orbit, the gap is shrinking at 774.5 km/day after 368.3 days of return time. It grows fastest at 718.3 days, at about 12,508 km/day. At 240 steps per orbit, the peak drops to 392.8 km/day. Both peaks occur at a matched reference angle of 53.5° in this example. The native tests verify the signed differences and export, and Edge reconstructs the rates and reference angles independently from the CSV. It also verifies that the two angle buttons reach different frames when the peaks differ. A follow-up could overlay rates at the same reference angles on successive orbits.

## 2026-11-30 Return error by turnaround

In `v1.51.0`, the round-trip view compares eight evenly spaced turnaround times from one eighth of the chosen horizon to its endpoint. The sweep computes one forward trajectory per step size and reuses its saved states for the eight returns. Moving the turnaround marker reuses the completed sweep. Its table links each sample to the end of its return. The summary CSV records both final errors, the force evaluations per pass, and a replay query for each row.

On the circular RK4 replay at 120 steps per orbit, the final position error was 17.69 km after reversing at half an orbit, 389.8 km at two orbits, and 1,553 km at four. Halving the step size gave 553 m, 12.17 km, and 48.5 km at the same turnarounds. The native tests matched every sampled final state to its standalone replay for both solvers. Edge matched the exact exported errors at each turnaround, reproduced the summary offline, and checked keyboard and mobile use. A follow-up could compare where in an eccentric orbit the return error accumulates fastest.

## 2026-11-30 Adjustable round-trip turnaround

In `v1.50.0`, the **Turnaround time** slider selects the saved frame where the two velocities reverse. The app reconstructs the chosen forward state on the original time grid when the slider is released. The full forward replay still supplies the sweep and budgets. For a turnaround at forward frame `T`, return frame `r` pairs with forward frame `T - r`. The share link and return CSV save the turnaround and return playhead.

On the circular RK4 replay at 120 steps per orbit, reversing after two orbits ends 389.8 km from the starting position with a velocity error of 0.0773 m/s. Reversing after four orbits gives 1,553 km and 0.309 m/s. Both runs use the same step size. Each pass takes 960 force evaluations for two orbits and 1,920 for four. Native tests checked turnarounds between whole orbit periods for both solvers. Edge verified the exact mirrored states against a forward CSV, keyboard and mobile controls, and byte-for-byte offline export. A follow-up could plot the final error across several turnaround times in one run.

## 2026-11-30 Round-trip reversibility

In `v1.49.0`, Accuracy lab stores each forward run's endpoint and reverses both velocities there. The return pass reuses the same solver, step size, and duration. Return frame zero matches the forward endpoint, and the last return frame is compared with the initial state. The timeline plots position mismatch and the table includes the final velocity error after restoring its direction. The return CSV pairs both states, with units and the setup needed to reproduce the replay. [Hut, Makino and McMillan on leapfrog and time symmetry](https://ntrs.nasa.gov/citations/19950050037)

The circular example advances four orbits and then returns for the same duration. At 1,921 force evaluations per pass, leapfrog at 480 steps per orbit finishes 12.7 mm from its starting position. At 1,920 evaluations per pass, RK4 at 120 steps per orbit finishes about 1,553 km away with a velocity error of 0.309 m/s. RK4 at 240 steps per orbit reduces the final position error to 48.5 km. These measurements describe retracing consistency. The Kepler comparison gives the one-way position error. Native and Edge checks verified the mirrored frame mapping, CSV residuals, and all 72 replay settings. A future experiment could vary the turnaround time to measure how return errors grow with the length of the forward run.

## 2026-11-30 Angular momentum drift replay

In `v1.48.0`, Accuracy lab measures specific angular momentum from the cross product of the star-relative position and velocity. The replay shows the signed change divided by the initial magnitude, expressed as a percentage. It also shows the largest sampled magnitude and the run-end reading. The CSV provides the state needed to reconstruct the diagnostic, and its setup query saves the selected replay view. [JPL Fundamentals of Orbital Mechanics, §7.2.2](https://spsweb.fltops.jpl.nasa.gov/portaldataops/mpg/MPG_Docs/MPG%20Book/Release/Chapter7-OrbitalMechanics.pdf)

In the circular four-orbit example, RK4 at 120 steps per orbit ends at −1.37 × 10⁻⁵% after 1,920 force evaluations. Leapfrog at 480 steps per orbit has a peak drift of about 3.96 × 10⁻¹³% over its 1,921-evaluation run. Native tests and Edge verified the signed values and peak jumps against the exported state. The energy sweep and the force recommendation use the selected comparison metric. A future diagnostic could integrate forward and backward to measure how closely each solver returns to its initial state.

## 2026-11-30 Signed energy drift replay

In `v1.47.0`, the energy replay displays the signed energy change as a percentage of the initial energy magnitude. The chart shares its playhead with the orbital paths and uses a symmetric scale around zero. The peak button jumps to the largest absolute sampled change, and the measurement table includes the signed change at the end. The replay view and the sweep objective are independently shareable.

In the circular four-orbit example, leapfrog at 480 steps per orbit peaks at +7.34 × 10⁻⁷% in frame 420 and ends at +8.24 × 10⁻¹³%. RK4 at 120 steps per orbit reaches its largest magnitude at the end with a signed change of −2.75 × 10⁻⁵%. These are the two runs compared at nearly equal cost in the previous release. Native and Edge checks verified that the legacy summary, peak jump, and CSV agree. Edge also restored the same view offline. A future conservation diagnostic could track angular momentum alongside energy.

## 2026-11-30 Energy drift under a force budget

In `v1.46.0`, Accuracy lab can compare peak position error or peak energy drift. Both views reuse the same saved trajectories. The energy view shows the largest absolute sampled change as a percentage of the initial energy magnitude. The sweep and force-budget recommendation use the selected metric. The kilometer budget uses position error, and its horizontal marker and the theoretical convergence guide appear in position mode.

In the circular four-orbit example at a cap of 1,921 force evaluations, RK4 at 120 steps per orbit gives the lowest position error at about 1,400 km. Leapfrog at 480 steps per orbit gives the lowest peak energy drift at 0.000000734%. At these step sizes, leapfrog's peak position error is about 217,100 km and RK4's peak energy drift is 0.0000275%. Native tests and Edge verified the change in recommendation, matched the reported energy peak to the replay CSV, and reproduced the view offline. A future timeline view could show how the signed energy drift develops over the replay.

## 2026-11-30 Force-budget planner

In `v1.45.0`, Accuracy lab can rank the runs already measured in the sweep against a maximum number of force evaluations. The planner reports the lowest peak position error for each solver and can open the replay containing the overall winner. It includes runs at the exact cap and breaks equal-error ties by the number of evaluations. The cap appears as a vertical line in the work chart when it falls within the plotted range.

At 1,921 evaluations over four reference orbits, leapfrog's best qualifying run uses 480 steps per orbit and peaks at 14.001 million km. Lowering the cap to 1,920 drops that run and leaves the 240-step run at 54.286 million km as leapfrog's best. RK4's winning 120-step run qualifies at both caps and peaks at 2.477 million km. Native and Edge checks cover the one-evaluation boundary, an empty result, the replay button, and exact offline CSV reproduction. A future method comparison could use this budget to study energy drift alongside position error.

## 2026-11-30 Position error by computational work

In `v1.44.0`, the resolution sweep can plot both solvers by steps per orbit or by force evaluations over the full run. The work view uses a shared logarithmic scale and plots each run at its exact evaluation count, including leapfrog's initial evaluation. The table shows those counts for the active solver. Switching axes reuses the measured errors, and both bookmarks and CSV setup queries capture the selection.

In the four-orbit example, RK4 at 1,920 evaluations and leapfrog at 1,921 line up near the same tick. Their measured peaks are 2.477 million km and 14.001 million km. Edge checked all eight marker coordinates, identical errors in both views, and offline restoration of the work view and CSV. Native tests check compatibility with previous links. A future planner could use an evaluation cap to find the lowest measured error available within it.

## 2026-11-30 Leapfrog and RK4 comparison

In `v1.43.0`, Accuracy lab plots leapfrog and classical RK4 against the same Kepler reference. RK4 integrates the relative two-body position and velocity and reconstructs the barycentric pair for the existing diagnostics. Both methods share the softened force law. The replay, budget, convergence guide, and CSV follow the selected solver. The lab counts acceleration evaluations across the full run to compare numerical work. [MIT on the classical RK4 method](https://web.mit.edu/10.001/Web/Course_Notes/Differential_Equations_Notes/node5.html)

At eccentricity 0.6 over four reference orbits, RK4 at 120 steps per orbit peaks at 2.477 million km with 1,920 force evaluations. Leapfrog at 480 steps per orbit peaks at 14.001 million km with 1,921 evaluations. With a one-million-km budget, RK4 at 240 steps per orbit is the first qualifying run at 94.6 thousand km. Leapfrog's best measured result is 3.503 million km. Native tests check the shared start, RK4 refinement, and the saved samples through eight orbits. Edge independently reproduced the first RK4 step from the CSV and verified both replay methods, offline exports, and mobile controls. A future sweep could plot the error against force evaluations directly.

## 2026-11-30 Accuracy replay CSV

In `v1.42.0`, Accuracy lab can export a full replay with one row per step size at each saved frame. Each pair shares the Kepler position and elapsed time. The rows include star-relative position and velocity, the five error measurements, and signed energy drift from the initial energy. The embedded setup query captures the orbit, step sizes, view, budget, and playhead. The export uses the trajectories already in memory.

The featured four-orbit replay produces 962 rows. Native tests verify the column layout, full numeric precision, and blank cells for unavailable elements. Edge downloaded the file by keyboard, reproduced it byte for byte offline, and independently recovered the errors and energy drift from the exported state. The browser also verified 242 and 1,922 rows for the one- and eight-orbit settings. A future solver comparison can use these exported measurements as a baseline.

## 2026-11-30 Orbital element drift

In `v1.41.0`, Accuracy lab uses the sandbox's orbit estimator at each saved state to measure how the fitted semimajor axis and eccentricity differ from the Kepler reference. The fits apply the inverse-square Kepler model to the star-relative state. The two trajectories use the sandbox's softened solver. The semimajor axis view reports differences from 1 AU in kilometers when the fit is a bound ellipse. The eccentricity view reports unitless differences from the selected eccentricity. Both views reuse the replay and save the selected measurement in shared links. [JPL on osculating orbital elements](https://ssd.jpl.nasa.gov/orbits_doc.html#orbital-elements)

With eccentricity 0.8 over four reference orbits, the peak sampled semimajor axis drift is 124.971 million km at 120 steps per orbit and 16.891 million km at 240. At frame 272, the first run is at its axis peak and its fitted eccentricity is 0.09658 higher than the reference. Native tests recover the initial elements and verify that the fitted ellipses preserve the initial angular momentum. Edge checks cover both measurements, peak jumps, existing links, mobile layouts, and offline replay. A future export could include the sampled state and both element differences so readers can analyze the same run independently.

## 2026-11-30 Directional orbit error

In `v1.40.0`, Accuracy lab can show radial or transverse position error in kilometers. At each saved time, the solver error is projected onto the Kepler reference radius and its perpendicular toward increasing angle. Switching views reuses the saved trajectories and keeps the playhead in place. Each directional chart marks zero, and its peak jump uses the largest absolute component. The resolution sweep and budget still measure total position error. [CCSDS Orbit Data Messages, Annex A](https://www.nasa.gov/wp-content/uploads/2023/09/ccsds-orbit-data-messages.pdf#page=57)

In the portfolio example, a run at eccentricity 0.6 and 480 steps per orbit ends after eight reference orbits with −4.089 million km of radial error and −27.465 million km of transverse error. The total is 27.768 million km. The radial magnitude reaches its maximum earlier, at frame 847 of 960. Native tests check the projections, peak magnitudes, and stable links. Edge checks cover shared frames, mobile layouts, and offline replay. A future comparison could track changes in the osculating orbital elements alongside the position error.

## 2026-11-30 Error across multiple orbits

In `v1.39.0`, Accuracy lab can replay one, four, or eight reference orbits. Each orbit adds 120 saved intervals. Each resolution sets a time step per reference orbit and integrates from periapsis. The Kepler reference repeats its sampled cycle. The charts, peaks, and budget planner use the entire selected run. Shrinking the run clamps the elapsed frame to the new endpoint.

At eccentricity 0.6, the 480-step peak was 3.510 million km over one reference orbit, 14.001 million km over four, and 27.768 million km over eight. Under the same 25 million km budget, the lowest tested resolutions were 240, 480, and 960 steps per orbit, respectively. The 960-step run peaked at 7.002 million km after eight orbits.

Native tests compared the original readings with the shared prefix of each extended run, checked period boundaries and the full-run peaks, and verified links. Edge checked play, pause, peak and end jumps, clamping on shorter runs, mobile layout, and offline reproduction.

## 2026-11-30 Step-size planner

In `v1.38.0`, the **Peak error budget** finds the lowest tested step count with a peak position error at or below the entered value in kilometers. The chart marks the budget and the table marks each result. The planner uses the existing four measured runs. If every peak exceeds the budget, it reports the lowest measured error.

A budget of 25 million km selects 240 steps at eccentricity 0.6, with a peak error of about 14.12 million km. At eccentricity 0.8, the same budget selects 960 steps, with a peak of about 24.00 million km. **Show 480 and 960 steps** opens the latter result as the half-step run with the current playhead.

Native tests checked the inclusive boundary, the lowest qualifying step count, and numeric round trips. Edge checked keyboard replay selection, infeasible and invalid budgets, mobile layout, and reproduction from the shared URL on a local copy.

## 2026-11-30 Resolution sweep and observed order

In `v1.37.0`, Accuracy lab reports the peak sampled position error at 120, 240, 480, and 960 steps per orbit. All runs share the same two-body start and the same 121 reference times. The replay selects two of the four saved trajectories. The new chart and table mark which pair the replay shows.

The observed order between adjacent step counts is `log₂(previous error / current error)`. The chart’s dashed second-order guide passes through the finest measured point. At eccentricity 0.6, the observed orders are 1.99, 2.01, and 2.00. At eccentricity 0.8, they rise from 1.31 to 1.39 to 1.72, and the peak error falls from 515.95 million km to 24.00 million km over the full sweep. [NASA on observed convergence order](https://www.grc.nasa.gov/www/wind/valid/tutorial/spatconv.html?force_isolation=true)

Native tests checked that every sweep pair reproduces the direct pair calculation and that each observed order reproduces its measured error ratio. Edge checked the pair highlights, recomputation on eccentricity changes, mobile layout, and reproduction from a shared local setup.

## 2026-11-30 Orbit accuracy lab

In `v1.36.0`, **Accuracy lab** runs the production leapfrog solver at a selected step size and at half that step size. Both simulations start from the same two-body state at periapsis. The reference solves Kepler’s equation at the same 121 times across one orbit, and the charts use star-relative coordinates. The numerical runs retain the sandbox’s small gravitational softening. [JPL on Keplerian positions](https://ssd.jpl.nasa.gov/planets/approx_pos.html) · [REBOUND on leapfrog](https://rebound.hanno-rein.de/integrators/leapfrog/)

At eccentricity 0.6, increasing the step count from 120 to 240 reduced peak sampled position error from 55.96 million km to 14.12 million km, a factor of 3.96. Peak sampled energy drift fell from 2.06% to 0.51%. At eccentricity 0.8, the 240- and 480-step runs gave a smaller reduction of 2.63, illustrating how the measured ratio depends on the orbit and step size.

Native tests checked the Kepler apsides, closure after one orbit, all preset pairs, and convergence. Edge checked playback, the jump to peak error, mobile layout, and reproduction of a shared frame from a local file.

## 2026-11-30 Shareable coverage trials

In `v1.35.0`, **Share this trial** links to a specific draw in a seeded coverage experiment. The URL carries its one-based trial number and the analysis settings. On opening, the browser runs the experiment in batches, restores the trial, and moves focus to the inspector. The bookmark omits the animation frame so its URL stays stable while the light curve plays.

The portfolio bookmark opens trial 25 of 512 at nominal 95%. The simulated midpoint is +30.0 minutes. The matching fit estimates +24.0 minutes with an interval from +19.5 to +31.5. The selected independent fit estimates +28.5 minutes with an interval from +25.5 to +31.5. Both intervals cover the simulated midpoint.

Native tests checked the first and last draw, invalid indices, and zero noise. Edge checked automatic opening, equal results from a local file, keyboard copying and its manual fallback, mobile layout, and cancellation when a setting changes during startup.

## 2026-11-30 Coverage trial CSV export

In `v1.34.0`, **Download trials CSV** exports every completed trial at the displayed nominal level. The file includes both estimates and intervals, coverage and search-limit flags, the paired outcome, noise assumptions, and the setup query. The export reads the same saved trials as the inspector, so changing level uses the same estimates and updates the interval bounds and coverage flags.

Timing is expressed in seconds relative to nominal midpoint and depth in ppm. Each interval field contains a JSON array of lower and upper bound pairs. This keeps separate timing bands intact in one CSV cell. A missing midpoint leaves an empty estimate and an empty interval list.

In the saved 512-trial timing export, the interval bounds reproduce 475 covers for the matching fit and 226 for the independent fit. They also reproduce 36 and 7 trials at the search limit. Native tests verified separate bands, missing estimates, and saved query metadata. Edge checked keyboard download, cancelled runs, depth bounds, mobile layout, and byte-for-byte reproduction from the embedded query on a local copy.

## 2026-11-30 Coverage trial inspector

In `v1.33.0`, **Inspect a trial** shows both estimates and intervals against the known depth or midpoint. The filter uses the same coverage decision as the aggregate report. Trials keep their original draw numbers as the filter and nominal level change. Completed runs retain fit summaries and timing profiles, so the inspector can regroup timing bands without generating another stack or fitting it again.

At nominal 95% in the saved timing run, trial 1 has a true midpoint of +30.0 minutes. The matching fit reports +30.0 minutes with an interval from +24.0 to +37.5 minutes. The independent fit reports −60.0 minutes and an interval from −60.0 to −58.5 minutes that reaches the search limit. In the one-visit run at 68.3%, the selected fit has two separate bands in trial 17 and no midpoint estimate in trial 115.

Native tests compared inspected bounds with the live timing fitter and checked that the four outcome filters reproduce all paired totals. Edge checked keyboard access, separate bands, empty filters, missing estimates, mobile layout, and identical inspection results from a local file.

## 2026-11-30 Paired coverage differences

In `v1.32.0`, the coverage report counts how often both fits, each fit alone, or neither fit covers the true value on the same simulated stack. The run tracks the overlap at all three levels along with the existing totals. The panel derives the four counts and the signed gap from those totals, so switching levels reuses the same run.

Newcombe’s hybrid score interval combines the two Wilson intervals with the correlation from the paired outcomes and a continuity correction for positive correlation. When the fit assumptions are identical, the report gives a gap of zero. [Newcombe on paired binomial proportions, method 10](https://pubmed.ncbi.nlm.nih.gov/9839354/)

In the saved 512-trial midpoint run at nominal 95%, both fits cover 226 times, only the matching fit covers 249 times, and neither covers 37 times. The matching fit covers 48.6 percentage points more often, with a paired 95% interval from +44.2 to +52.9 points. With independent simulated noise and a correlated selected fit, the depth example shows a gap of −3.1 points, with an interval of −7.8 to +0.4.

Native tests checked published examples, positive and negative gaps, and the assignment of individual trials to the paired counts. Edge checked the segment widths, level changes, the identical-fit case, a negative gap, mobile layout, and offline reproducibility.

## 2026-11-30 Precision of measured coverage

In `v1.31.0`, a whisker beneath each coverage bar gives the two-sided 95% Wilson confidence interval for that fit’s measured rate. The confidence level stays fixed as the nominal level of the fitted depth or timing intervals changes. Wilson bounds remain within 0–100% and show uncertainty even when every trial covers or every trial misses. [NIST on Wilson confidence intervals](https://www.itl.nist.gov/div898/handbook/prc/section2/prc241.htm)

The 512-trial option extends the same seeded stream. Older links retain 128 trials, and the extended setup records its trial count in the URL. Changing the count cancels an in-progress run, while changing the nominal level keeps using the same trials. At nominal 95%, the matching midpoint fit went from 116 of 128 covered (95% CI 84.3–94.6%) to 475 of 512 (95% CI 90.2–94.7%). The independent fit covered 226 of 512 (95% CI 39.9–48.5%).

Native tests checked interior bounds, all-hit and all-miss behavior, and share links. Edge checked that whisker endpoints match their numeric bounds, 512-trial reports reproduce from local files, and the controls and cards fit a 320-pixel viewport.

## 2026-11-30 Coverage at multiple levels

In `v1.30.0`, **Nominal level** switches between 68.3%, 90%, and 95% for depth and midpoint coverage. The experiment records all three levels from a single set of paired trials. The fitter supplies the same depth estimates and timing profiles to all three counts. This also lets the repeated experiment skip residual arrays and rounded timing ranges used by the live display. The share link records the selected level and retains the previous default for older links.

Depth uses the two-sided Gaussian multiplier `z`. Timing uses the profiled cutoffs `z²`, approximately 1, 2.706, and 3.841, and checks the loss at the injected midpoint and at both search endpoints. The reference line marks the nominal level. The discrete and bounded timing search can give different empirical coverage. [NIST standard normal critical values](https://www.itl.nist.gov/div898/handbook/eda/section3/eda3671.htm) · [Algeri et al. on profiled likelihoods](https://arxiv.org/abs/1911.10237)

On the saved 16-visit correlated stack, changing the timing level from 68.3% to 95% raises coverage from 78 to 116 trials for the matching fit and from 30 to 56 for the independent fit, out of 128 trials. The matching timing band reaches a search endpoint in 12 trials at 95%. At the same level, depth coverage is 121 trials for the matching fit and 47 for the independent fit. Native tests checked the earlier counts, the ordering of coverage and endpoint counts, and link round trips. Edge verified level switches during and after a run, mobile layout, and reproduction over HTTP and from a local file.

## 2026-11-30 Midpoint interval coverage

In `v1.29.0`, the repeated experiment can check transit midpoint bands. Each trial uses the same seeded stack for the matching and selected fits. The shape is supplied, and both fits search the existing 90-second grid from −60 to +60 minutes.

The run checks the simulated midpoint against every surviving band. A trial without an estimate counts as uncovered. Midpoint RMSE uses the fitted midpoints, and the search-limit count includes every trial where at least one band touches an endpoint. Both coverage modes use short browser batches and the share link preserves the selected mode. [Algeri et al. on the interpretation of profiled likelihoods](https://arxiv.org/abs/1911.10237)

For the saved 16-visit stack, the matching fit covered the midpoint in 78 of 128 trials (60.9%) and the independent fit covered it in 30 (23.4%). Their midpoint RMSEs were 10.5 and 12.9 minutes. With one visit, the independent fit gave 127 estimates, and 41 trials reached the search limit. Native tests checked membership and flags against the live fitter for early and late transits. Edge verified mode switches, cancellations, layout, and reproducibility over HTTP and from a local file.

## 2026-11-30 Depth interval coverage

In `v1.28.0`, **Depth interval coverage** repeats a photometry setup 128 times. It reports the proportion of fitted depth intervals containing the true depth, the depth RMSE, and the reported standard error for each noise assumption.

We hold the transit shape and time fixed so the experiment isolates depth. The stack noise is sampled directly from the distribution of the mean of independent Gaussian visits. Both fits use the same seeded stack in each trial. The browser processes short batches and discards an in-progress run when a photometry setting changes. [Morris, White and Crowther on paired simulation studies and coverage](https://pmc.ncbi.nlm.nih.gov/articles/PMC6492164/)

With 3,000 ppm input noise, correlation 0.90, and 16 visits per stack, the matching fit covered the true depth in 85 of 128 trials (66.4%). The independent fit covered it in 22 trials (17.2%) and reported a standard error of 172 ppm alongside an actual depth RMSE of 656 ppm. Native tests checked reproducibility across batch sizes and the scaling with visit count. Edge verified keyboard controls, cancellation, mobile layout, and identical results over HTTP and from a local file.

## 2026-11-30 Photometry CSV export

In `v1.27.0`, **Download CSV** exports one row for each of the 481 photometry samples, including the ideal curve, the first and stacked measurements, both fits, and raw and transformed residuals. Each row includes the noise and fit settings, the timing offsets, and the setup query with the current playhead.

We retain the residuals already used by the lag-1 calculation and export them alongside the cached fit. Flux values keep full floating-point precision. Fit fields use empty cells when a fit is unavailable, so flat light curves still export a complete table. Photometry reuses the sandbox’s browser download path. [RFC 4180 CSV format](https://www.rfc-editor.org/rfc/rfc4180)

The saved correlated-noise export spans −21,600 to +21,600 seconds. Its stacked fitted midpoint is 1,890 seconds, and the transformed residuals reproduce the displayed lag-1 correlation of −0.05. Native tests checked precision, missing fits, and setup metadata. Edge downloaded the file by keyboard, reproduced it from a local copy, and verified the existing sandbox telemetry downloads.

## 2026-11-30 Noise assumptions and residual diagnostics

In `v1.26.0`, **Fit noise model** can match the simulated model or explicitly assume independent or correlated errors. The new residual lag-1 statistic measures correlation between adjacent residuals after applying the fit’s own transform. The depth errors and shaded timing ranges use the fit’s covariance. Shared links preserve both noise choices. [NIST on checking adjacent residuals](https://www.itl.nist.gov/div898/handbook/pmd/section4/pmd444.htm)

For the saved 16-visit correlated stack, assuming independent errors gives 1,574 ± 172 ppm and a +31.5 to +34.5 minute timing range. Matching the simulation gives 1,733 ± 612 ppm and +28.5 to +34.5 minutes. The lag-1 statistic changes from 0.83 to −0.05. Applying the correlated fit to independent data in this example gives −0.52.

Native tests verify exact measurement equality across fit assumptions and exercise both mismatch directions. Edge checked the plotted fluxes, the zero-noise and flat-curve states, mobile layout, and shared and older links over HTTP and from a local file.

## 2026-11-30 Correlated transit photometry

In `v1.25.0`, **Noise model** switches between independent Gaussian errors and stationary AR(1) errors with adjacent correlation 0.90. The same seed supplies the innovations in both modes. Each visit starts a fresh noise sequence, so the expected per-sample scatter after averaging still scales as `σ / √N`.

We apply the normalized Prais–Winsten transform to the measured flux, the constant baseline, and each candidate transit shape. The first sample retains its marginal variance, and subsequent transformed samples use normalized innovations. This lets the existing linear solve use the selected covariance for depth, timing, and the timing range. [Bottomley et al. on Prais–Winsten](https://pmc.ncbi.nlm.nih.gov/articles/PMC10946734/)

With 3,000 ppm input noise and a +30-minute injected midpoint, the correlated single visit fits a dip at the −60-minute search limit. The 16-visit stack estimates +31.5 minutes, with a +28.5 to +34.5 minute range. The independent stack gives +30.0 to +31.5 minutes at the same input noise level. Native tests compared the fit to an explicit inverse-covariance calculation and verified the seeded noise recurrence. Edge checked the measured correlation, charts, and shared or older links on mobile and from a local file.

## 2026-11-30 Transit timing uncertainty

In `v1.24.0`, the first and averaged photometry plots shade the timing ranges that fit nearly as well as their chosen midpoints. The numeric readouts keep separate solutions visible and flag any range that reaches the search limit.

We retain the squared error reduction at each of the 81 shifts after refitting depth and baseline. The difference between its reduction and the best reduction gives the increase in squared error. A trial remains in the range when that increase is at most one variance of the simulated per-sample noise. This gives the `Δχ² ≤ 1` profile on the existing grid and reduces to equal minima with zero noise. [CERN Minuit2 guide on refitting nuisance parameters and interpreting the profile](https://root.cern.ch/doc/v636/Minuit2Page.html)

For the saved grazing transit with a +30-minute injection, one visit supports +19.5 to +34.5 minutes and a separate point at the −60-minute search limit. The 16-visit stack gives +30.0 to +31.5 minutes. Native tests compared the ranges with a direct squared-error calculation and checked disjoint and search-edge cases. Edge checked the drawn endpoints, noise-free result, and shared and older bookmarks over HTTP and from a local file.

## 2026-11-30 Mid-transit timing

In `v1.23.0`, **Fit mid-transit time** can shift the simulated transit by −30, 0, or +30 minutes. The single visit and averaged visits each report an inferred midpoint. A vertical marker shows it on the focused light curve, and the share link preserves the simulated shift.

The fitter uses the known shape and tests 81 integer sample shifts across ±60 minutes. It reuses the centered depth and baseline calculation at each step. It picks the positive dip with the greatest reduction in squared error from a flat curve. The chart shows the central six hours, and the fit uses the full 12-hour window. The depth standard error is conditional on the selected midpoint. [Price and Rogers on transit timing and observational cadence](https://arxiv.org/abs/1408.4124)

With 3,000 ppm input noise and a +30-minute simulated shift, the saved grazing transit gives +27.0 minutes for the first visit and +30.0 minutes after averaging 16 visits. The fitted depths are 952 and 2,064 ppm against the ideal depth of 2,149 ppm. Native tests covered the three injected offsets without noise and the flat-curve case. Edge checked timing markers, shared and older bookmarks, and layouts down to 320 pixels over HTTP and from a local file.

## 2026-11-30 Transit depth from noisy measurements

In `v1.22.0`, the photometry charts fit a depth and baseline to the first visit and the averaged observations. A dashed line shows each fit against the simulated measurements. The fit uses a unit-depth template from the supplied transit shape and timing. The readouts compare the inferred depths, one standard error on either side, and the ideal depth.

Centering the template lets the slope be solved independently of the constant baseline. Depth remains signed so a noise realization can produce a fitted brightening. The per-sample noise level is known in this experiment, so the formal depth error depends on the template and shrinks by the square root of the visit count. Flat light curves leave depth undetermined. [Carter et al. on transit depth and parameter uncertainty](https://arxiv.org/abs/0805.0238)

The saved grazing transit has an ideal depth of 2,149 ppm. At 3,000 ppm per-sample noise, the first visit gives 949 ± 687 ppm, four visits give 1,846 ± 344 ppm, and 16 give 1,961 ± 172 ppm. The native test checks the analytic result for a box-shaped transit, a signed estimate, a flat template, and exact recovery with zero noise. Edge verified both overlays, controls, saved seeds, and layout down to 320 pixels over HTTP and from a local file.

## 2026-11-30 Transit photometry and repeat visits

In `v1.21.0`, **Photometry and noise** plots one noisy visit alongside the mean of up to 16 visits at the same times from conjunction. Both plots use the same brightness scale and ideal reference. The original transit replay and geometry fitter use the ideal light curve.

We generate samples with a fixed integer sequence and a Box–Muller transform. This makes the observations reproducible by seed and lets the first visit stay the same when the stack grows. Every visit shares the same conjunction time. The expected stack scatter is the input standard deviation divided by the square root of the number of visits, under the simulation’s independent-noise assumption. [Pont, Zucker and Queloz on noise in transit photometry](https://arxiv.org/abs/astro-ph/0608597)

In the saved grazing example with 3,000 ppm input noise, the RMS scatter was 2,946.5 ppm for one visit, 1,496.7 ppm for four, and 755.5 ppm for 16. Native checks covered repeatability, zero noise, flat curves, and query validation. Edge verified the shared scale, seeded links, and layouts down to 320 pixels over HTTP and from a local file.

## 2026-11-30 Transit fit sensitivity

In `v1.20.0`, **Fit sensitivity** opens under the light curve when **Radius and angle** is selected for a transiting observation. The plot compares the residuals of both stellar brightness profiles at 81 angles from 0° to 8°. Select an angle using the plot or the slider to read the fitted radii and errors and overlay the alternate trial. The light-curve axis adapts to shallow dips while the panel is open.

The plot reuses the joint fitter’s depth solver and geometry. It computes the error sweep on first inspection of an observation and caches it while the slider and playhead change. The trial radius and curve are computed for the selected angle, and the refined best fits remain visible. Older bookmarks open with the panel closed. [Carter et al. on transit light-curve parameter sensitivity](https://arxiv.org/abs/0805.0238)

For the grazing limb-darkened observation, a 5.3° uniform-disc trial returns 0.601 Jupiter radii with 9.0 ppm RMS. The limb-darkened trial at that angle gives 0.736 Jupiter radii with 29.6 ppm RMS and reaches 0.0 ppm at 5.5°. Native checks compared trial curves with the sampled profile and checked the endpoints and flat observations. Edge verified the chart, keyboard control, overlay, bookmark restoration, and the layout at 320 pixels over HTTP and from a local file.

## 2026-11-30 Transit radius and viewing angle

In `v1.19.0`, **Transit fit** estimates the planet radius and viewing angle under each stellar brightness profile. The orbit and stellar size are supplied. The Project page opens a saved comparison, and earlier bookmarks restore their original fit method.

We match the deepest sample at each candidate angle with the existing radius solver. That reduces the fit to a bounded search over the angle. Squared projected separation varies linearly with the square of the sine of that angle, so we precompute the orbit terms and search in that variable from 0° to 8°. Each candidate is ranked by the residual across all 481 samples. [Espinoza on planetary radius and transit impact parameter](https://arxiv.org/abs/1811.04859)

For the grazing limb-darkened observation, the matching fit recovers 1.000 Jupiter radius and 5.500°. The uniform-disc fit returns 0.598 Jupiter radii and 5.297° with 9.0 ppm RMS, down from 42.2 ppm when the viewing angle is supplied and only the depth is matched. Native checks covered 18 transiting setups and flat curves. Edge verified the comparison, shared and legacy links, and layouts down to 320 pixels over HTTP and from a local file.

## 2026-11-30 Whole light-curve fitting

In `v1.18.0`, **Radius estimate** offers a whole-curve fit alongside the deepest-sample method. Both report RMS brightness error over the same 481 samples. The fit reuses the projected orbit and varies the planet radius. The Project page opens a saved whole-curve comparison. Earlier links select the deepest-sample method.

We bracket the radius using the outermost dimmed sample, scan that range, and refine the best interval with golden-section search. We choose the lower-RMS fit between the refined radius and the deepest-sample estimate. The annular integration reuses its quadrature nodes between evaluations. [NASA on fitting transit observations](https://science.nasa.gov/citizen-science/exoplanet-watch/how-to-contribute/how-to-analyze-your-data/)

For an edge-on limb-darkened planet of one Jupiter radius, the uniform-disc estimate moves from 1.117 to 1.051 Jupiter radii and its RMS error drops from 1,049.7 to 755.1 ppm. The matching limb-darkened fit returns 1.000 Jupiter radius. Native tests check radius recovery across the preset transits and compare the central fit with an independent radius sweep. Edge verified shared and legacy links, both browsing modes, and the mobile layout. Switching methods took 32–35 ms in the central example on the local test machine.

## 2026-11-30 Transit radius inference

In `v1.17.0`, **Radius estimate** uses the deepest sample to fit a planet size under both stellar brightness profiles. The experiment supplies the stellar radius and the planet’s projected separation. The **Overlay the alternate fit** control shows the light curve produced by the other profile’s inferred radius. Earlier links keep their original comparison.

We use bisection because increasing the radius at a fixed projected position blocks more light. Each fit matches one depth. Plotting its full curve shows the remaining differences around ingress and egress. [Espinoza and Jordán on limb-darkening bias](https://arxiv.org/abs/1503.07020)

For a limb-darkened observation of a one-Jupiter-radius planet, the uniform fit returns 1.117 Jupiter radii edge-on and 0.858 at 5.5°. The limb-darkened fit recovers 1.000 in both cases. Native tests checked radius recovery across all preset transits, the matched depth, and the missing fit for a flat curve. Edge verified the overlay, shared frames, and mobile layout over HTTP and from a local file.

## 2026-11-30 Stellar limb darkening

In `v1.16.0`, Transit Lab can shade the star from a bright centre to a dimmer edge. It overlays the uniform-disc light curve at the same planet radius and viewing angle. The Project page opens a saved comparison. Links from the previous release still select the uniform model.

We used a fixed linear coefficient of 0.6. The model combines the analytic overlap area with an intensity integral over the covered annuli. A change of integration variable smooths the ends of the partially covered band before applying Simpson’s rule. The geometry still determines the contact times. [Mandel and Agol on transit light curves](https://faculty.washington.edu/agol/MandelAgol2002.pdf)

For the Jupiter-sized planet, maximum dimming rose from 1.056% to 1.318% edge-on and fell from 0.321% to 0.215% at 5.5°. Native checks agreed with an analytic central transit and an independent vertical-strip integral for a grazing transit. Edge verified both profiles, the curve overlay, shared observations, and layouts down to 320 pixels over HTTP and from a local file.

## 2026-11-30 Transit lab

In `v1.15.0`, **Transit lab** connects the orbit solver to a simulated observation. The telescope view and light curve follow the same playhead. Visitors can change radius and angle above the orbital plane, jump between contacts, and share a particular observation.

We solve the short orbit segment once and reuse its positions when the viewing geometry changes. The radius affects the projected silhouette and the blocked light. The planet's mass and orbit stay fixed. The uniform-brightness model lets us check a full transit against the square of the radius ratio. [NASA on the transit light curve](https://science.nasa.gov/resource/light-curve-of-a-planet-transiting-its-star/)

The Jupiter-sized example gives a 1.056% edge-on dip over 3.20 hours. A 5.5° view grazes the disc and gives a 0.321% dip, while 8° misses it. Native checks covered disc overlap, transit duration, the symmetry of a circular transit, and share queries. Edge verified the same results over HTTP and from a local file, click and keyboard seeking, and layouts down to 320 pixels.

## 2026-11-30 Gravity assist

In `v1.14.0`, two massless probes pass opposite sides of a giant planet. The orbit view follows Giant and shows both trails, the planet's direction of motion, and the distance used for the speed comparison. The Project page opens a saved replay at departure.

We compare the speeds at the first outgoing sample outside the starting separation. Sampling both legs at almost the same distance makes it easier to see the lasting change in the Sun's frame after the temporary rise in planet-relative speed during the flyby. The experiment uses the normal sandbox solver, replay buffer, encounter finder, and share format. [NASA on gravity assists](https://science.nasa.gov/learn/basics-of-space-flight/chapter4-1/)

Both probes reached about 0.01504 AU from Giant. At departure, 38.15 days into the replay, the probe passing behind the planet gained 5.37 km/s relative to the Sun and the probe passing ahead lost 7.46 km/s. Each changed by less than 0.01 km/s relative to Giant. Halving the solver step preserved both saved checkpoints. Both Edge solver modes gave the same results and restored the bookmarked frame and selected probe.

## 2026-11-30 Rotating reference frames

In `v1.13.0`, the sandbox lets visitors choose any two massive starting bodies for the rotating view. The primary and secondary set the direction of the horizontal axis, and the plot still uses AU. The Project page links to an **Eccentric orbits** replay with Circle first and the Sun second.

We moved the coordinate transform out of the Lagrange experiment and reused it for any valid pair. The renderer calculates one frame transform per trail sample and shares it across bodies. A merger can end the chosen pair's history. The plot uses simulation coordinates at those frames and returns to the chosen pair when the visitor seeks back before the impact.

Version 5 setups record the ordered pair or store an explicit switch out of a preset's rotating view. The existing formats still open with their original defaults. Native checks covered mass-weighted translation, reversing the axis, missing bodies, and setup round trips. Edge verified the same view and playhead in both solver modes, with correct canvas selection and controls down to 320 pixels.

## 2026-11-30 Lagrange points

In `v1.12.0`, the **Lagrange points** scenario compares two massless probes in a circular Sun–Giant system. The rotating view keeps the massive bodies on the same axis, marks L1 and L4, and shows each probe's distance from its equilibrium point at the playhead. A saved replay on the Project page opens at 2.67 years. [NASA on Lagrange points](https://science.nasa.gov/solar-system/resources/faq/what-are-lagrange-points/)

We found L1 by solving the force balance with the same softening as the integrator. A first trial nudged both probes toward the Giant along the horizontal axis and produced a modest difference in their excursions. The released experiment uses the same 0.01 AU diagonal nudge for both probes. It gives a clearer view of L1's departure within the four-year window. The camera transforms each historical point with its own saved frame, so the trails agree with the rotating positions.

At four years, the L1 probe was 1.14837 AU from equilibrium and the L4 probe was 0.03689 AU away. The native checks covered bounded L4 motion across the whole run, convergence in the first half year, and setup-file restoration. The browser checks covered both solver modes, the rotating and inertial views, canvas selection, shared frames, and layouts down to 320 pixels.

## 2026-11-30 Arrival burn sensitivity

In `v1.11.0`, Transfer Lab accepts 0% to 150% of the circularizing burn in one-percent increments. The flight plot overlays the predicted orbit, and the arrival panel shows its eccentricity and turning radii alongside the estimates from the saved arrival state. The Project page opens a replay of the 65% example.

We kept the departure and coast fixed to isolate the effect of the second burn. The prediction uses the ideal arrival state with the adjusted tangential speed. The simulation uses the same velocity increment on the state reached by the integrator. Both use the existing orbit estimator. The replay still accepts the original on and off links, and shared custom burns use an integer percentage.

At 1.52 AU, a 65% burn produces a 1.30809 AU periapsis and a 1.52000 AU apoapsis. A 150% burn moves the opposite turning point to a 1.90383 AU apoapsis. The arrival radius stayed 37.5 km above target in both runs. Native checks covered six burn strengths at all three target distances. Edge verified matching Worker and local-file results, keyboard control, restored share links, and layouts down to 320 pixels.

## 2026-11-30 Transfer lab

In `v1.10.0`, **Transfer lab** adds a guided Hohmann transfer from 1 AU. The visitor chooses an inner or outer orbit, reads the two calculated changes in speed and their coast time, and steps through the resulting trajectory. Switching off the arrival burn preserves the transfer ellipse, and the **Later** jump shows the return to 1 AU. The Project page uses a capture from the experiment’s flight plot. [JPL orbital mechanics](https://spsweb.fltops.jpl.nasa.gov/portaldataops/mpg/MPG_Docs/MPG%20Book/Release/Chapter7-OrbitalMechanics.pdf)

The analytical plan sets the interval between saved frames so the two burns are exactly one half-period apart. The numerical run uses the existing solver and its softened gravity. The transfer link records the target, arrival setting, and playhead frame in a versioned query.

Native checks covered inward and outward burns, both arrival settings, and all three target radii. In Edge, the 1.52 AU plan used 2.929 km/s at departure and 2.636 km/s at arrival, separated by 258.3 days. The measured arrival radius was 37.5 km above the target and the arrival eccentricity was approximately 0.0000001533. The Worker and local-file modes agreed and reopened the one-burn version at the exact shared frame.

## 2026-11-30 Maneuver sequences

In `v1.9.0`, a run can schedule velocity changes at successive saved frames. Every row has a result and a jump to the frame before and after the change. The reference in **Compare maneuvers** keeps the commands before the chosen frame. The modified path includes the whole sequence.

We keep the plan chronological because the direction and target of a later maneuver depend on the state produced by the earlier ones. Removing a maneuver also removes its successors. Worker packets carry every result in the frame batch, and replay checks their order before accepting the batch. The energy correction accumulates each signed change from its own frame onward. Version 4 files and links carry the ordered sequence, and the original formats still open.

Native checks covered missing and reordered results, cumulative energy changes, plan removal, old setups, and a skipped maneuver followed by a successful one. In Edge, adding 3 km/s to Earth at frame 240 and 2.7 km/s at frame 326 raised the orbit to 1.535–1.541 AU with an eccentricity of 0.002001. Both solver modes agreed and restored both commands from links and files.

In the 532-body benchmark, the two-maneuver replay was ready in 1.44 seconds. Comparing from the second maneuver took 1.50 seconds to build the reference run. Playback with the comparison open measured a 16.7 ms 95th-percentile display interval.

## 2026-11-30 Maneuver comparison

In `v1.8.0`, **Compare with original** overlays both trajectories of the maneuver target under the timeline. Both positions use the same saved time and scale. The comparison reports their distance at the playhead and can jump to the largest shared separation from the maneuver onward.

We start the original calculation when the panel opens. Closing it during calculation cancels that work. A completed comparison is reused until the replay changes. The view keeps the target’s exact body ID so a merger ends its path. It scans each newly available frame once for bounds and the peak. Playback moves the markers over cached paths. Shared setup files retain their existing format.

Native checks covered partially available replays, gaps, ties, and the peak against an independent scan of the solver output. In Edge, adding 3 km/s at year 2 in **Sun & Earth** gave a largest separation of 2.537 AU at year 7, frame 840. Both solver modes agreed. In **Glancing impact**, the modified path continued after the original path ended at a merger, and the distance readout showed a gap.

The 532-body benchmark finished the original replay for comparison in 1.23 seconds. The additional packed replay used 15.61 MiB. With the comparison open, the 95th-percentile display interval was 16.7 ms.

## 2026-11-30 Scheduled maneuvers

In `v1.7.0`, the velocity planner can schedule one change at a paused frame. The replay starts from the same initial conditions and applies the vector after that interval’s contacts. The saved position stays fixed at the maneuver frame, and subsequent frames use the changed velocity. The timeline and speed chart mark the change. Removing the maneuver restores the original run at the same playhead position.

The solver reports the actual kinetic energy change with the result. The replay subtracts this contribution when calculating energy drift. The version 3 setup format stores the command and the playhead separately, and older snapshots still open. Changing the starting setup clears the command because the selected body and its velocity may differ in the rebuilt system.

Native checks compared the original and modified prefix frame for frame, verified the kinetic energy calculation, and checked collision ordering for a retiring body and its remnant. In Edge, adding 3 km/s to Earth at frame 240 preserved the position at 2 years and changed the rest of the orbit. Both browser solver modes agreed, including reopening the modified replay from a link and a file, and restoring the original after removal.

In the 532-body belt benchmark, a scheduled change at frame 240 became available in 0.40 seconds. All frames finished in 1.27 seconds. Playback with the orbit inspector visible measured a 16.7 ms 95th-percentile frame interval.

## 2026-11-30 Starting velocity planner

In `v1.6.0`, **Plan a velocity change** overlays a proposed orbit on the current estimate while editing initial conditions. The user chooses a positive speed change and a direction relative to the selected reference body. The proposal shows the new relative speed, orbital classification, periapsis, apoapsis, and period where defined.

The OCaml model adds one velocity vector to the selected body and recalculates starting energy before the ordinary solver runs. Because a setup already records each initial velocity, existing file and link formats carry the change. The latest edit can be undone until the body list or setup changes. [NASA on velocity changes during navigation](https://science.nasa.gov/learn/basics-of-space-flight/chapter13-1/)

Native checks covered all four directions with a moving reference, invalid inputs, closed and escaping orbits, composition and field retention, and undo. In **Sun & Earth**, adding 3 km/s along Earth’s relative velocity kept periapsis at 1 AU and gave an ideal apoapsis of 1.53674 AU. Edge measured 1.53677 AU at the farthest saved frame. Both browser solvers agreed, and setup links and files restored the new orbit.

With the orbit inspector open during playback, the 532-body benchmark measured a 16.7 ms 95th-percentile display interval and made all frames available in 1.23 seconds.

## 2026-11-30 Encounter finder

In `v1.5.0`, **Find close approaches** searches the active separation trace. Consecutive readings within the chosen distance form a pass. Blue bands mark the saved ranges, and each result jumps to the earliest frame with the smallest distance. The display reports relative speed at that frame and indicates when a pass extends to a replay boundary or ends because a body disappears.

We use the saved trace so every result can be inspected at the same frame and checked against the CSV. Finer closest-approach timing would need more samples near the encounter. The finder refreshes when new samples arrive, and seeking through completed data reuses the same passes.

Native checks covered equality at the threshold, tied minima, growing passes, relative velocity, and a gap after a merger. In Edge, the Kepler–Tess pair in **Close encounter** had two passes at or below 0.7 AU. Its closest saved separation was 0.0415258 AU at frame 264, or 2.20 years, with a relative speed of 20.4183 AU/yr. The browser results matched the exported trace in both solver modes.

With the finder open, the 532-body browser benchmark measured a 16.8 ms 95th-percentile display interval. All frames were ready after 1.15 seconds.

## 2026-11-30 Orbit inspector

In `v1.4.0`, **Orbit estimate** fits an instantaneous two-body conic from a saved frame. The Inspector lets the user pick a massive reference and shows eccentricity, direction, specific energy, the apsides, and period where defined. The sketch uses the same relative position as the estimate. It displays a full bound ellipse or a finite arc around an unbound encounter. [JPL on orbital elements at one instant](https://ssd.jpl.nasa.gov/orbits_doc.html)

The native checks cover circular, elliptic, parabolic, hyperbolic, and radial states, including a near-parabolic drawing and invariance when both bodies share a common position and velocity offset. Edge reproduced the clockwise example’s 0.7 to 2.8 AU apsides, accepted a new reference, and cleared the estimate when a merger left no reference in the frame. Rewinding restored the reference. The Worker and local-file modes agreed on the saved estimates.

The 532-body browser benchmark measured a 16.8 ms 95th-percentile frame interval with the Inspector open.

## 2026-11-30 Pinned telemetry and CSV export

In `v1.3.0`, the telemetry chart can pin a saved frame and show how the reading at the playhead differs from it. The pin stays at its time when the measurement changes. A new replay clears it. Missing values stay blank when a body is absent, and the difference between two energy drift readings is shown in percentage points.

CSV export uses the same saved series as the chart. It preserves frame indices, elapsed time in years, body and reference IDs when applicable, and round-trip numeric precision. It writes all frames that have arrived, including rows whose measurement is unavailable.

Native checks covered partial exports, units and IDs, merger gaps, and corrected energy drift. Edge downloaded and compared the 961-row lunar series and remnant speed series in both browser solver modes. The files matched byte for byte. The 532-body benchmark measured a 16.8 ms 95th-percentile frame interval.

## 2026-11-30 Elastic rebounds

In `v1.2.0`, **Impact outcome** selects a merger or a frictionless elastic rebound. The rebound impulse reverses the relative velocity along the contact normal. Both bodies retain their spin, radius, composition, and replay identity. The timeline marks the result with a blue dot and displays the normal speed.

The first Edge run showed about 36% energy drift at the close rebound. We subdivided the integration step locally when a drift predicted contact, bringing the drift at the first saved rebound frame to about 0.99%. Halving the base timestep kept that frame and agreed on normal speed within 1%. The finer run's drift was below 0.6%. [MIT on frictionless impulses](https://underactuated.csail.mit.edu/multibody.html)

Native checks covered unequal-mass head-on collisions, glancing conservation, simultaneous contacts, separating pairs, and replay identity. Edge ran both rules with the same **Glancing impact** setup. The rebound preserved both bodies and restored the same paused position in both browser solver modes. Its setup snapshot records the rule as version 2. The 532-body benchmark measured a 16.8 ms 95th-percentile frame interval.

## 2026-11-30 Elliptical and clockwise orbits

In `v1.1.0`, **Orbit shape** lets the user set eccentricity and orbital direction independently of spin. An elliptical placement starts at periapsis, so the existing initial-separation timestep estimate already accounts for the shortest distance to its primary. The preview draws the direction of travel and gives the closest distance, farthest distance, and ideal two-body period.

We used the solver’s softened potential to match orbital energy at both turning points. Cancelling the squared-distance difference keeps the calculation stable as the apsides approach each other. Existing circular placements use the same speed as before. A shared setup carries the starting position and velocity, so elliptical placements work with the existing archive format.

Native tests checked both directions, invalid and overlapping placements, and the estimated apsides and period for both a wide orbit and a close tracer. Edge measured 0.70000 AU and 2.80021 AU for a custom orbit targeting 0.7 and 2.8 AU. It also checked the preset, diagram, and shared frame on both solver paths. The 532-body benchmark measured a 16.7 ms 95th-percentile frame interval.

## 2026-11-30 Portfolio release

In `v1.0.0`, **Project** gives visitors a starting point with links to the mass comparison, the Moon’s orbit, a glancing impact, a layered planet, and the 532-body belt. The visuals come from the simulation itself. The comparison capture is from frame 418 at five times the reference mass, the Moon capture is from frame 380, and the impact capture is from frame 84.

The opam manifest records the compiler and direct dependency versions used for the release. The shell and Windows build scripts run the native tests and compile both browser bundles. GitHub Actions runs the same build on Ubuntu after pushes to `main` and on pull requests.

Edge checks covered the experiment links, layout at 320 and 390 px, the local-file solver, and reopening shared systems. The 532-body run measured a 16.7 ms 95th-percentile frame interval, with all frames ready in 1.22 s. [Benchmark details](browser-benchmark.md)

## 2026-11-30 Replay telemetry

In `v0.9.0`, the sandbox plots speed, separation from a chosen body, and system energy drift. The graph follows the existing playhead. Its lowest and highest values jump to their original saved frames. A trace reads only the newly available data from the replay buffer, and the cursor moves without redrawing the completed curves. Each body’s graph ends at its merger, and the remnant starts a new trace.

The **Earth & Moon** trace ranged from 0.00256956 to 0.00257015 AU. The narrow range required more significant figures on the vertical axis so each tick showed a distinct value. In **Glancing impact**, the chart and inspector agreed on roughly 0.4974% corrected energy drift at the first saved frame after contact.

Native checks covered streaming values, extrema, missing frames, and the before-and-after impact data. Edge verified chart seeking, 390 px layout, and matching telemetry in the Web Worker and the local-file solver. The 532-body benchmark measured a 16.7 ms 95th-percentile frame interval with telemetry visible.

## 2026-11-30 Share custom sandbox systems

In `v0.8.0`, **Share setup** captures the starting bodies, inspector selection, and optional replay frame. Keeping the starting conditions makes the same snapshot useful as a link and as a JSON file. A downloaded file includes every body. A built-in preset can use a shorter link that identifies the preset. An edited 531-body belt produced a 178,075-byte setup file and reopened from that file.

The OCaml decoder checks the snapshot before it can replace the current system. Opening a saved replay uses the normal solver. Playback stays paused while the requested frame becomes available, and a saved remnant selection resolves against the rebuilt impact events. Loading a second run cancels the one it replaces.

Native checks covered all preset round trips, a layered world with a Unicode name, invalid data, and remnant selection. Edge restored a custom world at frame 417 and the impact remnant at frame 128. The worker and local-file solver agreed on the custom world’s recorded position. The guided comparison checks still passed, and the 532-body sandbox measured a 16.7 ms 95th-percentile frame interval.

## 2026-11-30 Guided portfolio comparison

In `v0.7.0`, **Compare runs** overlays two Earth trajectories with a single timeline. The changed run starts from the same positions and velocities and varies only the outer planet’s mass. Each run is plotted relative to its own star. Key-moment links jump to the initial frame, the closest saved pass, and the largest separation at the same simulated time. **Share this frame** restores the mass choice and frame from the URL.

Early runs with a coarser step made the fivefold-mass pass look like a much larger deflection. We shortened the solver step to about ten minutes and kept the timeline’s 480 saved intervals. At half that step, each changed run still placed both key moments on the same frames and shifted the sampled Earth positions by less than 0.005 AU. With five times the reference mass, the closest saved pass occurs 0.575 years in, and the largest separation is about 0.388 AU near year 2.61.

Native checks confirmed exact agreement at equal masses and round-tripped all four mass choices through share links. Edge checks covered playback, rapid mass changes, clipboard, layout at 390 px, and reopening a link on the Worker and local-file paths. The 532-body sandbox benchmark again measured a 16.8 ms 95th-percentile frame interval.

## 2026-11-30 Layered interiors and dipole fields

In `v0.6.0`, a body's recipe can include quartz and forsterite, or assign one material to the core and another to the mantle. The **Layered world** preset has a 32.5% iron core by mass. Its core takes up about 55.1% of the radius, because the radii are calculated from each layer’s volume. The inspector draws those proportions as a cutaway.

We kept the physics inputs for a dynamo explicit. The simulation uses the entered spin and reports whether the user assumed convection and a conducting liquid core. The field starts unspecified. The user can enter a surface strength for a separate dipole visualization. The preset shows 25 µT at the equator’s surface and 3.125 µT at two body radii from the center. Recipes and field settings stay outside the orbit solver.

Native checks covered density, layer radius, mineral mass accounting, field falloff, invalid inputs, and the absence of an inferred field. Edge checks covered the form, cutaway, and seeking in both the Web Worker and the local-file solver. The 532-body browser benchmark measured a 95th-percentile frame interval of 16.8 ms on the reference desktop.

The next milestone is the portfolio release, starting with a guided comparison and shareable setup.

## 2026-11-30 Spin and mergers

In `v0.5.0`, a body can spin clockwise or counterclockwise, and a contact can merge two massive bodies. The solver checks the space covered during each drift so a fast body can collide between saved frames. The first browser check exposed a large numerical energy change in the impact demo. Splitting the step at contact and using finer steps in the demo brought its corrected drift below 1% at the first frame after the impact.

Every remnant gets a new identity. Replay stores the identity and material inventory changes as events beside the existing numeric frame buffer. That lets the timeline rewind to the original bodies without drawing their trails under the remnant's name. The **Glancing impact** preset merges Ferrum and Silica around day 1.07 and leaves a remnant spinning once every 16.55 hours.

Native checks cover fast collisions, near misses, simultaneous contacts, conservation, and replay. Edge checks confirmed the same impact timeline in the worker and the local-file fallback. The 532-body benchmark still measured a 16.7 ms 95th-percentile display interval, with the full replay ready in 1.23 seconds on the reference desktop.

The next milestone is magnetic fields and richer materials. The spin input and remnant inventory give that work a starting point.

## 2026-11-30 Browser performance

The 50-body belt in `v0.3.0` spent 62 ms inside the Start click on the reference machine, because it calculated the full replay before returning. In `v0.4.0`, a Web Worker streams the first playable frame and then batches the remaining frames. The first frame has a worker startup cost, but the controls are available while the rest of the orbit is calculated.

We switched the integrator to reusable numeric arrays and packed replay frames into one fixed-size buffer. This kept the existing leapfrog method and force law. The 532-body preset met the display target in Edge, with a 16.7 ms 95th-percentile frame interval and 15.61 MiB of stored replay data. Direct force calculation was fast enough for this milestone. [Benchmark setup and results](browser-benchmark.md)

The native checks compare streamed frames with the direct solver and reject duplicate or out-of-order data. Browser checks cover early playback, cancellation, seeking, and the cooperative fallback. Spin and impact events are next, with the timeline as the first place to see them.

## 2026-11-30 Moons and asteroid belts

In `v0.3.0`, the Earth and Moon preset exposed a problem with the original planet-scale settings. The old softening length of 0.003 AU was larger than the 0.00257 AU orbit we wanted. We reduced it to 0.000001 AU and let the initial separations and masses determine a suitable fixed integration step and run length. Timeline snapshots keep their own cadence. [JPL lunar distance](https://cneos.jpl.nasa.gov/glossary/LD.html)

The follow camera uses the target's position at each saved frame, so both current positions and trails show motion relative to the same body. Asteroid tracers use one-way gravity. This lets the belt simulate 48 orbiting particles while the two massive bodies continue to pull on each other.

Native checks verified the lunar period and its convergence at a smaller step, along with the tracer force rules. Edge checks covered adding a Moon around Earth, keeping Earth in view while inspecting the Moon, placing both kinds of asteroid, and replaying the belt.

The next milestone is browser performance. The belt gives us a repeatable starting point for profiling the solver, display, and replay memory before raising the tracer cap.

## 2026-11-30 Planet composition

In `v0.2.0`, a planet can take its radius from an elemental recipe. We chose mass percentages because they let us estimate each ingredient's share of the volume from its density. The initial model uses solid reference densities and adds the ingredient volumes to estimate the planet's size. We store the recipe outside the orbit solver so the timeline can show it without adding composition data to each physics snapshot.

The **Compare compositions** scenario makes the difference visible. Its iron-rich and silicon-rich planets have the same mass, but their estimated radii are about 5,635 km and 8,285 km, respectively. The radius comparison uses a shared scale independent of the orbit view.

Native checks cover the density calculation, invalid and fractional totals, recipe retention during replay, and the equal-mass preset. Edge checks covered both creation modes, live estimates, validation, timeline replay, and the comparison display.

The next milestone is moons and asteroids. The first experiment will be a planet and its moon, with a timestep and softening length suited to the shorter orbit.

## 2026-11-30 Roadmap and version history

We agreed to build composition first, followed by moons and asteroids, browser performance, and spin and collisions. Magnetic fields come later because a field model needs inputs for the planet's interior and rotation as well as its elemental makeup. The roadmap includes a demonstration and verification criteria for each release.

The `v0.1.0` tag points to the first deployed simulator at commit `54753a5`. The roadmap and this journal are tracked on `main`, so future changes to either have their own Git history.

The next milestone starts with a small element catalog and a pure OCaml calculation that turns a fixed mass and a valid recipe into a density and radius. The first demonstration will compare two equal-mass planets with different recipes.

## 2026-11-30 First playable gravity sandbox

Orbit Lab started as an OCaml portfolio project. We chose a planar gravity simulator where visitors can place a body, watch every body respond to gravity, and inspect the same moment more than once. The Sun and Earth, binary stars, and close encounter examples provide starting systems.

We kept the physics and playback state separate from the browser interface. The engine uses fixed-step leapfrog integration. The timeline reads stored snapshots, so jumping to a frame returns the same state after restarting or changing playback speed.

Bonsai was the first frontend choice. Its dependencies could not be resolved on the native Windows toolchain because opam excludes `core_unix` there. The first browser build uses direct js_of_ocaml bindings. The OCaml simulation and typed playback actions can be reused by a later Bonsai frontend.

Native tests checked the two-body orbit, the effect of a third body, momentum and energy conservation, time reversal, invalid input, and replay. A headless Edge check exercised planet creation, playback, seeking, restarting, stepping, switching presets, and drawing the orbit view. That build was deployed as the first private preview.
