#!/bin/sh
# Rebuilds the tree stump from nothing: master, meshes, bake, GLB (also copied to assets/props/), reports.
# Run from anywhere: sh art/world_assets/tree_stump/rebuild.sh   (about two minutes)
set -e
cd "$(dirname "$0")"
B="${BLENDER_BIN:-/Applications/Blender.app/Contents/MacOS/Blender}"
S="../../../.claude/skills/blender-image-to-3d/scripts"
run() { "$B" --background --factory-startup --python-exit-code 1 --python "$@"; }
mkdir -p out review tex
run "$S/init_master.py" -- --out out/PR_TreeStump_master.blend --name PR_TreeStump --height 0.42 \
  --ref-extra ref/stump.png --cell 1.0 --capsule 0.35 0.42 --cam-elev 50 --cam-az 30 --cam-dist 12 --cam-lens 50
run build.py -- meshes
run "$S/validate.py" -- --blend out/PR_TreeStump_master.blend --collections LOW --out review/04_validate.json \
  --budget-tris 6000 --require-uv
run "$S/bake_maps.py" -- --blend out/PR_TreeStump_master.blend --low LOW --high HIGH --res 1024 \
  --maps normal,basecolor --out out/bake --extrusion 0.02 --ray-dist 0.06 --margin 8 --samples 16 \
  --rebuild-material --save out/PR_TreeStump_baked.blend
run build.py -- export
run "$S/roundtrip.py" -- --file out/tree_stump.glb --out review/09_roundtrip --expect-height 0.45 || \
  echo "roundtrip reported errors: see review/09_roundtrip/roundtrip.json (the 3 cm skirt under the ground is meant)"
