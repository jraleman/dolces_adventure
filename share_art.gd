extends Control

## The share card's portrait: Dolce in her victory sit, in the outfit she ran
## in, on a little lawn under the Backyard sky (DESIGN §9.4).
##
## `ShareManager` hands this the round's payload through `configure()`; the
## distance or clear time, burgers and score are already on the card around
## it, so the art only has to be her. Still on purpose, so a capture never
## depends on an animation's phase.

const Studio = preload("res://games/dolces_adventure/world/studio.gd")
const Daylight = preload("res://games/dolces_adventure/world/daylight.gd")
const DolceModel = preload("res://games/dolces_adventure/world/dolce_model.gd")
const FoodModels = preload("res://games/dolces_adventure/world/food_models.gd")
const MeshBuilder = preload("res://scripts/mesh_builder.gd")
const Greenery = preload("res://games/dolces_adventure/world/greenery.gd")
const Art = preload("res://games/dolces_adventure/dolce_art.gd")
const State = preload("res://games/dolces_adventure/run_state.gd")
const Grid = preload("res://games/dolces_adventure/tile_grid.gd")
const Options = preload("res://games/dolces_adventure/dolces_adventure_options.gd")

## A front three-quarter near her own eye height, so the warm horizon glows
## behind her head and the lawn still shows its top.
const LENS := Vector3(1.0, 0.27, 1.4)
const FIELD_OF_VIEW := 34.0
const SKY := {
	"top": Color("79b8e0"), "horizon": Color("ffeedd"), "ground": Color("a5d5ea"),
	"ambient": Color("d8d6dc"), "sun": Color("ffe9c4"), "fill": Color("c4dbe8"),
}

var model: DolceModel
var _treat: MeshInstance3D
var _set: Dictionary = {}
var _outfit: Array[String] = [Options.HARNESS_PINK, "", ""]


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_set = Studio.build(self, false, Viewport.MSAA_4X)
	(_set["viewport"] as SubViewport).render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var stage: Node3D = _set["stage"]
	# The lens looks down on her, so what it sees behind the lawn is the lower
	# half of the sky: a soft blue there keeps green turf off a green ground.
	(_set["daylight"] as Daylight).set_palette(SKY, true)
	var lawn := MeshBuilder.new()
	lawn.stamp(Greenery.lawn_plinth(), Transform3D.IDENTITY)
	var plinth := MeshInstance3D.new()
	plinth.name = "Lawn"
	plinth.mesh = lawn.finish()
	plinth.material_override = Art.material()
	stage.add_child(plinth)
	_treat = MeshInstance3D.new()
	_treat.name = "BigBurger"
	_treat.mesh = FoodModels.mesh_for(State.BIG_BURGER)
	_treat.material_override = Art.toy_material()
	# Half size and at her shoulder: a prize beside her, not a wall in front
	# of her.
	_treat.scale = Vector3.ONE * 0.46
	_treat.position = Vector3(0.14, 0.095, -0.24)
	stage.add_child(_treat)
	model = DolceModel.new()
	model.set_victory(true)
	stage.add_child(model)
	_pose()
	resized.connect(_frame)
	_frame()


## Reads `outfit` (`[collar, hat, neck]` item ids) from the payload, so the
## card shows the dog that just ran, dressed as she ran.
func configure(data: Dictionary) -> void:
	var outfit: Array = data.get("outfit", [])
	if outfit.size() == 3:
		_outfit.assign(outfit)
	if is_node_ready():
		_pose()
		_frame()


func _pose() -> void:
	var rows: Array[String] = ["", "", "", "", "#".repeat(8), "#".repeat(8)]
	var state := State.new(Grid.new(rows), Vector2(4.5 * Grid.TILE, 4.0 * Grid.TILE))
	model.set_outfit(_outfit[0], _outfit[1], _outfit[2])
	model.present(state, 0.0, true)
	model.position = Vector3(-0.05, 0.0, 0.0)


func _frame() -> void:
	if size.x <= 0.0 or size.y <= 0.0:
		return
	# The picture is of her and her burger, so the lawn may run off its sides.
	var outline := Studio.outline(_set["stage"], model)
	outline.append_array(Studio.outline(_set["stage"], _treat))
	# The studio's container stretches its viewport to this card's size.
	Studio.frame(_set["camera"], outline, LENS, FIELD_OF_VIEW, size.x / size.y, 1.16)
