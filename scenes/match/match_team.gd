class_name MatchTeam
extends RefCounted
## Datos compartidos de un equipo durante el partido 6v6: lado de ataque,
## porterías, formación y roles colectivos (quién va al balón, quién marca).
## Los cerebros de la CPU consultan esta información; no mueve a nadie.

const PITCH := Rect2(78, 52, 694, 282)
const HALF_X := 425.0
## Tiempo que un pase reserva el balón para su receptor.
const PASS_RESERVATION := 1.6
## Margen para no intercambiar continuamente quién va al balón.
const SWITCH_MARGIN := 14.0

var team_id := 0
## +1 si ataca hacia la derecha, -1 si ataca hacia la izquierda.
var direction := 1
var own_goal := Vector2.ZERO
var target_goal := Vector2.ZERO
var goal_half_width := 32.0
var goalkeeper: Player
var field_players: Array[Player] = []
## Posición de formación normalizada de cada jugador de campo.
var slots: Dictionary = {}
var formation_name := "2-1-2"
var ball: SoccerBall
var opponents: MatchTeam

## Pase en curso: el receptor elegido tiene prioridad para ir a buscarlo.
var pass_target: Player
var _pass_time_left := 0.0
## Tras soltar el balón, el pasador no lo persigue durante un momento.
var _recovery: Dictionary = {}
var _chaser: Player
var _marker: Player
var _cover: Player


func all_players() -> Array[Player]:
	var result: Array[Player] = field_players.duplicate()
	if is_instance_valid(goalkeeper):
		result.append(goalkeeper)
	return result


func connect_events() -> void:
	for player in all_players():
		if not player.ball_interaction.action_released.is_connected(_on_action_released):
			player.ball_interaction.action_released.connect(_on_action_released.bind(player))


## Se llama una vez por paso de física desde la sesión del partido.
func update(delta: float) -> void:
	_pass_time_left = maxf(_pass_time_left - delta, 0.0)
	if _pass_time_left <= 0.0 or not is_instance_valid(ball) or ball.state == SoccerBall.State.CARRIED:
		pass_target = null
	for player: Player in _recovery.keys():
		_recovery[player] = float(_recovery[player]) - delta
		if _recovery[player] <= 0.0:
			_recovery.erase(player)
	_update_roles()


func reset() -> void:
	pass_target = null
	_pass_time_left = 0.0
	_recovery.clear()
	_chaser = null
	_marker = null
	_cover = null


func is_recovering(player: Player) -> bool:
	return _recovery.has(player)


func has_ball() -> bool:
	return is_instance_valid(ball) and ball.state == SoccerBall.State.CARRIED and ball.carrier is Player and (ball.carrier as Player).team_id == team_id


func opponent_has_ball() -> bool:
	return is_instance_valid(ball) and ball.state == SoccerBall.State.CARRIED and ball.carrier is Player and (ball.carrier as Player).team_id != team_id


func chaser() -> Player:
	return _chaser


func marker() -> Player:
	return _marker


func cover() -> Player:
	return _cover


## Avance del balón hacia la portería rival: 0 en nuestra línea de gol, 1 en la rival.
func ball_progress() -> float:
	if not is_instance_valid(ball):
		return 0.5
	return clampf((ball.global_position.x - own_goal.x) * direction / PITCH.size.x, 0.0, 1.0)


## FORMACIÓN DINÁMICA: el bloque avanza con el balón y se estira al atacar.
func formation_position(player: Player, attacking: bool) -> Vector2:
	var slot: Vector2 = slots.get(player, Vector2(0.5, 0.5))
	var stretch := 0.8 + ball_progress() * 0.8 + (0.3 if attacking else 0.0)
	var x := own_goal.x + slot.x * absf(HALF_X - own_goal.x) * stretch * direction
	var ball_y := ball.global_position.y if is_instance_valid(ball) else PITCH.get_center().y
	var y := PITCH.position.y + slot.y * PITCH.size.y + (ball_y - PITCH.get_center().y) * 0.3
	# Los delanteros no se quedan detrás de la línea del balón al atacar.
	if attacking and slot.x > 0.7 and is_instance_valid(ball):
		x = own_goal.x + maxf((x - own_goal.x) * direction, (ball.global_position.x - own_goal.x) * direction + 30.0) * direction
	return Vector2(x, y).clamp(PITCH.position + Vector2(8, 8), PITCH.end - Vector2(8, 8))


## Kickoff: cada jugador vuelve a su casilla en su propio campo.
func kickoff_position(player: Player) -> Vector2:
	if player == goalkeeper:
		return own_goal + Vector2(direction * 14.0, 0.0)
	var slot: Vector2 = slots.get(player, Vector2(0.5, 0.5))
	var x := own_goal.x + slot.x * absf(HALF_X - own_goal.x) * 0.95 * direction
	var y := PITCH.position.y + slot.y * PITCH.size.y
	return Vector2(x, y)


func _update_roles() -> void:
	if not is_instance_valid(ball):
		return
	var ball_position := ball.global_position
	# Los roles son para la CPU: el humano decide por su cuenta y su cambio
	# automático de jugador (HumanControl) ya lo acerca al balón.
	var cpu_players: Array[Player] = []
	for player in field_players:
		if player.control_scheme == Player.ControlScheme.CPU:
			cpu_players.append(player)
	# CHASER: el jugador de campo de la CPU más cercano al balón libre.
	var best := _nearest(cpu_players, ball_position, null)
	if is_instance_valid(_chaser) and is_instance_valid(best) and best != _chaser and not is_recovering(_chaser):
		if _chaser.global_position.distance_to(ball_position) <= best.global_position.distance_to(ball_position) + SWITCH_MARGIN:
			best = _chaser
	_chaser = best
	_marker = null
	_cover = null
	if not opponent_has_ball():
		return
	var carrier := ball.carrier as Player
	# MARCADOR: el más cercano al portador rival. COBERTURA: el siguiente más
	# cercano a la línea entre el portador y nuestra portería.
	_marker = _nearest(cpu_players, carrier.global_position, null)
	var guard_point := carrier.global_position.lerp(own_goal, 0.45)
	_cover = _nearest(cpu_players, guard_point, _marker)


func _nearest(candidates: Array[Player], point: Vector2, excluded: Player) -> Player:
	var result: Player
	var best_distance := INF
	for player in candidates:
		if not is_instance_valid(player) or player == excluded or is_recovering(player):
			continue
		if player.state == Player.State.RECOVERING:
			continue
		var distance := player.global_position.distance_to(point)
		if distance < best_distance:
			best_distance = distance
			result = player
	return result


func _on_action_released(kind: String, receiver: Player, passer: Player) -> void:
	_recovery[passer] = 0.8 if kind == "pass" else 0.5
	if kind == "pass" and is_instance_valid(receiver) and receiver.team_id == team_id:
		pass_target = receiver
		_pass_time_left = PASS_RESERVATION
