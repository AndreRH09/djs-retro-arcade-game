extends Node2D
## Opciones del juego. Izquierda/derecha cambia el valor; se guardan al salir.

const BACKGROUND: Texture2D = preload("res://assets/art/ui/mainmenu/menu-background.png")
const LABEL: Texture2D = preload("res://assets/art/ui/mainmenu/options-selected.png")
const BALL_ICON: Texture2D = preload("res://assets/art/ui/mainmenu/ball-selection.png")
const INK := Color("dedede")
const YELLOW := Color("e8ef00")
const ORANGE := Color("f08a1c")
const SHADOW := Color("1b1b2a")
const PANEL := Color(0.08, 0.08, 0.14, 0.85)
const ROWS: Array[String] = [
	"DIFICULTAD CPU", "DURACION", "GOLES PARA GANAR", "FORMACION",
	"MUSICA", "EFECTOS", "PANTALLA COMPLETA", "VOLVER",
]
const HINTS: Array[String] = [
	"CAMBIA REACCION, ANTICIPACION Y PUNTERIA DE LA CPU",
	"TIEMPO DE JUEGO. SI HAY EMPATE: GOL DE ORO",
	"EL PRIMERO EN LLEGAR GANA EL PARTIDO",
	"FORMACION DE TU CLUB: 5 JUGADORES + ARQUERO",
	"VOLUMEN DE LA MUSICA",
	"VOLUMEN DE LOS EFECTOS DE SONIDO",
	"TAMBIEN CON F11 O ALT+ENTER",
	"GUARDAR Y VOLVER AL MENU",
]

var selection := 0
var _font: Font


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_font = GameState.make_sharp_font(GameState.PIXEL_FONT)
	MusicPlayer.play_music(MusicPlayer.Music.MENU)


func _process(_delta: float) -> void:
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	match MenuInput.read(event):
		MenuInput.Command.UP:
			selection = posmod(selection - 1, ROWS.size())
			SoundPlayer.play(SoundPlayer.Sound.UI_NAV)
		MenuInput.Command.DOWN:
			selection = posmod(selection + 1, ROWS.size())
			SoundPlayer.play(SoundPlayer.Sound.UI_NAV)
		MenuInput.Command.LEFT:
			_change(-1)
		MenuInput.Command.RIGHT:
			_change(1)
		MenuInput.Command.ACCEPT:
			if selection == ROWS.size() - 1:
				_leave()
			else:
				_change(1)
		MenuInput.Command.BACK:
			_leave()
		_:
			return
	get_viewport().set_input_as_handled()


func _change(step: int) -> void:
	match selection:
		0:
			GameState.difficulty_index = posmod(GameState.difficulty_index + step, GameState.DIFFICULTIES.size())
		1:
			GameState.duration_index = posmod(GameState.duration_index + step, GameState.DURATIONS.size())
		2:
			GameState.goals_index = posmod(GameState.goals_index + step, GameState.GOAL_LIMITS.size())
		3:
			GameState.formation_index = posmod(GameState.formation_index + step, GameState.FORMATION_CHOICES.size())
		4:
			GameState.music_volume = clampf(snappedf(GameState.music_volume + step * 0.1, 0.1), 0.0, 1.0)
		5:
			GameState.sfx_volume = clampf(snappedf(GameState.sfx_volume + step * 0.1, 0.1), 0.0, 1.0)
		6:
			GameState.fullscreen = not GameState.fullscreen
		_:
			return
	GameState.apply_settings()
	SoundPlayer.play(SoundPlayer.Sound.UI_SELECT)


func _leave() -> void:
	GameState.save_settings()
	SoundPlayer.play(SoundPlayer.Sound.UI_SELECT)
	GameState.go_to(GameState.MAIN_MENU_SCENE)


func _value(row: int) -> String:
	match row:
		0:
			return GameState.DIFFICULTY_NAMES[GameState.difficulty_index]
		1:
			return GameState.duration_label()
		2:
			return str(GameState.get_goals_to_win())
		3:
			return GameState.FORMATION_CHOICES[GameState.formation_index]
		4:
			return "%d/10" % roundi(GameState.music_volume * 10.0)
		5:
			return "%d/10" % roundi(GameState.sfx_volume * 10.0)
		6:
			return "SI" if GameState.fullscreen else "NO"
	return ""


func _draw() -> void:
	var size := get_viewport_rect().size
	draw_texture(BACKGROUND, ((size - BACKGROUND.get_size()) * 0.5).floor())
	var center_x := floorf(size.x / 2.0)
	draw_texture(LABEL, Vector2(center_x - floorf(LABEL.get_width() / 2.0), 8))

	var panel := Rect2(center_x - 110, 34, 220, 122)
	draw_rect(panel, PANEL)
	draw_rect(panel, Color(INK, 0.4), false, 1.0)
	for row in range(ROWS.size()):
		var baseline := panel.position.y + 15 + row * 13.5
		var selected := row == selection
		var color := YELLOW if selected else INK
		if selected:
			draw_rect(Rect2(panel.position.x + 2, baseline - 10, panel.size.x - 4, 13), Color(1, 1, 1, 0.08))
			draw_texture_rect(BALL_ICON, Rect2(panel.position.x + 4, baseline - 9, 10, 10), false)
		if row == ROWS.size() - 1:
			GameState.draw_centered(self, _font, ROWS[row], center_x, baseline, 5, color, SHADOW)
			continue
		draw_string(_font, Vector2(panel.position.x + 18, baseline), ROWS[row], HORIZONTAL_ALIGNMENT_LEFT, -1, 5, color)
		var value_x := panel.end.x - 40
		GameState.draw_centered(self, _font, _value(row), value_x, baseline, 5, ORANGE if selected else INK)
		if selected:
			# Flechas dibujadas: la fuente pixel no tiene glifos claros para < y >.
			var y := baseline - 4
			draw_colored_polygon(PackedVector2Array([Vector2(value_x - 36, y), Vector2(value_x - 32, y - 3), Vector2(value_x - 32, y + 3)]), ORANGE)
			draw_colored_polygon(PackedVector2Array([Vector2(value_x + 36, y), Vector2(value_x + 32, y - 3), Vector2(value_x + 32, y + 3)]), ORANGE)

	draw_rect(Rect2(0, size.y - 22, size.x, 22), Color(0, 0, 0, 0.78))
	GameState.draw_centered(self, _font, HINTS[selection], center_x, size.y - 12, 4, ORANGE)
	GameState.draw_centered(self, _font, "ARRIBA/ABAJO ELEGIR - IZQ/DER CAMBIAR - ESC VOLVER", center_x, size.y - 3, 4, INK)
