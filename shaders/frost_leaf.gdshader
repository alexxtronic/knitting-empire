// Frost on cut-out leaf cards (bushes, hedges, shrubs). weather.gd lays this as the `next_pass` of
// each leaf material, with that material's own leaf picture and cut-out threshold, so the frost only
// lands on the leaf's shape. (A material_overlay can't: it covers the whole transparent card, which
// read as big white sheets round every bush, Alex 2026-12-05.) A light dusting, broken up by grain,
// heavier on what faces the sky, the leaf's own colour always showing through.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, diffuse_burley, specular_schlick_ggx;

#include "snow.gdshaderinc"

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform float cutoff = 0.5;
uniform vec3 frost_colour : source_color = vec3(0.88, 0.93, 0.98);

varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec4 c = texture(albedo_tex, UV);
	if (c.a < cutoff) {
		discard;
	}
	float here = snow_here(wpos.xz);
	if (here <= 0.001) {
		discard;
	}
	float n = FRONT_FACING ? wnrm.y : -wnrm.y;
	float up = smoothstep(-0.2, 0.9, n);
	// patches of rime a few centimetres across, so the leaf shows between them
	float grain = snow_noise(wpos.xz * 22.0 + wpos.yy * 17.0) * 0.55 + snow_noise(wpos.xz * 7.0 - wpos.yy * 6.0) * 0.45;
	float amount = here * smoothstep(0.5, 0.8, grain + up * 0.25 - 0.1) * (0.15 + 0.3 * up);
	ALBEDO = frost_colour;
	ROUGHNESS = 0.6;
	SPECULAR = 0.4;
	ALPHA = clamp(amount, 0.0, 0.4);
}
