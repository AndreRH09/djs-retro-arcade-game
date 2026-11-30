extends Node2D
## Selección de club. Muestra la equipación real con el mismo shader del partido
## y la plantilla del club (HU-19). En versus eligen P1 y luego P2 (HU-13).

const BACKGROUND: Texture2D = preload("res://assets/art/ui/teamselection/team-selection-background.png")
const LABEL: Texture2D = preload("res://assets/art/ui/teamselection/select-team-label.png")
const FRAME: Texture2D = preload("res://assets/art/ui/flags/flag-selection.png")
const PLAYER_SHEET: Texture2D = preload("res://assets/art/characters/soccer-player.png")
const PLAYER_SHADOW: Texture2D = preload("res://assets/art/characters/player-shadow.png")
const PALETTE_SHADER: Shader = preload("res://scenes/match/player_palette.gdshader")
const TEAM_PALETTE: Texture2D = preload("res://assets/art/palettes/teams-color-palette.png")
const SKIN_PALETTE: Texture2D = preload("res://assets/art/palettes/skin-colors-palette.png")
const LABEL_P1: Texture2D = preload("res://assets/art/props/1p.png")
const LABEL_P2: Texture2D = preload("res://assets/art/props/2p.png")
const LABEL_CPU: Texture2D = preload("res://assets/art/props/cpu.png")
const RUN_FRAMES: Array[int] = [6, 7, 8, 9, 10, 11]
const FLAG_SIZE := Vector2(44, 28)
const FLAG_GAP := 16.0
const INK := Color("dedede")
const YELLOW := Color("e8ef00")
const ORANGE := Color("f08a1c")
const SHADOW := Color("10303a")

static var last_team := 0

var selection := 0
## En versus: 1 mientras elige P1, 2 mientras elige P2.
var picking := 1
var p1_choice := -1
var _font: Font
var _time := 0.0
var _material: ShaderMaterial
var _previews: Array[Sprite2D] = []


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_font = GameState.make_sharp_font(GameState.PIXEL_FONT)
	selection = clampi(last_team, 0, GameState.TEAMS.size() - 1)
	MusicPlayer.play_music(MusicPlayer.Music.MENU)
	_material = ShaderMaterial.new()
	_material.shader = PALETTE_SHADER
	_material.set_shader_parameter("team_palette", TEAM_PALETTE)
	_material.set_shader_parameter("skin_palette", SKIN_PALETTE)
	for index in range(2):
		var shadow := Sprite2D.new()
		shadow.texture = PLAYER_SHADOW
		shadow.position = Vector2(118 + index * 44, 145)
		add_child(shadow)
		var sprite := Sprite2D.new()
		sprite.texture = PLAYER_SHEET
		sprite.centered = false
		sprite.offset = Vector2(-16, -32)
		sprite.hframes = 6
		sprite.vframes = 13
		sprite.material = _material.duplicate() if index == 1 else _material
		sprite.position = Vector2(118 + index * 44, 152)
		sprite.flip_h = index == 1
		add_child(sprite)
		_previews.append(sprite)
	(_previews[1].material as ShaderMaterial).set_shader_parameter("skin_row", 2)
	_apply_kit()


func _process(delta: float) -> void:
	_time += delta
	var frame := RUN_FRAMES[int(_time * 10.0) % RUN_FRAMES.size()]
	for sprite in _previews:
		sprite.frame = frame
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	match MenuInput.read(event):
		MenuInput.Command.LEFT, MenuInput.Command.UP:
			_move(-1)
		MenuInput.Command.RIGHT, MenuInput.Command.DOWN:
			_move(1)
		MenuInput.Command.ACCEPT:
			SoundPlayer.play(SoundPlayer.Sound.UI_SELECT)
			if GameState.is_versus():
				if picking == 1:
					p1_choice = selection
					picking = 2
					_move(1)
				else:
					GameState.start_versus(p1_choice, selection)
					GameState.go_to(GameState.MATCH_SCENE)
			else:
				last_team = selection
				GameState.start_tournament(selection, GameState.human_players)
				GameState.go_to(GameState.TOURNAMENT_SCENE)
		MenuInput.Command.BACK:
			SoundPlayer.play(SoundPlayer.Sound.UI_NAV)
			if picking == 2:
				picking = 1
				selection = p1_choice
				p1_choice = -1
				_apply_kit()
			else:
				GameState.go_to(GameState.MAIN_MENU_SCENE)
		_:
			return
	get_viewport().set_input_as_handled()


