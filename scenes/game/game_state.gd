extends Node
## Estado compartido entre escenas (autoload "GameState"): opciones guardadas,
## modo de juego, clubes y avance del torneo. No contiene reglas del partido.

enum Stage {SEMIS, FINAL, CHAMPION, ELIMINATED}
enum Mode {TOURNAMENT, VERSUS}
## Roles de las plantillas (assets/json/squads_liga1.json).
enum Role {GOALKEEPER, DEFENDER, MIDFIELDER, FORWARD}

const MAIN_MENU_SCENE := "res://scenes/ui/main_menu.tscn"
const OPTIONS_SCENE := "res://scenes/ui/options_menu.tscn"
const TEAM_SELECTION_SCENE := "res://scenes/ui/team_selection.tscn"
const TOURNAMENT_SCENE := "res://scenes/ui/tournament.tscn"
const MATCH_SCENE := "res://scenes/match/match.tscn"
const TRAINING_SCENE := "res://scenes/main.tscn"
const SETTINGS_PATH := "user://settings.cfg"
const SQUADS_PATH := "res://assets/json/squads_liga1.json"
const ROLE_NAMES: Array[String] = ["POR", "DEF", "MED", "DEL"]
## Formaciones de los 5 jugadores de campo (el arquero va aparte). Coordenadas
## normalizadas para el equipo que ataca hacia la derecha: x = 0 en la línea de su
## portería y 1 en el medio campo; y = 0 arriba y 1 abajo de la cancha.
const FORMATIONS: Dictionary = {
	"2-1-2": [Vector2(0.30, 0.28), Vector2(0.30, 0.72), Vector2(0.56, 0.50), Vector2(0.84, 0.30), Vector2(0.84, 0.70)],
	"2-2-1": [Vector2(0.30, 0.28), Vector2(0.30, 0.72), Vector2(0.58, 0.26), Vector2(0.58, 0.74), Vector2(0.86, 0.50)],
	"3-1-1": [Vector2(0.28, 0.18), Vector2(0.24, 0.50), Vector2(0.28, 0.82), Vector2(0.58, 0.50), Vector2(0.86, 0.50)],
	"1-2-2": [Vector2(0.26, 0.50), Vector2(0.54, 0.26), Vector2(0.54, 0.74), Vector2(0.84, 0.30), Vector2(0.84, 0.70)],
}
## Opción del jugador: 0 usa la formación propia de su club.
const FORMATION_CHOICES: Array[String] = ["DEL CLUB", "2-1-2", "2-2-1", "3-1-1", "1-2-2"]

const PIXEL_FONT: FontFile = preload("res://assets/fonts/Pixeled.ttf")
const TITLE_FONT: FontFile = preload("res://assets/fonts/Daydream.ttf")

## team_row y shirt_pattern corresponden a scenes/match/player_palette.gdshader.
const TEAMS: Array[Dictionary] = [
	{
		"name": "MELGAR", "full_name": "FBC MELGAR",
		"flag": preload("res://assets/art/ui/flags/flag-melgar.png"),
		"team_row": 9, "shirt_pattern": 1,
	},
	{
		"name": "ALIANZA", "full_name": "ALIANZA LIMA",
		"flag": preload("res://assets/art/ui/flags/flag-alianza.png"),
		"team_row": 10, "shirt_pattern": 2,
	},
	{
		"name": "CRISTAL", "full_name": "SPORTING CRISTAL",
		"flag": preload("res://assets/art/ui/flags/flag-cristal.png"),
		"team_row": 11, "shirt_pattern": 0,
	},
	{
		"name": "CIENCIANO", "full_name": "CIENCIANO",
		"flag": preload("res://assets/art/ui/flags/flag-cienciano.png"),
		"team_row": 12, "shirt_pattern": 0,
	},
]

