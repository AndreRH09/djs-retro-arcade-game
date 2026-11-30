class_name MenuInput
extends RefCounted
## Traduce el teclado a acciones de menú. Acepta los controles de P1 y P2
## además de Enter/Espacio/Esc, para que nadie tenga que cambiar de manos.

enum Command {NONE, UP, DOWN, LEFT, RIGHT, ACCEPT, BACK}


static func read(event: InputEvent) -> Command:
	if event.is_echo() or not event.is_pressed():
		return Command.NONE
	if _any(event, ["p1_up", "p2_up", "ui_up"]):
		return Command.UP
	if _any(event, ["p1_down", "p2_down", "ui_down"]):
		return Command.DOWN
	if _any(event, ["p1_left", "p2_left", "ui_left"]):
		return Command.LEFT
	if _any(event, ["p1_right", "p2_right", "ui_right"]):
		return Command.RIGHT
	if _any(event, ["ui_cancel"]):
		return Command.BACK
	if event is InputEventKey:
		if (event as InputEventKey).keycode == KEY_BACKSPACE:
			return Command.BACK
		# Alt+Enter cambia a pantalla completa (GameState); no debe confirmar.
		if (event as InputEventKey).alt_pressed:
			return Command.NONE
	if _any(event, ["p1_pass", "p2_pass", "p1_shoot", "p2_shoot", "ui_accept"]):
		return Command.ACCEPT
	return Command.NONE


static func _any(event: InputEvent, actions: Array[String]) -> bool:
	for action in actions:
		if InputMap.has_action(action) and event.is_action_pressed(action):
			return true
	return false
