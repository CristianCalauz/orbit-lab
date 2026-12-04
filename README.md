# Orbit Lab

Orbit Lab is a browser sandbox for planar Newtonian gravity. Place a planet, change the starting system, and watch each body's path respond to all the others. You can pause, step, and revisit any saved point to inspect its speed, position, and the system's energy drift.

The [project overview](dist/project.html) introduces the experiments, shows captures from real replays, and explains how the OCaml physics and browser playback fit together. In a running copy, open **Project** from the header.

Open **Compare runs** to change the outer planet’s mass and overlay Earth’s path in both runs. The timeline opens at the closest saved pass in the changed run. Try **Same starting positions** and **Largest separation at the same time** to see how the paths diverge. **Share this frame** gives you a link that restores the chosen mass and exact timeline position.

Open **Transfer lab** to send a probe from 1 AU toward a circular orbit at 0.72, 1.52, or 2 AU. Adjust **Arrival burn strength** from 0% to 150% and compare the predicted periapsis, apoapsis, and eccentricity with the replay. Try **Skip burn** and jump to **Later** to see the probe return to 1 AU. **Share this frame** saves the target orbit, burn strength, and playhead position in a link.

Choose **Lagrange points** in the sandbox and start the simulation. Both probes begin 0.01 AU from equilibrium. Use **End of run** to compare their distances after four years. Toggle **Rotating view** to watch the same saved motion from the usual simulation frame.

In any sandbox system with two or more massive bodies, open **Rotating view** and choose the two starting bodies that define the frame. **Swap bodies** reverses the axis at the same playhead position. Try **Eccentric orbits** with the Sun and Circle as the pair to watch Ellipse move in their frame. **Share setup** saves the active pair and current time.

Choose **Gravity assist** and start the simulation to compare two probes passing opposite sides of Giant. The orbit view follows the planet. Use **Closest pass** to see their speed near the planet, then **Departure** to compare each probe's outgoing speed with its approach.

Open **Transit lab** to watch a planet cross a star and plot the visible starlight. Under **Transit fit**, choose **Radius and angle**, then open **Fit sensitivity** below the light curve. Click the error plot or move the trial-angle slider to compare the two stellar brightness models at the same angle. Turn on **Overlay the alternate trial** to see its shape on the light curve. **Share this frame** preserves the selected trial along with the observation and replay frame.

Open **Photometry and noise** to compare one simulated visit with the average of 1, 4, or 16 visits. Choose **Correlated** under **Simulated noise** to see brightness errors persist across neighboring samples. Change **Fit noise model** to refit the same measurements under a different assumption. Turn on **Fit mid-transit time** to compare the shaded timing ranges. A shared link reproduces the measurements and fits.

Use **Download CSV** at the bottom of the photometry panel to export the full 481-sample window with measurements, fitted values, and residuals.

Under **Interval coverage**, choose **Transit depth** or **Transit midpoint** and run 128 or 512 trials. Switch between the 68.3%, 90%, and 95% nominal levels to compare results on those same trials. Shared setups preserve the quantity, nominal level, and trial count. Rerunning with the same setup reproduces the trials, and the 512-trial run starts with the same first 128 stacks.

**Paired outcomes** shows how many stacks were covered by both fits, each fit alone, or neither fit. The coverage gap subtracts the selected fit’s rate from the matching fit’s rate.

Open **Inspect a trial** after a run to compare the two estimates and their intervals against the simulated value. Filter by outcome and choose a trial by its draw number. Changing the nominal level updates the intervals and the filtered list. The inspector keeps the current trial selected when it still matches the filter.

Choose **Share this trial** to copy a link to the selected draw. Opening the link reruns the seeded experiment, opens the inspector, and selects that trial. The link saves the analysis settings and trial number independently of the light-curve playhead.

**Download trials CSV** exports every trial at the displayed nominal level. Each row records the simulated value, both estimates and intervals, their coverage and search-limit flags, the paired outcome, and the setup query. Depth is in ppm and midpoint timing is in seconds relative to nominal. Each interval field is a JSON array of `[start, end]` pairs, so separate timing bands retain their gaps. A missing midpoint has a blank estimate and an empty interval array.

Open [`dist/index.html`](dist/index.html) to run the bundled app. Choose **Binary stars** and start the simulation to see both stars move around their shared center of mass. Try **Close encounter** to see a system where the initial circular orbit approximation breaks down.

**Sun & Earth** starts near perihelion at 147.1 million km and reaches about 152.1 million km at aphelion. **Earth & Moon** starts at mean perigee and uses the Moon's mean orbital eccentricity of 0.0549. Both presets use planar two-body models with measured mean radii and sidereal rotation periods. The Sun uses a representative rotation period. Body markers on the map are enlarged for legibility. [NASA Earth fact sheet](https://nssdc.gsfc.nasa.gov/planetary/factsheet/earthfact.html) · [NASA Moon fact sheet](https://nssdc.gsfc.nasa.gov/planetary/factsheet/moonfact.html) · [NASA Sun fact sheet](https://nssdc.gsfc.nasa.gov/planetary/factsheet/sunfact.html)

In **Sun & Earth**, the map marks perihelion and aphelion on a to-scale ellipse. Move the playhead from zero to 0.5 years to see Earth's distance cross the range in the Inspector. Use **Open Solar System** to explore the Sun and eight interacting planetary systems, starting from JPL data for 1 January 2026 TDB. **Inner planets** zooms in while keeping distances to scale. [Solar System model and validation](docs/solar-system-model.md)

In **System**, use **Find body by name** and **Body type** to filter the bodies at the current frame. In **Large asteroid belt**, choose **Tracers** and search for **Belt 500** to inspect that tracer. **Clear** resets both filters and restores the list's previous tracer expansion.

Use **Download bodies CSV** to export every match at the current frame, including tracers in a collapsed group. Each row includes the preset, frame, time in years, body ID, name, type, mass in solar masses, radius and position in AU, and velocity in AU per year. Positions and velocities use the simulation frame. The download's filename includes the preset and frame number.

