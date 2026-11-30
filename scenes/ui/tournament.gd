extends Node2D
## Cuadro del torneo de 4 clubes: dos semifinales, final y campeón.
## El partido del jugador se juega; la otra llave se simula en GameState.

const BACKGROUND: Texture2D = preload("res://assets/art/ui/teamselection/tournament-screen.png")
const SEMIS_LABEL: Texture2D = preload("res://assets/art/ui/teamselection/semis-label.png")
const FINALS_LABEL: Texture2D = preload("res://assets/art/ui/teamselection/finals-label.png")
const WINNER_LABEL: Texture2D = preload("res://assets/art/ui/teamselection/winner-label.png")
const PLACEHOLDER: Texture2D = preload("res://assets/art/ui/flags/flag-placeholder.png")
const FRAME: Texture2D = preload("res://assets/art/ui/flags/flag-selection.png")
const FLAG_SIZE := Vector2(44, 28)
const INK := Color("dedede")
const YELLOW := Color("e8ef00")
const ORANGE := Color("f08a1c")
const LINE := Color("f5f5f5")
const SHADOW := Color("0d4a22")

var _font: Font
var _time := 0.0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_font = GameState.make_sharp_font(GameState.PIXEL_FONT)
	GameState.ensure_tournament()
	if GameState.stage == GameState.Stage.CHAMPION:
		MusicPlayer.play_music(MusicPlayer.Music.WIN)
	else:
		MusicPlayer.play_music(MusicPlayer.Music.TOURNAMENT)


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	match MenuInput.read(event):
		MenuInput.Command.ACCEPT:
			SoundPlayer.play(SoundPlayer.Sound.UI_SELECT)
			if _is_over():
				GameState.go_to(GameState.MAIN_MENU_SCENE)
			else:
				GameState.go_to(GameState.MATCH_SCENE)
		MenuInput.Command.BACK:
			SoundPlayer.play(SoundPlayer.Sound.UI_NAV)
			GameState.go_to(GameState.MAIN_MENU_SCENE)
		_:
			return
	get_viewport().set_input_as_handled()


func _is_over() -> bool:
	return GameState.stage in [GameState.Stage.CHAMPION, GameState.Stage.ELIMINATED]


func _draw() -> void:
	var size := get_viewport_rect().size
	draw_texture(BACKGROUND, ((size - BACKGROUND.get_size()) * 0.5).floor())
	var cx := floorf(size.x / 2.0)
	var label := SEMIS_LABEL
	if GameState.stage == GameState.Stage.FINAL:
		label = FINALS_LABEL
	elif _is_over():
		label = WINNER_LABEL
	draw_texture(label, Vector2(cx - floorf(label.get_width() / 2.0), 3))

	var semis: Array = GameState.semis
	var finalists := GameState.finalists
	var champion := GameState.champion
	# Posiciones: semifinales a los lados, final al centro y campeón abajo.
	var left_a := Vector2(10, 38)
	var left_b := Vector2(10, 98)
	var right_a := Vector2(size.x - 10 - FLAG_SIZE.x, 38)
	var right_b := Vector2(size.x - 10 - FLAG_SIZE.x, 98)
	var final_a := Vector2(cx - 12 - FLAG_SIZE.x, 62)
	var final_b := Vector2(cx + 12, 62)
	var champ := Vector2(cx - FLAG_SIZE.x / 2.0, 112)

	_bracket_lines(left_a, left_b, final_a, false)
	_bracket_lines(right_a, right_b, final_b, true)
	# La línea hacia el campeón pasa por debajo de los nombres de los finalistas.
	var final_mid_y := final_a.y + FLAG_SIZE.y + 4
	draw_line(Vector2(final_a.x + FLAG_SIZE.x / 2.0, final_mid_y), Vector2(final_a.x + FLAG_SIZE.x / 2.0, final_mid_y + 6), LINE)
	draw_line(Vector2(final_b.x + FLAG_SIZE.x / 2.0, final_mid_y), Vector2(final_b.x + FLAG_SIZE.x / 2.0, final_mid_y + 6), LINE)
	draw_line(Vector2(final_a.x + FLAG_SIZE.x / 2.0, final_mid_y + 6), Vector2(final_b.x + FLAG_SIZE.x / 2.0, final_mid_y + 6), LINE)
	draw_line(Vector2(cx, final_mid_y + 6), Vector2(cx, champ.y), LINE)

	var semi_winners: Array[int] = [finalists[0], finalists[1]]
	_flag(int(semis[0][0]), left_a, semi_winners[0] >= 0 and semi_winners[0] != int(semis[0][0]))
	_flag(int(semis[0][1]), left_b, semi_winners[0] >= 0 and semi_winners[0] != int(semis[0][1]))
	_flag(int(semis[1][0]), right_a, semi_winners[1] >= 0 and semi_winners[1] != int(semis[1][0]))
	_flag(int(semis[1][1]), right_b, semi_winners[1] >= 0 and semi_winners[1] != int(semis[1][1]))
	_flag(finalists[0], final_a, champion >= 0 and champion != finalists[0])
	_flag(finalists[1], final_b, champion >= 0 and champion != finalists[1])
	_flag(champion, champ, false)

	_score("semi0", Vector2(left_a.x + FLAG_SIZE.x / 2.0, left_a.y + FLAG_SIZE.y + 15))
	_score("semi1", Vector2(right_a.x + FLAG_SIZE.x / 2.0, right_a.y + FLAG_SIZE.y + 15))
	var final_text := _result_text("final")
	GameState.draw_centered(self, _font, final_text if not final_text.is_empty() else "VS", cx, final_a.y + 18, 6, YELLOW, SHADOW)
	if champion >= 0:
		GameState.draw_centered(self, _font, "CAMPEON", cx, champ.y + FLAG_SIZE.y + 9, 5, YELLOW, SHADOW)

	_footer(size)


