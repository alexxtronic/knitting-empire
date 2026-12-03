extends Node
## The live half of the game's lighting, on top of main.gd's sun, sky and Environment
## (_setup_environment, _update_lighting):
## - Morning mist: a low, patchy layer of volumetric fog over the whole map (shaders/mist.gdshader),
##   thickest just after first light and gone by mid-morning. The low sun's shadows through it are
##   the light shafts between the tree branches; the sun's fog energy and forward scattering go up
##   with it. On Low graphics (no volumetric fog) a plain height fog stands in.
## - SDFGI on High and Ultra: light bouncing across the whole scene and the sky shut out under the trees and
##   inside buildings, which the screen-space effects (SSIL, SSAO) can't see off screen.
## The other half is baked: art/world_assets/light_bake/build.py path-traces each prop's own contact
## shadows and bounce light in Cycles into an atlas the prop's material reads as ambient occlusion.

const SkyBodies = preload("res://scripts/sky_bodies.gd")

## The map's extent (World and Town scatter from about x -24 to 92, z -40 to 34), plus a margin
## for the mist volume's soft edges.
const MIST_CENTRE := Vector3(34.0, 2.5, -3.0)
const MIST_SIZE := Vector3(150.0, 7.0, 100.0)
const MIST_DENSITY := 0.06 # at its thickest, at ground level
const SHAFT_FOG := 0.0035 # thin fog in the air above the mist, for the shafts to show in

## The props that carry the Cycles light bake (art/world_assets/light_bake/build.py, PROPS): the
## autotest checks each one still does, since rebuilding a prop with its own build.py drops it.
const BAKED := [
	"armchair", "bakery_counter", "bakery_stall", "barn", "bench_park", "bench_park_short",
	"bookshelf", "bread_rack", "brick_oven", "chalkboard_sign", "coffee_table", "daisy_crate",
	"dining_table", "fence_post", "fence_rails", "fence_section", "filing_cabinet", "fireplace",
	"flour_sacks", "gran_bed", "hay_bale", "kitchen", "lamp", "lamp_post", "mailbox", "market_stall",
	"milk_churn", "office_desk", "plaza_fountain", "rocking_chair", "rug_red", "scarecrow",
	"shop_counter", "sofa", "spinning_wheel", "storage_crate", "sweater_rack", "trash_can", "wardrobe", "yarn_shelf",
	"sunflowers", "rose_bush", "mallow", "hollyhocks", "hydrangea", "computer", "arborvitae", "red_shrub",
	"clawfoot_bath", "coat_rack", "dining_chair", "double_bed", "dresser", "kitchen_dresser", "nightstand", "single_bed",
	"egg_chair_leather", "footstool_leather", "lounge_chair_velvet", "wishbone_chair", "sideboard_tambour", "pendant_tiered", "mushroom_lamp_cream", "vase_glass", "coffee_table_pedestal", "swan_chair_velvet", "nesting_tables",
	"mushroom_lamp", "paper_lantern_lamp", "tripod_lamp", "arc_lamp", "pleated_lamp", "tulip_lamp", "chaise_longue", "papasan_chair", "wingback_chair", "egg_chair", "scallop_chair", "floor_lounger", "knit_pouf", "cushion_pile", "bunny_stool", "rug_scallop", "rug_checker", "rug_arch", "floor_vase", "cactus_trio", "fiddle_fig", "plant_stand", "arch_mirror", "basket_trio", "candle_stand", "mushroom_table", "pedestal_table",
	"rug_scallop_blue", "rug_checker_fringe", "rug_rainbow", "pampas_urn", "cactus_pots", "fig_planter", "plant_ladder", "mirror_easel", "basket_throw", "candelabra_iron", "toadstool_table", "tulip_table_oak",
	"stereo_set", "aquarium", "dome_lamp", "desk_globe", "espresso_machine", "bar_cart", "boucle_chair", "arch_bookcase", "record_stand", "arc_lamp_brass", "chess_set", "aroma_diffuser", "knit_basket", "retro_speaker"
]

## The autotest's picture of the light (48_light_*.png): the north edge of the woods behind the farm.
const SHOT_TARGET := Vector3(8.0, 0.0, -24.0)
const SHOT_DIST := 22.0
const SHOT_YAW := 200.0
const SHOT_PITCH := 18.0

