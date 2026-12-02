extends Node
## Headless test: Full signal triangulation loop.
## Boots the menu, starts a run, scans 3 terminals, extracts, returns to menu.

var _menu: Control = null
var _world: Node = null
var _terminals_scanned: int = 0


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	# Start at menu
	var menu_packed := load("res://UI/main_menu/main_menu.tscn") as PackedScene
	if menu_packed == null:
		print("CORE_FAIL: Menu scene missing")
		get_tree().quit(1)
		return
	_menu = menu_packed.instantiate()
	get_tree().root.add_child(_menu)
	await get_tree().process_frame
	await get_tree().process_frame
	
	# Press NEW EXPEDITION (starts daily run)
	_menu.call("_begin", true)
	
	# Wait for world to load
	for i in 600:
		await get_tree().process_frame
		_world = get_tree().current_scene
		if _world != null and _world.get_node_or_null("Player") != null:
			break
	
	if _world == null:
		print("CORE_FAIL: World never loaded")
		get_tree().quit(1)
		return
	
	print("CORE_INFO: World loaded, SignalAnalyzer state=%s" % str(SignalAnalyzer.state))
	
	# Verify SignalAnalyzer initialized
	if SignalAnalyzer.state != SignalAnalyzer.SignalState.HUNTING:
		print("CORE_FAIL: SignalAnalyzer not in HUNTING state")
		get_tree().quit(1)
		return
	
	# Scan 3 terminals
	var terminal_names := ["SignalTerminalArmoury", "SignalTerminalClinic", "SignalTerminalCistern"]
	for name in terminal_names:
		var term := _world.get_node_or_null(name)
		if term == null:
			print("CORE_FAIL: Terminal %s not found" % name)
			get_tree().quit(1)
			return
		
		print("CORE_INFO: Scanning %s..." % name)
		term.start_interaction(_world.get_node("Player"))
		
		# Wait for scan to complete
		for j in 120:
			await get_tree().process_frame
			if SignalAnalyzer.get_terminals_scanned() > _terminals_scanned:
				_terminals_scanned = SignalAnalyzer.get_terminals_scanned()
				break
		
		if SignalAnalyzer.get_terminals_scanned() <= _terminals_scanned - 1:
			print("CORE_FAIL: Terminal scan did not register")
			get_tree().quit(1)
			return
		
		print("CORE_INFO: Terminal scanned, total=%d, radius=%.1f" % [
			SignalAnalyzer.get_terminals_scanned(), SignalAnalyzer.get_search_radius()
		])
	
	# After 3 terminals, extract should be ready
	if not SignalAnalyzer.is_extract_ready():
		print("CORE_FAIL: Extract not ready after 3 terminals")
		get_tree().quit(1)
		return
	
	print("CORE_INFO: Extract ready at %s" % SignalAnalyzer.get_extract_position())
	
	# Move player to extract
	var player := _world.get_node("Player")
	var extract_pos := SignalAnalyzer.get_extract_position()
	player.global_position = extract_pos
	
	# Wait for extraction
	for i in 300:
		await get_tree().process_frame
		if SignalAnalyzer.state == SignalAnalyzer.SignalState.COMPLETE:
			break
	
	if SignalAnalyzer.state != SignalAnalyzer.SignalState.COMPLETE:
		print("CORE_FAIL: Extraction did not complete, state=%s" % str(SignalAnalyzer.state))
		get_tree().quit(1)
		return
	
	# Should be back at menu
	for i in 60:
		await get_tree().process_frame
		if get_tree().current_scene.get_class() == "MainMenu":
			break
	
	if get_tree().current_scene.get_class() != "MainMenu":
		print("CORE_FAIL: Did not return to menu")
		get_tree().quit(1)
		return
	
	print("CORE_PASS: Full triangulation loop completed")
	get_tree().quit(0)