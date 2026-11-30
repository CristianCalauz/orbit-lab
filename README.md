# Orbit Lab

Orbit Lab is a browser sandbox for planar Newtonian gravity. Place a planet, change the starting system, and watch each body's path respond to all the others. You can pause, step, and revisit any saved point to inspect its speed, position, and the system's energy drift.

Open [`dist/index.html`](dist/index.html) to run the bundled app. Choose **Binary stars** and start the simulation to see both stars move around their shared center of mass. Try **Close encounter** to see a system where the initial circular orbit approximation breaks down.

The [roadmap](#development-roadmap) tracks planned versions and how to verify each one. The [development journal](docs/development-journal.md) records what changed, why we chose it, and what we learned.

To build a planet from elements, open **Add planet**, select **Composition** under **Sizing**, and enter percentages by mass that add to 100%. The form previews the density and radius before placement. The **Compare compositions** scenario shows two equal-mass planets side by side at the same radius scale.

## Build

The app uses OCaml, Dune, and js_of_ocaml. The browser bundle runs as a static site, and all calculations run on the device.

```sh
opam install dune js_of_ocaml js_of_ocaml-compiler js_of_ocaml-ppx
opam exec -- dune build --profile release @runtest web/main.bc.js
cp _build/default/web/main.bc.js dist/orbit.js
```

On Windows, `.\build.cmd` runs the same checks and stages the browser bundle. It uses the existing project-local toolchain if available. Deploy the `dist/` directory to a static host.

## How the model works

- The two coordinates describe a plane inside ordinary inverse-square gravity. In the chosen units, distances are in AU, time is in years, and masses are in solar masses. The model uses \(G = 4\pi^2\) in those units.
- Each pair contributes equal and opposite forces. A fixed-step leapfrog integrator advances every body, and a small softening length keeps gravitational acceleration finite at very small separations. Physical radius is used for overlap detection. Close encounters can still produce integration error, which the energy inspector helps reveal.
- A new planet's starting velocity is calculated from the chosen parent, orbit radius, and angle. It is a two-body circular estimate. The subsequent trajectory accounts for every additional body.
- The app saves 120 snapshots per simulated year. The playhead reads those snapshots, so a seek gives the same state regardless of playback speed or the direction you scrub.

[`lib/physics.ml`](lib/physics.ml) contains the integrator. [`lib/scenario.ml`](lib/scenario.ml) validates initial conditions, and [`lib/session.ml`](lib/session.ml) defines the model and typed actions. [`web/browser.ml`](web/browser.ml) and [`web/plot.ml`](web/plot.ml) connect that model to the browser. The native OCaml checks cover the two-body orbit, momentum and energy conservation, time reversal, invalid input, and replay.

## Composition model

[`lib/materials.ml`](lib/materials.ml) stores reference densities for solid iron, nickel, silicon, and carbon as graphite. It validates mass percentages in hundredths of a percent, so 33.33%, 33.33%, and 33.34% add to exactly 100%. [NIST reference densities](https://physics.nist.gov/PhysRefData/XrayMassCoef/tab1.html)

For each ingredient, the model divides its mass by its reference density to estimate its volume. The sum gives the planet's volume, which determines the mean density and the radius of a sphere. The estimate assumes constant solid densities and additive volumes. With manual sizing, the inspector computes mean density from the entered mass and spherical radius. [NASA solar mass and radius](https://nssdc.gsfc.nasa.gov/planetary/factsheet/sunfact.html) · [JPL astronomical unit definition](https://cneos.jpl.nasa.gov/glossary/au.html)

## Development roadmap

### v0.1 · Gravity sandbox

Create planets with a mass, radius, and starting orbit. Run planar mutual gravity, return to the initial conditions, and inspect any frame with the timeline. Keep the two-body orbit, close encounter, and deterministic replay as regression cases for the later releases.

### v0.2 · Planet composition (current)

Manual mass and radius remain a creation option. In composition mode, the user chooses a mass and enters percentages **by mass** for iron, nickel, silicon, and carbon. The editor shows the total and requires 100% before placement.

**Verified** that a pure element reproduces its catalog density, invalid mixes are rejected, and the equal-mass preset gives the iron-rich and silicon-rich planets different radii.

### v0.3 · Moons, asteroids, and larger systems

Use the same underlying body model for stars, planets, moons, and asteroids. The selected primary defines the initial orbit. During the run, every massive body responds to the gravity of the other massive bodies. Add a tracer option for asteroid belts. Tracers respond to massive bodies and contribute zero gravity, which keeps a large belt tractable. [REBOUND test particles](https://rebound.hanno-rein.de/ipython_examples/Testparticles/)

Add a planet–moon preset and let the camera follow the selected planet. The current minimum orbit radius is 0.2 AU and the gravity softening length is 0.003 AU, so adding a realistic close moon needs changes to the input ranges and gravity settings. Choose a step size and softening length appropriate to the smallest supported orbit and compare the result with a run at a finer resolution. Keep the physics step, saved timeline interval, and display refresh independent.

**Done when** the moon preset resolves a stable orbit and its measured period agrees with an isolated two-body reference to a documented tolerance. A second preset should show a small asteroid belt being perturbed by a planet.

### v0.4 · Browser performance

Start collecting timings before raising the body count. Measure solver time, time to first playable frame, display frame times, and replay memory. Begin with direct pairwise gravity for massive bodies and one-way gravity for tracers. Move the solver to a dedicated Web Worker that streams snapshots, so the timeline and controls stay responsive during calculation. Reuse numeric buffers and bound the trail and replay data. Consider a Barnes–Hut quadtree only if profiling shows that massive-body force calculations exceed budget, and compare its error against direct summation. [HTML Standard on Web Workers](https://html.spec.whatwg.org/multipage/workers.html#scope) · [REBOUND gravity solvers](https://rebound.hanno-rein.de/gravity/)

**Proposed benchmark** is 32 massive bodies and 500 tracers on a named desktop and browser, with a 95th-percentile display frame time of at most 20 ms during playback. Record the simulation rate and memory alongside frame time. Keep the two-body accuracy and replay checks in the benchmark so speed improvements have a numerical reference.

### v0.5 · Spin, impacts, and mergers

First add a spin period, direction, and visible surface marker. Use a single spin axis perpendicular to the orbital plane for the first model. Next detect contact between physical radii during a physics step, including fast bodies that cross between saved frames. Record the impact as a timeline event and let the user scrub to the moments before and after it. [REBOUND collision checks](https://rebound.hanno-rein.de/collisions/)

Start with one collision outcome, a perfectly inelastic merger. Preserve total mass, each material's mass, and linear momentum. Use the incoming spin and orbital angular momentum about the impact pair's center of mass to set the remnant's spin under a simple spherical model. Track impact energy loss separately from numerical energy drift. Save stable body IDs and event order so the inspector and timeline can follow the remnant. Bounce, fragmentation, and tidal effects can follow once mergers work.

**Done when** a fast crossing produces an impact event, a head-on merger conserves mass and momentum, an off-center impact transfers angular momentum into spin, and replay shows the same bodies on either side of the event.

### v0.6 · Magnetic fields and richer materials

Element percentages can help describe the ingredients for a core. A field model also needs an electrically conducting liquid, a source of convection, and rotation. Start with an explicitly illustrative dipole where the user supplies the strength. Add a simplified dynamo model only once the planet has inputs for conductive layers and convection. Show the assumptions alongside any result. [NASA planetary dynamo overview](https://science.gsfc.nasa.gov/attic/sunearthday.nasa.gov/2012/transit/dynamo.php)

**Done when** the inspector distinguishes the composition, the interior assumptions, and the illustrative field. An iron-rich recipe by itself should leave the field unspecified.

### Portfolio release

Keep the physics, materials, and event timeline in separate OCaml modules. A Bonsai frontend on a supported Linux build can reuse the engine and typed playback actions. Build one guided comparison that changes a single input, overlays both runs, and links its key timeline events. Package that example as a shareable setup and document the numerical assumptions and benchmark results alongside the demo.
