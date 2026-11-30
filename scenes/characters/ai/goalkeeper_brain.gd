class_name GoalkeeperBrain
extends Node
## HU-23: arquero controlado siempre por la CPU.
## - CUBRIR: se mueve sobre la línea de gol siguiendo al balón. Si viene un tiro,
##   calcula por dónde cruzará la línea y se coloca ahí para atajarlo.
## - ATAJAR: si un tiro pasa a su alcance, se queda con el balón.
## - SALIR: si el balón queda libre dentro de su área, sale a recogerlo; si un
##   rival entra conduciendo, sale a quitárselo con una entrada.
## - SACAR: con el balón en las manos espera un momento y pasa al compañero más
##   libre; si nadie está libre, despeja en largo.
## La dificultad cambia su tiempo de reacción y su error de colocación.

enum Action {GUARD, RUSH, DISTRIBUTE}

const ACTION_NAMES: Array[String] = ["CUBRIR", "SALIR", "SACAR"]
const AREA_DEPTH := 64.0
const AREA_HALF_HEIGHT := 72.0
const LINE_OFFSET := 12.0
const HOLD_TIME := 0.7
## El arquero reacciona más rápido que el resto, pero sigue dependiendo del nivel.
const MAX_REACTION := 0.3
## Alcance de la atajada según la dificultad: menor error = más alcance.
const SAVE_REACH_MIN := 12.0
const SAVE_REACH_BONUS := 7.0
const MIN_TACKLE_DISTANCE := 12.0

var player: Player
var team: MatchTeam
var action := Action.GUARD
var destination := Vector2.ZERO

var _decision_left := 0.0
var _hold_time := 0.0
var _random := RandomNumberGenerator.new()


func setup(owner_player: Player, owner_team: MatchTeam) -> void:
	player = owner_player
	team = owner_team
	_random.randomize()
	var line_x := team.own_goal.x + team.direction * 4.0
	var far_x := team.own_goal.x + team.direction * AREA_DEPTH
	player.movement_bounds = Rect2(
		Vector2(minf(line_x, far_x), team.own_goal.y - AREA_HALF_HEIGHT),
		Vector2(absf(far_x - line_x), AREA_HALF_HEIGHT * 2.0))
	player.ball_interaction.shot_power = 230.0
	destination = team.kickoff_position(player)
	team.ball.kicked.connect(_on_ball_kicked)


func reset() -> void:
	action = Action.GUARD
	_decision_left = 0.0
	_hold_time = 0.0


func action_name() -> String:
	return ACTION_NAMES[action]


func think(delta: float) -> void:
	if not is_instance_valid(player) or team == null or not is_instance_valid(team.ball):
		return
	if player.has_ball():
		action = Action.DISTRIBUTE
		_hold_time += delta
		if _hold_time >= HOLD_TIME and player.ball_interaction.action_state == PlayerBallInteraction.ActionState.IDLE:
			_distribute()
		return
	_hold_time = 0.0
	var profile := player.cpu_movement.difficulty if player.cpu_movement.difficulty != null else CpuMovement.DEFAULT_DIFFICULTY
	_try_save(profile)
	if action == Action.RUSH:
		_consider_tackle()
	_decision_left -= delta
	if _decision_left > 0.0:
		return
	_decision_left = clampf(profile.decision_interval, 0.04, MAX_REACTION)
	if _should_rush():
		action = Action.RUSH
	else:
		action = Action.GUARD
		destination = _guard_position(profile)


func get_velocity(delta: float) -> Vector2:
	if not is_instance_valid(player) or team == null:
		return Vector2.ZERO
	var position := player.global_position
	var bounds := player.movement_bounds
	match action:
		Action.RUSH:
			var interceptor := player.cpu_interceptor
			if interceptor.update(position, player.speed, delta, bounds):
				return interceptor.get_velocity(position, player.speed, delta, bounds)
			return player.cpu_movement.get_arrival_velocity(position, team.ball.global_position, player.speed, delta, bounds, 0.0, 6.0)
		Action.GUARD:
			return player.cpu_movement.get_arrival_velocity(position, destination, player.speed, delta, bounds, 0.0, 10.0)
	return Vector2.ZERO