var main: Node
var env: Environment
var sun: DirectionalLight3D
var mist_volume: FogVolume
var mist_mat: ShaderMaterial
var mist := 0.0 # 0..1, how much morning mist there is now
var local_fog := false # regions.gd: the camera is near the swamp, whose mist needs volumetric fog on
var bodies := SkyBodies.new() # the sun and the moon (sky_bodies.gd)
var mist_enabled := true # the frame-cost probe (--fpsprobe) switches it off to time it
var fog_hold := false # perf_check.gd: holds the volumetric fog off, which update() would turn back on every frame
var gfx := 2
var _sun_fog_energy := 1.3
var _anisotropy := 0.6
var _ambient_inject := 0.04
var _exposure := 0.95


## Morning mist by the hour: rising from 4:45, at its thickest from about 6:15 (she wakes at 6),
## thinning from 7:45 and gone by 10:15.
static func morning(h: float) -> float:
	return smoothstep(4.75, 6.25, h) * (1.0 - smoothstep(7.75, 10.25, h))


func setup(m: Node) -> void:
	main = m
	env = m.env
	sun = m.sun
	_sun_fog_energy = sun.light_volumetric_fog_energy
	_anisotropy = env.volumetric_fog_anisotropy
	_ambient_inject = env.volumetric_fog_ambient_inject
	_exposure = env.tonemap_exposure
	mist_mat = ShaderMaterial.new()
	mist_mat.shader = preload("res://shaders/mist.gdshader")
	var tex := NoiseTexture3D.new()
	tex.width = 64
	tex.height = 32
	tex.depth = 64
	tex.seamless = true
	var fn := FastNoiseLite.new()
	fn.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	fn.frequency = 0.06
	fn.fractal_octaves = 3
	tex.noise = fn
	mist_mat.set_shader_parameter("noise", tex)
	mist_volume = FogVolume.new()
	mist_volume.name = "MorningMist"
	mist_volume.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
	mist_volume.size = MIST_SIZE
	mist_volume.position = MIST_CENTRE
	mist_volume.material = mist_mat
	add_child(mist_volume)
	bodies.setup(m)


func apply_graphics(level: int) -> void:
	gfx = level
	# SDFGI: big-scale bounce and sky occlusion. High and Ultra only: it costs a few milliseconds a frame.
	env.sdfgi_enabled = level >= 2
	env.sdfgi_use_occlusion = true
	env.sdfgi_read_sky_light = true
	# High keeps Ultra's effects at a lower cost: three SDFGI cascades (the bounce reaches less far
	# out), SSIL at low quality and a coarser haze volume. These setters are global, so Ultra sets its
	# own values (Godot's defaults, the High of before 2026-11-17) back every time.
	var ultra := level >= 3
	env.sdfgi_cascades = 4 if ultra else 3
	RenderingServer.environment_set_ssil_quality(RenderingServer.ENV_SSIL_QUALITY_MEDIUM if ultra else RenderingServer.ENV_SSIL_QUALITY_LOW, true, 0.5, 4, 50.0, 300.0)
	RenderingServer.environment_set_volumetric_fog_volume_size(64 if ultra else 48, 64 if ultra else 48)
	env.sdfgi_min_cell_size = 0.25
	env.sdfgi_bounce_feedback = 0.4
	env.sdfgi_energy = 0.9
	env.sdfgi_normal_bias = 1.1
	env.sdfgi_y_scale = Environment.SDFGI_Y_SCALE_75_PERCENT


