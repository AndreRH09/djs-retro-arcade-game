extends Node2D
## Pausa del partido con Esc: continuar, reiniciar, ver controles o salir al menú.

const ITEMS: Array[String] = ["CONTINUAR", "REINICIAR PARTIDO", "CONTROLES (F1)", "SALIR AL MENU"]
const PANEL_SIZE := Vector2(150, 84)
const BACKGROUND := Color("252525")
const INK := Color("dedede")
const YELLOW := Color("e8ef00")

@export var session: Node
@export var controls_help: Node

var is_open := false
var selection := 0
var _font: Font


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_font = GameState.make_sharp_font(GameState.PIXEL_FONT)
	visible = false


func _unhandled_input(event: InputEvent) -> void:
	var command := MenuInput.read(event)
	if not is_open:
		if command == MenuInput.Command.BACK:
			open()
			get_viewport().set_input_as_handled()
		return
	match command:
		MenuInput.Command.UP:
			selection = posmod(selection - 1, ITEMS.size())
			SoundPlayer.play(SoundPlayer.Sound.UI_NAV)
		MenuInput.Command.DOWN:
			selection = posmod(selection + 1, ITEMS.size())
			SoundPlayer.play(SoundPlayer.Sound.UI_NAV)
		MenuInput.Command.BACK:
			close()
		MenuInput.Command.ACCEPT:
			SoundPlayer.play(SoundPlayer.Sound.UI_SELECT)
			_choose()
	# Mientras la pausa está abierta, ninguna tecla llega al partido.
	get_viewport().set_input_as_handled()
	queue_redraw()


func open() -> void:
	is_open = true
	selection = 0
	visible = true
	get_tree().paused = true
	SoundPlayer.play(SoundPlayer.Sound.UI_NAV)
	queue_redraw()


func close() -> void:
	is_open = false
	visible = false
	get_tree().paused = false


func _choose() -> void:
	match selection:
		0:
			close()
		1:
			close()
			if is_instance_valid(session) and session.has_method("restart_match"):
				session.restart_match()
		2:
			if is_instance_valid(controls_help) and controls_help.has_method("toggle_help"):
				controls_help.toggle_help()
		3:
			close()
			GameState.abandon_tournament()
			GameState.go_to(GameState.MAIN_MENU_SCENE)


func _exit_tree() -> void:
	if is_open:
		get_tree().paused = false


func _draw() -> void:
	if not is_open or _font == null:
		return
	var size := get_viewport_rect().size
	var origin := ((size - PANEL_SIZE) * 0.5).floor()
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.5))
	draw_rect(Rect2(origin, PANEL_SIZE), BACKGROUND)
	draw_rect(Rect2(origin, PANEL_SIZE), INK, false, 1.0)
	GameState.draw_centered(self, _font, "PAUSA", origin.x + PANEL_SIZE.x / 2.0, origin.y + 15, 7, YELLOW)
	for index in range(ITEMS.size()):
		var selected := index == selection
		var baseline := origin.y + 32 + index * 13
		if selected:
			draw_rect(Rect2(origin.x + 8, baseline - 9, PANEL_SIZE.x - 16, 12), Color(1, 1, 1, 0.12))
		GameState.draw_centered(self, _font, ITEMS[index], origin.x + PANEL_SIZE.x / 2.0, baseline, 5, YELLOW if selected else INK)
