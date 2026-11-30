class_name CpuDecisionBrain
extends Node
## HU-14: IA de los jugadores de campo con un ÁRBOL DE DECISIÓN binario.
##
## Cada cierto tiempo (según la dificultad) se recorre el árbol desde la raíz.
## Cada nodo interno es una pregunta de sí/no y cada hoja es una acción:
##
##   ¿Tengo el balón?
##   ├─ SÍ: ¿Acabo de recibirlo?
##   │      ├─ SÍ: CONDUCIR
##   │      └─ NO: ¿Tengo tiro claro a portería?
##   │             ├─ SÍ: TIRAR
##   │             └─ NO: ¿Hay un compañero adelantado y libre?
##   │                    ├─ SÍ: PASE ADELANTE
##   │                    └─ NO: ¿Tengo un rival encima?
##   │                           ├─ SÍ: ¿Hay un pase seguro?
##   │                           │      ├─ SÍ: PASE SEGURO
##   │                           │      └─ NO: CONDUCIR
##   │                           └─ NO: CONDUCIR
##   └─ NO: ¿Mi equipo tiene el balón?
##          ├─ SÍ: APOYAR (ocupar espacio en ataque)
##          └─ NO: ¿El balón está libre?
##                 ├─ SÍ: ¿El pase va dirigido a mí?
##                 │      ├─ SÍ: RECIBIR
##                 │      └─ NO: ¿Soy el más cercano al balón?
##                 │             ├─ SÍ: IR AL BALÓN
##                 │             └─ NO: MANTENER FORMACIÓN
##                 └─ NO: ¿Soy el marcador del portador?
##                        ├─ SÍ: PRESIONAR (y entrar)
##                        └─ NO: ¿Soy la cobertura?
##                               ├─ SÍ: CUBRIR
##                               └─ NO: MANTENER FORMACIÓN
##
## La dificultad cambia el tiempo de reacción, la anticipación y la puntería,
## nunca la velocidad del jugador.

enum Action {DRIBBLE, SHOOT, PASS_FORWARD, PASS_SAFE, SUPPORT, RECEIVE, CHASE_BALL, HOLD_SHAPE, PRESS, COVER}

const ACTION_NAMES: Array[String] = [
	"CONDUCIR", "TIRAR", "PASE ADELANTE", "PASE SEGURO", "APOYAR",
	"RECIBIR", "IR AL BALON", "FORMACION", "PRESIONAR", "CUBRIR",
]
const SHOT_RANGE := 180.0
const MIN_POSSESSION := 0.35
const PRESSURE_DISTANCE := 26.0
const LANE_CLEARANCE := 12.0
const MIN_PASS_PROGRESS := 36.0
const MARKING_DISTANCE := 20.0
## La entrada necesita recorrido: desde más cerca se pasaría de largo el balón.
const MIN_TACKLE_DISTANCE := 12.0
const COVER_DISTANCE := 80.0


## Nodo del árbol: pregunta (método de este script) con ramas sí/no, u hoja con acción.
class DecisionNode:
	var question: StringName
	var yes: DecisionNode
	var no: DecisionNode
	var action := -1

	static func ask(text: StringName, yes_branch: DecisionNode, no_branch: DecisionNode) -> DecisionNode:
		var node := DecisionNode.new()
		node.question = text
		node.yes = yes_branch
		node.no = no_branch
		return node

	static func leaf(result: int) -> DecisionNode:
		var node := DecisionNode.new()
		node.action = result
		return node

	func decide(brain: Object) -> int:
		if action >= 0:
			return action
		return (yes if brain.call(question) else no).decide(brain)


static var _tree: DecisionNode

var player: Player
var team: MatchTeam
var action := Action.HOLD_SHAPE
var destination := Vector2.ZERO

var _decision_left := 0.0
var _possession_time := 0.0
var _had_ball := false
var _seen_carrier: Node2D
var _tackle_reaction := 0.0
var _pass_receiver: Player
var _shot_target := Vector2.ZERO
var _random := RandomNumberGenerator.new()


static func get_tree_root() -> DecisionNode:
	if _tree == null:
		var with_ball := _ask(&"q_just_received", _leaf(Action.DRIBBLE),
			_ask(&"q_clear_shot", _leaf(Action.SHOOT),
				_ask(&"q_forward_pass", _leaf(Action.PASS_FORWARD),
					_ask(&"q_under_pressure",
						_ask(&"q_safe_pass", _leaf(Action.PASS_SAFE), _leaf(Action.DRIBBLE)),
						_leaf(Action.DRIBBLE)))))
		var loose_ball := _ask(&"q_pass_for_me", _leaf(Action.RECEIVE),
			_ask(&"q_nearest_to_ball", _leaf(Action.CHASE_BALL), _leaf(Action.HOLD_SHAPE)))
		var defending := _ask(&"q_is_marker", _leaf(Action.PRESS),
			_ask(&"q_is_cover", _leaf(Action.COVER), _leaf(Action.HOLD_SHAPE)))
		var without_ball := _ask(&"q_team_has_ball", _leaf(Action.SUPPORT),
			_ask(&"q_ball_loose", loose_ball, defending))
		_tree = _ask(&"q_has_ball", with_ball, without_ball)
	return _tree


