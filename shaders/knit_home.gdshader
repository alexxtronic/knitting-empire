// A knitted thing for the house (scripts/knit_home.gd): a rug, cushion, blanket or wall tapestry in
// the yarn she chose. `design` has one texel a stitch (its alpha says where the knit is ribbed:
// 0 stockinette, about a half rib, 1 rib turned a quarter for the side borders); each stitch is drawn
// with the sweaters' knit tiles (4 stitches by 4 rows a tile). The model's UVs run 0..1 over the whole
// piece of knitting, so `grid` (stitches across, rows) sets the stitch size.
// With `rounds` on (the round rug) the UVs lie flat across the disc and the knitting winds outward
// from the middle: grid.y rounds, grid.x stitches in the last one, fewer in each round further in,
// as a rug worked in rounds is made.
shader_type spatial;

uniform sampler2D design : source_color, filter_nearest_mipmap, repeat_enable;
uniform vec2 grid = vec2(88.0, 60.0);
uniform bool rounds = false;
uniform sampler2D stock : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D stock_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rib : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rib_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float fuzz : hint_range(0.0, 1.0) = 0.3;
uniform float relief : hint_range(0.0, 2.0) = 1.0;

void fragment() {
	vec2 st;      // where we are in stitches
	vec2 cell;    // this stitch's texel in the design
	vec2 dgx = dFdx(UV);
	vec2 dgy = dFdy(UV);
	vec2 tgx;
	vec2 tgy;
	float phi = 0.0;
	if (rounds) {
		vec2 p = (UV - 0.5) * 2.0;
		float r = clamp(length(p), 0.0, 0.9999);
		phi = atan(p.y, p.x);
		float th = phi / TAU + 0.5;
		float row = r * grid.y;
		float k = floor(row);
		float n = 4.0 * max(2.0, floor(grid.x * (k + 0.5) / grid.y / 4.0 + 0.5));
		st = vec2(th * n, row);
		cell = vec2((floor(st.x) + 0.5) / n, (k + 0.5) / grid.y);
		dgx *= 2.0;
		dgy *= 2.0;
		tgx = dFdx(UV) * grid.y * 0.5;
		tgy = dFdy(UV) * grid.y * 0.5;
	} else {
		st = UV * grid;
		cell = (floor(st) + 0.5) / grid;
		tgx = dFdx(st) * 0.25;
		tgy = dFdy(st) * 0.25;
	}
	vec4 d = textureGrad(design, cell, dgx, dgy);
	float ribbed = step(0.25, d.a);
	float turned = step(0.75, d.a);
	vec2 tuv = mix(st, st.yx, turned) * 0.25;
	vec3 shade = mix(textureGrad(stock, tuv, tgx, tgy).rgb, textureGrad(rib, tuv, tgx, tgy).rgb, ribbed);
	vec3 n = mix(textureGrad(stock_n, tuv, tgx, tgy).rgb, textureGrad(rib_n, tuv, tgx, tgy).rgb, ribbed) * 2.0 - 1.0;
	if (turned > 0.5) {
		n.xy = vec2(-n.y, n.x);
	}
	if (rounds) {
		// the tile's x runs round the rug and its rows run outward: turn its normal into the disc's flat UVs
		vec2 e_th = vec2(-sin(phi), cos(phi));
		vec2 e_r = vec2(cos(phi), sin(phi));
		vec2 w = n.x * e_th - n.y * e_r;
		n.xy = vec2(w.x, -w.y);
	}
	n.xy *= relief;
	ALBEDO = d.rgb * shade;
	NORMAL_MAP = vec3(clamp(n.xy, -1.0, 1.0) * 0.5 + 0.5, 1.0);
	ROUGHNESS = 1.0;
	SPECULAR = 0.2;
	RIM = fuzz;
	RIM_TINT = 0.8;
}
