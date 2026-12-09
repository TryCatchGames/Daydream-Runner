extends RefCounted

# As mesmas camadas atingidas pelas armas, independentes das exceções do dash.
const DAMAGE_RECEIVER_MASK := 2 | 8

var _player: CharacterBody2D
var _player_shape: CollisionShape2D
var _power_ups: PlayerPowerUps
var _active := false
var _hit_enemies: Dictionary[int, bool] = {}
# Cada entrada guarda somente as exceções criadas pelo dash.
var _exceptions: Dictionary[PhysicsBody2D, Vector2i] = {}


func _init(player: CharacterBody2D) -> void:
	_player = player


func start(player_shape: CollisionShape2D) -> void:
	_player_shape = player_shape
	_power_ups = _player.get_node_or_null("PowerUps") as PlayerPowerUps
	_hit_enemies.clear()
	_active = true
	var tree := _player.get_tree()
	tree.node_added.connect(_on_node_added)
	for enemy in tree.get_nodes_in_group(&"inimigo"):
		_ignore_enemy(enemy)


func finish() -> void:
	_stop_tracking_spawns()
	restore_separated()


func clear() -> void:
	_stop_tracking_spawns()
	for enemy in _exceptions.keys():
		_restore(enemy)


func restore_separated() -> void:
	if _active or _exceptions.is_empty():
		return
	for enemy: PhysicsBody2D in _exceptions.keys():
		var can_collide := (_player.collision_mask & enemy.collision_layer) != 0 \
				or (enemy.collision_mask & _player.collision_layer) != 0
		if not can_collide or not _shapes_overlap(enemy):
			_restore(enemy)


func move_during_dash() -> void:
	var offensive := _power_ups != null and _power_ups.offensive_dash_remaining > 0.0
	var start_transform := _player_shape.global_transform if offensive else Transform2D.IDENTITY
	var enemy_layers := 0
	for enemy in _exceptions:
		enemy_layers |= enemy.collision_layer
	var floor_layers := _player.platform_floor_layers
	var wall_layers := _player.platform_wall_layers
	# O move_and_slide ainda pode seguir a plataforma do quadro anterior.
	_player.platform_floor_layers = floor_layers & ~enemy_layers
	_player.platform_wall_layers = wall_layers & ~enemy_layers
	_player.move_and_slide()
	_player.platform_floor_layers = floor_layers
	_player.platform_wall_layers = wall_layers
	if offensive:
		_hit_along_movement(start_transform)


func _hit_along_movement(start_transform: Transform2D) -> void:
	var travel := _player_shape.global_position - start_transform.origin
	# Os inimigos comuns recebem golpes no corpo. Áreas receptoras explícitas
	# também contam, com o mesmo receptor de dano usado nos golpes de espada.
	for enemy: PhysicsBody2D in _exceptions.keys():
		if is_instance_valid(enemy):
			_try_swept_hit(enemy, enemy, start_transform, travel)
	for area: Area2D in _player.get_tree().get_nodes_in_group(&"enemy_damage_receiver"):
		if area.monitorable:
			var enemy := area.get_parent() as Node2D
			if enemy != null and enemy.is_in_group(&"inimigo"):
				_try_swept_hit(enemy, area, start_transform, travel)


func _try_swept_hit(
	enemy: Node2D, receiver: CollisionObject2D, start_transform: Transform2D, travel: Vector2
) -> void:
	var enemy_id := enemy.get_instance_id()
	if (receiver.collision_layer & DAMAGE_RECEIVER_MASK) == 0 or _hit_enemies.has(enemy_id):
		return
	if enemy.is_queued_for_deletion():
		return
	for owner in receiver.get_shape_owners():
		if receiver.is_shape_owner_disabled(owner):
			continue
		var transform := receiver.global_transform * receiver.shape_owner_get_transform(owner)
		for index in receiver.shape_owner_get_shape_count(owner):
			var shape := receiver.shape_owner_get_shape(owner, index)
			if _player_shape.shape.collide_with_motion(start_transform, travel, shape, transform, Vector2.ZERO):
				if _power_ups.try_hit_with_offensive_dash(enemy):
					_hit_enemies[enemy_id] = true
				return


func _stop_tracking_spawns() -> void:
	if _active:
		_active = false
		_hit_enemies.clear()
		_player.get_tree().node_added.disconnect(_on_node_added)


func _on_node_added(node: Node) -> void:
	if node is PhysicsBody2D:
		# Os inimigos entram no grupo em _ready(), antes do primeiro movimento.
		if node.is_in_group(&"inimigo"):
			_ignore_enemy(node)
		else:
			node.ready.connect(_ignore_enemy.bind(node), CONNECT_ONE_SHOT)


func _ignore_enemy(node: Node) -> void:
	if not _active or not node is PhysicsBody2D or not node.is_in_group(&"inimigo"):
		return
	var enemy := node as PhysicsBody2D
	if _exceptions.has(enemy):
		return
	var added_to_player := not _player.get_collision_exceptions().has(enemy)
	var added_to_enemy := not enemy.get_collision_exceptions().has(_player)
	if added_to_player:
		_player.add_collision_exception_with(enemy)
	if added_to_enemy:
		enemy.add_collision_exception_with(_player)
	_exceptions[enemy] = Vector2i(int(added_to_player), int(added_to_enemy))
	enemy.tree_exiting.connect(_restore.bind(enemy))


func _restore(enemy: PhysicsBody2D) -> void:
	var added := _exceptions[enemy]
	_exceptions.erase(enemy)
	enemy.tree_exiting.disconnect(_restore.bind(enemy))
	if added.x:
		_player.remove_collision_exception_with(enemy)
	if added.y:
		enemy.remove_collision_exception_with(_player)


func _shapes_overlap(enemy: PhysicsBody2D) -> bool:
	# Compara as formas físicas atuais, inclusive depois de trocar a animação.
	for owner in enemy.get_shape_owners():
		if enemy.is_shape_owner_disabled(owner):
			continue
		var enemy_transform := enemy.global_transform * enemy.shape_owner_get_transform(owner)
		for index in enemy.shape_owner_get_shape_count(owner):
			var enemy_shape := enemy.shape_owner_get_shape(owner, index)
			if _player_shape.shape.collide(_player_shape.global_transform, enemy_shape, enemy_transform):
				return true
	return false
