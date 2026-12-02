extends SceneTree
## Dumps the first and last key of every track in a clip straight from a
## source GLB's AnimationPlayer. Needed to compare a bake against its original.
## Usage: godot --headless --path . --script res://tools/dump_source_clip.gd -- <ClipName>

func _init() -> void:
	var clip := &"Death01"
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		clip = StringName(args[0])
	var scene := load("res://assets/animation/universal/UAL1_Standard.glb") as PackedScene
	if scene == null:
		print("dump_source_clip: source missing")
		quit(1)
		return
	var root := scene.instantiate()
	var player := root.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if player == null or not player.has_animation(clip):
		print("dump_source_clip: no clip ", clip)
		quit(1)
		return
	var anim := player.get_animation(clip)
	print("dump_source_clip: ", clip, " length ", anim.length, " tracks ", anim.get_track_count())
	for i in anim.get_track_count():
		var path := anim.track_get_path(i)
		var keys := anim.track_get_key_count(i)
		var kind := anim.track_get_type(i)
		if kind == Animation.TYPE_ROTATION_3D:
			print("  %s first %s last %s" % [path,
				anim.rotation_track_interpolate(i, 0.0),
				anim.rotation_track_interpolate(i, anim.length)])
		elif kind == Animation.TYPE_POSITION_3D:
			print("  %s first %s last %s" % [path,
				anim.position_track_interpolate(i, 0.0),
				anim.position_track_interpolate(i, anim.length)])
	root.free()
	quit()
