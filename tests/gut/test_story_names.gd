extends GutTest

## What the story tool calls things, and what it only mentions

var document: StoryDocument
var checker: StoryChecker


func before_each() -> void:
	document = StoryCopy.open()
	checker = StoryChecker.new(document.world)


func test_an_ending_that_changes_nothing_is_only_a_note() -> void:
	var quest: QuestDefinition = document.world.town.quests[0]
	var ending: QuestChoice = quest.steps.back().choices[0]
	ending.marks.clear()
	ending.teaches = null
	var found := checker.check().filter(
		func(p: StoryProblem) -> bool: return p.thing == ending and p.property == &"marks"
	)
	assert_eq(found.size(), 1)
	assert_eq(found[0].kind, StoryProblem.Kind.NOTE)
	assert_false(found[0].is_serious())


func test_what_the_player_reads_says_what_it_has_to_be_made_of() -> void:
	var wanted := WantedGoods.new()
	wanted.kinds = [GoodsDefinition.Kind.RING, GoodsDefinition.Kind.AMULET]
	wanted.wish = EnchantingWish.new()
	wanted.wish.wanted = [document.world.shapes[0]]
	var shape := document.world.shapes[0].display_name
	assert_eq(wanted.describe(), "A ring or an amulet with %s" % shape)
	wanted.wish.essence = load("res://enchanting/content/essences/ice.tres")
	assert_eq(wanted.describe(), "A ring or an amulet made of ice, with %s" % shape)
	wanted.goods = load("res://town/content/goods/ice_ring.tres")
	assert_eq(wanted.describe(), "An ice ring with %s" % shape)


func test_pictures_for_the_map_are_told_apart() -> void:
	for patch in document.world.town.patches:
		assert_true(StoryPictures.is_for_map(patch.texture.resource_path))
	for goods in document.world.goods:
		if goods.icon != null and goods.icon.resource_path.begins_with(StoryPictures.FOLDER):
			assert_false(StoryPictures.is_for_map(goods.icon.resource_path), goods.display_name)


func test_two_pictures_never_share_a_name() -> void:
	var maker := StoryMaker.new(document)
	var texture := document.world.town.patches[0].texture
	var first := StoryWorld.title_of(document.world.town.patches[0])
	var patch := maker.add_patch(texture, Vector2(500, 500), &"bridge", false)
	assert_eq(StoryWorld.title_of(patch), first + " 2")
	document.set_value(patch, &"display_name", "Bunting")
	assert_eq(StoryMarks.effects(document.world, &"bridge").map(_title_of).count("Bunting"), 1)


func _title_of(effect: StoryMarks.Effect) -> String:
	return StoryWorld.title_of(effect.thing)
