#!/bin/sh
# The gate evidence: clay renders of LOW and HIGH from the fitted reference camera, compare sheets and
# numbers against ref/stump_matte.png, then the same for the delivered GLB (review.py). Run after rebuild.sh.
set -e
cd "$(dirname "$0")"
B="${BLENDER_BIN:-/Applications/Blender.app/Contents/MacOS/Blender}"
S="../../../.claude/skills/blender-image-to-3d/scripts"
PY="uv run --no-project --with numpy --with pillow python"
for pair in "02_blockout GATE_LOW" "03_forms GATE_HIGH"; do
  set -- $pair
  "$B" --background --factory-startup --python-exit-code 1 --python "$S/review_render.py" -- \
    --blend out/PR_TreeStump_master.blend --out "review/$1" --collections "$2" \
    --views front,side,threequarter,top --ref-cam 0 18.6 85 --mode clay --res 1536 1024 --gameplay-px 90 >/dev/null
  $PY "$S/compose_review.py" --ref ref/stump_matte.png --render "review/$1/clay_ref.png" \
    --out "review/$1/compare_ref.png" --measure --gameplay-px 90
  $PY fit.py --render "review/$1/clay_ref.png" --json "review/$1/world_registered.json"
done
"$B" --background --factory-startup --python-exit-code 1 --python "$S/review_render.py" -- \
  --blend out/PR_TreeStump_master.blend --out review/04_topology --collections LOW \
  --views threequarter,top --ref-cam 0 18.6 85 --mode wire --res 1536 1024 >/dev/null
"$B" --background --factory-startup --python-exit-code 1 --python review.py >/dev/null
$PY "$S/compose_review.py" --ref ref/stump_matte.png --render review/final/ref_material.png \
  --out review/final/compare_ref_material.png --measure --gameplay-px 90
$PY "$S/compose_review.py" --ref ref/stump_matte.png --render review/final/ref_material.png \
  --out review/final/compare_ref_grey.png --grey --gameplay-px 90
$PY "$S/compose_review.py" --ref ref/stump_matte.png --render review/final/ref_clay.png \
  --out review/final/compare_ref_clay.png --measure
$PY fit.py --render review/final/ref_material.png --json review/final/world_registered.json
$PY fit.py --colours review/final/ref_material.png
$PY fit.py --small review/final/_game_small.png review/final/game_90px.png
