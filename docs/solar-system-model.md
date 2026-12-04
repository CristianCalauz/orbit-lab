# Solar System model and validation

The release target is a to-scale Sun & Earth orbit, a dated Solar System with mutual gravity, and repeatable comparisons with independent planetary positions. Both presets run the same OCaml solver and work from a downloaded copy of Orbit Lab.

## Sun & Earth

Earth starts at perihelion. Its estimated orbital eccentricity is 0.0167, so the minor axis is about 0.014% shorter than the major axis. The Sun is at a focus of the ellipse and Earth’s distance varies between approximately 147.1 and 152.1 million km. The dashed map path and apsis markers use one distance scale. The Inspector’s separate distance scale spans that radial range so the change is easy to see. [NASA Earth fact sheet](https://nssdc.gsfc.nasa.gov/planetary/factsheet/earthfact.html)

## Solar System

The starting epoch is 1 January 2026 at 00:00 TDB (JD 2461041.5). The initial vectors come from JPL Horizons DE441 in the J2000 ecliptic. The preset subtracts the Sun's state from each vector, rotates each orbit around its line of nodes into the common plane, and recentres the resulting system. This preserves the radius and speed of each initial state, including the radial and tangential components. The solver then advances the Sun and eight planetary systems together, using their gravitational parameters in the solver's AU and Julian-year units. [JPL Horizons manual](https://ssd.jpl.nasa.gov/horizons/manual.html) · [JPL gravitational parameters](https://ssd.jpl.nasa.gov/astro_par.html)

The bodies represent planetary system barycentres. In particular, Earth stands for the combined Earth–Moon system. The markers use the planets’ mean radii and representative rotation periods. Model densities use the masses and radii represented in the simulation. The preset omits inclination, individual moons, dwarf planets, small bodies, relativistic corrections, and higher gravitational harmonics. The view enlarges the body markers on a linear distance scale. The dashed curves are starting orbit estimates. Solid trails record the integrated trajectory at saved frames. [JPL physical parameters](https://ssd.jpl.nasa.gov/planets/phys_par.html)

## Checkpoints

The original independent comparison used the raw Horizons XY coordinates relative to the Sun at 0.25, 1, 2.5 and 5 Julian years after the starting epoch. Each error is the separation between simulated and reference XY positions divided by the reference's projected heliocentric distance. The tolerances are 0.8% for each planetary system and 0.002% for the Earth–Moon barycentre.

## Full replay audit

On 4 December 2026, local Chrome and Edge sessions exported all 961 saved frames from the release build’s Solar System worker replay. The audit subtracted the Sun’s XY position at each date and compared all 7,688 planetary positions with independently fetched Horizons coordinates. Both browsers gave the same maxima, and every saved position passed its tolerance.

| Planetary system | Maximum XY error | Frame |
| --- | ---: | ---: |
| Mercury | 0.753752% | 864 |
| Venus | 0.176001% | 909 |
| Earth–Moon | 0.000910% | 829 |
| Mars | 0.052014% | 392 |
| Jupiter | 0.025892% | 549 |
| Saturn | 0.094346% | 338 |
| Uranus | 0.002274% | 0 |
| Neptune | 0.041470% | 960 |

The [native test](../test/solar_system_test.ml) now checks the original 32 positions and the additional worst-case frames with the production integrator. Chrome and Edge also verified the earlier compact-link and offline replay. These results apply to the projected positions of the bundled five-year preset at its saved times.

The two-body Earth and Moon figures were also cross-checked against the NASA fact sheets. Earth’s perihelion and aphelion round to 147.1 and 152.1 million km in the app. The lunar preset uses the Moon’s **mean** apsides of about 363,300 and 405,500 km and its sidereal orbit period of about 27.32 days. The real lunar orbit varies over the year. [NASA Earth fact sheet](https://nssdc.gsfc.nasa.gov/planetary/factsheet/earthfact.html) · [NASA Moon fact sheet](https://nssdc.gsfc.nasa.gov/planetary/factsheet/moonfact.html)

In three fresh desktop Edge benchmark runs, the median first playback frame arrived after 90.6 ms, the complete replay was ready after 106.6 ms, and the median 95th-percentile display interval was 16.7 ms. The replay buffer held 284,456 bytes. The existing 532-body belt also measured a median 95th-percentile display interval of 16.7 ms in both the preceding and new builds, across three alternating runs per build. [Browser benchmark method](browser-benchmark.md)

To reproduce the reference vectors, request Horizons targets `10` and `1` through `8`, with centre `500@0`, `EPHEM_TYPE=VECTORS`, `REF_SYSTEM=ICRF`, `REF_PLANE=ECLIPTIC`, `VEC_CORR=NONE`, `VEC_TABLE=2`, `OUT_UNITS=AU-D`, and `CSV_FORMAT=YES`. For all saved frames, use `START_TIME='JD2461041.5'`, `STOP_TIME='JD2462867.75'`, and `STEP_SIZE='960'`. For the original comparison, use the following values for `TLIST` in TDB.

```text
2461041.5 2461132.8125 2461406.75 2461954.625 2462867.75
```

[Horizons API parameters](https://ssd-api.jpl.nasa.gov/doc/horizons.html)
