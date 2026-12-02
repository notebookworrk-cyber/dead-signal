extends Node
## DailyRunManager
##
## Generates deterministic daily run seeds from a date string.
## Same date = same district layout, terminal selection, source position.
##
## Autoloaded as `DailyRunManager`.

signal seed_generated(seed_data: Dictionary)

## Fixed terminal definitions per sector.
## Each sector has one terminal location.
const TERMINAL_DEFINITIONS: Dictionary = {
	"armoury_comms": {
		"sector_id": &"armoury_comms",
		"position": Vector3(45.2, 8.0, -12.3),
		"display_name": "Armoury Comms Relay",
		"log_id": &"armoury_comms_log"
	},
	"clinic_basement": {
		"sector_id": &"clinic_basement",
		"position": Vector3(-78.5, 4.0, 34.1),
		"display_name": "Clinic Server Rack",
		"log_id": &"clinic_basement_log"
	},
	"cistern_pump": {
		"sector_id": &"cistern_pump",
		"position": Vector3(12.0, -6.0, -156.0),
		"display_name": "Cistern Pump Control",
		"log_id": &"cistern_pump_log"
	},
	"village_bell": {
		"sector_id": &"village_bell",
		"position": Vector3(-134.0, 18.0, 89.0),
		"display_name": "Village Bell Tower",
		"log_id": &"village_bell_log"
	},
	"fuel_depot_manifest": {
		"sector_id": &"fuel_depot_manifest",
		"position": Vector3(210.0, 5.0, -45.0),
		"display_name": "Fuel Depot Manifest",
		"log_id": &"fuel_depot_manifest_log"
	}
}

## Valid extract spawn zones (sky-visible, flat-ish areas).
const EXTRACT_ZONES: Array[Vector3] = [
	Vector3(140.0, 15.0, -90.0),   # Near armoury/cistern
	Vector3(-80.0, 12.0, 40.0),    # Near clinic/village
	Vector3(200.0, 10.0, -50.0),   # Near fuel depot
	Vector3(-130.0, 20.0, 95.0),   # Village high ground
	Vector3(50.0, 8.0, -150.0)     # Cistern rim
]


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


## Generate deterministic seed data for a date string (YYYY-MM-DD).
## Returns a Dictionary ready for SignalAnalyzer.begin_new_run().
func generate_seed_data(date_string: String) -> Dictionary:
	var seed := _date_to_seed(date_string)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	
	# Pick 3 of 5 terminals
	var terminal_keys := TERMINAL_DEFINITIONS.keys()
	# Deterministic shuffle using seed
	for i in range(terminal_keys.size() - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var tmp: StringName = terminal_keys[i]
		terminal_keys[i] = terminal_keys[j]
		terminal_keys[j] = tmp
	var selected_terminals := terminal_keys.slice(0, 3)
	
	# Pick source position: weighted toward center of selected terminals
	var source_pos := _pick_source_position(selected_terminals, rng)
	
	# Pick extract zone nearest to source
	var extract_pos := _pick_extract_position(source_pos, rng)
	
	# Build terminal positions array for SignalAnalyzer
	var terminal_positions := []
	for key in selected_terminals:
		terminal_positions.append([TERMINAL_DEFINITIONS[key].position.x,
			TERMINAL_DEFINITIONS[key].position.y,
			TERMINAL_DEFINITIONS[key].position.z])
	
	var seed_data := {
		"date": date_string,
		"seed": seed,
		"source_position": [source_pos.x, source_pos.y, source_pos.z],
		"terminal_positions": terminal_positions,
		"selected_terminals": selected_terminals,
		"extract_position": [extract_pos.x, extract_pos.y, extract_pos.z],
		"weather_seed": rng.randf(),
		"infected_seed": rng.randf()
	}
	
	seed_generated.emit(seed_data)
	return seed_data


## Get today's seed data (uses system date).
func get_today_seed() -> Dictionary:
	var now := Time.get_datetime_dict_from_system()
	var date_str := "%04d-%02d-%02d" % [now.year, now.month, now.day]
	return generate_seed_data(date_str)


## Generate seed for a specific date (for testing / daily challenge UI).
func generate_seed_for_date(year: int, month: int, day: int) -> Dictionary:
	var date_str := "%04d-%02d-%02d" % [year, month, day]
	return generate_seed_data(date_str)


func _date_to_seed(date_string: String) -> int:
	# Simple deterministic hash: YYYYMMDD as integer
	var clean := date_string.replace("-", "")
	return clean.to_int()


func _pick_source_position(selected_terminals: Array[String], rng: RandomNumberGenerator) -> Vector3:
	# Center of mass of selected terminals + jitter
	var sum := Vector3.ZERO
	for key in selected_terminals:
		sum += TERMINAL_DEFINITIONS[key].position
	var center := sum / selected_terminals.size()
	
	# Jitter within 40m of center (only X/Z)
	var angle := rng.randf() * TAU
	var dist := rng.randf_range(15.0, 40.0)
	var jitter := Vector3(cos(angle), 0, sin(angle)) * dist
	
	var candidate := center + jitter
	# Keep Y from center (terminals already have correct Y)
	candidate.y = center.y
	return candidate


func _pick_extract_position(source_pos: Vector3, rng: RandomNumberGenerator) -> Vector3:
	# Find nearest extract zone to source
	var best_zone := EXTRACT_ZONES[0]
	var best_dist := INF
	for zone in EXTRACT_ZONES:
		var d := zone.distance_to(source_pos)
		if d < best_dist:
			best_dist = d
			best_zone = zone
	
	# Small jitter (only X/Z)
	var angle := rng.randf() * TAU
	var dist := rng.randf_range(0.0, 8.0)
	var jitter := Vector3(cos(angle), 0, sin(angle)) * dist
	var result := best_zone + jitter
	# Keep Y from extract zone
	result.y = best_zone.y
	return result


## Get terminal definition for spawning (used by world setup).
func get_terminal_definition(sector_id: StringName) -> Dictionary:
	return TERMINAL_DEFINITIONS.get(sector_id, {})


## Get all terminal definitions (for editor/debug).
func get_all_terminal_definitions() -> Dictionary:
	return TERMINAL_DEFINITIONS.duplicate(true)