static func _ask(question: StringName, yes_branch: DecisionNode, no_branch: DecisionNode) -> DecisionNode:
	return DecisionNode.ask(question, yes_branch, no_branch)


static func _leaf(result: int) -> DecisionNode:
	return DecisionNode.leaf(result)


func setup(owner_player: Player, owner_team: MatchTeam) -> void:
	player = owner_player
	team = owner_team
	_random.randomize()


func reset() -> void:
	action = Action.HOLD_SHAPE
	_decision_left = 0.0
	_possession_time = 0.0
	_had_ball = false
	_tackle_reaction = 0.0
	_pass_receiver = null
	_seen_carrier = null


func action_name() -> String:
	return ACTION_NAMES[action]


## Se llama antes de BallInteraction.update_action, para que un golpeo empiece este tick.
func think(delta: float) -> void:
	if not _ready_to_play():
		return
	var has_ball := player.has_ball()
	_possession_time = _possession_time + delta if has_ball else 0.0
	if player.ball_interaction.action_state != PlayerBallInteraction.ActionState.IDLE:
		return
	_decision_left -= delta
	# Un cambio de posesión obliga a decidir de inmediato.
	var carrier := team.ball.carrier if team.ball.state == SoccerBall.State.CARRIED else null
	if _decision_left <= 0.0 or has_ball != _had_ball or carrier != _seen_carrier:
		_had_ball = has_ball
		_seen_carrier = carrier
		_decision_left = maxf(_difficulty().decision_interval, 0.05)
		action = get_tree_root().decide(self)
		_start_action()
	if action == Action.PRESS:
		_consider_tackle(delta)


func get_velocity(delta: float) -> Vector2:
	if not _ready_to_play():
		return Vector2.ZERO
	var position := player.global_position
	var speed := player.speed
	var bounds := player.movement_bounds
	var movement := player.cpu_movement
	match action:
		Action.DRIBBLE:
			return movement.get_arrival_velocity(position, _dribble_destination(), speed * 0.8, delta, bounds, 0.0, 12.0)
		Action.SHOOT, Action.PASS_FORWARD, Action.PASS_SAFE:
			return Vector2.ZERO
		Action.RECEIVE, Action.CHASE_BALL:
			var interceptor := player.cpu_interceptor
			if interceptor.update(position, speed, delta, bounds):
				return interceptor.get_velocity(position, speed, delta, bounds)
			return movement.get_arrival_velocity(position, team.ball.global_position, speed, delta, bounds, 0.0, 6.0)
		Action.PRESS, Action.COVER:
			return movement.get_arrival_velocity(position, destination, speed, delta, bounds, 0.0, 20.0)
		Action.SUPPORT, Action.HOLD_SHAPE:
			var target := team.formation_position(player, action == Action.SUPPORT)
			return movement.get_arrival_velocity(position, target, speed * 0.85, delta, bounds, 2.0, 30.0)
	return Vector2.ZERO


# --- Preguntas del árbol (cada una responde sí o no) --------------------------

func q_has_ball() -> bool:
	return player.has_ball()


func q_just_received() -> bool:
	return _possession_time < MIN_POSSESSION


func q_clear_shot() -> bool:
	var ball_position := team.ball.global_position
	var goal_distance := ball_position.distance_to(team.target_goal)
	if goal_distance > SHOT_RANGE:
		return false
	# Muy cerca del arco siempre se remata, al palo más lejano del arquero.
	var forced := goal_distance < 60.0
	# Probar el centro y los dos palos; elegir la línea libre más alejada del arquero.
	var keeper: Player = team.opponents.goalkeeper
	var best_score := -INF
	var found := false
	for offset in [-0.6, 0.0, 0.6]:
		var aim := team.target_goal + Vector2(0, team.goal_half_width * float(offset))
		if not forced and not _lane_is_clear(ball_position, aim):
			continue
		var score := 0.0
		if is_instance_valid(keeper):
			score = aim.distance_to(keeper.global_position)
		if score > best_score:
			best_score = score
			_shot_target = aim
			found = true
	return found


func q_forward_pass() -> bool:
	_pass_receiver = _find_receiver(true)
	return is_instance_valid(_pass_receiver)


func q_under_pressure() -> bool:
	for rival in team.opponents.all_players():
		if rival.global_position.distance_to(player.global_position) < PRESSURE_DISTANCE:
			return true
	return false


func q_safe_pass() -> bool:
	_pass_receiver = _find_receiver(false)
	return is_instance_valid(_pass_receiver)


func q_team_has_ball() -> bool:
	return team.has_ball()


func q_ball_loose() -> bool:
	return team.ball.state != SoccerBall.State.CARRIED


func q_pass_for_me() -> bool:
	return team.pass_target == player


func q_nearest_to_ball() -> bool:
	return team.chaser() == player and not team.is_recovering(player)


func q_is_marker() -> bool:
	return team.marker() == player


func q_is_cover() -> bool:
	return team.cover() == player


# --- Acciones -----------------------------------------------------------------

