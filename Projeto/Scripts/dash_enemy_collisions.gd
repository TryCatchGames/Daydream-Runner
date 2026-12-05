extends RefCounted

var _player: CharacterBody2D
var _player_shape: CollisionShape2D
var _active := false
# Cada entrada guarda somente as exceções criadas pelo dash.
var _exceptions: Dictionary[PhysicsBody2D, Vector2i] = {}


func _init(player: CharacterBody2D) -> void:
	_player = player


func start(player_shape: CollisionShape2D) -> void:
	_player_shape = player_shape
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


func _stop_tracking_spawns() -> void:
	if _active:
		_active = false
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
