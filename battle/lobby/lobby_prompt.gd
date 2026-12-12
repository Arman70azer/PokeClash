class_name LobbyPrompt
extends Control
## Question posée au joueur de cet ordinateur pour un combat à plusieurs (défi,
## invitation à une coopération ou à un raid, attente des autres joueurs) : un texte,
## des options à choisir avec les flèches et « interact », et un compte à rebours.
## « cancel » choisit la dernière option (Non, Annuler...). Sans option, c'est un simple
## message d'attente, refermé par BattleLobby.

## Salle de BattleLobby à laquelle se rapporte la question (0 : question locale).
var room_id := 0

var _panel: Control
var _text: Label
var _timer_label: Label
var _options: Array[Label] = []
var _index := 0
var _deadline_ms := 0
var _callback := Callable()


func _ready() -> void:
	Game.register(&"lobby_prompt", self)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = GameFont.get_theme()
	_panel = Control.new()
	_panel.draw.connect(_draw_panel)
	add_child(_panel)
	_text = Label.new()
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_panel.add_child(_text)
	_timer_label = Label.new()
	_panel.add_child(_timer_label)
	visible = false


func is_open() -> bool:
	return visible


## Pose une question. `seconds` : temps pour répondre (0 ou moins : sans limite) ; à la
## fin, `on_chosen` reçoit -1. `on_chosen(index)` est appelé une seule fois.
func ask(text: String, options: PackedStringArray, seconds: float, on_chosen: Callable, p_room_id := 0) -> void:
	room_id = p_room_id
	_callback = on_chosen
	_text.text = text
	for label in _options:
		label.queue_free()
	_options.clear()
	for option in options:
		var label := Label.new()
		label.text = option
		_panel.add_child(label)
		_options.append(label)
	_index = 0
	_deadline_ms = Time.get_ticks_msec() + int(seconds * 1000.0) if seconds > 0.0 else 0
	_layout()
	visible = true
	_update_timer()


func close() -> void:
	visible = false
	room_id = 0
	_callback = Callable()


func _layout() -> void:
	var width := minf(size.x - 16.0, 300.0)
	var text_height := _text_height(width - 16.0)
	var height := 10.0 + text_height + _options.size() * GameFont.CELL + 8.0
	_panel.size = Vector2(width, height)
	_panel.position = Vector2((size.x - width) / 2.0, size.y - height - 6.0)
	_text.position = Vector2(8, 5)
	_text.size = Vector2(width - 16.0, text_height)
	for i in _options.size():
		_options[i].position = Vector2(24, 5 + text_height + i * GameFont.CELL)
	_timer_label.position = Vector2(width - 40, height - GameFont.CELL - 4)
	_panel.queue_redraw()


func _text_height(width: float) -> float:
	_text.size.x = width
	return maxf(GameFont.CELL, _text.get_minimum_size().y)


func _process(_delta: float) -> void:
	if visible:
		_update_timer()


func _update_timer() -> void:
	if _deadline_ms <= 0:
		_timer_label.text = ""
		return
	var left := _deadline_ms - Time.get_ticks_msec()
	if left <= 0:
		_choose(-1)
		return
	_timer_label.text = "%d s" % ceili(left / 1000.0)


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("move_down") or event.is_action_pressed("move_up"):
		get_viewport().set_input_as_handled()
		if not _options.is_empty():
			var step := 1 if event.is_action_pressed("move_down") else -1
			_index = clampi(_index + step, 0, _options.size() - 1)
			_panel.queue_redraw()
	elif event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		if not _options.is_empty():
			_choose(_index)
	elif event.is_action_pressed("cancel") or event.is_action_pressed("menu"):
		get_viewport().set_input_as_handled()
		if not _options.is_empty():
			_choose(_options.size() - 1)
	elif event.is_action_pressed("move_left") or event.is_action_pressed("move_right"):
		get_viewport().set_input_as_handled()


func _choose(index: int) -> void:
	var callback := _callback
	close()
	if callback.is_valid():
		callback.call(index)


func _draw_panel() -> void:
	DsUi.draw_message_frame(_panel, Rect2(Vector2.ZERO, _panel.size))
	if _index < _options.size():
		var label := _options[_index]
		DsUi.draw_cursor(_panel, label.position + Vector2(-14, 3))