const DIFFICULTIES: Array[CpuDifficulty] = [
	preload("res://scenes/characters/ai/easy.tres"),
	preload("res://scenes/characters/ai/normal.tres"),
	preload("res://scenes/characters/ai/hard.tres"),
]
const DIFFICULTY_NAMES: Array[String] = ["FACIL", "NORMAL", "DIFICIL"]
## Segundos de juego efectivo. Cero significa sin límite de tiempo.
const DURATIONS: Array[int] = [60, 120, 180, 0]
const GOAL_LIMITS: Array[int] = [1, 3, 5]

# Opciones (se guardan en user://settings.cfg).
var difficulty_index := 1
var duration_index := 1
var goals_index := 1
var fullscreen := false
var music_volume := 0.8
var sfx_volume := 0.8
var formation_index := 0

# Plantillas cargadas desde JSON: un Array de Dictionary por club (mismo orden que TEAMS).
var squads: Array = []

# Partida actual.
var mode := Mode.TOURNAMENT
## En versus, P2 controla este club en el lado derecho.
var versus_team := 1
var human_players := 1
var player_team := 0
var stage := Stage.SEMIS
## semis[0] siempre contiene al club del jugador en la primera posición.
var semis: Array = [[0, 1], [2, 3]]
var finalists: Array[int] = [-1, -1]
var champion := -1
## Resultados por llave: "semi0", "semi1" y "final" -> [goles_a, goles_b].
var results: Dictionary = {}

var _random := RandomNumberGenerator.new()
var _tournament_started := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_random.randomize()
	_load_squads()
	load_settings()
	apply_settings()


func _unhandled_input(event: InputEvent) -> void:
	# Alt+Enter o F11 alternan pantalla completa en cualquier escena.
	if event is InputEventKey and event.pressed and not event.echo:
		var key := event as InputEventKey
		if key.keycode == KEY_F11 or (key.keycode == KEY_ENTER and key.alt_pressed):
			fullscreen = not fullscreen
			apply_settings()
			save_settings()
			get_viewport().set_input_as_handled()


# --- Navegación -------------------------------------------------------------

func go_to(scene_path: String) -> void:
	# Ninguna pausa del partido debe sobrevivir al cambio de pantalla.
	get_tree().paused = false
	get_tree().change_scene_to_file.call_deferred(scene_path)


func quit_game() -> void:
	save_settings()
	get_tree().quit()


# --- Opciones ---------------------------------------------------------------

func get_difficulty() -> CpuDifficulty:
	return DIFFICULTIES[clampi(difficulty_index, 0, DIFFICULTIES.size() - 1)]


func get_match_duration() -> float:
	return float(DURATIONS[clampi(duration_index, 0, DURATIONS.size() - 1)])


func get_goals_to_win() -> int:
	return GOAL_LIMITS[clampi(goals_index, 0, GOAL_LIMITS.size() - 1)]


func duration_label() -> String:
	var seconds := DURATIONS[clampi(duration_index, 0, DURATIONS.size() - 1)]
	return "SIN LIMITE" if seconds <= 0 else "%d MIN" % (seconds / 60)


func apply_settings() -> void:
	var mode := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	if DisplayServer.get_name() != "headless" and DisplayServer.window_get_mode() != mode:
		DisplayServer.window_set_mode(mode)
	MusicPlayer.volume_db = _volume_to_db(music_volume)
	SoundPlayer.set_volume_db(_volume_to_db(sfx_volume))


func load_settings() -> void:
	var config := ConfigFile.new()
	if config.load(SETTINGS_PATH) != OK:
		return
	difficulty_index = clampi(int(config.get_value("game", "difficulty", difficulty_index)), 0, DIFFICULTIES.size() - 1)
	duration_index = clampi(int(config.get_value("game", "duration", duration_index)), 0, DURATIONS.size() - 1)
	goals_index = clampi(int(config.get_value("game", "goals", goals_index)), 0, GOAL_LIMITS.size() - 1)
	formation_index = clampi(int(config.get_value("game", "formation", formation_index)), 0, FORMATION_CHOICES.size() - 1)
	fullscreen = bool(config.get_value("video", "fullscreen", fullscreen))
	music_volume = clampf(float(config.get_value("audio", "music", music_volume)), 0.0, 1.0)
	sfx_volume = clampf(float(config.get_value("audio", "sfx", sfx_volume)), 0.0, 1.0)


