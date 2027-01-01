@tool
class_name StudyRunner
extends Node

## Keeps the workshop's answers up to date. A little after every change it searches again, a slice
## every frame, first through what is saved and then through the drafts.

## Some of the search was done, or it started or stopped
signal moved_on
## `study` is new
signal finished

## Waits this long after a change, so typing and drawing don't start a search each time
const WAIT_SECONDS := 0.2

## What can be made with the drafts, or null before the first search
var study: ContentStudy
## What unsaved changes do, or null if the game plays the same
var impact: ImpactReport
var wishes: Array[TownWish] = []
var prices: Dictionary[StringName, int] = {}
var is_stopped := false

var _library: WorkshopLibrary
var _focus: WorkshopItem
var _before: ContentStudy
var _job: StudyJob
var _wait := 0.0
var _is_wanted := false


func _init(library: WorkshopLibrary) -> void:
	_library = library
	read_town()


## Called when the town, or what is saved, changed
func read_town() -> void:
	wishes = TownUses.wishes(_library.town)
	prices = TownUses.prices(_library.town)
	_before = null
	want()


## The enchantment to try beside the others
func focus_on(item: WorkshopItem) -> void:
	if item != _focus:
		_focus = item
		want(0.0)


## Asks for a search soon. The one that is running starts over.
func want(wait: float = WAIT_SECONDS) -> void:
	_is_wanted = true
	is_stopped = false
	_wait = wait
	_job = null
	moved_on.emit()


func stop() -> void:
	_is_wanted = false
	_job = null
	is_stopped = true
	moved_on.emit()


func is_busy() -> bool:
	return _is_wanted or _job != null


func progress() -> float:
	return 0.0 if _job == null else _job.progress()


## Does all of the search now
func finish_now() -> void:
	while is_busy():
		_start()
		while _job != null:
			_work(StudyJob.SLICE_USEC * 100)


func _process(delta: float) -> void:
	if _job != null:
		_work(StudyJob.SLICE_USEC)
	elif _is_wanted:
		_wait -= delta
		if _wait <= 0.0:
			_start()


func _start() -> void:
	if _job != null:
		return
	_is_wanted = false
	if _before == null:
		_job = StudyJob.new(
			_saved(WorkshopItem.Kind.ENCHANTMENT),
			_saved(WorkshopItem.Kind.ESSENCE),
			_saved(WorkshopItem.Kind.REAGENT),
			prices,
			null,
			wishes
		)
		return
	var asked: Array[TownWish] = []
	if _plays_differently():
		asked = wishes
	_job = StudyJob.new(
		_library.shapes(),
		_library.essences(),
		_library.reagents(),
		prices,
		_focus.draft if _focus != null and not _focus.deleted else null,
		asked
	)


func _work(usec: int) -> void:
	if not _job.run_for(usec):
		moved_on.emit()
		return
	var done := _job.study
	_job = null
	if _before == null:
		_before = done
		_start()
		moved_on.emit()
		return
	study = done
	impact = ImpactReport.compare(_before, study, wishes) if _plays_differently() else null
	moved_on.emit()
	finished.emit()


func _plays_differently() -> bool:
	return _library.changed_items().any(
		func(item: WorkshopItem) -> bool: return item.plays_differently()
	)


func _saved(kind: WorkshopItem.Kind) -> Array:
	var out: Array = []
	match kind:
		WorkshopItem.Kind.ENCHANTMENT:
			out = [] as Array[EnchantmentShape]
		WorkshopItem.Kind.REAGENT:
			out = [] as Array[ReagentDefinition]
		WorkshopItem.Kind.ESSENCE:
			out = [] as Array[EssenceDefinition]
	for item in _library.items:
		if item.kind == kind and item.saved != null:
			out.append(item.saved)
	return out