func _start_action() -> void:
	var interaction := player.ball_interaction
	var profile := _difficulty()
	match action:
		Action.SHOOT:
			# PUNTERÍA: el error de la dificultad desvía el objetivo del tiro.
			var error := _random.randf_range(-1.0, 1.0) * profile.target_error * 1.5
			var aim := _shot_target + Vector2(0, error)
			var distance := team.ball.global_position.distance_to(aim)
			var charge := clampf(0.35 + distance / SHOT_RANGE * 0.5, 0.35, 0.9)
			if not interaction.request_shot(aim - team.ball.global_position, charge):
				action = Action.DRIBBLE
		Action.PASS_FORWARD, Action.PASS_SAFE:
			if not is_instance_valid(_pass_receiver) or not interaction.request_pass(_pass_receiver):
				action = Action.DRIBBLE
		Action.PRESS:
			var carrier := team.ball.carrier as Node2D
			if is_instance_valid(carrier):
				destination = _guard_point(carrier, MARKING_DISTANCE, profile)
		Action.COVER:
			var carrier := team.ball.carrier as Node2D
			if is_instance_valid(carrier):
				var gap := minf(COVER_DISTANCE, carrier.global_position.distance_to(team.own_goal) * 0.55)
				destination = _guard_point(carrier, gap, profile)


func _guard_point(carrier: Node2D, separation: float, profile: CpuDifficulty) -> Vector2:
	# PURSUIT: anticipar al portador según la dificultad y quedar del lado de nuestra portería.
	var carrier_velocity := (carrier as CharacterBody2D).velocity if carrier is CharacterBody2D else Vector2.ZERO
	var distance := player.global_position.distance_to(carrier.global_position)
	var prediction := minf(profile.prediction_time, distance / maxf(player.speed, 1.0))
	var predicted := carrier.global_position + carrier_velocity * prediction
	var to_goal := (team.own_goal - predicted).normalized()
	var error := Vector2.from_angle(_random.randf_range(-PI, PI)) * _random.randf() * profile.target_error
	return predicted + to_goal * separation + error


func _consider_tackle(delta: float) -> void:
	var tackle := player.ball_tackle
	if not is_instance_valid(tackle) or not tackle.can_start():
		_tackle_reaction = 0.0
		return
	var distance := player.global_position.distance_to(team.ball.global_position)
	if distance > tackle.approach_distance or distance < MIN_TACKLE_DISTANCE:
		_tackle_reaction = 0.0
		return
	_tackle_reaction += delta
	if _tackle_reaction < maxf(_difficulty().decision_interval, 0.12):
		return
	_tackle_reaction = 0.0
	player.start_tackle(team.ball.global_position - player.global_position)


func _dribble_destination() -> Vector2:
	var position := player.global_position
	var goal := team.target_goal
	# Esquivar: si un rival tapa el camino, desviarse hacia el lado contrario.
	for rival in team.opponents.all_players():
		var offset := rival.global_position - position
		if offset.length() > 40.0 or offset.x * team.direction < 0.0:
			continue
		var side := -signf(offset.y) if absf(offset.y) > 1.0 else (1.0 if position.y < MatchTeam.PITCH.get_center().y else -1.0)
		return position + Vector2(team.direction * 30.0, side * 36.0)
	# Conducir hasta la zona de remate, no hasta meterse en el arco con el balón.
	return goal - Vector2(team.direction * 40.0, 0.0)


func _find_receiver(forward_only: bool) -> Player:
	var interaction := player.ball_interaction
	var position := player.global_position
	var my_distance := position.distance_to(team.target_goal)
	var best: Player
	var best_score := -INF
	for mate in team.all_players():
		if mate == player or not interaction.is_valid_receiver(mate):
			continue
		var progress := (mate.global_position.x - position.x) * team.direction
		if forward_only and (progress < MIN_PASS_PROGRESS or mate.global_position.distance_to(team.target_goal) >= my_distance):
			continue
		if mate == team.goalkeeper and forward_only:
			continue
		var target := mate.global_position + mate.velocity * interaction.pass_prediction_time * 0.5
		if not _lane_is_clear(team.ball.global_position, target):
			continue
		var space := INF
		for rival in team.opponents.all_players():
			space = minf(space, rival.global_position.distance_to(mate.global_position))
		var score := progress + minf(space, 60.0)
		if score > best_score:
			best_score = score
			best = mate
	return best


func _lane_is_clear(start: Vector2, end: Vector2) -> bool:
	var segment := end - start
	var length_squared := segment.length_squared()
	if length_squared <= 0.01:
		return false
	for rival in team.opponents.all_players():
		var along := (rival.global_position - start).dot(segment) / length_squared
		if along < 0.0 or along > 1.0:
			continue
		if (start + segment * along).distance_to(rival.global_position) <= LANE_CLEARANCE:
			return false
	return true


func _difficulty() -> CpuDifficulty:
	var profile := player.cpu_movement.difficulty
	return profile if profile != null else CpuMovement.DEFAULT_DIFFICULTY


func _ready_to_play() -> bool:
	return is_instance_valid(player) and team != null and is_instance_valid(team.ball) and team.opponents != null
