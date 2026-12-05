extends RefCounted
## Text that hangs in the world (name tags, speech over heads, star badges, "Woof!", meters) behaves
## the same everywhere (Alex, 2026-12-05): depth-tested, so a wall hides it (a "Wild sheep · Common"
## tag showed through her house in first person), and faded out inside `near` metres of the camera,
## so close to someone from her eyes it isn't a huge smear of letters.

const NEAR := 2.0 # metres from the camera inside which a label is gone
const MARGIN := 0.6 # the distance over which it fades out


static func tame(l: Label3D, near: float = NEAR) -> void:
	l.no_depth_test = false
	l.visibility_range_begin = near
	l.visibility_range_begin_margin = MARGIN
	l.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF


## Depth-tested only (meters and counters that are small enough not to need the near fade).
static func solid(l: Label3D) -> void:
	l.no_depth_test = false