To see a selected body's elemental percentages, open **Elemental breakdown** in the Inspector. Earth shows a bulk estimate by mass. The Sun shows mass shares for the photosphere. The Moon shows a crust-and-mantle estimate based on the O’Neill model, with oxide percentages converted to elemental mass shares and normalized. Each profile links to its source. [McDonough's bulk Earth estimate](https://www.mso.anu.edu.au/PSI/PSI_Meetings/Entries/2007/6/27_The_bulk_composition_of_the_Earth_%282%29_files/Treatise%20on%20Geochemistry%202003%20McDonough.pdf) · [Asplund, Amarsi and Grevesse's solar abundances](https://arxiv.org/abs/2105.01661) · [Charlier et al., Table 1](https://orbi.uliege.be/bitstream/2268/240256/1/Charlier%20et%20al%202018%20LMO.pdf#page=3)

In **Layered world**, select **Strata** to compare its iron and forsterite recipe with the corresponding elemental shares. In **Glancing impact**, leave the breakdown open and scrub across contact to see the remnant's combined composition.

The body CSV also records density in g/cm³ and its basis, spin period in hours and direction, and surface field strength in microteslas and its model. A stationary body has direction `none` and a blank period. A configured surface field is an `illustrative_dipole`.

The composition fields give the basis, the known shares of iron, nickel, silicon, carbon, magnesium, and oxygen, and the unknown share. The appended fields record sulfur, calcium, aluminum, and other elements grouped by the reference model. The basis is `recipe`, `bulk_reference`, `merger_inventory`, or `unspecified`. Each share is a fraction of the body's total mass from 0 to 1. The Sun's photosphere and Moon's silicate estimates are available in the Inspector. Massless tracers and probes leave the physical property and composition fields blank.

Quartz (SiO₂) and forsterite (Mg₂SiO₄) contribute elemental mass shares based on their ideal formulas and abridged standard atomic weights. A zero in a known element column means the recorded composition accounts for none of that element. [Quartz formula](https://pubchem.ncbi.nlm.nih.gov/compound/Quartz) · [Forsterite formula](https://handbookofmineralogy.org/pdfs/forsterite.pdf) · [CIAAW atomic weights](https://ciaaw.org/abridged-atomic-weights.htm)

In the sandbox, use **Share setup** to copy a link or download a setup file. Opening the panel pauses an active replay and captures the current frame and selected body. Use **Open setup file** to restore a download. Large custom systems use setup files, while unmodified presets have short links.

Shared setups also remember the magnetic probe distance, latitude, cutaway side, pinned distance, and whether **Field by latitude** is open. Loading an older setup starts the probe at two radii on the equator with the comparison closed.

After starting a simulation, use **Replay telemetry** below the timeline. Plot the selected body’s speed, its separation from a reference body, or the system’s energy drift. Click the chart or either extreme value to jump to its saved frame. Use **Pin current frame** to compare another point on the timeline, or **Download CSV** to export the selected series.

Choose **Near-side tide** and a massive reference body to plot the same outward acceleration shown in **Orbit estimate → Tidal forces**. In **Tidal encounter**, select **Nacre**, set **Haven** as the reference, and click **Highest saved value** to jump to frame 426. The chart and CSV keep gaps when either body is absent or the pair overlaps.

Open **Fluid Roche passages** under the tidal chart to see consecutive saved frames at or inside the fluid Roche distance. Blue bands mark the saved portions of each pass. The list shows the minimum separation as a ratio to the fluid estimate and jumps to that saved frame. Entry and exit times marked **≈** interpolate between neighboring samples. For Nacre and Haven, the demo enters at about 4.32 hours, leaves at about 6.34 hours, and reaches a minimum of 0.7334 times the estimate.

With **Near-side tide** active, **Share setup** saves the reference body, the pinned frame if present, and whether **Fluid Roche passages** is open. The setup file and compact link restore the chart after rebuilding the replay. **Project → Open the saved Roche passage** opens an example paused at frame 426 with frame 800 pinned.

With **Body separation** selected, open **Find close approaches** and enter a distance in AU. Each highlighted pass shows the closest saved distance and relative speed, with a button to jump there. Try **Close encounter** with Kepler selected, Tess as the reference, and a threshold of 0.7 AU.

Open **Orbit estimate** in the Inspector to read the selected body’s instantaneous orbit relative to a massive body. The estimate follows the playhead and draws a bound ellipse or a portion of an open path.

In setup, expand **Plan a velocity change** under **Orbit estimate**. Enter a speed change in km/s and choose a direction to see the proposed orbit alongside the current one. In **Sun & Earth**, try adding 3 km/s along Earth’s velocity relative to the Sun. **Apply change** updates the starting setup, which you can run or share. **Undo change** restores the latest edit to the selected body’s velocity.

To change a velocity during a run, pause on a saved frame after the start and open the same planner. **Schedule maneuver** rebuilds the replay and pauses at the change. Pause at a later frame to add the next maneuver. Each row has **Previous frame** and **Maneuver frame** buttons. **Remove maneuver** drops the last change, while **Remove this and later** removes a suffix of the sequence and keeps the current playhead position.

Open **Compare with original** below a single maneuver, or **Compare maneuvers** for a sequence. Choose a maneuver to compare the full sequence to a reference run with only the earlier changes. The affected body’s two markers move with the playhead. **Largest separation** jumps to the widest gap from the chosen frame onward.

The [roadmap](#development-roadmap) tracks planned versions and how to verify each one. The [development journal](docs/development-journal.md) records what changed, why we chose it, and what we learned. The [design, usability, and accessibility plan](docs/design-usability-accessibility-plan.md) records the interface goals, browser results, and checks that require a physical device or screen reader.

To build a planet from elements and minerals, open **Add body**, select **Composition** under **Sizing**, and enter percentages by mass that add to 100%. The form previews the density and radius before placement. Open **Elemental preview** to see the resulting percentages and how they change as you edit a valid recipe. The preview also works with **Core + mantle**. The **Compare compositions** scenario shows two equal-mass planets side by side at the same radius scale.

To build a variant of an existing recipe, select a composed body in setup and choose **Use recipe in Add body** in the Inspector. A mixed recipe fills the ingredient percentages. A layered recipe fills the core, mantle, and core mass share. Use the draft to set the new body's mass, orbit, rotation, and field, then choose **Place body**.

To change an existing massive body's mass or size, choose **Edit body** in the Inspector during setup. The mass field starts at the body's saved mass. Changing mass updates the mean density at a manual radius or the estimated radius for a recipe. The editor flags a radius that would overlap another body.

**Save changes** applies the draft to the same body at its saved starting position and velocity. The next run uses the new mass for gravity and the timeline is recalculated. Scheduled maneuvers keep their frame numbers, so their elapsed time can change if the timeline duration changes.

Under **Rotation** in **Edit body**, change the spin period, direction, or starting orientation before running the simulation. In **Starting orientation**, 0° points right along the simulation's positive x-axis, and 90° points up. The marker preview follows the angle you enter. The Inspector reports the orientation relative to the simulation axes at the selected frame. Use a period of zero to keep the marker fixed.

The merger model uses the revised spin to calculate a remnant's rotation. The remnant's marker starts along the contact direction.

Choose **Set radius** to enter an explicit radius in AU and preview the mean density. The input starts at the current radius. Saving this mode clears the composition recipe and any core dynamo assumptions while retaining the configured illustrative field. In **Sun & Earth**, choose **Mixed recipe** or **Core + mantle** to replace the bulk reference with a custom recipe and compare the resulting radius with Earth's measured size.

The first switch between **Mixed recipe** and **Core + mantle** starts from the valid recipe in the other format when available. With two ingredients, the denser material starts in the core at its original mass share. With one ingredient, both layers start with that material and an equal split. With more than two, the editor suggests the two largest ingredients by mass and asks you to enter a core share. The dialog keeps each sizing draft until you save or cancel. Saving a mixed recipe clears the core's dynamo assumptions while retaining any configured illustrative field.

Choose **Earth & Moon** for a 180-day run with the camera centered on Earth. **Asteroid belt** starts with a star, a giant planet, and 48 massless tracers. **Large asteroid belt** demonstrates 32 massive bodies and 500 tracers. Select a dot or expand **Asteroid tracers** to inspect its path. Use **Add body** to place your own moon, massive asteroid, or tracer around an existing massive body.

In **Tidal encounter**, select **Nacre** and open **Orbit estimate → Tidal forces**. Run the replay and scrub toward frame 426 to compare the farthest distance with the close pass. The near-side tide rises from about 0.032 m/s² to 0.699 m/s², and the separation falls below the fluid Roche estimate.

In **Tidal locking**, select **Nacre** and open **Orbit estimate → Tidal locking forecast**. With the example tidal response of 1 s, the moon starts with a 4-hour spin and approaches a synchronous period of about 18.69 hours. Use the slider to preview different forecast times. Doubling the response halves the time to reach the same spin.

Set **Reduce spin difference (%)** to see the time needed to reach a target between 0% and 100%. **Jump to target** moves the slider to the first position that reaches it. The chart marks the calculated time with a dashed line. Targets past the selected span still show their elapsed time.

Use **Forecast span (relaxation times)** to choose 1, 5, 10, 20, or 50 primary relaxation times. Changing the span snaps the cursor to the nearest sample at the same elapsed time, or to the new endpoint if the time falls outside it. The charts and both CSV downloads use the selected span.

Enter a value in **Elapsed time to inspect (yr)** and choose **Go to time** to inspect the nearest forecast sample. The control offers to extend the span when needed, and the slider shows the elapsed time of the selected sample.

Open **Plan a tidal response** to estimate the response needed to meet a goal by a chosen elapsed time. Choose **Spin reduction** to use the selected spin target, or plan for accumulated heat with **Heat share (%)** or **Heat amount (J)**. A joule target must be positive and below the displayed heat limit. Enter an amount such as `4e27` to use scientific notation. **Use as second response** opens the comparison with the estimated response and copies the equivalent heat share for heat plans.

For a spin target, heat target, or heat peak outside the current preview, **Extend and jump** chooses the smallest available span that includes the event. Target jumps seek the first sample that meets the target. The heat peak seeks the nearest sample. Events beyond all available spans keep their calculated times in the readout.

Open **Heating and torque** to see how braking torque and heating power fall while accumulated heat rises. **Heat left** shows the energy the forecast can still generate after the selected time. In the example the initial power is about \(6.20\times10^{18}\) W, and the generated heat approaches \(5.21\times10^{27}\) J.

Open **Compare tidal responses** and enter a second response. The two forecasts use the same body, orbit, and elapsed time selected by the primary forecast slider. The table shows each time to the chosen reduction target, spin difference remaining, heating power, heat generated, and heat left.

Below the comparison table, the spin curves share an axis from the start through the selected forecast span. The dashed horizontal line shows how much spin difference can remain at the chosen reduction target. Colored dots show when each response reaches it. **Jump to second target** moves to the first shared slider sample that meets the second response’s target. Click anywhere on the chart to move the slider and update both columns.

The heating power chart uses watts for both responses on the same elapsed-time axis. It marks when the curves cross and reports the crossing time even when it falls past the preview. Click the power chart to seek the same forecast slider.

The accumulated heat chart shows both responses in joules. Each curve starts at zero and approaches the shared energy limit at a rate set by the response. The starting spin difference and the body's rotational inertia determine that limit. Clicking this chart seeks the same forecast slider.

The accumulated heat chart also marks the largest gap and identifies which response leads. The gap peaks when the heating powers cross because power is the rate of heat accumulation. **Jump to peak difference** moves to the nearest slider position. For a peak beyond the chart, the readout still gives the calculated time and amount.

Enter a **Target share of final heat (%)** below the accumulated heat chart to compare the times each response needs to generate that amount. The chart shows the target line and marks each crossing within the preview. The readout gives the target in joules and offers a jump to each available crossing on the shared timeline. Clear the field to remove the target.

Open **Heat in an interval** to measure how many joules each response generates between two elapsed times. Enter a time directly, or move the forecast cursor and press **Use cursor** beneath **Start** or **End**. The button takes the exact sampled time. The accumulated heat chart shades the part of the interval in view, and the calculation also accepts entered times beyond the preview. **Share setup** saves both times with the comparison.

**Jump to start** and **Jump to end** move the forecast cursor to the nearest sample. An endpoint beyond the current preview offers to extend it to the smallest span that reaches that time. Each jump keeps both entered endpoints.

Use **Start interval at cursor** to move the whole interval to the current forecast sample and measure the same length of time there. The graph, totals, and interval CSV follow the moved endpoints.

**Move to equal heat** places an interval of the current length where both responses generate the same modeled heat. The option appears for distinct responses with a positive heat budget and a positive interval length.

The interval difference chart plots the second response’s heat minus the primary response’s heat for each possible start across the preview. The curve uses the measured interval length. A marker shows where the lead changes. Select a start on the chart to move the interval and forecast cursor together.

**Largest sampled leads** marks the strongest advantage each response reaches in the current preview. Use **Jump** to select that exact interval and forecast sample. A response appears in the list when it leads at some sampled start.

Open **Strongest modelled leads** to include starts between chart samples. The model compares the preview boundaries with the point where the slope of the heat difference is zero. Use **Use interval** to measure the calculated start and end and export that interval’s exact endpoints.

**Heat leads by interval length** compares those strongest leads across 101 lengths from zero to the forecast horizon. Use the slider or select a point on the chart to inspect both leads and their best start times. **Use interval** measures the chosen lead at its listed endpoints. **Download length CSV** records both leads and endpoints for every sampled length.

**Best sampled lengths** marks the largest lead in each curve. Select **Jump** to inspect that length and **Use interval** to measure it. If two lengths produce the same maximum lead, the marker uses the shorter one.

**Best modelled lengths** finds the strongest lead for each response across all start times and lengths in the duration chart’s range. Select **Use interval** to apply the computed start and end. **Download interval CSV** records those exact endpoints, including lengths between chart samples.

Each modelled result shows the endpoints and the heat produced by both responses over that interval. **Download best intervals CSV** saves one row per available optimum, with its leading response, exact endpoints, duration, both heat totals, and the signed difference.

The shared timeline under **Best modelled lengths** puts both intervals on the same elapsed-year scale. It follows the forecast cursor and marks the preview horizon if an interval extends past it. Select either band to measure that interval at its exact endpoints.

Use **Jump to start** and **Jump to end** under the shared timeline to move the cursor to the nearest forecast sample. The preview can expand to reach a later endpoint. If expanding it changes the modelled optima, the current measurement appears as a separate **Measured interval** band.

**Download curve CSV** exports a row for each of the 501 sampled starts, with both interval endpoints, the chosen length, both heat totals, and their signed difference. If the interval cannot be represented at a sampled start, the start remains in the file and the unavailable fields are blank.

The interval readout shows which response generated more heat and by how many joules. **Download interval CSV** saves a single row with both body IDs, response settings, exact start and end times, both heat totals, and the signed difference. A positive difference means the second response generated more heat.

**Download comparison CSV** exports both responses in columns at each of the 501 primary slider positions. Each row includes elapsed years, body IDs, responses, spin and heating readings, and heat remaining in joules. The spin reduction target and each time to reach it travel with the rows when available. The heat target columns record the percentage, target joules, and the exact crossing time in years for each response. Crossing times remain available beyond the plotted span. Unavailable readings have empty cells.

Open **Forecast curves** to compare the spin difference and heating power as fractions of their starting values and heat generated as a fraction of its limit. Click the chart to set the forecast slider. **Download forecast CSV** exports all 501 slider positions, including the body IDs, response, elapsed time, signed spin and torque, power, heat generated, and heat remaining in labeled units.

With a forecast open, **Share setup** captures its reference body, response, reduction target, elapsed-time slider position, and open panels. An open comparison with a valid response travels with the setup, including its heat target if specified. **Project → Open the saved tidal response comparison** opens Nacre's 2 s and 4 s responses at about 26.65 years with a 95% reduction target.

Choose **Glancing impact**, then select **Merge bodies** or **Elastic rebound** under **Impact outcome**. Start the simulation and use **Before** and **After** to compare the saved frames around contact. A gold diamond marks a merger. A blue dot marks a rebound. Use **Spin period** and **Spin direction** when placing a massive body to customize its rotation.

Choose **High-speed impact** to start with **Fragment when fast** selected. A purple diamond marks a breakup. After the impact, select **Remnant 1** or **Debris 1** to inspect the mass, composition, and trajectory of either product. The same starting setup can be run with any of the three impact outcomes.

Choose **Eccentric orbits** to compare a clockwise ellipse with a counterclockwise circle. To create your own, open **Orbit shape** while placing a body. Eccentricity 0 produces a circle, and values between 0 and 1 produce ellipses. An ellipse starts at its closest point to its primary. The preview displays its closest and farthest distances and estimated period.

Choose **Layered world** to inspect a planet's iron core, forsterite mantle, and dipole field. To build your own, select **Core + mantle** under **Sizing**, choose each material, and enter the core's share of the mass. In **Magnetic field**, choose **Illustrative dipole** and enter the strength at the surface equator in microteslas.

In setup, open **Edit body → Magnetic field** to adjust a body's illustrative field and preview the strength at two body radii from the center. Choose **Unspecified** to clear the dipole. For layered bodies, edit the core assumptions in the same section and check the dynamo status with the draft's spin.

In the Inspector's **Interior & field** panel, use **Probe distance** and **Magnetic latitude** to sample the field from one to four body radii and from pole to pole. The marker follows both sliders. The readout gives the physical distance and field strength during setup or replay. In **Layered world**, hold the probe at two radii and move it from the equator to a pole to compare 3.125 µT with 6.25 µT.

Tap, click, or drag on either side of the cutaway to set both sliders together. A point inside the body samples the surface at that latitude. A point past the outer limit samples at four radii.

The arrow at the probe shows the local field direction. The **Inclination** readout gives the angle from the local horizontal and labels it as inward or outward. At 45° N, Strata's dipole points about 63.4° inward. [NOAA magnetic inclination convention](https://www.ncei.noaa.gov/products/geomagnetism-frequently-asked-questions)

Open **Field strength by distance** to see the curve at the selected magnetic latitude. The strength axis uses a logarithmic scale in microteslas. The mint dot follows the probe, and the caption gives the surface and four-radius readings. At Strata's equator, those readings are 25 µT and 0.3906 µT.

Choose **Download field profile CSV** to save the selected body's profile at the current frame and latitude. It contains 61 samples at 0.05-radius intervals with distances in body radii and kilometers, strength in microteslas, and inclination in degrees, positive inward. The `selected_probe` column marks the current slider position. Unavailable readings leave their strength and inclination cells blank.

Open **Field by latitude** to compare the equator and poles at the current probe distance. The strength axis is linear across that range, and the mint dot follows the probe's latitude. At two radii, Strata's field is 3.125 µT at the equator and 6.25 µT at either pole.

Choose **Pin current distance**, then move the probe to compare the dashed gold reference with the live sweep on a shared microtesla scale. Both markers follow the current latitude, and the pin readout gives the reference strength there. The pin stores a distance in body radii and uses the selected body's field. Pin again to replace it or choose **Clear pin** to remove it.

**Current ÷ pinned strength** compares the two local readings at the probe latitude. Pinning two radii and moving to three gives 0.2963×. The ratio uses the samples before display rounding and remains available whenever both local readings are positive and finite.

With a distance pinned, choose **Download comparison CSV** to save both sweeps and their ratios at all 181 integer latitudes. Each row gives both distances in body radii and kilometers, identifies the selected probe latitude, and keeps available readings when part of a sweep falls outside the numeric range.

The inclination chart below it shows the angle from the local horizontal. It runs from −90° at the south pole through 0° at the equator to +90° at the north pole. The ideal curve depends only on latitude. Its marker follows the current probe when that reading is available. [MIT OpenCourseWare dipole model](https://ocw.mit.edu/courses/8-02-physics-ii-electricity-and-magnetism-spring-2007/378f66ab154c54f34f58ab72fbcf9414_ch9sourc_b_field.pdf#page=25) · [NOAA inclination convention](https://www.ncei.noaa.gov/products/geomagnetism-frequently-asked-questions)

Choose **Download latitude sweep CSV** for 181 one-degree samples at the fixed probe distance. It uses the same columns as the distance profile. The filename includes the distance in body radii and the `selected_probe` column marks the current latitude.

## Build

The app uses OCaml, Dune, and js_of_ocaml. The browser bundle runs as a static site, and all calculations run on the device. The [opam manifest](orbit-lab.opam) pins the compiler and direct build dependencies used for the release.

```sh
opam switch create 5.2.1 5.2.1
opam install . --deps-only --with-test
opam exec -- sh build.sh
```

Use an existing OCaml 5.2.1 switch if it is already available. On Windows, `.\build.cmd` runs the same checks and stages both browser bundles. It uses the project-local toolchain if available. The [GitHub Actions build](.github/workflows/build.yml) runs the native tests and compiles both browser entry points on Ubuntu.

Serve the `dist/` directory over HTTP locally or deploy it to a static host to run the Web Worker. Opening `dist/index.html` as a local file uses the same solver in short slices on the main thread.

## How the model works

- The two coordinates describe a plane inside ordinary inverse-square gravity. In the chosen units, distances are in AU, time is in years, and masses are in solar masses. The model uses \(G = 4\pi^2\) in those units.
- Each pair of massive bodies contributes equal and opposite forces. Tracers feel gravity from massive bodies and contribute none. A leapfrog integrator advances every body, with a softening length of 0.000001 AU. It checks for and resolves contact between massive bodies during each drift. Close encounters can still produce integration error, which the energy inspector helps reveal. [REBOUND on test particles](https://rebound.hanno-rein.de/ipython_examples/Testparticles/)
- A new body's starting position and velocity come from a two-body calculation based on its chosen primary, starting distance and angle, eccentricity, and orbital direction. The subsequent trajectory accounts for every additional body.
- The app saves 960 intervals per run. The initial separations and masses set an estimate of the shortest orbital timescale. The solver takes at least 160 steps per estimated period and the timeline spans at most 32 of those periods, up to the scenario's usual duration. The solver step is independent of the saved interval and playback speed, so seeking always returns the same state.
- The solver normally runs in a dedicated Web Worker. It sends the first playable frame, then transfers batches of frames as they finish. The replay stores positions, velocities, and energy in a single Float64 buffer. Switching scenarios or returning to setup cancels the calculation. [HTML Standard on Web Workers](https://html.spec.whatwg.org/multipage/workers.html#scope)

[`lib/physics.ml`](lib/physics.ml) contains the integrator. [`lib/scenario.ml`](lib/scenario.ml) validates initial conditions, and [`lib/session.ml`](lib/session.ml) defines the model and typed actions. [`web/browser.ml`](web/browser.ml) and [`web/plot.ml`](web/plot.ml) connect that model to the browser. The native OCaml checks cover the two-body orbit, momentum and energy conservation, time reversal, invalid input, and replay.

## Composition model

[`lib/materials.ml`](lib/materials.ml) stores solid reference densities for iron, nickel, silicon, carbon as graphite, quartz, and forsterite. It validates mass percentages in hundredths of a percent, so 33.33%, 33.33%, and 33.34% add to exactly 100%. [NIST reference densities](https://physics.nist.gov/PhysRefData/XrayMassCoef/tab1.html) · [Handbook of Mineralogy on quartz](https://www.handbookofmineralogy.org/pdfs/quartz.pdf) · [Handbook of Mineralogy on forsterite](https://www.handbookofmineralogy.org/pdfs/forsterite.pdf)

For each ingredient, the model divides its mass by its reference density to estimate its volume. The sum gives the planet's volume, which determines the mean density and the radius of a sphere. The estimate assumes constant solid densities and additive volumes. With manual sizing, the inspector computes mean density from the entered mass and spherical radius. [NASA solar mass and radius](https://nssdc.gsfc.nasa.gov/planetary/factsheet/sunfact.html) · [JPL astronomical unit definition](https://cneos.jpl.nasa.gov/glossary/au.html)

For two uniform concentric layers, the core's share of the radius is the cube root of its share of the volume. The density estimate uses the same solid reference values even when the user assumes a conducting liquid core. It omits pressure, temperature, and phase changes.

## Magnetic field model

[`lib/magnetism.ml`](lib/magnetism.ml) describes an ideal exterior dipole. If the user enters a surface equatorial strength \(B_s\), the equatorial strength at distance \(r\) from the center is \(B_s(R/r)^3\), where \(R\) is the planet's radius. The **Layered world** example drops from 25 µT at the surface to 3.125 µT at two radii from the center. The cutaway shows a slice through the dipole axis. The field is a visualization and has no effect on trajectories. [MIT OpenCourseWare on the magnetic field of a dipole](https://ocw.mit.edu/courses/8-02-physics-ii-electricity-and-magnetism-spring-2007/378f66ab154c54f34f58ab72fbcf9414_ch9sourc_b_field.pdf)

At magnetic latitude \(\lambda\), the probe scales the equatorial reading at the same distance by \(\sqrt{1 + 3\sin^2\lambda}\). The ideal dipole therefore has the same strength at equal northern and southern latitudes, and twice the equatorial strength at either pole for a fixed distance. [MIT OpenCourseWare, dipole components and latitude](https://ocw.mit.edu/courses/8-02-physics-ii-electricity-and-magnetism-spring-2007/378f66ab154c54f34f58ab72fbcf9414_ch9sourc_b_field.pdf#page=25)

Orbit Lab uses the illustrative polarity that points inward at the north pole and outward at the south pole. Inclination is positive inward from the local horizontal. [MIT OpenCourseWare dipole direction](https://ocw.mit.edu/courses/8-02-physics-ii-electricity-and-magnetism-spring-2007/378f66ab154c54f34f58ab72fbcf9414_ch9sourc_b_field.pdf#page=25) · [NOAA inclination convention](https://www.ncei.noaa.gov/products/geomagnetism-frequently-asked-questions)

The inspector lists missing dynamo inputs using the body’s spin and the user's assumptions about a conducting liquid and convection. A merger preserves material masses, while its layer structure and field are unspecified. [NASA planetary dynamo overview](https://science.gsfc.nasa.gov/attic/sunearthday.nasa.gov/2012/transit/dynamo.php)

### Estimate a dipole from the core

In **Layered world**, select the planet and open **Edit body → Magnetic field → Estimate from the core**. With the conducting-liquid and convection assumptions checked and a nonzero spin, try an effective convective flux of 2 W/m², an Ohmic dissipation share of 100%, and a core equatorial dipole to core RMS ratio of 10%. The solid reference core density stands in for the fluid density. The equation gives about 7.071 mT RMS in the core and 118 µT at the surface equator for that recipe. The flux and percentages are example assumptions.

The estimator uses the rapidly rotating dynamo scaling \(B_\mathrm{rms} = \sqrt{2\mu_0 c f_\mathrm{ohm}\rho^{1/3}} (Fq_0)^{1/3}\), with \(c=0.63\), core density \(\rho\) in kg/m³, and effective convective flux \(Fq_0\) in W/m². The supplied equatorial ratio projects the core RMS field onto the equatorial dipole at the core boundary. The dipole then falls off by \((R_\mathrm{core}/R)^3\) to the planet's surface. The scaling assumes convection can sustain a dynamo and rotation is fast enough for the modeled regime. The simulator uses nonzero spin and the two checkboxes as prerequisites and leaves the validity of those physical assumptions to the experimenter. [Christensen, Holzwarth & Reiners, equation 2](https://doi.org/10.1038/nature07626)

**Copy estimate into dipole** puts that surface strength into the existing field control. Save the body to keep the value in setup files and links. The estimator inputs belong to the current draft. Changing the inputs produces a new preview that can be copied again.

## Orbit accuracy lab

Open **Accuracy lab** to compare the sandbox's leapfrog solver and classical fourth-order Runge–Kutta (RK4). Choose a circular orbit or one of three eccentricities, and run for 1, 4, or 8 reference orbits. The replay shows the selected solver at a chosen step size and at half that step size. Shared links save the solver, eccentricity, step count, run length, error view, and frame. [MIT on the classical RK4 method](https://web.mit.edu/10.001/Web/Course_Notes/Differential_Equations_Notes/node5.html)

**Replay view** offers total distance, two signed position components, orbital element drift, conservation diagnostics, and a round-trip check. Radial error is positive outward from the star. Transverse error is positive toward increasing angle, perpendicular to the reference radius. The two components combine by Pythagoras to give the total distance. **Peak error** jumps to the largest sampled magnitude in the chosen view for the selected step size. [CCSDS Orbit Data Messages, Annex A](https://www.nasa.gov/wp-content/uploads/2023/09/ccsds-orbit-data-messages.pdf#page=57)

The **Semimajor axis** and **Eccentricity** views describe how the size and shape of the fitted two-body orbit change. At each saved frame, the sandbox orbit estimator derives both elements from the simulated star-relative position and velocity. The charts show the signed differences from the reference axis of 1 AU and the chosen reference eccentricity. Axis drift is displayed in kilometers for bound ellipses. Eccentricity drift is unitless. [JPL on osculating orbital elements](https://ssd.jpl.nasa.gov/orbits_doc.html#orbital-elements)

The **Energy drift** and **Angular momentum drift** replays plot signed percentage changes around zero. The table shows the current drift, largest sampled magnitude, and signed drift at the end of the run. **Peak drift** jumps to the largest magnitude for the selected step size. The **Compare by** setting controls the sweep and force budget independently of the replay view.

The angular momentum diagnostic measures the change in specific angular momentum relative to its initial magnitude. Reconstruct it from the CSV using the exported star-relative state. Compute `h = x * vy - y * vx` and report `100 * (h - h0) / abs(h0)`, where `h0` is the first sample for that step size. [JPL Fundamentals of Orbital Mechanics, §7.2.2](https://spsweb.fltops.jpl.nasa.gov/portaldataops/mpg/MPG_Docs/MPG%20Book/Release/Chapter7-OrbitalMechanics.pdf)

In **Round-trip error**, use **Turnaround time** to reverse both bodies' velocities at any saved frame after the start. The return pass uses the original step size and runs for as long as the forward leg to that point. Return frame 0 matches the chosen turnaround, and **Return end** reports the residual position and velocity errors relative to the initial state. Velocity comparisons restore the original direction. The round-trip table reports the force evaluations for one pass to or from the turnaround. The sweep and budgets measure the full forward run. [Hut, Makino and McMillan on leapfrog and time symmetry](https://ntrs.nasa.gov/citations/19950050037)

**Round-trip error growth** shows how many kilometers per day the position mismatch changes over each saved interval. The rate belongs to the end of the interval, and negative values show where the gap shrank. **Fastest growth** jumps to the largest positive rate for the selected step size. The angle buttons jump to the peak for either step size and show the Kepler reference angle measured from periapsis at the matched forward frame.

**Error growth by reference angle** overlays one curve per matched forward orbit on the same 0°–360° axis. Each curve follows the forward reference angle while the return replay visits those angles in reverse. Choose either integration step or select a peak in the table to open its return frame. If the turnaround is partway through an orbit, the chart includes only the measured part of that orbit.

In **Phase comparison**, select **Matched solver work** to compare leapfrog at 480 steps per orbit with RK4 at 120. The elapsed interval and reference angles are shared. Leapfrog uses one extra force evaluation per pass for initialization, and each chart uses its own vertical scale. The table shows both peak rates and their angles. Selecting an angle opens that solver and step size at its peak.

Set **Replay view** to **Matched Kepler error** to compare the same step counts over the full forward horizon. Both charts use the same vertical scale in kilometers. Each curve follows one orbit, with the shared periapsis displayed at 360° for the preceding orbit and 0° for the following orbit. Select a table angle to open that solver’s forward replay at its peak position error.

Use **Position component** in that view to switch between total distance, signed radial error, and signed transverse error. Positive radial error points outward from the star. Positive transverse error points perpendicular to the radius toward increasing angle. The signed charts use the same symmetric scale for both solvers. Each peak uses the largest magnitude in its orbit, and the table keeps the sign.

**Peak error by eccentricity** compares both solvers at eccentricities 0, 0.3, 0.6, and 0.8 over the selected forward horizon. Each point is the largest sampled magnitude across the run, with the sign retained for the two components. The vertical scale is linear within 1,000 km of zero and logarithmic beyond it. The component selector is shared with the phase chart. Select a measured peak to open its eccentricity, solver, and frame.

Enter a **Maximum peak magnitude** in kilometers to find the least work each solver needs at each eccentricity. The planner tests 120, 240, 480, and 960 steps per orbit and includes errors exactly at the tolerance. **Closest tested** marks a run outside the tolerance and opens the smallest measured magnitude. A 960-step result opens the 480/960 replay at the peak shown in its half-step column. The plan follows the selected component and forward horizon.

**Work by tolerance** shows the exact changes in least tested work for the selected eccentricity. Each curve starts at the smallest tolerance that solver meets and steps down when a cheaper run qualifies. Both axes are logarithmic. The dashed marker follows the current tolerance. Select a threshold in **Work changes** to apply its exact value and open the measured peak.

**Run length under both limits** combines the component tolerance with **Maximum force evaluations**. It tests 1, 4, and 8 reference orbits for the selected eccentricity and reports the longest tested fit for each solver. A qualifying cell uses the least work at that run length. **Closest under cap** shows the smallest measured error among affordable runs. **Above work cap** shows the cheapest tested run. The two limits stay in sync with the component tolerance and force budget controls.

**Time above tolerance** follows each affordable run selected by the planner. Thick bars show excursions above the tolerance, and open circles mark the first saved sample back within tolerance after each excursion. The table reports the total time above tolerance, the number of excursions, and whether the run ends above the limit. Select the first crossing or recovery day to open its replay. Duration runs from the first saved sample above the limit to the next one at or below it, or to the final frame if the error stays above.

**Longest fit by eccentricity** applies those limits to all four tested eccentricities in one chart. Each solver's bar shows its longest qualifying run. A dash marks a shape with no tested fit for that solver. The table shows the step count and evaluations for each fit. Select a run to open its measured peak, or use **Edit limits** to return to the shared controls.

**Time above tolerance by eccentricity** holds the selected run length, error tolerance, and work cap fixed across all four tested eccentricities. It uses the detailed planner's choice for each pair. The percentage divides the number of saved intervals above tolerance by the total intervals in the run. A colored dot marks a measured 0%, and a dash marks a candidate above the work cap. Select a percentage to replay its first crossing or its peak if the run stays within tolerance.

**Time above tolerance by work cap** holds eccentricity, run length, and tolerance fixed. Each solver's curve starts at its first affordable run and steps when the detailed planner selects a different tested resolution. The marker and highlighted rows follow the current cap. Select a threshold to apply that cap and open the first crossing or peak of the chosen run. The sweep is available with a tolerance alone.

**Share target planner** finds the cheapest tested run at each eccentricity that spends at most the entered percentage of saved intervals above the error tolerance. It checks all four resolutions for each solver. The target includes equality and accepts values from 0% through 100%. When no run meets it, **Closest tested** shows the smallest measured share, with ties favoring less work. An optional work cap flags choices above it. A crossing at the final sample contributes zero intervals, so use the run-length planner to require that every saved sample stay within tolerance.

**Share target by run length** compares 1, 4, and 8 orbits at the selected eccentricity under the same tolerance, share target, and work cap. Each solver's longest fit uses the cheapest tested resolution that satisfies both limits at that length. **Closest under cap** shows the smallest share among affordable runs. **Above work cap** shows the cheapest tested candidate, and a dash marks its place in the chart. Every result links to its first crossing or peak error.

**Longest run meeting the share target** applies those limits to all four tested eccentricities. Each bar and table entry uses the longest qualifying result from the detailed run-length planner. The table shows the measured share, steps per orbit, and evaluations, and each qualifying result opens its replay.

**Longest run by share target** holds the eccentricity, error tolerance, and work cap fixed. Each solver's curve starts at its first tested fit and steps when a longer run becomes possible. The table lists the exact inclusive percentage and least tested work at each transition. Select a threshold to apply it and open the replay. The curve is available with an error tolerance and work cap, and the marker follows any selected share target.

**Minimum share by work cap** compares the smallest measured share each solver can achieve as the cap increases. Choose 1, 4, or 8 orbits in the chart. Each solver's curve steps only when spending more evaluations lowers its best measured share. The markers follow the selected cap and share target. Select a table row to apply both exact values and open the corresponding replay.

Switch **Compare by** to **Share target** to see the minimum work each solver needs at progressively stricter targets. Each curve begins at its strictest tested fit. The highlighted row shows the cheapest fit at the current target, and the summary reports when a solver has no tested fit. Choosing a threshold applies its exact sampled percentage and cap. The saved setup link opens the same view.

**Cost of a stricter share target** compares the least tested work at two percentages for the current eccentricity, run length, and error tolerance. It searches all tested resolutions regardless of the current cap. Enter a baseline and a stricter target at or below it. Extra evaluations are shown when both targets have a tested fit. Choose a fit to apply its exact cap and target and replay the run. The two comparison inputs stay in place and travel with setup links.

Enter a **Work cap** to see how many evaluations each stricter fit has to spare or needs. An equal count is marked **At cap**. The cap is shared with the other work planners, and the detail and both overview tables update together. Clearing the cap leaves the target comparison available.

**Work cap across all runs** counts the stricter outcomes for Leapfrog, RK4, and both solvers combined across the full 24-case grid. Within-cap totals include exact matches. The missing-fit counts remain available with a blank cap, and the summary stays complete when you filter or change the overview slice.

Select a count to see its matching cases with their run lengths, eccentricities, and cap margins. Select the solver in a case to inspect its baseline and stricter fits. The Accuracy lab's setup link restores the open case list.

**Download cases CSV** exports the open list across all tested run lengths and eccentricities. It uses the cap report's columns. Replay links for available fits reopen the same case list with the selected solver scope and comparison cap. Missing-fit cases can be downloaded with a blank cap, and an empty list disables the download.

**Fits within each work cap** plots the cumulative count of stricter fits across the full grid. A step includes every fit that costs exactly that many evaluations. Open **Exact caps** to compare the solver counts and apply a cap to all planners. The table keeps one-evaluation differences visible, and the curve remains available when the cap is cleared.

**Download thresholds CSV** records the exact caps, cumulative solver counts, and cases still over the cap or without a tested fit. Each row includes the tolerance, both share targets, and the comparison cap at export. Append its `setup_query` to the app's `index.html` to open the same experiment and frame at that row's threshold, including offline.

Enter a **Comparison tolerance** to overlay a second curve for the same error component and share target. Both curves use the same work cap. Either exact-cap table can apply it, and saved setup links include both tolerances. The threshold CSV contains the primary counts, and its setup queries restore the comparison curve.

With both tolerances and a work cap set, **Cases that change cap status** lists the solver runs that move between within cap, over cap, and no tested fit. Each row shows the required work on both sides where a tested fit exists. Select a solver to open both tolerance tracks for that case.

**Replay tolerance crossings** measures both limits on the selected-step trajectory. The tracks share the replay playhead and show time above each tolerance. Open **Jump to crossings and returns** to seek an exact saved frame. **Share this frame** restores the case, both tolerances, and the selected crossing or return, including offline.

**Download crossings CSV** exports one row per excursion, with the tolerance track, signed errors, exact frames, and measured time above each limit. Append a row's `crossing_setup_query` or `return_setup_query` to `index.html` to reopen that frame with both tolerances. Excursions that remain above tolerance have blank return fields.

Turn on **Compare half-step replay** to show both tolerances on the finer trajectory. Both charts use the same elapsed-time axis and playhead. The comparison stays open in shared links, and the CSV includes both trajectories when shown. Use `steps_per_orbit` to identify the trajectory that produced each row.

Purple bands mark intervals where only one trajectory is above a tolerance. **Tolerance disagreements** counts those intervals for each limit. Open **Jump to disagreement boundaries** to see which run was above and seek either boundary. The end marks the first frame outside that window. **Share this frame** preserves the boundary and both trajectories.

**Disagreement intervals by resolution** compares 120/240, 240/480, and 480/960 steps per orbit with the same tolerances, solver, component, eccentricity, and run length. The bars show the fraction of saved intervals that differ. Select a pair to open its charts and windows at the current playhead.

The **Force evaluations** column lists the full-run cost for each replay in the same order as the step counts. RK4 uses four evaluations per step. Leapfrog uses one per step plus the initial evaluation.

Use **Edit cap** to change the shared force budget. Each pair shows whether both replays fit, only the selected step fits, or both are over. A replay that uses exactly the cap fits. Changing the cap preserves the selected resolution and playhead.

**Download resolution CSV** saves all three pairs with both tolerance counts, both force-evaluation totals, and the current cap status. Append a row's `setup_query` to `index.html` to open that pair at the saved playhead. When the cap is empty, the cap column is blank and the status is `no_cap`. Pairs with zero disagreements still have a row.

**Work and disagreement by solver** puts Leapfrog and RK4 side by side for all three pairs. Both columns use the same eccentricity, error component, run length, tolerances, and cap. Use **Open pair** to inspect that solver's replay and tolerance windows at the current playhead.

Each stacked bar covers the full run for one tolerance. Green shows **Both within**, purple shows **Disagree**, and orange shows **Both above**. The counts give the exact number of intervals in each segment. An error equal to the limit counts as within.

**Download solver CSV** saves all six results with the resolution report's columns followed by `primary_both_above_intervals`, `comparison_both_above_intervals`, `primary_both_within_intervals`, and `comparison_both_within_intervals`. Each row's `setup_query` opens the solver comparison with that pair selected at the saved playhead. The file includes rows above the cap and rows with zero disagreements.

**Download disagreements CSV** records one row per window with both tolerances, both step counts, the replay above the limit, and the duration in intervals and days. Append `start_setup_query` or `end_setup_query` to `index.html` to open either boundary with the comparison active. The `end_frame_exclusive` can be the final saved frame. The download is available when the comparison has at least one window.

**Download changed cases CSV** exports the displayed rows with both tolerances, statuses, work counts, the shared cap, and the share targets. Missing fits leave their work cells blank. Append the row's `setup_query` to `index.html` to reopen the comparison at that case. A shorter run opens at its last frame when the saved playhead falls beyond it.

Use **Stricter fit** to focus either overview on solver results within the cap, over the cap, or with no tested fit. Equality counts as within the cap. The missing-fit filter works without a cap. A row stays visible when either solver matches, and the other solver's cell is blank. Saved setup links retain the filter, while CSV downloads cover the scopes named on their buttons.

**Share-cost highlights** shows each solver's largest increase across all four eccentricities and three run lengths, including ties at a positive maximum. The missing-fit list shows which cases have a baseline fit only and which miss both targets. Select a case to open its detailed comparison and keep the target pair and current cap.

Use **Rank by** to switch between **Extra evaluations** and **Percentage increase**. The percentage is the added evaluations divided by baseline evaluations, multiplied by 100. Each winning case shows its baseline and stricter work counts. The ranking compares exact ratios before rounding the display, and saved setup links retain the selected view.

**Additional work by eccentricity** applies that pair to all four tested orbit shapes. Choose a run length in the chart to update both comparisons and the replay. A dot marks zero additional work and a dash marks a missing fit. Select an eccentricity in the table to inspect its baseline and stricter runs.

Switch **Compare by** to **Run length** to see the same comparison for 1, 4, and 8 orbits at a fixed eccentricity. Select a run length to see its two detailed fits. The replay keeps the current frame or moves to the last frame of a shorter run.

Use **Measure** to display **Percentage increase** for each row and on the chart axis. The highlights and chart share this setting. A zero percentage still marks two fits with equal work, and a missing fit keeps its own label. Saved chart links retain both the measure and the comparison view. CSVs provide the baseline and stricter evaluation counts used in the calculation.

**Required work by run length** compares the minimum tested evaluations that meet the same tolerance and share target at 1, 4, and 8 orbits. The optional work cap is marked on the chart when it falls within the plotted range. Select a fit to apply its required cap and open the replay. When all tested resolutions miss the target, **Closest tested** opens the run with the smallest measured share and keeps the current cap.

**Required work by eccentricity** compares those caps across all four tested orbit shapes at a common run length. Choose 1, 4, or 8 orbits to change the comparison and replay together. Both solvers use the same error component, tolerance, and share target.

**Final position error by turnaround** compares eight evenly spaced turnarounds across the full forward run at the two displayed step sizes. The dashed line marks the current turnaround. Choose a time in the table to jump to the end of its return and inspect the velocity error alongside the position error.

The star and planet start at periapsis on a 1 AU orbit. The reference uses the unsoftened two-body Kepler equation to compute a cycle of 120 positions. Each repetition adds 120 saved intervals. Both solvers use the same 0.000001 AU gravitational softening. Extending the run preserves the step size and the positions at earlier frames. Position error is the star-relative distance from the reference at the same time. Peak energy drift is the largest absolute energy change relative to the initial energy magnitude, measured at the saved frames. [JPL on Keplerian positions](https://ssd.jpl.nasa.gov/planets/approx_pos.html) · [REBOUND on the leapfrog method](https://rebound.hanno-rein.de/integrators/leapfrog/)

The **Resolution sweep** plots both solvers at 120, 240, 480, and 960 steps per orbit. Each row’s observed order is `log₂(previous error / current error)`. At order 2, halving the step cuts the measured error to one quarter. At order 4, it cuts the error to one sixteenth. The guide follows the selected solver's expected order and passes through its finest measured point. Switching solvers or step counts reuses the saved trajectories. [NASA on estimating convergence order from the log-log slope](https://www.grc.nasa.gov/www/wind/valid/tutorial/spatconv.html?force_isolation=true)

**Force evaluations** counts calls to the gravitational acceleration calculation in each replay. In this collision-free setup, leapfrog uses one per step plus initialization. RK4 uses four per step. At eccentricity 0.6 over four orbits, 120 RK4 steps per orbit use 1,920 evaluations and peak at 2.477 million km of position error. At 480 steps per orbit, leapfrog uses 1,921 and peaks at 14.001 million km.

Set **Horizontal axis** to **Force evaluations** to compare both methods on a shared logarithmic work scale. The sweep table shows exact evaluation counts for the selected solver in this view. The position error budget still uses the measured peak in kilometers. Shared links and the CSV setup query preserve the axis choice.

Enter a **Peak position error budget** in kilometers to find the fewest tested steps per orbit whose measured peak is within budget for the selected solver. The table and budget use total position error. The table marks each qualifying run and can open a replay pair that includes the recommended resolution. If the budget is below all four results, the planner shows the lowest measured error. Shared frames also preserve the budget.

Set **Maximum force evaluations** in the **Force budget** panel to compare the best measured result from each solver within that cap. Counts include the entire replay and the cap includes runs at exactly that count. If the measured peaks are equal, the recommendation favors the run with fewer evaluations. **Show best replay** opens the pair containing the overall winner. The force-axis chart marks the cap when it falls within the plotted range. Shared links and the CSV setup query save both budgets.

Set **Compare by** to **Energy drift** to plot the peak absolute energy change as a percentage of the initial energy magnitude. The sweep and force budget use the selected comparison metric, and the kilometer budget uses peak position error. Energy drift has its own measured refinement ratios. The chart shows the theoretical convergence guide in position mode. Shared links and CSV setup queries preserve the comparison metric.

**Download replay CSV** writes two rows per saved frame, one for each step size displayed in the replay. Each row includes elapsed days, the Kepler position, the simulated position and velocity relative to the star, all five error measurements, and signed energy drift. The headers specify units, and unavailable orbital elements leave their cells empty. Use the `setup_query` column with the app’s `index.html` to reopen the same view and frame, including from a local copy.

**Download return CSV** pairs each return state with its matching forward state and records the position and velocity errors at both step sizes. In **Round-trip error growth**, it also exports the signed rate in km/day and matched reference angle in degrees. The rate at the turnaround is empty because there is no preceding return interval. For samples with rates, the forward orbit is `1 + floor(forward_frame / 120)`. The `setup_query` restores the diagnostic, turnaround, selected return frame, and integration step shown in the phase chart.

**Download turnaround CSV** writes the final position and velocity errors and the force evaluations per pass for both step sizes at each of the eight turnarounds. Each row's `setup_query` opens that turnaround at its return end.

**Download matched peaks CSV** writes a peak for each solver and reference orbit, with its step count, force evaluations, and angle. In the round-trip comparison it records the growth rate and return frame. In **Matched Kepler error** it records total distance or the selected signed component and the forward frame. Each row links to the corresponding replay and restores the component.

**Download sweep CSV** in the eccentricity panel writes the two matched-work peaks for each eccentricity. It records the exact signed error, the reference angle and forward frame, and a link to the corresponding replay.

**Download tolerance CSV** records the recommended step count, force evaluations, whether the run meets the tolerance, its signed peak, and the replay column to inspect. The setup links preserve the component, horizon, and tolerance.

**Download curve CSV** records the exact tolerance at each work change, its signed measured peak, the tested step count, and the replay column. Each setup link applies that threshold and opens its peak.

**Download run-length CSV** records both limits, the fit or fallback for each solver and run length, the signed peak, and the replay column. The setup links preserve the limits and open the selected run length.

**Download crossing CSV** records the status of all six runs and the exact sample and replay link for each first crossing. Total run work and work through the crossing frame have separate columns.

**Download excursions CSV** gives each excursion its own row with the start frame, end frame, signed errors, sample interval count, elapsed days, and replay links. `total_above_intervals` and `total_above_days` describe the entire run and repeat on its rows. An excursion open at the end has a final frame and no recovery link. A crossing at the final frame contributes zero elapsed intervals.

**Download share CSV** records each eccentricity and solver pair, including the selected step count, the exact interval numerator and denominator, and the first crossing or peak replay. Rows for candidates above the work cap retain the cheapest tested work and leave the measured fields empty.

**Download work-cap CSV** records each change in the selected run for the current eccentricity, run length, and tolerance. Each row includes the exact inclusive cap and measured interval counts. Its replay link applies the recorded cap.

**Download target CSV** records the chosen result for each eccentricity and solver. The exact interval share, target status, and optional cap comparison are separate columns. Each replay link preserves the target and shared limits.

**Download run-length target CSV** records all six decisions, exact saved interval counts, and replay links. Each link preserves the chosen orbit count as well as the common tolerance, target, and work cap.

**Download longest runs CSV** gives each eccentricity and solver a row. A fit records its exact length, sampled share, work, and replay. Rows marked `no_tested_fit` keep the common limits and leave the run fields empty.

**Download share thresholds CSV** records each change in the longest tested run, including its exact `minimum_share_target_percent`, work, saved interval counts, and replay link. A link applies that threshold to the shared planner.

**Download work and share CSV** records each strict improvement in the minimum sampled share for the selected run length and eccentricity. Replay links apply the recorded share target and force cap together.

**Download required work thresholds CSV** orders the same measurements by increasing share target for each solver. The exact target and cap are preserved, and each replay link opens the share-target view.

**Download comparison CSV** in **Cost of a stricter share target** records both targets, statuses, required evaluations, sampled interval counts, and the difference for each solver. A missing fit leaves its measured fields and replay link empty.

**Download eccentricity comparison CSV** exports the same measurements and replay links for both solvers at all four shapes. Each link restores its own eccentricity while keeping the target pair.

**Download run length comparison CSV** exports the six solver and orbit-count decisions for the selected eccentricity. Each replay link restores the target pair, applicable cap, and run-length view.

**Download full 24-row CSV** on either added-work view exports all four eccentricities, all three run lengths, and both solvers for the current target pair. Rows are ordered by run length, eccentricity, and solver. Each available replay opens its detailed comparison with the original tolerance and target pair.

All four share-cost exports append `force_evaluation_increase_percent` after the replay fields. It is a numeric percentage computed from the exact work counts. Equal work is recorded as `0`, and a missing fit leaves the percentage empty.

Set a work cap to enable **Download cap comparison CSV**. This report includes all 24 decisions and adds `comparison_force_cap`, `stricter_cap_margin_evaluations`, and `stricter_cap_status`. Positive margins are spare evaluations, negative margins are shortfalls, and zero means the stricter fit is exactly at the cap. A missing fit leaves the margin empty. The report's replay links restore the comparison cap alongside the measured trajectory.

With **Stricter fit** filtered, **Download visible results CSV** exports the matching solver cells in the current view. It uses the cap report's columns and keeps the filter, measure, view, and comparison cap in replay links. The missing-fit filter can export with a blank cap. An empty view disables the download.

**Download required caps CSV** records all six solver and run-length results, with the tested resolution, exact interval counts, target status, and replay link. For a fit, the link applies the recorded required cap. For a closest-tested result, it opens the measured run with the existing cap or with the cap field empty.

**Download all 24 results as CSV** in the eccentricity comparison covers all four shapes, three lengths, and two solvers. Each link restores its shape and length along with the cap, share target, and replay frame.

**Download longest-fit CSV** exports one row per eccentricity and solver under the shared limits. Each fit records its signed peak, replay column, and setup link. Rows marked `no_tested_fit` record the limits and leave the run fields empty.

## Guided comparison

The reference run starts with the Sun, Earth, and an outer planet of 0.001 solar masses at 1.24 AU. The changed run multiplies only that mass. Both runs use the reference starting positions and velocities, so the changed planet’s velocity is held fixed even when its mass changes. The chart subtracts each run’s star position before overlaying Earth’s paths. Separation is the distance between Earth’s two positions at the same simulated time.

[`lib/comparison.ml`](lib/comparison.ml) defines the experiment, calculates the key moments, and encodes links. Both runs use the production solver and replay buffers with 480 saved intervals over three years. The solver advances by about ten minutes per step. The closest pass and largest separation refer to saved frames. Native checks halve the integration step and verify that those frames stay the same and that the sampled paths shift by less than 0.005 AU for each changed mass.

The share link records the experiment version, mass multiplier, and saved frame in its query string. A static host can open the link directly and recompute the runs in the browser. Links on a private deployment follow that deployment’s access settings.

## Transfer lab

The probe starts on a 1 AU circular orbit around a one-solar-mass Sun. For radii `r₁` and `r₂`, the Hohmann ellipse has semimajor axis `a = (r₁ + r₂) / 2`. The planner uses `v = √(μ(2/r − 1/a))` along the ellipse and `v_c = √(μ/r)` on each circular orbit. Differences between those speeds give the signed burns. The time between them is `π√(a³/μ)`. [JPL orbital mechanics](https://spsweb.fltops.jpl.nasa.gov/portaldataops/mpg/MPG_Docs/MPG%20Book/Release/Chapter7-OrbitalMechanics.pdf)

[`lib/transfer.ml`](lib/transfer.ml) places both burns on saved frames with the calculated coast time between them. The experiment uses the sandbox solver and replay buffer. For the 1.52 AU target, the plan gives burns of 2.929 and 2.636 km/s and a 258.3-day coast. The browser replay reached within 37.5 km of the target radius and measured an arrival eccentricity of about 1.53 × 10⁻⁷.

The slider scales the signed arrival velocity increment and keeps the departure burn and coast time fixed. The prediction estimates the orbit from the ideal tangential velocity and target position. The replay column estimates the orbit from the saved position and velocity at arrival. The same instantaneous change in velocity leaves the arrival radius fixed while changing the shape of the next orbit. The link format still accepts `arrival=on` and `arrival=off`. Intermediate and extra burns use an integer percentage in the same field. [NASA on orbital transfers](https://science.nasa.gov/learn/basics-of-space-flight/chapter5-1/)

## Lagrange points

A one-solar-mass Sun and a 0.01-solar-mass Giant start on circular orbits about their barycenter, 1 AU apart. L1 lies between the Sun and Giant. L4 forms an equilateral triangle with the two bodies. The secondary's low mass puts this circular system in the range where small disturbances near L4 can produce bounded motion. [NASA on Lagrange points](https://science.nasa.gov/solar-system/resources/faq/what-are-lagrange-points/) · [JPL on the circular restricted three-body problem](https://ssd.jpl.nasa.gov/tools/periodic_orbits.html)

[`lib/lagrange.ml`](lib/lagrange.ml) finds L1 by bisecting the horizontal acceleration balance with the solver's softened gravity. Both probes receive the same diagonal position offset and start at rest relative to the rotating frame. Their subsequent motion uses the normal solver. The rotating view projects each saved position and each point on the trail using that frame's barycenter and Sun–Giant axis. The readings are distances from the original equilibrium points. The built-in initial conditions enable the overlay. Edited systems open in the standard sandbox view.

## Rotating reference frames

[`lib/camera.ml`](lib/camera.ml) centers the view on the selected pair's mass-weighted barycenter and points the positive x-axis from the primary to the secondary. Each trail point uses the pair's orientation at its own saved frame. Positions on the plot are still in AU, so the bodies can move closer together or farther apart along the axis. The solver and telemetry use the original simulation state. [JPL's barycentric rotating frame convention](https://ssd.jpl.nasa.gov/tools/periodic_orbits.html)

If an impact removes either reference body, the plot returns to the simulation frame at those times. Seek back before the impact to use the saved pair again. The Lagrange preset opens in its original Sun–Giant frame. Swapping those bodies also flips the displayed equilibrium points.

## Gravity assist

Giant has 0.001 solar masses and starts in a circular orbit 5.2 AU from the Sun. The probes begin 0.11 AU outward from Giant, offset by 0.022 AU on opposite sides along its direction of motion. They approach at the same planet-relative speed. The massless probes feel the Sun and Giant's gravity throughout the replay.

[`lib/flyby.ml`](lib/flyby.ml) uses the encounter finder to locate the closest saved pass and the first outbound frame just outside the initial separation. The table subtracts each reference body's velocity vector before taking the probe's speed. Comparing at nearly the same separation limits the effect of Giant's local potential on the measured speed difference. In the Sun's frame, the incoming and outgoing velocity vectors combine with Giant's orbital motion in different directions. [NASA on how gravity assists change trajectories](https://science.nasa.gov/learn/basics-of-space-flight/chapter4-1/)

## Transit lab

[`lib/transit.ml`](lib/transit.ml) solves one circular orbit segment with a 1-solar-mass star and a 0.001-solar-mass planet at 0.05 AU. The 12-hour replay contains 481 samples spaced 90 seconds apart. The planet's mass and the solved positions stay fixed while radius and viewing angle change. [NASA on the transit method](https://science.nasa.gov/exoplanets/whats-a-transit/)

The observer sees two discs drawn at the same scale. The planet is opaque. In the default uniform model, dimming is the overlap area divided by the area of the stellar disc. For a full transit, the maximum fractional dimming is the square of the planet-to-star radius ratio. The **First dimming** and **Last dimming** jumps use the sampled frames. The duration uses linear interpolation between samples at the two contacts. [NASA’s geometric transit model](https://science.nasa.gov/wp-content/uploads/2023/09/Transit_Math-2.pdf) · [NASA Exoplanet Archive's radius convention](https://exoplanetarchive.ipac.caltech.edu/docs/atmospheres/atmospheres_calc.html)

The default Jupiter-sized planet reaches 1.056% dimming in a 3.20-hour edge-on transit. At 5.5° above the orbital plane, the maximum dip is 0.321%. The 8° view misses the star.

The linear limb-darkening model uses a fixed coefficient of 0.6. At a fraction `r` of the stellar radius, the relative surface intensity is `1 − 0.6 × (1 − √(1 − r²))`. The model integrates the blocked portions of concentric rings and normalizes each curve to its own total unobscured light. The Jupiter-sized example reaches 1.318% dimming edge-on and 0.215% at 5.5°. Both curves use the same geometric contacts. Links without a brightness setting open the uniform model. [Mandel and Agol on transit light curves](https://faculty.washington.edu/agol/MandelAgol2002.pdf)

The radius estimate fits the deepest saved sample with the stellar radius and projected separation supplied by the experiment. For each brightness model, bisection solves for the planet radius that blocks the measured fraction of the star’s total light. The dashed fit curve shows the result over the same orbit. It can match the deepest sample while differing in shape or contact times. A flat light curve has no fitted radius. [Espinoza and Jordán on limb-darkening bias in transit fits](https://arxiv.org/abs/1503.07020)

**Whole light curve** searches for the radius that minimizes the squared difference between predicted and simulated brightness across all 481 saved samples. It evaluates a grid of radii, refines the best sampled interval with golden-section search, and checks the result against the deepest-sample estimate. Each fit reports the root-mean-square (RMS) residual over the same window in parts per million. Earlier links open with **Deepest sample** selected. [NASA on fitting transit observations](https://science.nasa.gov/citizen-science/exoplanet-watch/how-to-contribute/how-to-analyze-your-data/)

**Radius and angle** uses the supplied orbit and stellar radius and searches from 0° to 8° above the orbital plane. For each candidate angle, it solves for the radius that matches the measured depth. It reports the angle and radius with the smallest RMS residual across all 481 samples. A grazing transit can give similar brightness curves at different radii and angles when the stellar brightness profiles differ. [Espinoza on planetary radius and transit impact parameter](https://arxiv.org/abs/1811.04859)

**Fit sensitivity** samples the same depth-constrained error every 0.1° for both stellar models. Its log-spaced axis includes zero and makes small residuals visible beside large ones. The trial shows the radii and RMS errors at the selected angle while the Transit fit panel keeps the refined best fits. The light-curve plot scales to the depth of the observation while the trial panel is open. The residuals describe this simulated, noise-free observation. [Carter et al. on transit light-curve parameter sensitivity](https://arxiv.org/abs/0805.0238)

**Photometry and noise** layers Gaussian measurement noise over the ideal 481-point light curve. The independent visits share the same conjunction time, and the stack averages the measurements at each corresponding frame. Both charts use the same scale in parts per million relative to the unobscured star. The panel compares the measured RMS scatter around the ideal curve with the expected per-sample scatter `σ / √N` for `N` visits. Transit fit continues to use the ideal curve. [Pont, Zucker and Queloz on white and correlated noise in transit photometry](https://arxiv.org/abs/astro-ph/0608597)

The photometry depth fit scales the supplied transit shape so its maximum dimming is one. It fits a constant baseline and a signed depth against all measured samples. With independent noise and unit-depth shape `t`, the depth standard error is `σ / sqrt(sum((t − mean(t))²))` using the known per-sample noise `σ` for the first visit or averaged stack. The reported interval is one standard error with the shape and timing held fixed. A varying transit shape supplies the contrast needed to estimate depth against the baseline. [Carter et al. on transit light-curve uncertainties](https://arxiv.org/abs/0805.0238)

**Fit mid-transit time** simulates an early, on-time, or late transit by shifting the reference signal for every visit. The fitter tries 81 shifts from −60 to +60 minutes, spaced 90 seconds apart. For each it solves for depth and baseline and ranks positive dips by their reduction in squared error from a flat curve. The charts focus on the central six hours and mark the fitted midpoint. The depth standard error is conditional on that midpoint, and the fit uses all 481 samples. [Price and Rogers on transit timing precision and cadence](https://arxiv.org/abs/1408.4124)

The timing profile keeps every tested midpoint whose refitted chi-square increases by at most one under the selected noise model. Separate qualifying regions appear as separate bands on the 90-second grid. A range that touches −60 or +60 minutes is marked at the search limit. With zero noise, the bands show the trial times tied for the minimum. [CERN Minuit2 guide on profile-based parameter errors](https://root.cern.ch/doc/v636/Minuit2Page.html)

**Correlated** uses a stationary AR(1) model with adjacent correlation `ρ = 0.90` and the same per-sample standard deviation as **Independent**. Each visit starts a fresh sequence. A correlated fit uses a normalized Prais–Winsten transform on the flux, projected transit shape, and baseline before computing weighted squared errors and standard errors. Both models use the supplied per-sample noise level. [Bottomley et al. on the Prais–Winsten transform](https://pmc.ncbi.nlm.nih.gov/articles/PMC10946734/) · [Carter and Winn on correlated transit errors](https://arxiv.org/abs/0909.0747)

**Fit noise model** defaults to matching the simulation. An explicit choice changes only the covariance used in the fit, so the measurements and RMS against the ideal curve stay reproducible. The reported standard errors and timing ranges follow the assumed covariance. Residual lag-1 correlation is the standardized autocorrelation between successive differences from the fitted curve, after applying the transform of the assumed model. [NIST on sample autocorrelation](https://itl.nist.gov/div898/handbook/eda/section3/eda35c.htm)

The photometry CSV records frames and times in seconds from nominal conjunction. The ideal, measured, and fitted flux columns are fractions of the unobscured star’s brightness. The two residual columns per fit give measured minus fitted flux in ppm, before and after the assumed covariance transform. Fit fields are empty when the observation has no fit. Fitted midpoint fields are populated when timing yields an estimate.

Each row also records the noise models, input noise level, visit count, seed, and simulated and fitted midpoint offsets. Append `setup_query` to the Orbit Lab URL to reopen the experiment at the exported playhead. The browser creates the file from the current measurements. [RFC 4180 CSV format](https://www.rfc-editor.org/rfc/rfc4180)

**Depth interval coverage** holds the transit shape and time fixed. Each seeded trial draws a fresh Gaussian stack with marginal noise `σ / √N` and the simulated model’s temporal correlation. This is the distribution of the mean of `N` independent visits. Both models fit the same stack. The depth interval counts when the true depth is within `z` reported standard errors of the estimate. The multipliers for 68.3%, 90%, and 95% are 1, 1.645, and 1.960, respectively. The panel reports the interval half-width and the root-mean-square error of the depth estimates. [NIST standard normal critical values](https://www.itl.nist.gov/div898/handbook/eda/section3/eda3671.htm)

**Transit midpoint** coverage reuses the same seeded stacks and fixes the shape. Each fit searches the existing 90-second grid from −60 to +60 minutes. A trial covers the simulated midpoint when any band with `Δχ² ≤ z²` includes that time. All trials count toward coverage, and midpoint RMSE uses trials with an estimate. The search-limit count at each level records trials with at least one band touching an endpoint. The dashed line marks the selected nominal reference for a regular one-parameter profile. The sampled, bounded likelihood can give different coverage. [Algeri et al. on profile likelihoods and their regularity conditions](https://arxiv.org/abs/1911.10237)

The whisker under each bar shows a 95% Wilson confidence interval for that fit’s measured coverage rate. It quantifies how much the observed proportion can vary with a finite number of simulated stacks. This confidence level stays at 95% when you change the nominal level of the fitted intervals. [NIST on Wilson confidence intervals](https://www.itl.nist.gov/div898/handbook/prc/section2/prc241.htm)

The coverage gap has its own 95% paired confidence interval. It uses Newcombe’s hybrid score method with a continuity correction for positive correlation. The gap and its interval are expressed in percentage points. Identical noise assumptions give identical outcomes and a fixed gap of zero. [Newcombe on paired binomial proportions, method 10](https://pubmed.ncbi.nlm.nih.gov/9839354/)

## Sandbox setup files

[`lib/shared_setup.ml`](lib/shared_setup.ml) writes and validates a versioned JSON snapshot. Downloaded files store every starting body in order, with its ID, type, mass, radius, position, velocity, spin, composition, and magnetic settings. `frame` is the saved interval index, or `null` for initial conditions. `selected` identifies the body to inspect. Units match the solver, with spin in radians per year, phase in radians, and dipole strength in microteslas.

The optional `magnetic_probe` object records the Inspector's probe view. Distance and pinned distance are measured in body radii on the 0.05-radius slider grid. Latitude is a whole number of degrees. Default views omit the object to keep preset links short.

The link encodes the same setup in the URL fragment. An unmodified preset can use its preset key in place of a body list. The calibrated Earth presets also store `preset_revision: 2` in compact links, so older links restore their original starting conditions. Snapshots with an explicit body list store `elemental_reference` on bodies with a sourced profile. Files allow up to 512 KiB, enough for the sandbox’s 32 massive bodies and 500 tracers. After opening a replay frame, the browser recomputes the trajectory and pauses at that frame. Invalid input is reported before replacing the current run.

Setups with the default view and no maneuvers use version 1 for mergers and version 2 for elastic rebounds. Version 3 records one planned maneuver and version 4 stores a sequence. Each entry records its saved frame, target body ID, and velocity increment in AU/year. Version 5 stores a custom rotating pair as two ordered starting body IDs, or records that the default rotating view was switched off. It carries the collision rule, maneuvers, and saved frame. Versions 1 through 4 restore their preset's default view.

Version 6 stores fragmentation mode, with optional maneuvers and rotation settings. A replay snapshot can select either breakup product. Reopening the snapshot regenerates both products from the original setup and impact rule.

An optional `tidal_telemetry` object stores the massive reference body's ID, the pinned frame, and the open state of the Roche passage panel. The field applies to saved replays with a near-side tide selected. Omitted fields keep ordinary setup links compact.

An optional `tidal_locking` object stores the reference body, response in seconds, forecast slider step from 0 to 500, and open states of **Heating and torque** and **Forecast curves**. Its optional `reduction_percent` field defaults to 90, and `preview_span` defaults to five relaxation times. The optional `comparison_seconds` field opens the comparison with the saved response. Opening a link or file restores an available forecast in the initial setup or at its paused replay frame.

## Replay telemetry

The telemetry reads directly from the replay buffer as frames become available. **Orbital speed** is the magnitude of the selected body’s velocity in the simulation frame. **Body separation** is the distance between the selected body and its chosen reference. Each trace uses saved values for the named bodies, with gaps when either body is absent. Dashed lines mark the first saved frame after an impact. A merger remnant has its own trace.

**Energy drift** is the signed percent change from the initial system energy after subtracting recorded changes at impacts and maneuvers. It uses the same calculation as the inspector and is undefined when the initial energy is zero. Extrema and chart jumps refer to saved frames. The chart fits its vertical scale to the data.

A pin marks a saved frame in violet and displays the playhead value minus the pinned value. Changing the measurement keeps the reference time. Energy drift changes are shown in percentage points. When either reading is missing, the comparison shows a gap.

The CSV contains every frame available at the time of export. Each row includes the frame index, elapsed simulation time in years, the measurement, and the body IDs for body-based readings. The header names the measurement and its units. An empty value represents an unavailable reading, such as a merger remnant before it forms.

The encounter finder groups consecutive readings at or below the distance threshold. It reports the earliest minimum in each group and computes relative speed from the difference of the two saved velocity vectors at that frame. When an impact removes a body, the last saved frame with both bodies ends the pass. Times and distances use the replay sample grid, so a brief encounter between saved frames can be missed.

## Orbit placement

For an ellipse, the starting distance is periapsis. Given periapsis distance `rₚ` and eccentricity `e`, the semi-major axis is `rₚ / (1 − e)` and apoapsis is `rₚ (1 + e) / (1 − e)`. The preview uses ideal Kepler geometry and period. The initial velocity is tangential, and its magnitude comes from matching energy at both turning points in the solver's softened potential. Orbital direction selects the sign of that velocity relative to the primary. The circular default keeps its original starting state. [JPL Orbital Mechanics](https://spsweb.fltops.jpl.nasa.gov/portaldataops/mpg/MPG_Docs/MPG%20Book/Release/Chapter7-OrbitalMechanics.pdf) · [NASA’s Kepler laws](https://science.nasa.gov/solar-system/orbits-and-keplers-laws/)

The forecast describes the initial pair. Other bodies can change the distances and period in the replay. Shared setups store the resulting position and velocity using the existing file format.

## Orbit estimates during replay

The inspector subtracts the reference body's position and velocity from the selected body's saved state. From that relative state, it calculates specific orbital energy, angular momentum, and the eccentricity vector for ideal Newtonian two-body gravity. The sign of the energy distinguishes a bound ellipse from an unbound hyperbola, with a small tolerance around the parabolic escape threshold. Radial motion has negligible angular momentum and displays its own status. [JPL Orbital Mechanics](https://spsweb.fltops.jpl.nasa.gov/portaldataops/mpg/MPG_Docs/MPG%20Book/Release/Chapter7-OrbitalMechanics.pdf)

Each estimate describes one frame and one choice of reference. The simulation continues to integrate all bodies with softened forces. Open paths display a finite arc around the encounter. Period and apoapsis are available for closed orbits. [JPL Horizons on osculating elements](https://ssd.jpl.nasa.gov/horizons/manual.html)

The planner uses an instantaneous velocity increment. Its direction follows the relative velocity vector or the line between the two bodies. It converts the requested magnitude from km/s to AU/year and adds the increment to the selected body’s starting velocity at its original position. The forecast reuses the two-body estimate. Shared setups store the resulting velocity and can be opened using the existing setup format. [NASA on velocity changes during navigation](https://science.nasa.gov/learn/basics-of-space-flight/chapter13-1/)

### Scheduled maneuvers

Each saved frame can contain one maneuver. The solver advances to that frame, resolves the interval’s contacts, and adds the planned vector to the target body’s velocity before writing the frame. A later maneuver is drafted from the replay produced by the earlier ones. The target keeps its position at the scheduled frame. If a target is unavailable, the timeline shows why that change was skipped and the replay continues to the next maneuver.

Each maneuver changes kinetic energy at a fixed position. The replay accumulates those signed changes so the energy chart tracks numerical drift. Changing the starting conditions or collision rule clears the sequence. Removing an earlier maneuver also removes its successors, as each was chosen using the trajectory left by its predecessors. The simulator keeps a fixed origin even when an impulse changes the system’s momentum.

The comparison calculates its reference trajectory on demand using the same starting setup, timeline, collision rule, and any maneuvers before the comparison point. The distance readout measures the separation between the target’s two positions at the same saved frame. The largest value starts its search at the chosen maneuver, and a tie uses the earliest frame. After the target merges in either run, that path ends and the comparison shows a gap. A finished reference replay stays cached until the run or comparison choice changes.

## Impact outcomes

**Merge bodies** makes a remnant that carries the incoming mass, linear and angular momentum, and material inventory. The inspector accounts for the signed energy change at contact when calculating drift.

**Elastic rebound** models frictionless hard spheres with a coefficient of restitution of 1. At contact, an equal and opposite impulse reverses relative motion along the line joining the centers. The tangential motion and each body's spin stay the same. Both bodies keep their identity and composition in replay. The impulse conserves kinetic energy, and local timestep subdivision places the gravity kicks closer to the contact. The drift chart shows the numerical error from integrating the motion. [MIT on frictionless impulses](https://underactuated.csail.mit.edu/multibody.html) · [REBOUND hard-sphere collisions](https://rebound.hanno-rein.de/collisions/)

**Fragment when fast** is a two-product approximation. When the closing speed along the line of centers exceeds the softened mutual escape speed at contact, the model estimates a debris fraction of \(\tfrac12[1-(v_\mathrm{esc}/v_\mathrm{close})^2]\). Breakups with a share of at least 1% use two spheres with the same mean density and a proportionate share of the combined material inventory. Half of the excess normal kinetic energy goes into their separation, and a common spin rate carries the remaining angular momentum. The event reports the mass share in debris and records the signed mechanical energy change for the drift chart.

Each product uses an existing replay slot. Later contacts involving either product or its descendants merge, so the event count and replay width stay bounded. The model also merges when the breakup would create overlap or require extra kinetic energy. This approximation models the debris as one resolved body. Detailed disruption predictions depend on the collision geometry and the properties of the bodies. [Leinhardt and Stewart, collision outcome regimes](https://doi.org/10.1088/0004-637X/745/1/79)

## Tidal forces

The Inspector compares a reference body's Newtonian pull at the selected body's center and its two surface points along the line of centers. If center separation is \(d\) and the selected radius is \(R\), the near-side acceleration relative to the center is \(GM_\mathrm{ref}[(d-R)^{-2}-d^{-2}]\). The far-side magnitude is \(GM_\mathrm{ref}[d^{-2}-(d+R)^{-2}]\). Both point outward in this frame. Factoring the differences keeps the readings stable for small bodies at large distances. The panel compares both to the body's self-gravity at the surface.

For a reference at least ten times heavier, the panel also shows the classic fluid Roche distance \(2.44R(M_\mathrm{ref}/M)^{1/3}\). It describes a small, incompressible fluid satellite on a circular, synchronous orbit and is shown as a comparison for the eccentric demo. The orbit solver continues to advance the bodies as softened point masses. [Roche density in the fluid model](https://doi.org/10.1088/0004-637X/764/1/20) · [Roche disruption during a close pass](https://ntrs.nasa.gov/api/citations/19920001682/downloads/19920001682.pdf)

### Tidal locking forecast

The analytic forecast holds the orbit at the fitted semimajor axis \(a\) and uses uniform-sphere inertia \(I=0.4MR^2\). For the signed orbital angular rate \(n\), the circular constant-time-lag torque is \(-C(\omega-n)\), with \(C=3(k_2\Delta t)GM_\mathrm{ref}^2R^5/a^6\). In solver units the entered lag in seconds is converted to years. The remaining spin offset decays exponentially with time constant \(I/C\), so removing a fraction \(f\) of the starting offset takes \(-(I/C)\log(1-f)\). The forecast accepts a bound, non-overlapping fit with eccentricity at most 0.05 and spans five time constants by default. Its time slider belongs to the analytic forecast. Coupled orbital evolution and tidal deformation remain future extensions. [Constant-time-lag torque, equation 9](https://doi.org/10.1088/0004-637X/810/2/110)

With torque \(T=-C(\omega-n)\), the heating power is \(-T(\omega-n)=C(\omega-n)^2\). Integrating it gives the loss of spin energy measured relative to the fixed orbit, \(\tfrac12 I[(\omega_0-n)^2-(\omega(t)-n)^2]\). The panel converts angular rates to radians per second and inertia to kg·m² before reporting torque in N·m, power in W, and accumulated heat in J. [Torque and dissipated power in the rotating frame](https://doi.org/10.1088/0004-637X/696/2/2054)

## Development roadmap

### v0.1 · Gravity sandbox

Create planets with a mass, radius, and starting orbit. Run planar mutual gravity, return to the initial conditions, and inspect any frame with the timeline. Keep the two-body orbit, close encounter, and deterministic replay as regression cases for the later releases.

### v0.2 · Planet composition

Manual mass and radius remain a creation option. In composition mode, the user chooses a mass and enters percentages **by mass** for iron, nickel, silicon, and carbon. The editor shows the total and requires 100% before placement.

**Verified** that a pure element reproduces its catalog density, invalid mixes are rejected, and the equal-mass preset gives the iron-rich and silicon-rich planets different radii.

### v0.3 · Moons, asteroids, and larger systems

Stars, planets, moons, and asteroids share the same body model. A selected primary defines the initial orbit. The **Follow** button pins the camera to the selected body. You can inspect another body and keep the same camera target.

The **Earth & Moon** preset uses a circular orbit at 384,400 km. It approximates the real Moon's orbit with an isolated two-body model. In a 180-day run, its distance stays within 0.1% of the starting radius. Its measured period agrees with the circular reference to within 0.01 day and with the observed 27.32-day period to within 0.1 day. [NASA Moon Fact Sheet](https://nssdc.gsfc.nasa.gov/planetary/factsheet/moonfact.html)

**Verified** the lunar period with a smaller timestep and confirmed that the belt's giant planet perturbs its tracers. The tracers leave the massive bodies' trajectories and total energy unchanged at the same timestep.

### v0.4 · Browser performance

The editor supports up to 32 massive bodies and 500 tracers. The solver reuses numeric arrays and keeps direct pairwise forces for massive bodies and one-way gravity for tracers. The large belt met the target of a 95th-percentile display frame interval at or below 20 ms on the reference desktop. See the [browser benchmark](docs/browser-benchmark.md) for the setup, measured results, and reproduction command.

**Verified** the two-body accuracy and replay checks with the new solver. Worker results and the local fallback agree when scrubbing to the same frame.

### v0.5 · Spin, impacts, and mergers

Bodies can spin about an axis perpendicular to the orbital plane. A moving surface dot shows rotation. The solver checks for contact along the predicted straight drift within each step, then splits the step at the impact. Each impact appears on the timeline with its contact time and buttons for the preceding and following saved frames. [REBOUND collision checks](https://rebound.hanno-rein.de/collisions/)

The impact model merges both bodies into a single sphere, conserving mass, linear momentum, angular momentum, and the mass of each known material. The remnant normally uses the sum of the original volumes. A grazing remnant can expand so its spin fits within the incoming kinetic energy. The event reports kinetic energy dissipated during the merger. The energy drift display accounts separately for the signed change in the simulation's total energy at contact. [OpenStax on inelastic collisions](https://openstax.org/books/physics/pages/8-key-equations) · [OpenStax on angular momentum conservation](https://openstax.org/books/university-physics-volume-1/pages/11-3-conservation-of-angular-momentum)

**Verified** fast crossings, near misses, momentum conservation, stable event order, composition, and deterministic replay on either side of contact. The **Glancing impact** preset uses steps of up to one minute to resolve the approach. Later releases add two-body fragmentation and differential-gravity readouts.

### v0.6 · Magnetic fields and richer materials

The catalog includes quartz and forsterite. The same material inputs can describe a mixed recipe or a core and mantle with distinct radii. The **Layered world** preset shows composition, dynamo assumptions, and the user-supplied illustrative field in the inspector.

**Verified** layered density and radii, conservation of each mineral's mass, and the dipole's inverse-cube falloff. An iron-rich recipe leaves the field unspecified until a surface strength is supplied. The later core estimator accepts explicit convection and dipole assumptions. A self-consistent dynamo simulation remains a research extension.

### v0.7 · Portfolio comparison

The guided comparison changes one input, overlays Earth’s path on a common scale, and links three moments on a shared timeline. Visitors can test 1×, 2×, 5×, and 10× the reference mass. **Verified** identical replay at 1×, visible divergence at the higher masses, and link round trips for all mass choices and timeline endpoints.

The engine and experiment are separate OCaml modules shared by the native checks and the js_of_ocaml frontend. A Bonsai frontend on a supported Linux build remains a possible extension. See the [browser benchmark](docs/browser-benchmark.md) for the sandbox’s larger-system measurements.

### v0.8 · Share custom sandbox systems

Share an initial setup or pause a replay and share the current frame. The snapshot preserves the system and inspector selection, including a remnant selected after a merger. Use a file to move a setup between installations or share one that exceeds the link limit.

### v0.9 · Replay telemetry

Read speed, separation, and corrected energy drift as time series. The chart follows the sandbox playhead, and the extrema point to their saved frames. The series extends as the solver returns more data. Selecting a body after a merger uses the remnant’s saved history.

### v1.0 · Portfolio release

The project overview links to the guided mass comparison, lunar replay, impact, layered world, and large belt. It documents the simulation, replay architecture, and measured browser performance. The build pins its direct dependencies and runs native tests before compiling both browser bundles.

### v1.1 · Elliptical and clockwise orbits

The placement editor previews eccentricity, orbital direction, and two-body turning points. **Eccentric orbits** shows a clockwise ellipse whose separation from the Sun ranges from about 0.7 to 2.8 AU. The original circular placements and share links remain compatible.

### v1.2 · Elastic rebounds

Run an identical starting system with a merger or an elastic rebound. The timeline reports each outcome and its contact measurement. Rebound history preserves both bodies’ tracks, and sharing a setup carries its collision rule.

### v1.3 · Pinned telemetry and CSV export

Compare any two saved frames using a pinned reference in the telemetry chart. Export speed, separation, or corrected energy drift as tabular data with explicit time and measurement units.

### v1.4 · Orbit inspector

Inspect the instantaneous two-body orbit around a chosen reference. Read its classification, direction, eccentricity, apsides, period, and specific orbital energy while setting up or replaying a system.

### v1.5 · Encounter finder

Find every interval where a pair of bodies is within a chosen distance in the saved replay. The separation chart marks each pass and links to its closest frame, with the relative speed at that moment.

### v1.6 · Starting velocity planner

Preview a velocity change along or against a body’s motion relative to its reference, or toward or away from the reference. Apply the change to the starting setup, undo the latest edit, or run and share the modified system.

### v1.7 · Scheduled maneuvers

Schedule a velocity change from a paused replay, navigate to the frames around it, and remove or share the planned run. The timeline and telemetry mark the change, and corrected energy drift accounts for it.

### v1.8 · Maneuver comparison

Overlay the original and modified trajectories for the maneuver target. Compare their positions at the playhead or jump to the saved frame with the largest separation.

### v1.9 · Maneuver sequences

Add velocity changes at successive saved frames and navigate their individual results. Compare the full sequence to a replay with only earlier maneuvers, or share the complete sequence as a link or setup file.

### v1.10 · Transfer lab

Calculate and simulate a Hohmann transfer between circular orbits. Compare the analytical burn plan with the replay, switch off the arrival burn, and share the chosen experiment and frame.

### v1.11 · Arrival burn sensitivity

Adjust the arrival burn from 0% to 150%. Compare the ideal and simulated orbit at the arrival frame, follow the resulting trajectory, and share a custom burn and timeline position. Check that the arrival radius stays fixed as the opposite turning point moves.

### v1.12 · Lagrange points

Compare a massless probe near L1 with one near L4. Use a rotating camera to hold the massive bodies on the same axis and verify the difference in the two probes' distances from equilibrium. Share a saved frame using the sandbox's existing setup links.

### v1.13 · Rotating reference frames

Choose and swap two massive starting bodies in any sandbox system. Verify that their trails follow the rotating axis at each saved frame, the original view returns when a reference body merges, and a shared link restores the ordered pair and playhead.

### v1.14 · Gravity assist

Compare two flybys on opposite sides of a moving planet. Measure the change in Sun-relative and planet-relative speed at the same distance on approach and departure. Inspect the closest saved passes and share either departure frame.

### v1.15 · Transit lab

Project the same solved orbit from several angles and calculate the light curve from the overlapping discs. Verify that a larger planet produces a deeper dip, a grazing chord has a smaller dip, and a miss leaves the light curve flat. Share the selected geometry and time.

### v1.16 · Stellar limb darkening

Compare two stellar brightness profiles at the same radius, angle, and time. Verify that a brighter centre deepens a central transit, a dimmer limb weakens a grazing transit, and both models agree on the contact times. Save the selected profile with the observation.

### v1.17 · Transit radius inference

Estimate the planet radius from one measured depth under both brightness profiles. Overlay the alternate fit and verify that the minima agree while the curve shapes differ. Share the fit comparison and check that a flat observation leaves the estimates empty.

### v1.18 · Whole light-curve fitting

Fit the radius against every saved observation and report its RMS error. Compare the recovered radius and curve shape with the deepest-sample fit, and verify that sharing restores the method and playhead.

### v1.19 · Joint transit radius and viewing angle

Use the measured depth to constrain the radius at each candidate angle, then compare the full light curve. Verify that the matching model recovers both parameters for central and grazing examples. Compare the alternate profile’s fitted geometry and share the resulting experiment.

### v1.20 · Transit fit sensitivity

Plot the whole-curve error for both stellar models across the viewing angle range. Select a trial with the chart or keyboard, inspect its inferred radii and overlay, and share it with the exact transit frame. Verify that the trial and the chart agree and that older links open at their original best fit.

### v1.21 · Transit photometry and repeat visits

Simulate noisy measurements and average aligned visits. Compare their RMS scatter with the prediction for independent noise. Verify that changing the number of visits preserves the first observation and that a shared seed reproduces both plots.

### v1.22 · Transit depth from noisy measurements

Fit the depth and baseline for a supplied transit shape. Compare the fitted curves and standard errors for one visit and the averaged stack. Verify recovery with zero noise and check that a constant shape leaves depth undetermined.

### v1.23 · Mid-transit timing

Shift the simulated timing and recover the midpoint from the noisy observations. Compare the timing of the first visit with the stack and share the injected offset and noise seed. Verify exact recovery for early and late noise-free transits and preserve the depth-only fit in older bookmarks.

### v1.24 · Transit timing uncertainty

Shade the tested midpoints within one chi-square unit of the best fit under the supplied noise model. Verify that separate ranges keep their gaps, limits are flagged, and the noise-free example identifies its exact midpoint.

### v1.25 · Correlated transit photometry

Simulate brightness errors that persist across successive samples and fit depth and timing with the known covariance. Compare the timing ranges with independent noise at the same input level. Check that the independent preset reproduces the earlier seeded experiment.

### v1.26 · Noise assumptions and residual diagnostics

Refit the same observations with a different noise assumption. Compare the residual correlation, timing ranges, and nominal depth errors. Verify that changing the assumption preserves each measurement and that shared links reproduce both choices.

### v1.27 · Transit photometry CSV export

Download all 481 samples with their settings, fitted fluxes, and raw and transformed residuals. Verify that the CSV reproduces the displayed lag-1 correlation and that its embedded query recreates the same file.

### v1.28 · Depth interval coverage

Run paired simulations to measure how often each fit’s interval covers the true transit depth. Compare empirical depth errors with reported standard errors. Verify seeded reproducibility, responsive batch execution, and invalidation when the photometry settings change.

### v1.29 · Midpoint interval coverage

Fit the midpoint on the existing time grid in every paired trial. Compare band coverage, error among fitted midpoints, and the frequency of bands reaching the search limit. Verify that sharing restores the chosen coverage quantity.

### v1.30 · Coverage at multiple levels

Compare nominal 68.3%, 90%, and 95% intervals on the same seeded trials for both depth and midpoint. Verify that the counts and reference marker follow the level, that fitted errors stay fixed, and that share links restore the selection.

### v1.31 · Precision of measured coverage

Show 95% Wilson confidence intervals for the empirical rates. Offer 128- and 512-trial runs to compare sampling precision on the same seeded stream. Verify the bounds at both extremes, layout of the whiskers, cancellation on trial count changes, and reproduction from a shared setup.

### v1.32 · Paired coverage differences

Count agreements and disagreements on the shared stacks. Show the signed coverage gap with a 95% paired confidence interval. Verify the published numerical examples, agreement for identical fits, and instantaneous updates when switching levels.

### v1.33 · Coverage trial inspector

Inspect the fitted estimates, intervals, and known value for a specific stack. Use the paired outcomes to filter the seeded trial list. Verify depth bounds, separate timing bands, missing timing estimates, and offline reproduction.

### v1.34 · Coverage trial CSV export

Download one row per completed trial at the displayed nominal level. Verify that the exported bounds reproduce the coverage and endpoint counts, and that the embedded setup query reproduces the same file.

### v1.35 · Shareable coverage trials

Link to a specific draw in a seeded coverage run. Verify that the link restores the trial, reveals its interval comparison, and opens from a local copy. Check cancellation and out-of-range trial numbers.

### v1.36 · Orbit accuracy lab

Replay the sandbox solver at two step sizes beside a Kepler reference. Compare position error and energy drift across one revolution. Check the reference at both apsides, numerical convergence when halving the step, and share links that restore the same comparison.

### v1.37 · Resolution sweep and observed order

Measure peak position error at four resolutions and compare the observed order with a second-order guide. Verify that the sweep agrees with all three replay pairs and that shared setups reproduce the same data.

### v1.38 · Step-size planner

Use measured peak errors to choose a tested resolution within a user-supplied budget. Show the cutoff on the convergence chart, expose the qualifying replay pair, and verify equality at the budget boundary and reproduction from shared links.

### v1.39 · Error across multiple orbits

Measure position error and energy drift over one, four, or eight reference orbits. Apply the selected horizon to the resolution sweep and error budget, and verify that earlier readings reproduce and shared frames restore the full run.

### v1.40 · Directional orbit error

Show signed radial and transverse error at the same replay time. Verify that the components reconstruct total position error, that each peak jump uses the largest magnitude, and that a shared frame restores its error view online and offline.

### v1.41 · Orbital element drift

Compare the fitted orbit's instantaneous semimajor axis and eccentricity with the Kepler reference. Verify the starting elements, angular momentum, peak jumps, and shared replays for both measurements.

### v1.42 · Accuracy replay CSV

Export both step sizes at every saved frame. Verify that the exported state reproduces the measured errors and that the embedded setup regenerates the same file offline.

### v1.43 · Leapfrog and RK4 comparison

Compare both solvers against the same reference, count force evaluations, and apply the error budget to the selected solver. Verify RK4 refinement, compatibility with leapfrog links, and exact offline export reproduction.

### v1.44 · Position error by computational work

Plot the peak errors of both solvers against exact force counts on a shared axis. Verify that near-equal work aligns on the chart and that a shared setup restores the work view offline.

### v1.45 · Force-budget planner

Find the lowest measured peak error available from each solver under a force evaluation cap. Verify exact budget boundaries, the recommended replay, and offline reproduction of the cap and results.

### v1.46 · Energy drift under a force budget

Compare peak energy drift and peak position error over the same trajectories. Verify the sampled energy peaks, the change in the recommended solver under the same force cap, and offline reproduction of the comparison metric.

### v1.47 · Signed energy drift replay

Plot signed energy drift at both step sizes, jump to the largest sampled magnitude, and compare it with the final drift. Verify both positive and negative peak jumps, CSV agreement, and the saved replay view.

### v1.48 · Angular momentum drift replay

Measure orbital angular momentum drift on the signed replay timeline. Verify its reconstruction from exported positions and velocities, and compare leapfrog and RK4 at nearly equal force counts.

### v1.49 · Round-trip reversibility

Reverse both numerical runs and compare the return states with their matching forward samples. Verify turnaround, final position and velocity errors, and offline reproduction from the return CSV.

### v1.50 · Adjustable round-trip turnaround

Choose any saved forward frame as the turnaround while keeping the solver and integration step size fixed. Verify the matching forward states, evaluation counts, and the exported setup at the shortened duration.

### v1.51 · Return error by turnaround

Compare eight turnaround times in a single chart. Open individual returns from the table and verify the summary CSV against their final states, errors, and force evaluation counts.

### v1.52 · Round-trip error growth

Measure the signed change in position mismatch over each saved return interval. Jump to the fastest growth for either step size and verify the rates and reference angles against the paired-state CSV.

### v1.53 · Compare error growth by orbital phase

Overlay the signed rate at matched reference angles for successive orbits. Verify each orbit’s peak against the return CSV, including partial orbits, and preserve the chart’s step selection in shared replays.

### v1.54 · Match solver work in the phase comparison

Compare peak growth rates and angles for leapfrog and RK4 at nearly equal force evaluation counts. Verify both charts against their standalone return replays and reproduce the matched setup from the peak CSV.

### v1.55 · Match one-way Kepler error by phase

Compare leapfrog and RK4 at nearby force evaluation counts on a shared kilometer scale. Link each orbit’s peak to its exact forward frame and verify the exported measurements against both standalone trajectories.

### v1.56 · Match radial and transverse error by phase

Compare signed radial and transverse errors using the same matched solver work. Verify the peak signs and angles against the forward reference vectors, and reopen each component from its CSV.

### v1.57 · Sweep eccentricity at matched work

Compare the largest one-way errors across the four supported eccentricities at fixed work. Verify each peak against its standalone replay and preserve the component, shape, and solver in exported links.

### v1.58 · Plan solver work for an error tolerance

Find the least tested work within a selected component tolerance for each solver and eccentricity. Verify exact threshold fits, closest tested results, and replay links for the half-step column.

### v1.59 · Chart work across error tolerances

Show where each solver’s least tested work changes as the tolerance varies. Verify the exact thresholds, plateaus between them, and links to the measured peaks.

### v1.60 · Plan run length under error and work limits

Compare the three tested run lengths against a component tolerance and force cap. Verify the exact cap boundary, distinguish the two fallback cases, and reopen each result at its measured peak.

### v1.61 · Compare longest fits across eccentricities

Compare each solver's longest tested fit across all four eccentricities under shared limits. Verify the results against the detailed planner and reopen each qualifying peak from the chart's companion table or CSV.

### v1.62 · Find the first saved tolerance crossing

Identify the earliest sampled error above the tolerance for each affordable run selected by the planner. Verify the strict threshold, signed error, work at the crossing frame, and both replay columns against the standalone trajectories.

### v1.63 · Measure time above tolerance

Compare all sampled excursions in the selected runs. Verify exact interval totals, recovery frames, final states, and exported links against the standalone trajectories.

### v1.64 · Compare time above tolerance across eccentricities

Hold run length and limits fixed across all four eccentricities. Verify each selected run and its sampled interval share, distinguish 0% from an unavailable result, and preserve exact replay links in the CSV.

### v1.65 · Compare time above tolerance across work caps

Find each tested work cap that changes the selected run. Verify the choices at and between thresholds, the exact sampled shares, and links that apply each cap.

### v1.66 · Plan the cheapest run for a share target

Find the least tested work that meets a maximum share above tolerance. Verify exact equality, closest results, independent work-cap comparisons, and replay links across eccentricities.

### v1.67 · Compare run lengths under a share target and work cap

Check all tested orbit counts against a shared percentage target and force cap. Verify least-work fits, both fallback cases, and the cap boundary where the longest fit changes.

### v1.68 · Compare longest share fits across eccentricities

Apply the shared limits to all four eccentricities. Verify that each displayed fit matches the detailed plan, and preserve exact work, interval counts, and replays in the export.

### v1.69 · Chart longest fits across share targets

Find the exact share thresholds where the longest tested run changes. Verify inclusive boundaries, tied thresholds, available work, and replay links at the transitions.

### v1.70 · Chart minimum share across work caps

Compare each solver's strict improvements in time above tolerance across tested work counts. Verify exact interval shares, equal-share plateaus, and replay links covering both limits.

### v1.71 · Find required caps across run lengths

Find the least tested work that meets a common share target at 1, 4, and 8 orbits. Verify exact target boundaries, closest-tested diagnostics, and replay links that apply each qualifying cap.

### v1.72 · Compare required caps across eccentricities

Compare all four orbit shapes at each tested run length. Verify the 24 solver decisions, linked run-length controls, and replay settings in the complete export.

### v1.73 · Chart required work by share target

Show the exact share thresholds at which each solver can use less work. Verify inclusive boundaries, targets with no tested fit, and replay links that restore both limits and the chart view.

### v1.74 · Compare the cost of tightening a share target

Compare two share targets at the same tolerance and run length. Verify exact work differences, plateaus, missing fits, and replay links that preserve the pair.

### v1.75 · Compare the added work across eccentricities

Apply the same pair to all four shapes at each tested run length. Verify the cost differences, zero and missing outcomes, shape selection, and every available replay link in the sweep.

### v1.76 · Compare the added work across run lengths

Hold eccentricity fixed and compare how the cost of tightening a target changes over one, four, and eight orbits. Verify the shared decisions, both comparison views, linked controls, and exact run lengths in the CSV replays.

### v1.77 · Export the complete share-cost comparison

Export all 24 decisions from the same target pair. Verify exact agreement with the smaller exports, stable ordering, and replay links for every tested fit.

### v1.78 · Highlight the largest increases and missing fits

Summarize the complete comparison for each solver. Verify the positive maxima and ties, cases with zero added work, both missing-fit outcomes, and links to the detailed comparison.

### v1.79 · Rank work increases relative to baseline

Compare the absolute and percentage increases across the full grid. Verify exact ratio ties, the underlying evaluation counts, missing cases, and saved links for both views.

### v1.80 · Chart percentage increases for every comparison

Use the same measure in the chart, table, and highlights. Verify both comparison views, zero values, missing fits, saved chart links, and agreement with the exported counts.

### v1.81 · Export percentage increases in solver work

Include the percentage in each share-cost CSV. Verify fractional values, zero, missing fits, stable replay fields, and agreement across all four export scopes.

### v1.82 · Compare stricter fits against the work cap

Show exact spare evaluations and shortfalls for stricter fits. Verify equality, one-evaluation boundaries, missing fits, linked cap controls, and replay updates.

### v1.83 · Export the work-cap comparison

Export all 24 decisions with the selected work cap, signed stricter margins, and exact replays at that cap. Verify the ordinary export, blank and invalid inputs, and integer precision.

### v1.84 · Filter solver results by the stricter work cap

Filter the chart and table per solver. Verify equality, missing fits, empty results, cap edits, saved filters, and the complete CSV exports.

### v1.85 · Export visible solver results

Download matching solver cells from either comparison view. Verify exact margins, saved filters, blank caps, empty results, and the original download scopes.

### v1.86 · Summarize cap status across all runs

Count stricter fits within and over the cap and missing fits by solver across the full grid. Verify exact-cap equality, blank caps, filter independence, and agreement with the cap CSV.

### v1.87 · Open the cases behind cap totals

Open a count to inspect matching solver cases across every eccentricity and run length. Verify the full CSV agreement, live cap updates, keyboard navigation, and saved links.

### v1.88 · Export the cases behind cap totals

Download the matching cases in the open list. Verify each solver and status scope against the full report, exact cap margins, replay links, and exports with a blank cap.

### v1.89 · Chart how fits accumulate across work caps

Plot the exact caps at which stricter fits come within budget across all tested runs. Verify ties, one-evaluation differences, linked planners, and the empty and out-of-range states.

### v1.90 · Export the exact cap thresholds

Export each chart threshold with its counts and comparison settings. Verify adjacent caps, blank and full-range comparison caps, and links that restore the selected frame and apply the exact threshold.

### v1.91 · Compare work-cap curves across two tolerances

Overlay two tolerances for the same error component and share target. Verify exact thresholds, a common work cap, saved comparisons, and cases where either tolerance has no tested fit.

### v1.92 · Identify cases that change cap status

Match results by solver, eccentricity, and run length. Show cap-status changes and both fitted work counts, and verify equality, missing fits, swapped tolerances, and saved comparisons.

### v1.93 · Export cases that change cap status

Export the displayed changes with both tolerances, exact work, and links to the selected cases. Verify empty comparisons, full-range caps, shorter replay lengths, and offline round trips.

### v1.94 · Show both tolerance crossings on a replay

Plot the two tolerances on the selected-step replay with a shared playhead. Verify exact crossing and return frames, component and resolution edits, empty tracks, and saved links.

### v1.95 · Export both replay crossing tracks

Export exact excursion durations, crossing and return data, and setup links for both tracks. Verify signed errors, open excursions, empty tracks, edited settings, and offline round trips.

### v1.96 · Compare crossings at the selected and half step

Show both tolerance tracks for each trajectory on a shared time axis. Verify exact excursions, playhead alignment, and combined exports and setup links.

### v1.97 · Highlight tolerance disagreements between replay steps

Highlight intervals where one trajectory alone is above each limit. Count the affected intervals, identify the run above tolerance, and verify jumps and shared links at the boundaries against the raw replay.

### v1.98 · Export replay tolerance disagreements

Export each window with its tolerance, the replay above the limit, its duration, and both boundary links. Verify one-track reports, the final saved frame, and identical offline re-exports.

### v1.99 · Compare tolerance disagreements by resolution

Measure both tolerances across the three adjacent step-size pairs in the existing solver sweep. Verify the interval counts against raw replays and keep the playhead when selecting a pair.

### v1.100 · Show force evaluations for each resolution pair

Show the full-run cost of both trajectories alongside their disagreement counts. Verify both solvers, changes in run length, and the layout with five-digit counts.

### v1.101 · Mark resolution pairs against the force cap

Show which replays fit the shared cap and update the labels when the cap changes. Verify exact fits, missing caps, solver and run-length changes, and shared links.

### v1.102 · Export the replay resolution comparison

Export all three pairs with their disagreement counts, work, cap status, and replay links. Verify edited settings, zero counts, and identical offline re-exports.

### v1.103 · Compare replay work and disagreement by solver

Show both solvers' three resolution pairs under the same tolerances and force cap. Verify all six comparisons against the raw replays and preserve the current frame when opening a pair.

### v1.104 · Export the replay solver comparison

Export all six results with disagreement counts, work, cap status, and replay links. Verify offline links for both solvers, cap edits, and zero counts.

### v1.105 · Count shared tolerance exceedances

Show and export the intervals where both trajectories exceed each tolerance. Verify the counts against raw replays and keep existing resolution and replay exports compatible.

### v1.106 · Count intervals where both replays meet tolerance

Show and export the intervals where both replays are at or below each tolerance. Verify that the three outcomes match the raw replays and add up to the full run.

### v1.107 · Show stacked tolerance outcomes by solver

Show both-within, disagreement, and both-above shares together for each tolerance. Verify the stacked segments against the raw replays at desktop and mobile widths.

### v1.108 · Run the browser benchmark on a device

Run the 532-body benchmark from the Project page and download the result as a CSV. Verify repeat runs, interrupted runs, mobile layout, and offline replay. Use the [benchmark guide](docs/browser-benchmark.md#run-on-a-phone) to collect physical phone measurements.

### v1.109 · Reduce browser layout work during replay

Redraw the orbit and telemetry canvases when their sizes change and skip redundant DOM updates during playback. Compare the 532-body benchmark with v1.108. Verify resizing while paused, selecting a body on the resized canvas, and seeking from the resized telemetry chart.

### v1.110 · Keep replay time under browser load

Advance the sandbox playhead from elapsed foreground time at 1×, 2×, or 4×. Verify catch-up after stalls, waiting at the last ready frame, pause and resume, and playback at the end of the timeline. [Playback benchmark](docs/browser-benchmark.md#playback-under-main-thread-stalls)

### v1.111 · Cache the orbit grid during replay

Reuse the grid and scale bar until the canvas size, pixel ratio, or view scale changes. Compare the 532-body replay with v1.110 and check the orbit canvas across camera modes, scrubbing, and resizing. [Grid benchmark](docs/browser-benchmark.md#orbit-grid-reuse)

### v1.112 · Draw telemetry when the chart is in view

Defer chart drawing outside the viewport while updating telemetry readings and exports. Verify that scrolling to the chart shows the current frame and metric, including after resizing, pausing, or seeking. [Telemetry benchmark](docs/browser-benchmark.md#offscreen-telemetry-drawing)

### v1.113 · Reduce trail work in the following camera

Read each trail's saved positions in order and share the following camera's history across trails. Check trail pixels across camera modes, resizing, and mergers. [Late-replay benchmark](docs/browser-benchmark.md#late-replay-with-the-following-camera)

### v1.114 · Find a body by name in the sandbox

Filter the current system by a full or partial name and select matching bodies, including tracers. Verify keyboard selection, Unicode names, preset changes, and results before and after mergers.

### v1.115 · Build tracer rows on demand

Create tracer rows when a name matches or the group opens. Reuse those rows through searches and verify the full list order, restored selections, and keyboard controls. [Body-list benchmark](docs/browser-benchmark.md#tracer-list-setup-and-search)

### v1.116 · Filter the sandbox by body type

Combine name search with the body types shown in the Inspector. Include experiment probes and merger remnants at the current frame. Verify combined filters, clear, and replay on both sides of a collision.

### v1.117 · Export system bodies at the playhead

Download the current frame's matching bodies as CSV. Check collapsed tracers, coordinates, quoted names, live playback, and exported states before and after a merger.

### v1.118 · Include body properties in the system CSV

Append density and its basis, rotation period and direction, and illustrative surface field data. Check layered worlds, stationary bodies, both spin directions, tracers, and merger remnants against the Inspector.

### v1.119 · Export elemental composition at the playhead

Append known elemental mass fractions and the unknown share to the body CSV. Check ideal mineral formulas, layered recipes, bodies without a recipe, massless tracers, and mergers with complete or partial material inventories.

### v1.120 · Show elemental composition in the Inspector

Show a proportional bar and labeled percentages for the selected massive body. Verify keyboard access, the narrow layout, agreement with CSV, and frame changes on either side of a merger.

### v1.121 · Preview elemental composition while building a body

Show the resulting elemental shares while editing mixed and layered recipes. Check validation, keyboard access, and agreement with the Inspector and CSV after placement.

### v1.122 · Reuse an existing body's material recipe

Use a mixed or layered recipe from the Inspector as the starting point for another body. Check exact shares, an open draft's other inputs, keyboard focus, placement, and system capacity.

### v1.123 · Edit a body's saved composition

Update a mixed or layered recipe in setup and recalculate the radius at the existing mass. Check canceled edits, starting overlap validation, keyboard access, stable starting state, and setup-file round trips.

### v1.124 · Switch between mixed and layered recipes

Convert exact one- and two-material mixtures or choose a core share when replacing a larger mix with two layers. Verify independent drafts, radius and CSV parity, and field settings in shared setups.

### v1.125 · Assign composition to a manually sized body

Set an initial recipe on an existing massive body and compare its current radius with the estimate. Verify opt-in ingredients, cancellation, capacity, body identity, and setup-file reload.

### v1.126 · Set an existing body's radius

Select manual sizing in the Inspector and preview the corresponding mean density. Verify the exact starting radius, validation, draft retention, and setup-file reload after clearing composition.

### v1.127 · Edit an existing body's mass

Preview density for a manual radius and radius for a recipe as mass changes. Verify bounds, starting overlap checks, timeline recalculation, saved maneuver frames, and replay after a setup-file reload.

### v1.128 · Edit an existing body's rotation

Set the spin period and direction in setup. Verify cancellation, bounds, stationary bodies, setup-file reload, and the effect on a merger remnant.

### v1.129 · Set a body's starting orientation

Set and preview the surface marker's initial angle in degrees. Verify angle wrapping, a stationary marker, the Inspector at later replay frames, and setup-file reload.

### v1.130 · Edit magnetic field settings

Edit or clear an existing body's illustrative dipole and see the field at two radii. Verify positive-strength validation, layered core controls, the Inspector and CSV readouts, and setup-file reload.

### v1.131 · Probe the equatorial field

Sample the illustrative dipole at one to four body radii in the Inspector. Verify the field and distance readouts, the cutaway marker, keyboard access, and replay.

### v1.132 · Sample the field at magnetic latitudes

Move the probe from pole to pole at any supported distance. Verify the ideal magnitudes, markers at the outer poles, keyboard controls, body selection, and replay.

### v1.133 · Show the local magnetic field direction

Draw a direction arrow at the probe and report its inclination from the local horizontal. Verify polarity at both poles, the equator and intermediate angles, and arrow bounds at the largest distance.

### v1.134 · Move the magnetic probe on the cutaway

Set the probe's distance and latitude together by pointing at the cutaway. Verify mouse and touch dragging, field direction on both sides, slider range limits, and keyboard access during replay.

### v1.135 · Chart magnetic field strength by distance

Graph strength across the probe's range at a fixed latitude, with microtesla labels and a marker at the selected distance. Verify the equator and poles, slider and cutaway controls, narrow layouts, body selection, and replay updates.

### v1.136 · Export the magnetic field profile

Download a 61-sample CSV for the selected body's magnetic latitude at the playhead. Verify the probe marker, distance units, signed inclination, body names, and unavailable readings.

### v1.137 · Chart magnetic field strength by latitude

Plot the field from pole to pole at the probe's current distance. Verify both poles, the equatorial minimum, marker movement, distance changes, and replay at phone widths.

### v1.138 · Export the magnetic latitude sweep

Download all 181 slider latitudes at the selected distance and frame. Verify the fixed distance, signed inclination, marker, agreement with the distance CSV, and available samples when a polar value exceeds the numeric range.

### v1.139 · Chart magnetic inclination by latitude

Add the signed inclination curve below the strength sweep. Verify the equatorial crossing, both poles, exact probe markers, unchanged angles across distances, and the phone layout during replay.

### v1.140 · Pin a magnetic strength sweep

Compare live and pinned distances on a shared strength axis. Verify both markers, pin replacement and clearing, setup and replay controls at phone widths, and plot availability when one sweep exceeds the numeric range.

### v1.141 · Show the current-to-pinned field strength ratio

Divide the live field strength by the pinned strength at the same latitude. Verify equal distances, stronger and weaker readings, pin replacement and replay, and comparisons when a sweep or local reading exceeds the numeric range.

### v1.142 · Share the magnetic probe and comparison

Restore the probe, pin, and latitude panel from setup files and links. Verify saved replay frames, legacy defaults, malformed probe data, and share-panel refresh after changes.

### v1.143 · Export the pinned comparison

Download both strengths and the current-to-pinned ratio at every latitude. Verify the snapshot frame, both distances, the selected probe, replay and saved-link access, and blank cells for unavailable readings.

### v1.144 · Reuse magnetic probe curves

Measure the pinned comparison on the 532-body belt and reuse the cutaway and sweep points between probe updates. Verify the rendered curves, probe controls, and steady replay. [Browser benchmark](docs/browser-benchmark.md#magnetic-probe-and-pinned-comparison)

### v1.145 · Estimate magnetic field strength from a layered core

Estimate the core RMS field from reference density and effective convective flux. Project an assumed share onto the surface dipole using the layered radius. Verify numerical scaling, unavailable estimates, add and edit flows, and setup round trips. [Magnetic field model](#magnetic-field-model)

The private portfolio release covers the original sandbox development milestones. A physical phone benchmark is still pending. Its browser runner and CSV export are available from Project. [Phone benchmark steps](docs/browser-benchmark.md#run-on-a-phone)

### v1.146 · Replay high-speed fragmentation

Offer a high-speed collision preset with a resolved remnant and debris body. Verify mass and momentum conservation, materials in both products, playback across the event, and restoration of a selected fragment from a shared setup. [Impact model](#impact-outcomes)

### v1.147 · Measure tides during a close pass

Show the near-side and far-side acceleration relative to the selected body's center. Compare each to surface gravity, and use the fluid Roche distance to reference a close pass. Verify stable distant readings, a changing tide across the demo orbit, and shared replay restoration. [Tidal model](#tidal-forces)

### v1.148 · Plot tidal acceleration across replay

Plot the near-side tide from a chosen massive body, jump to the highest saved reading, and export the series in m/s². Verify pinning, body identities across impacts, and gaps when the pair has no valid reading.

### v1.149 · Find fluid Roche passages

Shade saved frames at or inside the fluid Roche distance, estimate crossing times from adjacent samples, and jump to the minimum separation. Verify the demo passage, interrupted and incomplete passes, ineligible references, and the existing manual distance finder.

### v1.150 · Share tidal investigations

Restore the tide measurement, reference body, pinned frame, and Roche passage panel from a setup file or link. Verify legacy snapshots, malformed metadata, older and later pins, and references that appear during replay.

### v1.151 · Forecast circular tidal locking

Estimate time to spin synchronization for a fixed, nearly circular orbit. Change the tidal response and use the elapsed-time slider to follow the spin. Verify prograde and retrograde convergence, distance and time-lag scaling, and invalid inputs. [Forecast model](#tidal-locking-forecast)

### v1.152 · Read tidal heating and torque

Show signed torque, heating power, and accumulated heat at the forecast time. Verify the energy limit, both torque directions, the lag response, and numerical behavior at very small elapsed times. [Forecast model](#tidal-locking-forecast)

### v1.153 · Plot and export the locking forecast

Compare the normalized spin, power, and heat curves on a shared time axis. Seek from the chart or the slider and download the absolute quantities at each slider position. Verify chart sizing, time rescaling, and export agreement with the forecast at synchronous and asynchronous starts.

### v1.154 · Share a tidal locking forecast

Save an open forecast with its reference body, response, slider position, and panels. Verify setup file and offline link round trips, paused replay restoration, legacy setups, and refresh after edits.

### v1.155 · Set a tidal locking target

Calculate when the spin difference falls by a chosen percentage. Mark the time on the forecast and jump to the first slider position that meets the target. Verify beyond-preview targets, signed and synchronous starts, and saved custom targets.

### v1.156 · Compare tidal responses at the same elapsed time

Compare two responses for the same orbit and starting spin. Show time to a shared reduction target, spin difference remaining, heating power, and accumulated heat. Verify equal and invalid responses, common-time calculations, and saved comparisons.

### v1.157 · Plot spin curves for both responses

Overlay the two spin differences on the same elapsed-time axis. Show the reduction threshold, seek the shared forecast slider from the chart, and verify curve values, resizing, and existing saved comparisons.

### v1.158 · Export both tidal responses

Download side-by-side values at every shared forecast time. Verify the response and target metadata, every sample against the model, and exports from offline setups, paused replays, and synchronous starts.

### v1.159 · Compare tidal heating power

Plot both heating powers in watts at shared elapsed times. Calculate when their order reverses, mark the crossing within the preview, and verify the cursor, equal responses, and synchronous starts.

### v1.160 · Compare accumulated tidal heat

Plot both heat totals in joules on the shared timeline and show the common energy limit. Verify the curves, cursor, limits, and offline comparisons.

### v1.161 · Find the largest accumulated heat difference

Calculate the peak heat gap at the heating power crossing. Show its time, magnitude, and leading response. Verify the jump, beyond-preview results, equal responses, and near-equal inputs.

### v1.162 · Change the tidal forecast span

Choose a span between one and fifty primary relaxation times. Remap the cursor, charts, jumps, and CSV samples to the selected time grid. Verify default links, saved spans, and late events.

### v1.163 · Seek the second response’s spin target

Mark each response’s target time on the comparison chart. Jump to the first sample on the primary grid that meets the second response’s target. Verify faster and slower responses, coincident targets, and spans that exclude the second target.

### v1.164 · Extend the forecast to a target or peak

Extend to the smallest usable span when jumping to a late spin target or heat peak. Keep the same sample rules and verify eligible jumps, out-of-range events, and saved extensions.

### v1.165 · Seek a forecast by elapsed time

Enter an elapsed time in years and go to the nearest sampled position. Extend the preview when needed and verify the range, rounding, and saved cursor.

### v1.166 · Plan a response for a spin target

Calculate the response needed to reach the selected spin target at an entered elapsed time. Apply it to the second response and verify the round trip, valid inputs, and saved comparisons.

### v1.167 · Plan a response for accumulated heat

Estimate the tidal response needed to generate a chosen share of the final heat by an entered time. Show the target in joules and verify the comparison, input bounds, and synchronous starts.

### v1.168 · Compare the time to a heat target

Mark when each response reaches the same share of accumulated heat. Jump to the first qualifying sample, extend late previews, and share the selected target. Verify the crossings against the forward forecast, including legacy setups and synchronous starts.

### v1.169 · Export the heat target with both responses

Include the heat share, its energy in joules, and both exact crossing times in the comparison CSV. Keep the existing sample columns in place and verify late crossings, empty targets, and offline exports.

### v1.170 · Plan a heat target in joules

Enter an energy and a deadline, show the available heat limit and equivalent share, and apply the response to the comparison. Verify scientific notation, limits, the forward forecast, and offline sharing.

### v1.171 · Track the heat left to generate

Show the remaining heat in joules at the selected time for each response and include it in both forecast CSVs. Verify that generated and remaining heat sum to the modeled limit and that late residuals stay visible.

### v1.172 · Compare heat generated in an interval

Measure the heat each response generates between two elapsed times and shade the interval on the accumulated heat chart. Save the times with the comparison and verify late intervals, input bounds, and offline sharing.

### v1.173 · Set heat interval endpoints from the cursor

Capture either interval endpoint from the forecast cursor and show its current time beside the interval controls. Verify exact sample times, chart and keyboard use, preview span changes, and offline sharing.

### v1.174 · Export a measured heat interval

Download one row with the exact interval, response settings, and both heat totals. Verify small and zero-width intervals, edits, and identical exports from saved setups offline.

### v1.175 · Compare the heat difference within an interval

Show which response generated more heat in the interval and append the signed difference to its CSV. Verify intervals where the lead changes, ties, and saved setups.

### v1.176 · Jump to heat interval endpoints

Return to either endpoint on the forecast and extend the preview when needed. Verify the nearest sample, late endpoints, and that jumping preserves the measured interval and its export.

### v1.177 · Move a heat interval to the cursor

Keep the interval length while moving both endpoints to a new time. Verify that the chart, heat totals, CSV, and shared setup reflect the move.

### v1.178 · Find an interval with equal heat

Find where both tidal responses generate equal heat over the chosen duration. Verify the analytic result, the lead on either side, small rate differences, and offline restoration.

### v1.179 · Plot the heat difference by interval start

Plot the signed heat difference as the chosen interval moves along the forecast. Mark the selected start and equal-heat time, and verify chart selection, rescaling, and offline restoration.

### v1.180 · Export the heat difference curve

Export the interval endpoints, both heat totals, and their signed difference for each forecast sample. Share the sampling logic with the chart and verify range changes and offline exports.

### v1.181 · Find the largest sampled heat leads

Mark and open the strongest sampled lead for each response. Verify both peaks against the curve CSV, including changes in span and equal responses.

### v1.182 · Find the strongest heat leads between samples

Solve for the maximum modeled lead within the preview. Verify an interior turning point, a preview boundary, reversed responses, and the exported interval after offline restoration.

### v1.183 · Compare heat leads by interval length

Sweep the interval length and solve for the strongest lead each response reaches within the preview. Verify the graph, keyboard selection, the exported endpoints, and changes to the forecast span.

### v1.184 · Jump to the best sampled lengths

Mark the best length for each response on the duration chart and select it from the readout. Compare both markers with the CSV and verify ties, range changes, and keyboard activation.

### v1.185 · Solve for the best interval lengths

Find the largest heat leads over all starts and lengths within the preview bounds. Verify an off-grid length, a preview boundary, reversed responses, and exact measurement after offline restoration.

### v1.186 · Compare and export the best modelled intervals

Show the complete heat comparison for both best intervals and export them together. Verify that each row matches its single-interval measurement and that changing the preview updates the report.

### v1.187 · Compare the best intervals on one timeline

Plot both best intervals against the forecast cursor and preview horizon. Verify the interval positions, exact selection, the shortened preview, and restoration from a saved setup.

### v1.188 · Jump to measured endpoints from the timeline

Move the forecast cursor to either measured endpoint from the shared timeline. Verify preview extension, exact measurement retention when the optima change, and restoration offline.

### v1.189 · Make playback and analysis easier to reach

Bring preset selection and playback above the orbit map. Add a skip link and direct time entry, make body placement available through both the map and the form, and give Nacre’s tidal comparison a wider layout. Align playback controls across the labs and check exact shared setup restoration, CSV exports, and the large-belt replay benchmark.

### v1.190 · Calibrate the Earth presets

Use measured orbital parameters and sidereal rotation in **Sun & Earth** and **Earth & Moon**. Display sourced elemental estimates for Earth, the Sun, and the Moon. Preserve the starting conditions in older compact links and in the versioned mass comparison.

### v1.191 · Show Earth's ellipse and model the Solar System (current)

Show the actual Earth distance range throughout playback. Add a dated, mutually gravitating Solar System preset and verify its five-year replay against independent JPL Horizons positions. [Solar System model and validation](docs/solar-system-model.md)
