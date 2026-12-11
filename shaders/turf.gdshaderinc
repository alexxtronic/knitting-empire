// The turf's detail (Alex, 2026-12-11: "add texture to the grass without hurting performance much"):
// art/world_assets/turf/build.py's map of short blades lying in tufts with soil between, read twice:
// once at turf_scale (a tile about 0.9 m across, for close up and first person) and once turned 37
// degrees at turf_big (tufts you can make out from the game's camera), so the tile never lines up
// with itself. Two texture reads, mipmapped, so far off it fades to the ground's own colour by itself.
// The map: R, G the surface's slope as a normal map's x and y; B lightness (0.5 = no change);
// A height (low in the gaps). turf_strength 0 (a material that wasn't given the map) skips it all,
// since an unset sampler reads white.
uniform sampler2D turf_map : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float turf_strength = 0.0;
uniform float turf_scale = 0.9;
uniform float turf_big = 5.2;

// the sand's wind ripples (build.py sand()), for the beach and the dunes: the same channels, the same
// two reads at its own sizes; sand_strength 0 skips it
uniform sampler2D sand_map : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float sand_strength = 0.0;

// x, y: the normal's lean along world x and z; z: lightness about 0; w: height about 0 (gaps negative)
vec4 detail_reads(sampler2D map, vec2 p, float near_m, float big_m) {
	const mat2 TURN = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
	vec4 a = texture(map, p / near_m);
	vec4 b = texture(map, (TURN * p) / big_m + vec2(0.37, 0.71));
	vec2 na = a.rg * 2.0 - 1.0;
	vec2 nb = transpose(TURN) * (b.rg * 2.0 - 1.0); // the turned read's slope, back in world axes
	vec2 lean = na * 0.6 + nb * 0.4;
	float light = (a.b - 0.5) * 0.55 + (b.b - 0.5) * 0.45;
	float height = (a.a - 0.5) * 0.55 + (b.a - 0.5) * 0.45;
	return vec4(lean, light, height);
}

vec4 turf_detail(vec2 p) {
	if (turf_strength <= 0.0) {
		return vec4(0.0);
	}
	return detail_reads(turf_map, p, turf_scale, turf_big) * turf_strength;
}

vec4 sand_detail(vec2 p) {
	if (sand_strength <= 0.0) {
		return vec4(0.0);
	}
	return detail_reads(sand_map, p, 1.2, 4.1) * sand_strength;
}
