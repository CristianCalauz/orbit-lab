#!/bin/sh
set -eu

cd "$(dirname "$0")"
dune build --root . --profile release @runtest web/main.bc.js web/orbit_worker.bc.js
cp _build/default/web/main.bc.js dist/orbit.js
cp _build/default/web/orbit_worker.bc.js dist/orbit-worker.js
