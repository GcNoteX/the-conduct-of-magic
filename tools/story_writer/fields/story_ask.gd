@tool
class_name StoryAsk
extends VBoxContainer

## A small sheet that asks for some words, or only for a yes


static func open(
	desk: StoryDesk, title: String, text: String, words: String, action: Callable
) -> void:
	var out := _sheet(title, text)
	var line := StoryLineView.add_line(out, desk.document)
	line.text = words
	line.select_all()
	var accept := func(written: String) -> void:
		if not written.strip_edges().is_empty():
			desk.close_sheet()
			action.call(StoryTyping.curl_quotes(written.strip_edges()))
	line.text_submitted.connect(accept)
	_add_buttons(out, desk, "All right", func() -> void: accept.call(line.text))
	desk.wants_sheet.emit(out)
	line.grab_focus()


## Asks before something happens. `answers` is what each button says and does.
static func choose(
	desk: StoryDesk, title: String, text: String, answers: Dictionary[String, Callable]
) -> void:
	var out := _sheet(title, text)
	var row := StoryLook.box(out, 10, true)
	row.alignment = BoxContainer.ALIGNMENT_END
	for answer in answers:
		var action := answers[answer]
		StoryLook.button(
			row,
			answer,
			func() -> void:
				desk.close_sheet()
				action.call(),
			CandlelitStyles.INK_BUTTON
		)
	desk.wants_sheet.emit(out)


## Deletes a place, a stall or goods, or says why that can't be done yet
static func delete(desk: StoryDesk, thing: Resource) -> void:
	var name := StoryWorld.title_of(thing)
	var reason := desk.shop_maker.delete(thing)
	if reason.is_empty():
		desk.told.emit("“%s” is gone. Undo brings it back." % name)
	else:
		choose(desk, "“%s” has to stay for now" % name, reason, {"All right": func() -> void: pass})


static func _sheet(title: String, text: String) -> StoryAsk:
	var out := StoryAsk.new()
	out.custom_minimum_size.x = 560.0
	out.add_theme_constant_override("separation", 14)
	CandlelitStyles.add_text(out, title, CandlelitStyles.INK_HEADING_LABEL)
	if not text.is_empty():
		CandlelitStyles.add_text(out, text, CandlelitStyles.INK_LABEL)
	return out


static func _add_buttons(out: StoryAsk, desk: StoryDesk, yes: String, action: Callable) -> void:
	var row := StoryLook.box(out, 10, true)
	row.alignment = BoxContainer.ALIGNMENT_END
	StoryLook.button(row, "Never mind", desk.close_sheet)
	StoryLook.button(row, yes, action, CandlelitStyles.GOLD_BUTTON)
