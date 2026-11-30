# Orbit Lab

Orbit Lab is a browser sandbox for planar Newtonian gravity. Place a planet, change the starting system, and watch each body's path respond to all the others. You can pause, step, and revisit any saved point to inspect its speed, position, and the system's energy drift.

Open [`dist/index.html`](dist/index.html) to run the bundled app. Choose **Binary stars** and start the simulation to see both stars move around their shared center of mass. Try **Close encounter** to see a system where the initial circular orbit approximation breaks down.

The [roadmap](#development-roadmap) tracks planned versions and how to verify each one. The [development journal](docs/development-journal.md) records what changed, why we chose it, and what we learned.

To build a planet from elements, open **Add body**, select **Composition** under **Sizing**, and enter percentages by mass that add to 100%. The form previews the density and radius before placement. The **Compare compositions** scenario shows two equal-mass planets side by side at the same radius scale.

Choose **Earth & Moon** for a 180-day run with the camera centered on Earth. **Asteroid belt** starts with a star, a giant planet, and 48 massless tracers. **Large asteroid belt** demonstrates 32 massive bodies and 500 tracers. Select a dot or expand **Asteroid tracers** to inspect its path. Use **Add body** to place your own moon, massive asteroid, or tracer around an existing massive body.

Choose **Glancing impact** and start the simulation to see two worlds merge. Select the diamond on the timeline to inspect the remnant, or use **Before** and **After** to compare the adjacent saved frames. Use **Spin period** and **Spin direction** when placing a massive body to customize its rotation.

## Build

The app uses OCaml, Dune, and js_of_ocaml. The browser bundle runs as a static site, and all calculations run on the device.

```sh
opam install dune js_of_ocaml js_of_ocaml-compiler js_of_ocaml-ppx
opam exec -- dune build --profile release @runtest web/main.bc.js web/orbit_worker.bc.js
cp _build/default/web/main.bc.js dist/orbit.js
cp _build/default/web/orbit_worker.bc.js dist/orbit-worker.js
```

On Windows, `.\build.cmd` runs the same checks and stages both browser bundles. It uses the existing project-local toolchain if available. Serve the `dist/` directory over HTTP locally or deploy it to a static host to run the Web Worker. Opening `dist/index.html` as a local file uses the same solver in short slices on the main thread.

## How the model works

- The two coordinates describe a plane inside ordinary inverse-square gravity. In the chosen units, distances are in AU, time is in years, and masses are in solar masses. The model uses \(G = 4\pi^2\) in those units.
- Each pair of massive bodies contributes equal and opposite forces. Tracers feel gravity from massive bodies and contribute none. A leapfrog integrator advances every body, with a softening length of 0.000001 AU. It checks for and resolves contact between massive bodies during each drift. Close encounters can still produce integration error, which the energy inspector helps reveal. [REBOUND on test particles](https://rebound.hanno-rein.de/ipython_examples/Testparticles/)
- A new planet's starting velocity is calculated from the chosen parent, orbit radius, and angle. It is a two-body circular estimate. The subsequent trajectory accounts for every additional body.
- The app saves 960 intervals per run. The initial separations and masses set an estimate of the shortest orbital timescale. The solver takes at least 160 steps per estimated period and the timeline spans at most 32 of those periods, up to the scenario's usual duration. The solver step is independent of the saved interval and playback speed, so seeking always returns the same state.
- The solver normally runs in a dedicated Web Worker. It sends the first playable frame, then transfers batches of frames as they finish. The replay stores positions, velocities, and energy in a single Float64 buffer. Switching scenarios or returning to setup cancels the calculation. [HTML Standard on Web Workers](https://html.spec.whatwg.org/multipage/workers.html#scope)

[`lib/physics.ml`](lib/physics.ml) contains the integrator. [`lib/scenario.ml`](lib/scenario.ml) validates initial conditions, and [`lib/session.ml`](lib/session.ml) defines the model and typed actions. [`web/browser.ml`](web/browser.ml) and [`web/plot.ml`](web/plot.ml) connect that model to the browser. The native OCaml checks cover the two-body orbit, momentum and energy conservation, time reversal, invalid input, and replay.

## Composition model

[`lib/materials.ml`](lib/materials.ml) stores reference densities for solid iron, nickel, silicon, and carbon as graphite. It validates mass percentages in hundredths of a percent, so 33.33%, 33.33%, and 33.34% add to exactly 100%. [NIST reference densities](https://physics.nist.gov/PhysRefData/XrayMassCoef/tab1.html)

For each ingredient, the model divides its mass by its reference density to estimate its volume. The sum gives the planet's volume, which determines the mean density and the radius of a sphere. The estimate assumes constant solid densities and additive volumes. With manual sizing, the inspector computes mean density from the entered mass and spherical radius. [NASA solar mass and radius](https://nssdc.gsfc.nasa.gov/planetary/factsheet/sunfact.html) · [JPL astronomical unit definition](https://cneos.jpl.nasa.gov/glossary/au.html)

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

### v0.5 · Spin, impacts, and mergers (current)

Bodies can spin about an axis perpendicular to the orbital plane. A moving surface dot shows rotation. The solver checks for contact along the predicted straight drift within each step, then splits the step at the impact. Each impact appears on the timeline with its contact time and buttons for the preceding and following saved frames. [REBOUND collision checks](https://rebound.hanno-rein.de/collisions/)

The impact model merges both bodies into a single sphere, conserving mass, linear momentum, angular momentum, and the mass of each known material. The remnant normally uses the sum of the original volumes. A grazing remnant can expand so its spin fits within the incoming kinetic energy. The event reports kinetic energy dissipated during the merger. The energy drift display accounts separately for the signed change in the simulation's total energy at contact. [OpenStax on inelastic collisions](https://openstax.org/books/physics/pages/8-key-equations) · [OpenStax on angular momentum conservation](https://openstax.org/books/university-physics-volume-1/pages/11-3-conservation-of-angular-momentum)

**Verified** fast crossings, near misses, momentum conservation, stable event order, composition, and deterministic replay on either side of contact. The **Glancing impact** preset uses steps of up to one minute to resolve the approach. Bounce, fragmentation, and tidal effects remain later extensions.

### v0.6 · Magnetic fields and richer materials

Element percentages can help describe the ingredients for a core. A field model also needs an electrically conducting liquid, a source of convection, and rotation. Start with an explicitly illustrative dipole where the user supplies the strength. Add a simplified dynamo model only once the planet has inputs for conductive layers and convection. Show the assumptions alongside any result. [NASA planetary dynamo overview](https://science.gsfc.nasa.gov/attic/sunearthday.nasa.gov/2012/transit/dynamo.php)

**Done when** the inspector distinguishes the composition, the interior assumptions, and the illustrative field. An iron-rich recipe by itself should leave the field unspecified.

### Portfolio release

Keep the physics, materials, and event timeline in separate OCaml modules. A Bonsai frontend on a supported Linux build can reuse the engine and typed playback actions. Build one guided comparison that changes a single input, overlays both runs, and links its key timeline events. Package that example as a shareable setup and document the numerical assumptions and benchmark results alongside the demo.