func save_settings() -> void:
	var config := ConfigFile.new()
	config.set_value("game", "difficulty", difficulty_index)
	config.set_value("game", "duration", duration_index)
	config.set_value("game", "goals", goals_index)
	config.set_value("game", "formation", formation_index)
	config.set_value("video", "fullscreen", fullscreen)
	config.set_value("audio", "music", music_volume)
	config.set_value("audio", "sfx", sfx_volume)
	config.save(SETTINGS_PATH)


func _volume_to_db(volume: float) -> float:
	return -80.0 if volume <= 0.001 else linear_to_db(volume)


# --- Torneo -----------------------------------------------------------------

## Semifinal contra un rival al azar; la otra llave la juegan los dos restantes.
func start_tournament(team: int, players: int) -> void:
	mode = Mode.TOURNAMENT
	human_players = clampi(players, 1, 2)
	player_team = clampi(team, 0, TEAMS.size() - 1)
	var rivals: Array[int] = []
	for index in range(TEAMS.size()):
		if index != player_team:
			rivals.append(index)
	rivals.shuffle()
	semis = [[player_team, rivals[0]], [rivals[1], rivals[2]]]
	finalists = [-1, -1]
	champion = -1
	results.clear()
	stage = Stage.SEMIS
	_tournament_started = true


## Partido único P1 contra P2 (HU-13): cada uno dirige un club distinto.
func start_versus(p1_team: int, p2_team: int) -> void:
	mode = Mode.VERSUS
	human_players = 2
	player_team = clampi(p1_team, 0, TEAMS.size() - 1)
	versus_team = clampi(p2_team, 0, TEAMS.size() - 1)
	results.clear()
	_tournament_started = true


func is_versus() -> bool:
	return mode == Mode.VERSUS


func has_tournament() -> bool:
	return _tournament_started


## Garantiza un torneo válido si una escena se ejecuta directamente desde el editor.
func ensure_tournament() -> void:
	if not _tournament_started:
		start_tournament(player_team, human_players)


func current_opponent() -> int:
	ensure_tournament()
	if mode == Mode.VERSUS:
		return versus_team
	if stage == Stage.FINAL:
		return finalists[1]
	return int(semis[0][1])


func stage_name() -> String:
	match stage:
		Stage.SEMIS:
			return "SEMIFINAL"
		Stage.FINAL:
			return "FINAL"
		Stage.CHAMPION:
			return "CAMPEON"
	return "ELIMINADO"


## Registra el partido del jugador (siempre equipo 0) y simula las demás llaves.
func report_match(human_goals: int, rival_goals: int) -> void:
	ensure_tournament()
	if mode == Mode.VERSUS:
		results["versus"] = [human_goals, rival_goals]
		return
	var human_won := human_goals > rival_goals
	match stage:
		Stage.SEMIS:
			results["semi0"] = [human_goals, rival_goals]
			var other_winner := _simulate("semi1", int(semis[1][0]), int(semis[1][1]))
			if human_won:
				finalists = [player_team, other_winner]
				stage = Stage.FINAL
			else:
				finalists = [int(semis[0][1]), other_winner]
				champion = _simulate("final", finalists[0], finalists[1])
				stage = Stage.ELIMINATED
		Stage.FINAL:
			results["final"] = [human_goals, rival_goals]
			champion = player_team if human_won else finalists[1]
			stage = Stage.CHAMPION if human_won else Stage.ELIMINATED


func abandon_tournament() -> void:
	_tournament_started = false
	results.clear()


