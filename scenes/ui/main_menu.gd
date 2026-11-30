extends Node2D
## Menú principal: 1 jugador, 2 jugadores, opciones, entrenamiento y salir.

const BACKGROUND: Texture2D = preload("res://assets/art/ui/mainmenu/menu-background.png")
const BALL_ICON: Texture2D = preload("res://assets/art/ui/mainmenu/ball-selection.png")
const BUTTONS: Array[Texture2D] = [
	preload("res://assets/art/ui/mainmenu/1-player.png"),
	preload("res://assets/art/ui/mainmenu/2-players.png"),
	preload("res://assets/art/ui/mainmenu/options.png"),
]
const BUTTONS_SELECTED: Array[Texture2D] = [
	preload("res://assets/art/ui/mainmenu/1-player-selected.png"),
	preload("res://assets/art/ui/mainmenu/2-players-selected.png"),
	preload("res://assets/art/ui/mainmenu/options-selected.png"),
]
## En el navegador (itch.io) no se puede cerrar la ventana: SALIR solo existe en escritorio.
static var TEXT_ITEMS: Array[String] = _text_items()
const DESCRIPTIONS: Array[String] = [
	"TORNEO 6 VS 6: DIRIGES A TU CLUB CONTRA LA CPU",
	"",
	"DIFICULTAD, TIEMPO, GOLES Y SONIDO",
	"PRACTICA LIBRE CON LA IA, SIN MARCADOR",
	"CERRAR EL JUEGO",
]
const INK := Color("dedede")
const YELLOW := Color("e8ef00")
const ORANGE := Color("f08a1c")
const SHADOW := Color("1b1b2a")
const PANEL := Color(0.08, 0.08, 0.14, 0.72)

## Recordar la última opción al volver de otra pantalla.
static var last_selection := 0
## 2 PLAYERS: false = cooperativo (torneo juntos), true = P1 contra P2.
static var versus_mode := false

var selection := 0
var _font: Font
var _title_font: Font
var _time := 0.0


static func _text_items() -> Array[String]:
	var items: Array[String] = ["ENTRENAMIENTO"]
	if not OS.has_feature("web"):
		items.append("SALIR")
	return items


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_font = GameState.make_sharp_font(GameState.PIXEL_FONT)
	_title_font = GameState.make_sharp_font(GameState.TITLE_FONT)
	selection = clampi(last_selection, 0, BUTTONS.size() + TEXT_ITEMS.size() - 1)
	GameState.abandon_tournament()
	MusicPlayer.play_music(MusicPlayer.Music.MENU)


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	var count := BUTTONS.size() + TEXT_ITEMS.size()
	match MenuInput.read(event):
		MenuInput.Command.UP:
			selection = posmod(selection - 1, count)
			SoundPlayer.play(SoundPlayer.Sound.UI_NAV)
		MenuInput.Command.DOWN:
			selection = posmod(selection + 1, count)
			SoundPlayer.play(SoundPlayer.Sound.UI_NAV)
		MenuInput.Command.LEFT, MenuInput.Command.RIGHT:
			if selection != 1:
				return
			versus_mode = not versus_mode
			SoundPlayer.play(SoundPlayer.Sound.UI_NAV)
		MenuInput.Command.ACCEPT:
			SoundPlayer.play(SoundPlayer.Sound.UI_SELECT)
			_choose()
		MenuInput.Command.BACK:
			if OS.has_feature("web"):
				return
			# Esc lleva a SALIR; una segunda pulsación confirma.
			if selection == count - 1:
				GameState.quit_game()
			else:
				selection = count - 1
				SoundPlayer.play(SoundPlayer.Sound.UI_NAV)
		_:
			return
	get_viewport().set_input_as_handled()


func _choose() -> void:
	last_selection = selection
	match selection:
		0, 1:
			GameState.human_players = selection + 1
			GameState.mode = GameState.Mode.VERSUS if selection == 1 and versus_mode else GameState.Mode.TOURNAMENT
			GameState.go_to(GameState.TEAM_SELECTION_SCENE)
		2:
			GameState.go_to(GameState.OPTIONS_SCENE)
		3:
			GameState.go_to(GameState.TRAINING_SCENE)
		4:
			GameState.quit_game()


func _draw() -> void:
	var size := get_viewport_rect().size
	draw_texture(BACKGROUND, ((size - BACKGROUND.get_size()) * 0.5).floor())
	var center_x := floorf(size.x / 2.0)

	# Título con sombra en dos capas, al estilo de las etiquetas originales.
	var bob := roundf(sin(_time * 2.0))
	for offset in [Vector2(2, 2), Vector2(1, 1)]:
		GameState.draw_centered(self, _title_font, "DSJ RETRO", center_x + offset.x, 30 + bob + offset.y, 16, ORANGE if offset.x < 2 else SHADOW)
	GameState.draw_centered(self, _title_font, "DSJ RETRO", center_x, 30 + bob, 16, YELLOW)
	GameState.draw_centered(self, _font, "FUTBOL ARCADE  LIGA 1", center_x, 44, 5, INK, SHADOW)

	draw_rect(Rect2(center_x - 82, 52, 164, 110), PANEL)
	for index in range(BUTTONS.size()):
		var texture := BUTTONS_SELECTED[index] if index == selection else BUTTONS[index]
		var point := Vector2(center_x - floorf(texture.get_width() / 2.0), 56 + index * 23)
		draw_texture(texture, point)
		if index == selection:
			_draw_ball(Vector2(point.x - 20, point.y))
		if index == 1:
			# Etiqueta del modo de 2 jugadores, a la derecha del botón.
			var tag := "VERSUS" if versus_mode else "CO-OP"
			var tag_color := ORANGE if index == selection else INK
			GameState.draw_centered(self, _font, tag, point.x + texture.get_width() + 2, point.y + 14, 4, tag_color, SHADOW)
	for index in range(TEXT_ITEMS.size()):
		var item := BUTTONS.size() + index
		var baseline := 134.0 + index * 13.0
		var color := YELLOW if item == selection else INK
		GameState.draw_centered(self, _font, TEXT_ITEMS[index], center_x, baseline, 6, color, SHADOW)
		if item == selection:
			_draw_ball(Vector2(center_x - 62, baseline - 13))

	draw_rect(Rect2(0, size.y - 15, size.x, 15), Color(0, 0, 0, 0.78))
	var description := DESCRIPTIONS[selection]
	if selection == 1:
		description = "IZQ/DER: P1 CONTRA P2 (VERSUS)" if versus_mode else "IZQ/DER: P1 Y P2 JUNTOS CONTRA LA CPU (CO-OP)"
	GameState.draw_centered(self, _font, description, center_x, size.y - 8, 4, ORANGE)
	var hint := "FLECHAS/WASD MOVER  K/ENTER ELEGIR" + ("  F11 PANTALLA" if OS.has_feature("web") else "  ESC SALIR")
	GameState.draw_centered(self, _font, hint, center_x, size.y - 1, 4, INK)


func _draw_ball(point: Vector2) -> void:
	var spin := roundf(sin(_time * 6.0))
	draw_texture(BALL_ICON, point + Vector2(spin, 0))
