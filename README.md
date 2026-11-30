# Orbit Lab

Orbit Lab is a browser sandbox for planar Newtonian gravity. Place a planet, change the starting system, and watch each body's path respond to all the others. You can pause, step, and revisit any saved point to inspect its speed, position, and the system's energy drift.

Open [`dist/index.html`](dist/index.html) to run the bundled app. Choose **Binary stars** and start the simulation to see both stars move around their shared center of mass. Try **Close encounter** to see a system where the initial circular orbit approximation breaks down.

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

## Portfolio plan

| Milestone | Deliverable | How to show it |
| --- | --- | --- |
| First playable version | Place bodies, run mutual gravity, scrub the timeline, and inspect the current state. | Start with the binary preset so visitors can immediately see that both bodies move. |
| Compare experiments | Duplicate a setup and change one mass or starting velocity. Display both trajectories and chart the resulting separation over time. | Compare the original close encounter with a run where one planet is half as massive. |
| Explain the physics | Mark closest approaches and plot energy and angular momentum. Add a timestep comparison to show numerical error. | Offer guided examples that link notable moments on the chart to the corresponding frame. |
| Finish the portfolio version | Move the UI to Bonsai on a supported Linux build environment, add shareable initial conditions, and publish a short write-up with the demo. | Let a visitor open a preconfigured experiment and rerun it without setting up OCaml. |

The native Windows build uses js_of_ocaml's browser bindings. The OCaml state machine is independent of the browser, so a Bonsai frontend can use the same actions and physics on a supported toolchain. Keep collision outcomes and free placement as extensions once the comparison workflow is in place.
