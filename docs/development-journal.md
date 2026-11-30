# Orbit Lab Development Journal

The first release, `v0.1.0`, established a browser sandbox for mutual gravity and a timeline that can replay the same orbit. The composition release adds a way to build planets from elements. The [roadmap](../README.md#development-roadmap) records the scope and completion checks for each version.

## Keeping the journal current

Add a dated entry when a milestone is completed or a decision changes the direction of the project. Put the newest entry first. Record what changed, the reasoning or tradeoff worth remembering, what we verified, and what comes next. Add a commit or tag reference when it helps a reader find the work. Update the roadmap when scope, order, or completion criteria change.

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
