@tool
class_name PlainWords
extends RefCounted

## What the workshop calls the parts of the rules. Anything new that isn't listed here gets a
## readable name made from the name in its script.

const PARTS: Dictionary[StringName, String] = {
	&"GapGrowth": "Fills the gaps along the edge",
	&"RingGrowth": "Adds a ring around everything",
	&"JumpGrowth": "Jumps out and leaves holes",
	&"StretchGrowth": "Stretches left and right",
	&"QuenchRule": "One node changes beside another",
}
const FIELDS: Dictionary[StringName, String] = {
	&"element": "Its node",
	&"plain": "The other nodes",
	&"length": "How far",
	&"display_name": "Name",
	&"wells_needed": "Lit triangles",
	&"changes": "This node",
	&"beside": "beside this one",
	&"into": "turns into",
}

## What the words of the game mean, for who hasn't met them yet
const ABOUT_ESSENCE := (
	"An essence is what an item is made of, such as iron or ice."
	+ "\nIt decides how many reagents fit, and can have a rule of its own."
)
const ABOUT_BINDING := (
	"The binding is the board of nodes that reagents grow on an item."
	+ "\nThe player draws enchantments on it."
)
const ABOUT_DIFFICULTY := (
	"How hard it is for a player to make, from 0 to 100."
	+ "\nUnder 40 is easy, under 70 is tricky, and the rest is hard."
	+ "\nIt goes up when few reagent orders work (up to 60 points),"
	+ "\nwhen it takes many reagents (up to 20), and with many threads to draw (up to 20)."
)
const TRICKY := 40.0
const HARD := 70.0


static func difficulty(score: float) -> String:
	if score < 0.0:
		return "can’t be made"
	return "easy" if score < TRICKY else "tricky" if score < HARD else "hard"


static func of_part(script_name: StringName) -> String:
	return PARTS.get(script_name, String(script_name).capitalize())


static func of_field(field: StringName) -> String:
	return FIELDS.get(field, String(field).capitalize())


## "1 reagent", "3 reagents"
static func count(number: int, one: String, many: String = "") -> String:
	return "%d %s" % [number, one if number == 1 else (many if many else one + "s")]


## "Iron, Ice and Molten steel"
static func list(names: PackedStringArray) -> String:
	if names.size() < 2:
		return "".join(names)
	return ", ".join(names.slice(0, -1)) + " and " + names[-1]


## With a capital at the start
static func sentence(text: String) -> String:
	return text.left(1).to_upper() + text.substr(1)


## The scripts that can stand in for an abstract part of the rules, such as every GrowthPattern
static func kinds_of(base: StringName) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for entry in ProjectSettings.get_global_class_list():
		if entry.base == base and not entry.get("is_abstract", false):
			out.append({name = entry.class, script = load(entry.path)})
	return out
