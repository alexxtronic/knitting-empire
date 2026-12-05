// Frost on the bushes, hedges and shrubs (Alex, 2026-12-05: the snow overlay on them looked like
// sheets of white paper over their flat leaf shards). weather.gd sets this as their
// `material_overlay` instead of snow_overlay.gdshader: a thin, blended rime that keeps the leaves'
// own colour showing through, heavier on what faces the sky and the leaf edges, lighter on the
// sides, broken up by fine grain and a few glints, so it reads as hoar frost rather than a lid of snow.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, diffuse_burley, specular_schlick_ggx;

#include "snow.gdshaderinc"

const vec3 FROST = vec3(0.86, 0.91, 0.97);

varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float here = snow_here(wpos.xz);
	if (here <= 0.001) {
		discard;
	}
	// everything gets a little, what faces up gets most
	float up = smoothstep(-0.35, 0.9, wnrm.y);
	// fine grain a few centimetres across, so it is crystals and not a coat of paint
	float grain = snow_noise(wpos.xz * 38.0 + wpos.yy * 27.0) * 0.6 + snow_noise(wpos.xz * 11.0 - wpos.yy * 9.0) * 0.4;
	float amount = here * (0.18 + 0.5 * up) * mix(0.55, 1.15, grain);
	// the odd glint where a crystal catches the light
	float glint = step(0.965, snow_hash(floor(wpos.xz * 60.0) + floor(wpos.y * 60.0))) * up * here;
	ALBEDO = mix(FROST, vec3(1.0), glint);
	EMISSION = vec3(0.35, 0.38, 0.42) * glint;
	ROUGHNESS = mix(0.55, 0.2, glint);
	SPECULAR = 0.6;
	ALPHA = clamp(amount + glint * 0.6, 0.0, 0.72);
}
