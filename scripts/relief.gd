extends RefCounted
## The lands' hills as a pure sum (scripts/regions.gd relief()): the highest mound over a point, 0 off
## them, levelled round a hamlet's site (flats) and on land she bought (land_flats). A static function
## over plain arrays, so grass.gd's worker threads can work it out from their own copy without touching
## the regions node (the tech review of 2026-12-09, R4: a crash on a grass worker thread).

const LAND_FADE := 4.0


## mounds: [x, z, half-width, half-length, height, cos turn, sin turn, dune]; flats: [x, z, radius, fade];
## land_flats: Rect2s.
static func at(mounds: Array, flats: Array, land_flats: Array, x: float, z: float) -> float:
	var best := 0.0
	for m in mounds:
		var dx := x - float(m[0])
		var dz := z - float(m[1])
		var c: float = m[5]
		var sn: float = m[6]
		var lx := dx * c + dz * sn
		var lz := -dx * sn + dz * c
		if m[7] and lx > 0.0:
			lx *= 1.7
		var d2 := (lx / float(m[2])) * (lx / float(m[2])) + (lz / float(m[3])) * (lz / float(m[3]))
		if d2 < 1.0:
			best = maxf(best, float(m[4]) * (1.0 - d2) * (1.0 - d2))
	if best > 0.0:
		for f in flats:
			var fd := Vector2(x - float(f[0]), z - float(f[1])).length()
			if fd < float(f[2]) + float(f[3]):
				best *= smoothstep(float(f[2]), float(f[2]) + float(f[3]), fd)
		for lr in land_flats:
			var q := Vector2(x, z)
			var r: Rect2 = lr
			var dd := (q - q.clamp(r.position, r.end)).length()
			if dd < LAND_FADE:
				best *= smoothstep(0.0, LAND_FADE, dd)
	return best
