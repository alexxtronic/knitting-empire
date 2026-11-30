// A knitted hat or glove (scripts/knitwear.gd): the sweater's stockinette (or rib) tile over the
// shape's own UVs, in one wool colour. Stand-in shapes until the kiln models land.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec3 wool : source_color = vec3(0.75, 0.15, 0.11);
uniform sampler2D tile : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tile_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec2 tiles = vec2(10.0, 6.0);
uniform float fuzz : hint_range(0.0, 1.0) = 0.25;

void fragment() {
	vec2 uv = UV * tiles;
	ALBEDO = wool * texture(tile, uv).rgb;
	NORMAL_MAP = texture(tile_n, uv).rgb;
	ROUGHNESS = 1.0;
	SPECULAR = 0.2;
	RIM = fuzz;
	RIM_TINT = 0.8;
}
