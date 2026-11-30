extends Node2D
## Partido 6v6 (HU-22). Crea los dos equipos a partir de las plantillas (HU-19),
## los coloca según su formación, asigna los cerebros de la CPU (HU-14, HU-23)
## y el control humano según el modo: 1 jugador (HU-12), cooperativo o P1 contra
## P2 (HU-13). El controlador mantiene marcador, reloj, pausas y saques.

const PLAYER_SCENE: PackedScene = preload("res://scenes/characters/player.tscn")
const INDICATOR_SCRIPT: Script = preload("res://scenes/match/match_player_indicator.gd")
const PLAYER_SHADOW: Texture2D = preload("res://assets/art/characters/player-shadow.png")
const PALETTE_SHADER: Shader = preload("res://scenes/match/player_palette.gdshader")
const TEAM_PALETTE: Texture2D = preload("res://assets/art/palettes/teams-color-palette.png")
const SKIN_PALETTE: Texture2D = preload("res://assets/art/palettes/skin-colors-palette.png")
const TEAMMATE_DIFFICULTY: CpuDifficulty = preload("res://scenes/characters/ai/normal.tres")
## Velocidad y potencia de las plantillas se escalan respecto a estos valores base.
const BASE_SPEED := 120.0
const BASE_SPEED_STAT := 80.0
const BASE_SHOT_POWER := 200.0
const BASE_POWER_STAT := 170.0
## Pausa mínima antes de aceptar "continuar", para no saltar el resultado sin verlo.
const RESULT_INPUT_DELAY := 0.8

@export var controller: MatchController

@onready var ball: SoccerBall = $Ball
# ponytail: preload no depende de global_script_class_cache (se desincroniza y rompe el parser).
const MatchHudScript := preload("res://scenes/match/match_hud.gd")
@onready var hud: MatchHudScript = $Overlay/Hud
@onready var left_goal: SoccerGoal = $LeftGoal
@onready var right_goal: SoccerGoal = $RightGoal

var teams: Array[MatchTeam] = []
var humans: Array[HumanControl] = []
var _finished_time := 0.0
var _leaving := false


func _ready() -> void:
	GameState.ensure_tournament()
	var left_club := GameState.player_team
	var right_club := GameState.current_opponent()
	var versus := GameState.is_versus()
	var coop := not versus and GameState.human_players == 2

	var left := _build_team(0, left_club, 1, left_goal, right_goal, true)
	var right := _build_team(1, right_club, -1, right_goal, left_goal, versus)
	left.opponents = right
	right.opponents = left
	teams = [left, right]

	# Dificultad: el club rival de la CPU usa la elegida en Opciones; los
	# compañeros de un humano juegan en normal para no decidir el partido solos.
	for player in right.all_players():
		player.cpu_movement.difficulty = TEAMMATE_DIFFICULTY if versus else GameState.get_difficulty()
	for player in left.all_players():
		player.cpu_movement.difficulty = TEAMMATE_DIFFICULTY

	var everyone: Array[Player] = []
	everyone.append_array(left.all_players())
	everyone.append_array(right.all_players())
	for team in teams:
		team.connect_events()

	_add_human(Player.ControlScheme.P1, left, left.field_players.back())
	if coop:
		_add_human(Player.ControlScheme.P2, left, left.field_players[left.field_players.size() - 2])
		humans[0].partner = humans[1]
		humans[1].partner = humans[0]
	elif versus:
		_add_human(Player.ControlScheme.P2, right, right.field_players.back())

	hud.human_team_name = GameState.TEAMS[left_club]["name"]
	hud.cpu_team_name = GameState.TEAMS[right_club]["name"]
	hud.human_flag = GameState.TEAMS[left_club]["flag"]
	hud.cpu_flag = GameState.TEAMS[right_club]["flag"]

	controller.goals_to_win = GameState.get_goals_to_win()
	controller.match_duration = GameState.get_match_duration()
	controller.state_changed.connect(_on_state_changed)
	controller.register_players(everyone)


func _physics_process(delta: float) -> void:
	for team in teams:
		team.update(delta)


func _exit_tree() -> void:
	# Romper la referencia mutua entre equipos (RefCounted) al salir del partido.
	for team in teams:
		team.opponents = null


func _process(delta: float) -> void:
	if controller.state == MatchController.State.FINISHED:
		_finished_time += delta
	else:
		_finished_time = 0.0