func _bracket_lines(a: Vector2, b: Vector2, target: Vector2, mirrored: bool) -> void:
	var edge_x := a.x + FLAG_SIZE.x if not mirrored else a.x
	var joint_x := edge_x + (8.0 if not mirrored else -8.0)
	var a_mid := a.y + FLAG_SIZE.y / 2.0
	var b_mid := b.y + FLAG_SIZE.y / 2.0
	var mid := floorf((a_mid + b_mid) / 2.0)
	var target_x := target.x if not mirrored else target.x + FLAG_SIZE.x
	draw_line(Vector2(edge_x, a_mid), Vector2(joint_x, a_mid), LINE)
	draw_line(Vector2(edge_x, b_mid), Vector2(joint_x, b_mid), LINE)
	draw_line(Vector2(joint_x, a_mid), Vector2(joint_x, b_mid), LINE)
	draw_line(Vector2(joint_x, mid), Vector2(joint_x, target.y + FLAG_SIZE.y / 2.0), LINE)
	draw_line(Vector2(joint_x, target.y + FLAG_SIZE.y / 2.0), Vector2(target_x, target.y + FLAG_SIZE.y / 2.0), LINE)


func _flag(team: int, point: Vector2, eliminated: bool) -> void:
	draw_rect(Rect2(point + Vector2(2, 2), FLAG_SIZE), Color(0, 0, 0, 0.3))
	if team < 0:
		draw_texture_rect(PLACEHOLDER, Rect2(point, FLAG_SIZE), false)
		return
	var data: Dictionary = GameState.TEAMS[team]
	var tint := Color(0.4, 0.4, 0.4) if eliminated else Color.WHITE
	draw_texture_rect(data["flag"], Rect2(point, FLAG_SIZE), false, tint)
	var is_player := team == GameState.player_team
	if is_player and not eliminated and int(_time * 3.0) % 3 != 0:
		draw_texture(FRAME, point - Vector2(2, 2))
	var name_color := YELLOW if is_player else INK
	if eliminated:
		name_color = Color(0.55, 0.55, 0.55)
	GameState.draw_centered(self, _font, data["name"], point.x + FLAG_SIZE.x / 2.0, point.y + FLAG_SIZE.y + 7, 4, name_color, SHADOW)


func _result_text(key: String) -> String:
	if not GameState.results.has(key):
		return ""
	var score: Array = GameState.results[key]
	return "%d - %d" % [int(score[0]), int(score[1])]


func _score(key: String, point: Vector2) -> void:
	var text := _result_text(key)
	if not text.is_empty():
		GameState.draw_centered(self, _font, text, point.x, point.y, 5, YELLOW, SHADOW)


func _footer(size: Vector2) -> void:
	var cx := floorf(size.x / 2.0)
	var player_name: String = GameState.TEAMS[GameState.player_team]["name"]
	var title := ""
	var action := ""
	match GameState.stage:
		GameState.Stage.SEMIS, GameState.Stage.FINAL:
			var rival: String = GameState.TEAMS[GameState.current_opponent()]["name"]
			title = "%s: %s VS %s" % [GameState.stage_name(), player_name, rival]
			action = "K/ENTER JUGAR - ESC ABANDONAR TORNEO"
		GameState.Stage.CHAMPION:
			title = "%s ES CAMPEON DEL TORNEO!" % player_name
			action = "K/ENTER VOLVER AL MENU"
		GameState.Stage.ELIMINATED:
			var champion_name: String = GameState.TEAMS[GameState.champion]["name"] if GameState.champion >= 0 else "-"
			title = "ELIMINADO - CAMPEON: %s" % champion_name
			action = "K/ENTER VOLVER AL MENU"
	draw_rect(Rect2(0, size.y - 22, size.x, 22), Color(0, 0, 0, 0.6))
	GameState.draw_centered(self, _font, title, cx, size.y - 12, 5, ORANGE)
	GameState.draw_centered(self, _font, action, cx, size.y - 3, 4, INK)
