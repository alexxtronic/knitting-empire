shader_type spatial;
// One of the town's people in other clothes (scripts/town_growth.gd, data/companies.json; Alex,
// 2026-12-01: "a new cafe will still have Sabrina working there but with different colored ...
// clothes and a different name to help us save on assets", then: "do not change character skin
// color only clothing"). The character models have one colour map, so the clothes aren't a part of
// their own. Two things keep the skin as the model has it:
//  - the mesh's vertex colour (town_growth.gd makes a copy of the mesh with it) is 0 on everything
//    that follows the head, neck or hand bones, so the face, the hair and the hands never change;
//  - anywhere else, a pixel close to the model's own skin colour (`skin_ref`, measured from its
//    hands, compared at the pixel's own brightness) is left alone: bare arms and legs.
// What's left with colour in it, the clothes, has its hue turned by `hue_shift`. Greys, whites and
// blacks stay. Worked out in the map's own sRGB values, then the colour goes to linear for lighting.

uniform sampler2D albedo_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform float normal_on = 0.0;
uniform float normal_depth = 1.0;
uniform float roughness_v = 0.85;
uniform float hue_shift = 0.0; // in turns (0..1)
uniform vec3 skin_ref = vec3(0.85, 0.62, 0.5); // sRGB: the model's own skin
uniform float skin_reach = 0.16; // how far from skin_ref (at the same brightness) still counts as skin

vec3 to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

vec3 rgb2hsv(vec3 c) {
	vec4 K = vec4(0.0, -1.0 / 3.0, 2.0 / 3.0, -1.0);
	vec4 p = mix(vec4(c.bg, K.wz), vec4(c.gb, K.xy), step(c.b, c.g));
	vec4 q = mix(vec4(p.xyw, c.r), vec4(c.r, p.yzx), step(p.x, c.r));
	float d = q.x - min(q.w, q.y);
	float e = 1.0e-10;
	return vec3(abs(q.z + (q.w - q.y) / (6.0 * d + e)), d / (q.x + e), q.x);
}

vec3 hsv2rgb(vec3 c) {
	vec4 K = vec4(1.0, 2.0 / 3.0, 1.0 / 3.0, 3.0);
	vec3 p = abs(fract(c.xxx + K.xyz) * 6.0 - K.www);
	return c.z * mix(K.xxx, clamp(p - K.xxx, 0.0, 1.0), c.y);
}

void fragment() {
	vec3 c = texture(albedo_tex, UV).rgb;
	vec3 hsv = rgb2hsv(c);
	float lum = dot(c, vec3(0.3, 0.59, 0.11));
	float rlum = max(dot(skin_ref, vec3(0.3, 0.59, 0.11)), 0.05);
	float skin = 1.0 - smoothstep(skin_reach * 0.6, skin_reach, distance(c, clamp(skin_ref * (lum / rlum), 0.0, 1.0)));
	float cloth = COLOR.r * smoothstep(0.12, 0.25, hsv.y) * smoothstep(0.06, 0.14, hsv.z) * (1.0 - skin);
	vec3 turned = hsv2rgb(vec3(fract(hsv.x + hue_shift), hsv.y, hsv.z));
	ALBEDO = to_linear(mix(c, turned, cloth));
	ROUGHNESS = roughness_v;
	METALLIC = 0.0;
	if (normal_on > 0.5) {
		NORMAL_MAP = texture(normal_tex, UV).rgb;
		NORMAL_MAP_DEPTH = normal_depth;
	}
}
