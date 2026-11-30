// Snow on things that have a plain material of their own: roofs, rocks, benches, fences, walls'
// tops. weather.gd sets it as the `material_overlay` of the world's outdoor meshes while snow lies,
// so the mesh is drawn once more with this over it: white where the surface faces the sky, nothing
// elsewhere. Cut out (alpha scissor), not blended, so it is in the opaque pass: the window glass
// (which shows the opaque scene) shows it, and the fog over unexplored land lies over it.
shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

#include "snow.gdshaderinc"

varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float m = snow_mask(wnrm.y, wpos.xz + wpos.yy * 0.37, 0.25, 0.7);
	ALBEDO = SNOW * (0.92 + 0.08 * snow_noise(wpos.xz * 9.0));
	ROUGHNESS = 0.82;
	SPECULAR = 0.35;
	ALPHA = m;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
}
