extends Node
## Headless smoke test: walks through title -> level (intro, waves, bomb, death, boss) -> shop.

func _ready() -> void:
	# The scene changes would free this node, so run the test from a copy parked under the root.
	if not has_meta("driver"):
		var d := Node.new()
		d.set_meta("driver", true)
		d.set_script(get_script())
		get_tree().root.add_child.call_deferred(d)
		return
	Engine.time_scale = 4.0
	_run()


func _run() -> void:
	var tree := get_tree()
	tree.change_scene_to_file("res://scenes/title.tscn")
	await tree.create_timer(1.0).timeout
	print("SMOKE title ok: ", tree.current_scene.name)
	Game.new_game()
	tree.change_scene_to_file("res://scenes/level.tscn")
	await tree.create_timer(6.0).timeout
	var lvl = tree.current_scene
	print("SMOKE level ok, controllable=", lvl.player.controllable)
	Input.action_press("fire")
	Input.action_press("move_up")
	await tree.create_timer(1.0).timeout
	Input.action_release("fire")
	Input.action_release("move_up")
	print("SMOKE enemies=", tree.get_nodes_in_group("enemies").size(), " bullets=", tree.get_nodes_in_group("player_bullets").size())
	await tree.create_timer(10.0).timeout
	lvl.player.apply_pickup("triple")
	lvl.player.apply_pickup("auto")
	lvl.player.apply_pickup("shield")
	Input.action_press("fire")
	await tree.create_timer(1.0).timeout
	Input.action_release("fire")
	Input.action_press("bomb")
	await tree.create_timer(0.1).timeout
	Input.action_release("bomb")
	print("SMOKE after bomb enemies=", tree.get_nodes_in_group("enemies").size(), " score=", Game.score, " bombs=", Game.bombs)
	lvl.player.invuln_time = 0.0
	lvl.player.shield = 0
	lvl.player.take_hit(99)
	print("SMOKE died, lives=", Game.lives)
	await tree.create_timer(3.5).timeout
	print("SMOKE respawned alive=", lvl.player.alive, " invuln=", lvl.player.invuln_time)
	lvl._wave_time = lvl._wave_length
	await tree.create_timer(14.0).timeout
	print("SMOKE boss=", lvl.boss != null)
	lvl.player.invuln_time = 999.0
	await tree.create_timer(12.0).timeout
	print("SMOKE enemy bullets during boss=", tree.get_nodes_in_group("enemy_bullets").size())
	if lvl.boss and is_instance_valid(lvl.boss):
		lvl.boss.take_hit(99999)
	await tree.create_timer(10.0).timeout
	print("SMOKE scene after boss: ", tree.current_scene.name, " score=", Game.score)
	Game.score += 5000
	tree.current_scene._buy("damage")
	print("SMOKE upgrades=", Game.upgrades)
	print("SMOKE DONE")
	tree.quit()
