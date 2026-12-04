# Solar System model and validation

The release target is a to-scale Sun & Earth orbit, a dated Solar System with mutual gravity, and repeatable comparisons with independent planetary positions. Both presets run the same OCaml solver and work from a downloaded copy of Orbit Lab.

## Sun & Earth

Earth starts at perihelion. Its estimated orbital eccentricity is 0.0167, so the minor axis is about 0.014% shorter than the major axis. The Sun is at a focus of the ellipse and Earth’s distance varies between approximately 147.1 and 152.1 million km. The dashed map path and apsis markers use one distance scale. The Inspector’s separate distance scale spans that radial range so the change is easy to see. [NASA Earth fact sheet](https://nssdc.gsfc.nasa.gov/planetary/factsheet/earthfact.html)

## Solar System

The starting epoch is 1 January 2026 at 00:00 TDB (JD 2461041.5). The initial vectors come from JPL Horizons DE441 in the J2000 ecliptic. The preset subtracts the Sun's state from each vector, rotates each orbit around its line of nodes into the common plane, and recentres the resulting system. This preserves the radius and speed of each initial state, including the radial and tangential components. The solver then advances the Sun and eight planetary systems together, using their gravitational parameters in the solver's AU and Julian-year units. [JPL Horizons manual](https://ssd.jpl.nasa.gov/horizons/manual.html) · [JPL gravitational parameters](https://ssd.jpl.nasa.gov/astro_par.html)

The bodies represent planetary system barycentres. In particular, Earth stands for the combined Earth–Moon system. The markers use the planets’ mean radii and representative rotation periods. Model densities use the masses and radii represented in the simulation. The preset omits inclination, individual moons, dwarf planets, small bodies, relativistic corrections, and higher gravitational harmonics. The view enlarges the body markers on a linear distance scale. The dashed curves are starting orbit estimates. Solid trails record the integrated trajectory at saved frames. [JPL physical parameters](https://ssd.jpl.nasa.gov/planets/phys_par.html)

## Checkpoints

The independent comparison uses the raw Horizons XY coordinates relative to the Sun at 0.25, 1, 2.5 and 5 Julian years after the starting epoch. Each error is the separation between simulated and reference XY positions divided by the reference's projected heliocentric distance. The acceptance bound is 0.8% at all 32 checkpoints and 0.002% for the four Earth–Moon barycentre checkpoints. These are sampled five-year errors for the bundled preset.

| Planetary system | Largest sampled XY error |
| --- | ---: |
| Mercury | 0.65696% |
| Venus | 0.15947% |
| Earth–Moon | 0.00053% |
| Mars | 0.05107% |
| Jupiter | 0.02551% |
| Saturn | 0.09305% |
| Uranus | 0.00211% |
| Neptune | 0.04147% |

The [native test](../test/solar_system_test.ml) checks every checkpoint with the production integrator. Chrome and Edge repeated the comparison using the body CSV from the browser worker and restored the same coordinates using the compact link offline. Existing Sun & Earth setup links preserve their starting conditions.

In three fresh desktop Edge benchmark runs, the median first playback frame arrived after 90.6 ms, the complete replay was ready after 106.6 ms, and the median 95th-percentile display interval was 16.7 ms. The replay buffer held 284,456 bytes. The existing 532-body belt also measured a median 95th-percentile display interval of 16.7 ms in both the preceding and new builds, across three alternating runs per build. [Browser benchmark method](browser-benchmark.md)

To reproduce the reference vectors, request Horizons targets `10` and `1` through `8`, with centre `500@0`, `EPHEM_TYPE=VECTORS`, `REF_SYSTEM=ICRF`, `REF_PLANE=ECLIPTIC`, `VEC_CORR=NONE`, `VEC_TABLE=2`, `OUT_UNITS=AU-D`, and `CSV_FORMAT=YES`. Use the following values for `TLIST` in TDB.

```text
2461041.5 2461132.8125 2461406.75 2461954.625 2462867.75
```

[Horizons API parameters](https://ssd-api.jpl.nasa.gov/doc/horizons.html)
