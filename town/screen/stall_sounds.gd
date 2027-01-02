class_name StallSounds
extends Node

## The sounds of a stay at a stall: somebody stopping, the right and the wrong thing, and money.
## It compares the stall before and after each change, so the rules don't know about sound.

var _stall: StallSession
var _visitor: VisitorNeed
var _sold := 0
var _tries := 0
var _requests := 0


func watch(stall: StallSession) -> void:
	if stall == _stall:
		return
	_stall = stall
	_remember()
	stall.changed.connect(_on_changed)


func _on_changed() -> void:
	if _stall.sold > _sold:
		SoundPlayer.play(Sounds.OFFER_RIGHT)
		SoundPlayer.play(Sounds.COINS_EARNED)
	elif _stall.visitor != null and _stall.visitor != _visitor:
		SoundPlayer.play(Sounds.VISITOR_ARRIVES)
	elif _stall.tries_left < _tries:
		SoundPlayer.play(Sounds.OFFER_WRONG)
	elif _stall.session.run.requests.size() > _requests:
		SoundPlayer.play(Sounds.WRITTEN_DOWN)
	_remember()


func _remember() -> void:
	_visitor = _stall.visitor
	_sold = _stall.sold
	_tries = _stall.tries_left
	_requests = _stall.session.run.requests.size()
