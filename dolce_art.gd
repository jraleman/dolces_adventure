extends RefCounted

## Palette, scale and materials shared by the run, its portraits and the HUD.
##
## Same API shape as Cube Trials' `cube_art.gd` (DESIGN §2), copied rather
## than preloaded, so neither game depends on the other.

const INK := Color("2e2a33")
const CREAM := Color("fff1d6")
## The accent: burger cheese.
const MUSTARD := Color("f2b33d")
const KETCHUP := Color("d9533b")
const LETTUCE := Color("6fae4f")
const PATTY := Color("6b3b26")
## Dolce's own colour: her harness, her kennel, and everything in the menus and
## HUD that is hers rather than the food's. Nothing else in her world may be this
## vivid a pink, or she would lose herself in it; the scenery blossoms in `PETAL`.
const PINK := Color("ef6a9b")
const BLOSSOM := Color("ffc9db")
const PETAL := Color("f0bccb")
## Her pink lightened until small text can wear it, and the plum it is read
## against: 5.8 to 1, where `PINK` itself would only manage 3.8.
const ROSE := Color("ff9dc0")
const PLUM := Color("5b2b47")
## Dolce's coat and markings: fawn with a cream muzzle and chest and no mask
## (owner decision, DESIGN §7.2), all in one place, so reference photos mean a
## recolour here and not a new rig. The cream leans warm because ink shades it
## toward blue.
const FAWN := Color("dda56b")
const FAWN_DARK := Color("bb7f4c")
const MARKINGS := Color("ffe9cb")
const CHIN := Color("f6c9a0")
const EAR_INSIDE := Color("f2a6a0")
const BLUSH := Color("f39a8f")
const NOSE := Color("33242b")
const EYE := Color("2a1a1e")
const IRIS := Color("8a5230")
const MOUTH := Color("5c2a33")
const TONGUE := Color("f0808f")
const STITCH := Color("a9785a")
const SHADOW := Color(0.08, 0.06, 0.1, 0.38)

## 40 simulation units are one metre, and one tile.
const WORLD_SCALE := 0.025
## The simulation's y = 0 sits this far above the 3D origin, so the seam row
## (y = 160) is a little above the floor of the world.
const HEIGHT_ORIGIN := 400.0
## How deep the playfield's ground runs into and out of the screen, in metres.
const GROUND_DEPTH := 3.0
## Where the run's two orthographic cameras stand, relative to what they look at.
const SIDE_VIEW := Vector3(0, 5.0, 30.0)
const CHASE_VIEW := Vector3(-18.0, 10.0, 24.0)
## Everything the run is ever looked at from, and lit from: scenery facing away
## from all of these is never built. The last two bracket the sun's path.
const SIGHTLINES: Array[Vector3] = [
	Vector3(0, 0.164, 0.986), Vector3(-0.569, 0.316, 0.759),
	Vector3(0.559, 0.0, 0.829), Vector3(0.415, 0.669, 0.616),
]
## The same without the sun, for scenery that casts no shadow worth having.
const VIEWS: Array[Vector3] = [Vector3(0, 0.164, 0.986), Vector3(-0.569, 0.316, 0.759)]


## Physics stays in its tested side-view plane; the renderer adds real depth.
static func world_point(point: Vector2, depth := 0.0) -> Vector3:
	return Vector3(point.x * WORLD_SCALE, (HEIGHT_ORIGIN - point.y) * WORLD_SCALE, depth)


## Vertex paint batches details without losing per-part roughness.
static func material(roughness := 0.85, metallic := 0.0) -> StandardMaterial3D:
	var finish := StandardMaterial3D.new()
	finish.vertex_color_use_as_albedo = true
	finish.vertex_color_is_srgb = true
	finish.roughness = roughness
	finish.metallic = metallic
	return finish


## The finish of food, and of the pests that are bottles and appliances. The
## faint rim lifts a bun off tan planks. Dolce and the animals wear the
## collection's ink instead (`scripts/miniature_detail.gd`).
static func toy_material() -> StandardMaterial3D:
	var finish := material(0.7)
	finish.rim_enabled = true
	finish.rim = 0.35
	finish.rim_tint = 0.6
	return finish


## The particle pool's pictures side by side, white so a burst can tint them: a
## soft puff, a four-pointed sparkle and a heart. The last two have a darker rim,
## like the ink on the cast, so a pale one still shows against a pale sky.
static func particle_sheet() -> ImageTexture:
	const SIDE := 48
	const RIM := Color(0.55, 0.36, 0.46)
	var sheet := Image.create(SIDE * 3, SIDE, false, Image.FORMAT_RGBA8)
	for y in SIDE:
		for x in SIDE:
			var at := (Vector2(x, y) + Vector2(0.5, 0.5)) * 2.0 / SIDE - Vector2.ONE
			var puff := pow(maxf(0.0, 1.0 - at.length()), 1.6)
			sheet.set_pixel(x, y, Color(1, 1, 1, puff))
			var star := pow(absf(at.x), 0.68) + pow(absf(at.y), 0.68)
			var sparkle := RIM.lerp(Color.WHITE, smoothstep(0.78, 0.68, star))
			sparkle.a = smoothstep(0.98, 0.90, star)
			sheet.set_pixel(x + SIDE, y, sparkle)
			var heart := RIM.lerp(Color.WHITE, _heart(at * 1.27))
			heart.a = _heart(at)
			sheet.set_pixel(x + SIDE * 2, y, heart)
	sheet.generate_mipmaps()
	return ImageTexture.create_from_image(sheet)


## How much of `at` a heart covers: (x² + y² - 1)³ = x²y³ with y up, shrunk to
## leave a clear margin round it.
static func _heart(at: Vector2) -> float:
	var spot := Vector2(at.x, 0.06 - at.y) * 1.36
	return smoothstep(0.05, -0.05,
		pow(spot.length_squared() - 1.0, 3.0) - spot.x * spot.x * pow(spot.y, 3.0))


## Unlit and vertex-coloured, for lanterns and lit windows that should stay
## bright at night without a light of their own.
static func glow_material() -> StandardMaterial3D:
	var finish := StandardMaterial3D.new()
	finish.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	finish.vertex_color_use_as_albedo = true
	finish.vertex_color_is_srgb = true
	return finish


## Additive and unlit: the soft halo round a lantern and the pool under a lamp.
## `albedo_color`'s alpha turns the whole layer up at dusk.
static func halo_material() -> StandardMaterial3D:
	var finish := glow_material()
	finish.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	finish.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	finish.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	finish.disable_fog = true
	return finish


## Unlit and alpha-blended, for the blob shadow and other flat helpers that
## must read the same in daylight and at night.
static func flat_material(color: Color) -> StandardMaterial3D:
	var finish := StandardMaterial3D.new()
	finish.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	finish.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	finish.albedo_color = color
	finish.cull_mode = BaseMaterial3D.CULL_DISABLED
	return finish
