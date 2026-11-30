class_name HumanControl
extends Node
## HU-12: un humano dirige a todo su equipo controlando a un jugador a la vez.
## El resto lo maneja la CPU con el árbol de decisión.
## - Al recibir un pase, o si un compañero recupera el balón, pasa a controlarlo.
## - Con el balón libre o en poder del rival, cambia al compañero más cercano.
## - Sin balón, el botón de PASE cambia manualmente al más cercano al balón.
## Los arqueros siempre son de la CPU.

const SWITCH_MARGIN := 18.0
const SWITCH_COOLDOWN := 0.4

var scheme: Player.ControlScheme = Player.ControlScheme.P1
var team: MatchTeam
var controller: MatchController
var controlled: Player
## Modo cooperativo: el otro humano del mismo equipo.
var partner: HumanControl

var _cooldown := 0.0


func setup(control_scheme: Player.ControlScheme, owner_team: MatchTeam, match_controller: MatchController, first_player: Player) -> void:
	scheme = control_scheme
	team = owner_team
	controller = match_controller
	take_control(first_player)


func _physics_process(delta: float) -> void:
	if team == null or not is_instance_valid(controller) or not is_instance_valid(team.ball):
		return
	if controller.state not in [MatchController.State.KICKOFF, MatchController.State.PLAYING]:
		return
	_cooldown = maxf(_cooldown - delta, 0.0)
	if is_instance_valid(controlled) and (controlled.has_ball() or controlled.state != Player.State.MOVING):
		return
	var ball := team.ball

	# Un compañero CPU tiene el balón: el humano lo toma (salvo el arquero).
	if ball.state == SoccerBall.State.CARRIED and ball.carrier is Player:
		var carrier := ball.carrier as Player
		if carrier.team_id == team.team_id and carrier != controlled and _can_take(carrier):
			take_control(carrier)
		return

	# Pase en camino: controlar al receptor para que pueda ir a buscarlo.
	if is_instance_valid(team.pass_target) and team.pass_target != controlled and _can_take(team.pass_target):
		take_control(team.pass_target)
		return

	var nearest := _nearest_to_ball()
	if KeyUtils.is_action_just_pressed(scheme, KeyUtils.Action.PASS):
		if is_instance_valid(nearest) and nearest != controlled:
			take_control(nearest)
		return
	if _cooldown > 0.0 or not is_instance_valid(nearest) or nearest == controlled:
		return
	var current := controlled.global_position.distance_to(ball.global_position) if is_instance_valid(controlled) else INF
	if nearest.global_position.distance_to(ball.global_position) + SWITCH_MARGIN < current:
		take_control(nearest)


func take_control(player: Player) -> void:
	if not is_instance_valid(player) or player == controlled:
		return
	if is_instance_valid(controlled):
		controlled.control_scheme = Player.ControlScheme.CPU
		controlled.reset_cpu_controllers()
	controlled = player
	controlled.control_scheme = scheme
	controlled.reset_cpu_controllers()
	_cooldown = SWITCH_COOLDOWN


func _can_take(player: Player) -> bool:
	if player.is_goalkeeper or player.team_id != team.team_id:
		return false
	return partner == null or partner.controlled != player


func _nearest_to_ball() -> Player:
	var best: Player
	var best_distance := INF
	for player in team.field_players:
		if not _can_take(player) and player != controlled:
			continue
		var distance := player.global_position.distance_to(team.ball.global_position)
		if distance < best_distance:
			best_distance = distance
			best = player
	return best
