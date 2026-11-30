shader_type spatial;
// The party's mirror ball (scripts/town_events.gd): a sphere tiled in little mirrors with dark
// grout between them. Each tile is tipped a hair its own way, so the tiles catch the light one
// after another as the ball turns, and a few flash in colour.

uniform float tiles = 20.0; // rows from pole to pole
uniform float sparkle = 1.0; // how bright the flashes are (turned up after dark)

void fragment() {
	vec2 g = vec2(UV.x * tiles * 2.0, UV.y * tiles);
	vec2 cell = floor(g);
	vec2 f = fract(g);
	float tile = smoothstep(0.04, 0.1, f.x) * smoothstep(0.04, 0.1, f.y) * smoothstep(0.04, 0.1, 1.0 - f.x) * smoothstep(0.04, 0.1, 1.0 - f.y);
	float h = fract(sin(dot(cell, vec2(127.1, 311.7))) * 43758.5453);
	float h2 = fract(sin(dot(cell, vec2(269.5, 183.3))) * 24634.6345);
	// each tile's own tilt
	NORMAL = normalize(NORMAL + (vec3(h, h2, 0.0) - 0.5) * 0.22 * tile);
	ALBEDO = mix(vec3(0.05, 0.05, 0.06), vec3(0.86, 0.88, 0.92), tile);
	METALLIC = tile;
	ROUGHNESS = mix(0.7, 0.07, tile);
	SPECULAR = 0.8;
	// a flash as the tile swings past the eye
	float facing = clamp(dot(NORMAL, vec3(0.0, 0.0, 1.0)), 0.0, 1.0);
	float glint = pow(max(0.0, sin(h * 6.2832 + TIME * 2.2 + h2 * 9.0)), 30.0) * facing;
	vec3 hue = 0.55 + 0.45 * cos(6.2832 * (h2 + vec3(0.0, 0.33, 0.67)));
	EMISSION = tile * (glint * mix(vec3(1.0), hue, 0.65) * 3.0 * sparkle + 0.05 * sparkle);
}
