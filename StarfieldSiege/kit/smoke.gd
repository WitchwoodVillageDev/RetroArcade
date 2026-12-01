extends Node
## Headless check: starts the game, mashes random inputs (keys, stick, mouse) for a while,
## restarts on game over, pauses, resumes and ends. Any script error shows in the log.
## Run: godot --headless --path . res://kit/smoke.tscn

const FRAMES := 1500
const ACTIONS := ["up", "down", "left", "right", "a", "b", "x", "y", "lb", "rb", "aim_up", "aim_left", "aim_right", "aim_down"]


func _ready() -> void:
	var path: String = ProjectSettings.get_setting("application/run/main_scene")
	var game: RetroGame = load(path).instantiate()
	add_child(game)
	for i in 5:
		await get_tree().process_frame
	var args := OS.get_cmdline_user_args()
	if args.size() > 0 and args[0].begins_with("shot="):
		await _shots(game, args[0].substr(5))
		return
	game.start_game()
	var restarts := 0
	var held: Array = []
	for f in FRAMES:
		if f % 7 == 0:
			for a in held:
				Input.action_release(a)
			held.clear()
			for k in randi_range(1, 2):
				var a: String = ACTIONS.pick_random()
				Input.action_press(a)
				held.append(a)
		if f % 11 == 0:
			var m := InputEventMouseMotion.new()
			m.position = Vector2(randf_range(0, 640), randf_range(0, 360))
			m.relative = Vector2(5, 5)
			Input.parse_input_event(m)
		if f % 23 == 0:
			for pressed in [true, false]:
				var b := InputEventMouseButton.new()
				b.button_index = MOUSE_BUTTON_LEFT if randf() < 0.7 else MOUSE_BUTTON_RIGHT
				b.pressed = pressed
				b.position = Vector2(randf_range(0, 640), randf_range(0, 360))
				Input.parse_input_event(b)
		await get_tree().process_frame
		if game.state == RetroGame.State.OVER:
			restarts += 1
			game.start_game()
	for a in held:
		Input.action_release(a)
	game.pause()
	await get_tree().process_frame
	game.resume()
	await get_tree().process_frame
	game.end_game(false)
	await get_tree().process_frame
	game.show_title()
	await get_tree().process_frame
	print("SMOKE OK score=%d restarts=%d" % [game.score, restarts])
	get_tree().quit()


## Screenshot mode (run with a window): title, then the game a moment after starting.
func _shots(game: RetroGame, prefix: String) -> void:
	for i in 30:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(prefix + "_title.png")
	game.start_game()
	for i in 150:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(prefix + "_play.png")
	print("SHOTS OK")
	get_tree().quit()