## Called every frame from main._update_lighting, after it has set the day's fog and sun.
## dl: Game.daylight().
func update(rain: float, dl: float) -> void:
	var h: float = Game.hour
	# the light comes from the sun by day and the moon (or starlight) by night; the moon's phase
	# sets how bright the night is, its sky light too
	bodies.update(h, dl, rain)
	var moon := lerpf(NIGHT_FILL, NIGHT_FILL_FULL, SkyBodies.illumination(bodies.current_phase) * bodies.moon_up)
	env.ambient_light_energy *= lerpf(1.0, moon, 1.0 - dl)
	_depth(dl, rain)
	# the night sky itself is too dark to light anything: a blue fill of its own stands in for it,
	# so the ground, the trees and Nora can always be seen
	env.ambient_light_sky_contribution = lerpf(NIGHT_SKY_SHARE, env.ambient_light_sky_contribution, dl)
	env.ambient_light_color = NIGHT_FILL_COLOR.lerp(env.ambient_light_color, dl)
	# rain brings its own grey haze; the morning mist burns off in it too
	mist = morning(h) * (1.0 - 0.7 * rain) if mist_enabled else 0.0
	var lit := clampf(dl * 1.5, 0.0, 1.0) # before sunrise the mist is there but nothing shines through it
	mist_mat.set_shader_parameter("density", MIST_DENSITY * mist)
	var tint := Color(1.0, 0.95, 0.9).lerp(Color(0.75, 0.8, 0.95), 1.0 - lit)
	mist_mat.set_shader_parameter("albedo", tint)
	mist_volume.visible = mist > 0.01
	env.volumetric_fog_density += SHAFT_FOG * mist
	env.volumetric_fog_enabled = gfx >= 1 and not fog_hold and (env.volumetric_fog_density > 0.0006 or mist > 0.01 or local_fog)
	# shafts: the low sun lights the mist strongly, mostly forward (towards the camera when you look at the sun)
	sun.light_volumetric_fog_energy = lerpf(_sun_fog_energy, 4.5, mist * lit)
	env.volumetric_fog_anisotropy = lerpf(_anisotropy, 0.72, mist)
	# main.gd tints the haze toward the horizon's colour (pink at dawn): the mist stays a pale cream
	env.volumetric_fog_albedo = env.volumetric_fog_albedo.lerp(Color(0.95, 0.93, 0.88), mist)
	# a little of the sky's light in the mist, so it glows softly in the shade rather than going dark
	env.volumetric_fog_ambient_inject = lerpf(_ambient_inject, 0.1, mist)
	# eyes get used to the dark: the whole picture is exposed a little more at night
	env.tonemap_exposure = lerpf(_exposure * NIGHT_EXPOSURE, _exposure, dl)
	# at night mist that takes no light is a black veil (the swamp's was): it takes the night's fill
	env.volumetric_fog_ambient_inject = maxf(env.volumetric_fog_ambient_inject, NIGHT_MIST_GLOW * (1.0 - dl))
	# Low graphics has no volumetric fog: a plain ground fog gives the look of the mist from afar
	env.fog_height = 0.6
	env.fog_height_density = (0.32 if gfx == 0 else 0.03) * mist
	env.fog_sun_scatter = 0.25 * mist * lit
	_dim_indoors(dl, lerpf(1.0, moon, 1.0 - dl))


## Low and Medium have no SDFGI, so a roof shuts none of the sky's light out: indoors she stood in
## the full fill, the night's boost and its longer exposure on top of every lamp and candle (Alex,
## 2026-12-01: "at low settings interior seems a bit too bright", the café at 11pm). While she's
## inside a building the fill is taken down and most of the night's boost with it. High and Ultra
## are left alone (main._update_room_fill looks after those).
const INDOOR_FILL := 0.62 # the sky's fill indoors, times the open air's
const INDOOR_NIGHT := 0.3 # how much of the night's extra fill and exposure is kept indoors
var _indoors := 0.0 # eased 0..1
var indoor_dim := 0.0 # what the last frame applied, for the check

func _dim_indoors(dl: float, night: float) -> void:
	var inside := false
	if gfx < 2 and main != null and main.get("player") != null and main.player != null and main.has_method("building_at"):
		inside = main.building_at(main.player.position)
	_indoors = move_toward(_indoors, 1.0 if inside else 0.0, get_process_delta_time() * 1.5)
	indoor_dim = _indoors
	if _indoors <= 0.001:
		return
	var kept := lerpf(1.0, night, INDOOR_NIGHT) / maxf(night, 0.001) # the night's boost, mostly taken back
	env.ambient_light_energy *= lerpf(1.0, INDOOR_FILL * kept, _indoors)
	var night_exposure := lerpf(_exposure * NIGHT_EXPOSURE, _exposure, dl)
	env.tonemap_exposure = lerpf(env.tonemap_exposure, lerpf(_exposure, night_exposure, INDOOR_NIGHT), _indoors)


## Against the flat look by day: a stronger, warmer sun over a cool blue fill (the shade under the
## trees and on the sides away from the sun turns bluish instead of the same green, just darker),
## and a clearer sky at midday rather than the same cream haze from dawn to dusk. Dawn and dusk
## keep their warm glow; rain keeps its grey. depth_enabled off gives the old look (the autotest's
## before-and-after picture, 48_light_noon_flat.png).
var depth_enabled := true

