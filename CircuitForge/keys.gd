extends CanvasLayer
signal toggle(escape: bool)

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var escape: bool = event.keycode==KEY_ESCAPE
		if event.keycode==KEY_F1 or (escape and get_child(0).visible):
			get_viewport().set_input_as_handled()
			toggle.emit(escape)
