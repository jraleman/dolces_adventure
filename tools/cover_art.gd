extends RefCounted

## The playable Dolce rig and real burger, framed as one irresistible leap.
const Helpers = preload("res://tools/cover_art_helpers.gd")
const Gallery = preload("res://games/dolces_adventure/gallery_stage.gd")
const DolceModel = preload("res://games/dolces_adventure/world/dolce_model.gd")
const Art = preload("res://games/dolces_adventure/dolce_art.gd")
const State = preload("res://games/dolces_adventure/run_state.gd")
const Grid = preload("res://games/dolces_adventure/tile_grid.gd")
## The cover studio's lights are brighter than the game's; this brings a cream
## chest back under white.
const EXPOSURE := Color(0.80, 0.80, 0.80)
## Ink takes its light in flat bands, so it needs a little more holding back.
const INK_EXPOSURE := Color(0.64, 0.64, 0.64)


## A mint sky and a blossom sun, so the pink that is hers is the brightest thing
## on the cover, and a big dog silhouette rather than a tiny setup portrait.
static func design() -> Dictionary:
	return {
		"paper": Color("b9e1dc"), "ink": Art.PLUM, "accent": Color("ffb3cb"),
		"motif": "garden", "camera": Vector3(42, 12, -7),
		"photo": Rect2(-70, 314, 1160, 678),
		"lettering": [
			{"text": "DOLCE'S", "at": Vector2(50, 185), "size": 169, "font": "round"},
			{"text": "ADVENTURE", "at": Vector2(55, 317), "size": 142},
			{"text": "LITTLE PAWS. BIG APPETITE.", "at": Vector2(54, 981),
				"size": 34, "font": "round", "color": Color("fff2ce")},
		],
	}


## No outfit, stage, physics or save state is changed by this staged portrait.
static func build(parent: Node) -> Node:
	var root := Helpers.group(parent)
	Helpers.place(root, _leaping(), Vector3(-0.28, 0.06, 0), Vector3(0, 0, -2), 2.45)
	Helpers.place(root, Gallery.build("big_burger"), Vector3(1.02, 0.78, 0.25),
		Vector3(0, -15, -10), 0.80)
	Helpers.place(root, Gallery.build("pigeon"), Vector3(0.70, 0.02, 0.1),
		Vector3(0, 168, 0), 0.58)
	for part: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		# Copies: the originals are shared with the game.
		var finish := part.material_override.duplicate()
		if finish is ShaderMaterial:
			(finish as ShaderMaterial).set_shader_parameter("tint", INK_EXPOSURE)
		else:
			(finish as StandardMaterial3D).albedo_color = EXPOSURE
			(finish as StandardMaterial3D).rim_enabled = false
		part.material_override = finish
	return root


## Her real jump pose, held: forelegs reaching, ears back.
static func _leaping() -> DolceModel:
	var rows: Array[String] = ["", "", "", "", "#".repeat(8), "#".repeat(8)]
	var state := State.new(Grid.new(rows), Vector2(4.5 * Grid.TILE, 4.0 * Grid.TILE))
	state.grounded = false
	state.velocity = Vector2(State.RUN_SPEED, -600.0)
	var dolce := DolceModel.new()
	dolce.present(state, 0.0, true)
	dolce.present(state, 1.0, true)
	return dolce