func _try_save(profile: CpuDifficulty) -> void:
	var ball := team.ball
	if ball.state == SoccerBall.State.CARRIED or player.state != Player.State.MOVING:
		return
	# Solo balones que vienen hacia nuestra portería (o casi quietos en el área).
	if ball.velocity.x * team.direction > 10.0:
		return
	var precision := 1.0 - clampf(profile.target_error / 12.0, 0.0, 1.0)
	ball.try_save(player, SAVE_REACH_MIN + SAVE_REACH_BONUS * precision)


func _consider_tackle() -> void:
	var tackle := player.ball_tackle
	if not team.opponent_has_ball() or not is_instance_valid(tackle) or not tackle.can_start():
		return
	var distance := player.global_position.distance_to(team.ball.global_position)
	if distance >= MIN_TACKLE_DISTANCE and distance <= tackle.approach_distance:
		player.start_tackle(team.ball.global_position - player.global_position)


func _on_ball_kicked(kind: String) -> void:
	# Un tiro acorta el tiempo hasta la próxima decisión: reacción del arquero.
	if kind == "shot" and is_instance_valid(player):
		var profile := player.cpu_movement.difficulty if player.cpu_movement.difficulty != null else CpuMovement.DEFAULT_DIFFICULTY
		_decision_left = minf(_decision_left, profile.decision_interval * 0.5)


func _should_rush() -> bool:
	var ball := team.ball
	var area := player.movement_bounds.grow(6.0)
	if ball.state == SoccerBall.State.CARRIED:
		# Achique: un rival conduce dentro del área.
		return team.opponent_has_ball() and area.has_point(ball.global_position)
	if not area.has_point(ball.global_position):
		return false
	# Solo sale si llega antes que cualquier rival.
	var my_distance := player.global_position.distance_to(ball.global_position)
	for rival in team.opponents.all_players():
		if rival.global_position.distance_to(ball.global_position) < my_distance * 0.8:
			return false
	return true


func _guard_position(profile: CpuDifficulty) -> Vector2:
	var ball := team.ball
	var line_x := team.own_goal.x + team.direction * LINE_OFFSET
	var target_y := team.own_goal.y + (ball.global_position.y - team.own_goal.y) * 0.4
	# TIRO EN CAMINO: proyectar la trayectoria hasta la línea del arquero.
	var approaching := ball.velocity.x * team.direction < -20.0
	if ball.state != SoccerBall.State.CARRIED and approaching:
		var time_to_line := (ball.global_position.x - line_x) / -ball.velocity.x
		if time_to_line >= 0.0 and time_to_line < 2.0:
			target_y = ball.global_position.y + ball.velocity.y * time_to_line
	target_y += _random.randf_range(-1.0, 1.0) * profile.target_error
	var reach := team.goal_half_width - 4.0
	target_y = clampf(target_y, team.own_goal.y - reach, team.own_goal.y + reach)
	return Vector2(line_x, target_y)


func _distribute() -> void:
	var interaction := player.ball_interaction
	var best: Player
	var best_space := 24.0
	for mate in team.field_players:
		if not interaction.is_valid_receiver(mate):
			continue
		var space := INF
		for rival in team.opponents.all_players():
			space = minf(space, rival.global_position.distance_to(mate.global_position))
		if space > best_space:
			best_space = space
			best = mate
	if is_instance_valid(best) and interaction.request_pass(best):
		return
	# Despeje largo hacia el lado con menos rivales.
	var side := 1.0 if _rivals_on_side(-1.0) > _rivals_on_side(1.0) else -1.0
	interaction.request_shot(Vector2(team.direction, side * 0.45), 0.8)


func _rivals_on_side(side: float) -> int:
	var count := 0
	for rival in team.opponents.all_players():
		if (rival.global_position.y - team.own_goal.y) * side > 0.0:
			count += 1
	return count
