// Winter's snow (scripts/weather.gd). `snow_cover` (0..1) is how much lies on the world, eased in
// and out by the weather; `snow_free` is one rectangle of the map (x0, z0, x1, z1) where none lies
// (the dunes). Both are global uniforms (project.godot [shader_globals]), so every surface that
// includes this agrees: the ground, the lands, the grass, the leaves, the roofs, and the overlay
// that weather.gd lays over everything else out of doors (snow_overlay.gdshader).
global uniform float snow_cover;
global uniform vec4 snow_free;
// One rectangle (x0, z0, x1, z1) where snow lies whatever the season: Frostfell Vale
// (scripts/regions.gd sets it from the land with "snow" in data/regions.json). All zeros: none.
global uniform vec4 snow_always;

const vec3 SNOW = vec3(0.76, 0.8, 0.88);

float snow_hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

// soft blotches a metre or two across, so the snow's edge isn't a ruled line
float snow_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(snow_hash(i), snow_hash(i + vec2(1.0, 0.0)), f.x), mix(snow_hash(i + vec2(0.0, 1.0)), snow_hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

// How much snow lies at this place on the map (0..1), whatever the surface.
float snow_here(vec2 xz) {
	vec2 d = max(snow_free.xy - xz, xz - snow_free.zw);
	float here = snow_cover * smoothstep(0.0, 8.0, max(d.x, d.y));
	if (snow_always.z > snow_always.x) {
		vec2 a = max(snow_always.xy - xz, xz - snow_always.zw);
		here = max(here, 1.0 - smoothstep(-10.0, 0.0, max(a.x, a.y)));
	}
	return here;
}

// How much lies on a surface there: `up` is its world normal's y. It settles on what faces the sky
// (from `lo`) and covers what faces it squarely (from `hi`), a little unevenly.
float snow_mask(float up, vec2 xz, float lo, float hi) {
	float here = snow_here(xz);
	if (here <= 0.001) {
		return 0.0;
	}
	float n = snow_noise(xz * 0.9) * 0.6 + snow_noise(xz * 3.7) * 0.4;
	return smoothstep(lo, hi, up + (n - 0.5) * 0.3) * smoothstep(0.0, 0.6, here * 1.6 - (1.0 - n) * 0.6);
}