func _simulate(key: String, team_a: int, team_b: int) -> int:
	var winner_goals := _random.randi_range(1, maxi(get_goals_to_win(), 1))
	var loser_goals := _random.randi_range(0, winner_goals - 1)
	var a_wins := _random.randf() < 0.5
	results[key] = [winner_goals, loser_goals] if a_wins else [loser_goals, winner_goals]
	return team_a if a_wins else team_b


# --- Plantillas y formaciones (HU-19, HU-22) ---------------------------------

func _load_squads() -> void:
	squads.clear()
	var text := FileAccess.get_file_as_string(SQUADS_PATH)
	var data: Variant = JSON.parse_string(text)
	var by_club: Dictionary = {}
	if data is Array:
		for entry: Variant in data:
			if entry is Dictionary and entry.has("club"):
				by_club[str(entry["club"])] = entry
	else:
		push_error("No se pudo leer %s" % SQUADS_PATH)
	for team in TEAMS:
		var entry: Dictionary = by_club.get(team["name"], {})
		squads.append(_sanitize_squad(entry))


## Garantiza 1 arquero + 5 de campo aunque el JSON esté incompleto.
func _sanitize_squad(entry: Dictionary) -> Dictionary:
	var players: Array[Dictionary] = []
	for raw: Variant in entry.get("players", []):
		if raw is Dictionary:
			players.append({
				"name": str(raw.get("name", "JUGADOR")).to_upper(),
				"skin": clampi(int(raw.get("skin", 0)), 0, 2),
				"role": clampi(int(raw.get("role", Role.MIDFIELDER)), 0, 3),
				"speed": clampf(float(raw.get("speed", 80)), 50.0, 100.0),
				"power": clampf(float(raw.get("power", 170)), 80.0, 200.0),
			})
	var goalkeepers := players.filter(func(p: Dictionary) -> bool: return p["role"] == Role.GOALKEEPER)
	var field := players.filter(func(p: Dictionary) -> bool: return p["role"] != Role.GOALKEEPER)
	field.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["role"] < b["role"])
	if goalkeepers.is_empty():
		goalkeepers.append({"name": "ARQUERO", "skin": 0, "role": Role.GOALKEEPER, "speed": 76.0, "power": 100.0})
	while field.size() < 5:
		field.append({"name": "JUGADOR %d" % (field.size() + 2), "skin": 0, "role": Role.MIDFIELDER, "speed": 80.0, "power": 170.0})
	var formation := str(entry.get("formation", "2-1-2"))
	if not FORMATIONS.has(formation):
		formation = "2-1-2"
	return {"goalkeeper": goalkeepers[0], "field": field.slice(0, 5), "formation": formation}


func get_squad(team: int) -> Dictionary:
	return squads[clampi(team, 0, squads.size() - 1)]


## Los clubes de la CPU usan su formación; el jugador puede elegir otra en Opciones.
func get_formation(team: int, controlled_by_human: bool) -> String:
	if controlled_by_human and formation_index > 0:
		return FORMATION_CHOICES[formation_index]
	return str(get_squad(team)["formation"])


# --- Utilidades de dibujo ---------------------------------------------------

## Copia nítida de una fuente pixel art, sin suavizado ni posiciones subpíxel.
static func make_sharp_font(source: FontFile) -> FontFile:
	var font := source.duplicate() as FontFile
	font.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	font.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	font.hinting = TextServer.HINTING_NONE
	font.oversampling = 1.0
	return font


static func draw_centered(canvas: CanvasItem, font: Font, text: String, center_x: float, baseline: float, size: int, color: Color, shadow := Color(0, 0, 0, 0)) -> void:
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var point := Vector2(floorf(center_x - width / 2.0), floorf(baseline))
	if shadow.a > 0.0:
		canvas.draw_string(font, point + Vector2(1, 1), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, shadow)
	canvas.draw_string(font, point, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