## The night's own fill light (Alex, 2026-11-15: even the darkest night must be easy to see in):
## how much of the ambient light still comes from the sky, the fill's colour, and how strong the
## ambient light is at new moon and at full moon (times main.gd's night level).
const NIGHT_SKY_SHARE := 0.15
const NIGHT_FILL_COLOR := Color(0.42, 0.52, 0.86)
const NIGHT_EXPOSURE := 1.7 # the camera's exposure at night, times the day's
const NIGHT_MIST_GLOW := 0.6 # how much of the fill the mist and haze take at night
const NIGHT_FILL := 3.4
const NIGHT_FILL_FULL := 4.0


func _depth(dl: float, rain: float) -> void:
	var k := dl * (1.0 - rain) if depth_enabled else 0.0
	# the distance fog left the whole sky its own flat colour (Godot fogs the sky fully by default):
	# only a little now, so the sky's gradient, clouds, stars, sun and moon show through
	env.fog_sky_affect = 0.15 if depth_enabled else 1.0
	env.volumetric_fog_sky_affect = 0.2 if depth_enabled else 1.0
	env.ambient_light_sky_contribution = lerpf(1.0, 0.68, k)
	env.ambient_light_color = Color(0.5, 0.62, 0.92)
	sun.light_energy *= lerpf(1.0, 1.2, k)
	var high := k * smoothstep(15.0, 40.0, SkyBodies.sun_angles(Game.hour).x)
	if high > 0.001:
		var hz: Color = main.sky_mat.get_shader_parameter("sky_horizon_color")
		hz = hz.lerp(Color(0.8, 0.87, 0.92), 0.55 * high)
		main.sky_mat.set_shader_parameter("sky_horizon_color", hz)
		main.sky_mat.set_shader_parameter("ground_horizon_color", hz)
		env.fog_light_color = env.fog_light_color.lerp(hz, 0.55 * high)


## A surface's Cycles light bake: the ambient occlusion texture its GLB material carries on the
## second UV map, or null. Godot's glTF import doesn't always mark that texture as UV2 (it missed it
## on the props without other textures), so this sets the flag when the mesh has a UV2.
static func bake_of(mesh: Mesh, surface: int) -> Texture2D:
	var mat := mesh.surface_get_material(surface) as BaseMaterial3D
	if mat == null or not mat.ao_enabled or mat.ao_texture == null:
		return null
	if not (mesh.surface_get_format(surface) & Mesh.ARRAY_FORMAT_TEX_UV2):
		return null
	if bake_swapped(mesh, surface):
		return mat.ao_texture # read on UV, where the import put the bake's map: the flag stays off
	mat.ao_on_uv2 = true
	return mat.ao_texture


## Whether the import swapped this surface's two UV maps. Godot's glTF import does that for a
## material whose only texture is on TEXCOORD_1 (a plain colour with just the light bake: brass
## pulls, paper, books, plant pots): the bake's map arrives as UV, the model's own as UV2, and the
## material's ao_on_uv2 comes in off, which is right. Forcing the flag on read the bake with the
## wrong map: the black and white noise on the drawers' handles and the things on the bookshelf
## (Alex, 2026-12-01; measured on filing_cabinet, bookshelf, nightstand and wardrobe). Props baked
## since 2026-11-18 carry a white base texture (light_bake/build.py white_base) and aren't swapped.
static func bake_swapped(mesh: Mesh, surface: int) -> bool:
	var mat := mesh.surface_get_material(surface) as BaseMaterial3D
	if mat == null or mat.ao_texture == null or mat.ao_on_uv2:
		return false
	return mat.albedo_texture == null and mat.normal_texture == null and mat.roughness_texture == null and mat.metallic_texture == null and mat.emission_texture == null


## How many of a model's surfaces carry the Cycles light bake (ambient occlusion on UV2): for the autotest.
static func baked_ao_count(root: Node) -> int:
	var n := 0
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var mesh := (mi as MeshInstance3D).mesh
		if mesh == null:
			continue
		for s in mesh.get_surface_count():
			if bake_of(mesh, s) != null:
				n += 1
	return n