func _move(step: int) -> void:
	var count := GameState.TEAMS.size()
	selection = posmod(selection + step, count)
	# En versus P2 no puede elegir el mismo club que P1.
	if picking == 2 and selection == p1_choice:
		selection = posmod(selection + step, count)
	SoundPlayer.play(SoundPlayer.Sound.UI_NAV)
	_apply_kit()


func _apply_kit() -> void:
	var team: Dictionary = GameState.TEAMS[selection]
	for sprite in _previews:
		var material := sprite.material as ShaderMaterial
		material.set_shader_parameter("team_row", int(team["team_row"]))
		material.set_shader_parameter("shirt_pattern", int(team["shirt_pattern"]))


func _draw() -> void:
	var size := get_viewport_rect().size
	draw_texture(BACKGROUND, ((size - BACKGROUND.get_size()) * 0.5).floor())
	var center_x := floorf(size.x / 2.0)
	draw_texture(LABEL, Vector2(center_x - floorf(LABEL.get_width() / 2.0), 6))

	var count := GameState.TEAMS.size()
	var total := count * FLAG_SIZE.x + (count - 1) * FLAG_GAP
	var start_x := floorf(center_x - total / 2.0)
	for index in range(count):
		var team: Dictionary = GameState.TEAMS[index]
		var point := Vector2(start_x + index * (FLAG_SIZE.x + FLAG_GAP), 44)
		var selected := index == selection
		var lift := Vector2(0, -2) if selected else Vector2.ZERO
		draw_rect(Rect2(point + Vector2(2, 2), FLAG_SIZE), Color(0, 0, 0, 0.35))
		draw_texture_rect(team["flag"], Rect2(point + lift, FLAG_SIZE), false, Color.WHITE if selected else Color(0.7, 0.7, 0.7))
		if selected and int(_time * 3.0) % 3 != 0:
			draw_texture(FRAME, point + lift - Vector2(2, 2))
		if index == p1_choice:
			draw_texture(LABEL_P1, point + Vector2(FLAG_SIZE.x / 2.0 - 7, -12))
		GameState.draw_centered(self, _font, team["name"], point.x + FLAG_SIZE.x / 2.0, point.y + 40, 4, YELLOW if selected else INK, SHADOW)

	var chosen: Dictionary = GameState.TEAMS[selection]
	GameState.draw_centered(self, _font, chosen["full_name"], center_x, 98, 7, YELLOW, SHADOW)
	var squad := GameState.get_squad(selection)
	GameState.draw_centered(self, _font, "FORMACION " + GameState.get_formation(selection, true), center_x, 106, 4, INK, SHADOW)
	_draw_squad(squad)
	# Etiquetas encima de las vistas previas: quién elige y su compañero.
	var picker := LABEL_P2 if picking == 2 else LABEL_P1
	var partner := LABEL_P2 if GameState.human_players == 2 and not GameState.is_versus() else LABEL_CPU
	draw_texture(picker, _previews[0].position + Vector2(-7, -42))
	draw_texture(partner, _previews[1].position + Vector2(-7, -42))

	var mode := "1 JUGADOR - TORNEO 6 VS 6: SEMIFINAL Y FINAL"
	if GameState.is_versus():
		mode = "VERSUS: %s ELIGE SU CLUB" % ("P2" if picking == 2 else "P1")
	elif GameState.human_players == 2:
		mode = "CO-OP: P1 Y P2 JUNTOS - TORNEO 6 VS 6"
	draw_rect(Rect2(0, size.y - 22, size.x, 22), Color(0, 0, 0, 0.6))
	GameState.draw_centered(self, _font, mode, center_x, size.y - 12, 4, ORANGE)
	GameState.draw_centered(self, _font, "IZQ/DER ELEGIR - K/ENTER CONFIRMAR - ESC VOLVER", center_x, size.y - 3, 4, INK)


## HU-19: plantilla del club (rol, nombre y velocidad) a ambos lados de la vista previa.
func _draw_squad(squad: Dictionary) -> void:
	var roster: Array = [squad["goalkeeper"]]
	roster.append_array(squad["field"])
	for index in range(roster.size()):
		var data: Dictionary = roster[index]
		var column := index / 3
		var row := index % 3
		var x := 8.0 if column == 0 else 196.0
		var y := 122.0 + row * 9.0
		var role: String = GameState.ROLE_NAMES[int(data["role"])]
		draw_string(_font, Vector2(x, y), role, HORIZONTAL_ALIGNMENT_LEFT, -1, 4, ORANGE)
		draw_string(_font, Vector2(x + 16, y), str(data["name"]), HORIZONTAL_ALIGNMENT_LEFT, 62, 4, INK)
