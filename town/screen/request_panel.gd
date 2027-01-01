class_name RequestPanel
extends TownPanel

## Talking to somebody who needs something: hear what it is, agree to it, and hand it over

var request: TownRequest


func open(new_session: TownSession, new_request: TownRequest) -> void:
	session = new_session
	request = new_request
	show_person(request.definition.person)
	refresh()


func refresh() -> void:
	CandlelitStyles.clear(content)
	var definition := request.definition
	if request.state == TownRequest.State.DONE:
		CandlelitStyles.add_text(content, "“%s”" % definition.thanks, CandlelitStyles.INK_LABEL)
		CandlelitStyles.add_label(
			content, "You were paid %d gold." % definition.pay, CandlelitStyles.INK_HEADING_LABEL
		)
		add_leave_button("Back to the map")
		return
	if request.state == TownRequest.State.MISSED:
		CandlelitStyles.add_text(
			content, "They couldn’t wait any longer.", CandlelitStyles.INK_LABEL
		)
		add_leave_button("Back to the map")
		return
	CandlelitStyles.add_text(content, "“%s”" % definition.words, CandlelitStyles.INK_LABEL)
	_add_order()
	if request.state == TownRequest.State.ASKING:
		_add_gold_button("I’ll do it", session.requests.agree_to.bind(request), false)
		add_leave_button("Not now")
	else:
		var ready := not session.requests.answers_to(request).is_empty()
		_add_gold_button(
			"Hand it over" if ready else "You don’t have it yet",
			session.requests.hand_over.bind(request),
			not ready
		)
		add_leave_button("Back to the map")


func _add_order() -> void:
	var definition := request.definition
	var slip := PanelContainer.new()
	slip.theme_type_variation = CandlelitStyles.SLIP_PANEL
	content.add_child(slip)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	slip.add_child(row)
	CandlelitStyles.add_picture(row, definition.goods.icon, Vector2(96, 96))
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(words)
	CandlelitStyles.add_text(words, definition.describe(), CandlelitStyles.INK_LABEL)
	CandlelitStyles.add_label(words, "Pays %d gold" % definition.pay, CandlelitStyles.INK_LABEL)
	CandlelitStyles.add_label(words, _time_text(), CandlelitStyles.INK_SOFT_LABEL)
	if definition.wish != null and not definition.wish.wanted.all(session.knows):
		CandlelitStyles.add_text(
			words, "You don’t know all of these enchantments yet.", CandlelitStyles.INK_SOFT_LABEL
		)


func _time_text() -> String:
	if request.has_deadline():
		return "%s left" % TownClock.span_text(request.deadline() - session.run.minutes)
	if request.definition.hours > 0:
		return "Within %d hours of agreeing" % request.definition.hours
	return "No rush"


func _add_gold_button(text: String, action: Callable, disabled: bool) -> void:
	var button := CandlelitStyles.add_button(content, text, action, CandlelitStyles.GOLD_BUTTON)
	button.custom_minimum_size.y = 60
	button.disabled = disabled
