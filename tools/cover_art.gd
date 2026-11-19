extends RefCounted

## The playable Dolce rig and real burger, framed as one irresistible leap.
const Helpers = preload("res://tools/cover_art_helpers.gd")
const Gallery = preload("res://games/dolces_adventure/gallery_stage.gd")


## Bright garden colours and a big dog silhouette, rather than a tiny setup portrait.
static func design() -> Dictionary:
	return {
		"paper": Color("b9e1dc"), "ink": Color("3e4030"), "accent": Color("f8c650"),
		"motif": "garden", "camera": Vector3(42, 12, -7),
		"photo": Rect2(-18, 320, 1060, 620),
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
	Helpers.place(root, Gallery.build("dolce"), Vector3(-0.35, 0, 0),
		Vector3(0, 0, 16), 1.75)
	Helpers.place(root, Gallery.build("big_burger"), Vector3(0.9, 0.8, 0.25),
		Vector3(0, -15, -10), 0.5)
	Helpers.place(root, Gallery.build("pigeon"), Vector3(-1.0, -0.25, -0.5),
		Vector3(0, 160, 0), 0.5)
	return root