func _unhandled_input(event: InputEvent) -> void:
	if _leaving or not is_instance_valid(controller):
		return
	if controller.state != MatchController.State.FINISHED or _finished_time < RESULT_INPUT_DELAY:
		return
	if MenuInput.read(event) == MenuInput.Command.ACCEPT:
		_leaving = true
		SoundPlayer.play(SoundPlayer.Sound.UI_SELECT)
		GameState.report_match(controller.scores[0], controller.scores[1])
		if GameState.is_versus():
			GameState.go_to(GameState.MAIN_MENU_SCENE)
		else:
			GameState.go_to(GameState.TOURNAMENT_SCENE)
		get_viewport().set_input_as_handled()


func restart_match() -> void:
	controller.start_match()


func _on_state_changed(new_state: MatchController.State) -> void:
	if new_state in [MatchController.State.KICKOFF, MatchController.State.GOAL]:
		for team in teams:
			team.reset()


func _add_human(scheme: Player.ControlScheme, team: MatchTeam, first_player: Player) -> void:
	var human := HumanControl.new()
	human.name = "Human%s" % ("P1" if scheme == Player.ControlScheme.P1 else "P2")
	add_child(human)
	human.setup(scheme, team, controller, first_player)
	humans.append(human)


func _build_team(team_id: int, club: int, direction: int, own_goal: SoccerGoal, target_goal: SoccerGoal, human_side: bool) -> MatchTeam:
	var team := MatchTeam.new()
	team.team_id = team_id
	team.direction = direction
	team.own_goal = own_goal.global_position
	team.target_goal = target_goal.global_position
	team.goal_half_width = own_goal.goal_width / 2.0
	team.ball = ball
	team.formation_name = GameState.get_formation(club, human_side)

	var squad := GameState.get_squad(club)
	var club_data: Dictionary = GameState.TEAMS[club]
	var slots: Array = GameState.FORMATIONS[team.formation_name]
	var field: Array = squad["field"]
	# Los jugadores ya vienen ordenados por rol (DEF, MED, DEL) y las casillas
	# de la formación de atrás hacia adelante: se emparejan en ese orden.
	for index in range(field.size()):
		var player := _spawn_player(field[index], team, club_data, false)
		team.field_players.append(player)
		team.slots[player] = slots[index]
	team.goalkeeper = _spawn_player(squad["goalkeeper"], team, club_data, true)

	for player in team.all_players():
		player.global_position = team.kickoff_position(player)
		player.heading = Vector2.RIGHT if direction > 0 else Vector2.LEFT
		var brain: Node = GoalkeeperBrain.new() if player.is_goalkeeper else CpuDecisionBrain.new()
		brain.name = "Brain"
		player.add_child(brain)
		brain.setup(player, team)
		player.brain = brain
		player.flip_sprite()
	return team


func _spawn_player(data: Dictionary, team: MatchTeam, club_data: Dictionary, goalkeeper: bool) -> Player:
	var player := PLAYER_SCENE.instantiate() as Player
	player.name = "%s_%s" % ["L" if team.team_id == 0 else "R", str(data["name"]).replace(".", "").replace(" ", "_")]
	player.team_id = team.team_id
	player.display_name = str(data["name"])
	player.control_scheme = Player.ControlScheme.CPU
	player.is_goalkeeper = goalkeeper
	player.speed = BASE_SPEED * float(data["speed"]) / BASE_SPEED_STAT

	var indicator := player.get_node("BallIndicator")
	indicator.set_script(INDICATOR_SCRIPT)
	var shadow := Sprite2D.new()
	shadow.name = "PlayerShadow"
	shadow.texture = PLAYER_SHADOW
	shadow.position = Vector2(0, -7)
	shadow.z_index = -1
	player.add_child(shadow)
	var tackle := PlayerBallTackle.new()
	tackle.name = "PlayerBallTackle"
	tackle.enabled = true
	tackle.ball = ball
	player.add_child(tackle)

	var interaction := player.get_node("BallInteraction") as PlayerBallInteraction
	interaction.ball = ball
	interaction.shot_power = BASE_SHOT_POWER * float(data["power"]) / BASE_POWER_STAT
	var interceptor := player.get_node("CpuBallInterceptor") as CpuBallInterceptor
	interceptor.ball = ball
	interceptor.enabled = true

	var material := ShaderMaterial.new()
	material.shader = PALETTE_SHADER
	material.set_shader_parameter("team_palette", TEAM_PALETTE)
	material.set_shader_parameter("skin_palette", SKIN_PALETTE)
	material.set_shader_parameter("team_row", int(club_data["team_row"]))
	material.set_shader_parameter("shirt_pattern", int(club_data["shirt_pattern"]))
	material.set_shader_parameter("skin_row", int(data["skin"]))
	(player.get_node("playerSprite") as Sprite2D).material = material
	add_child(player)
	return player
