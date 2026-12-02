extends SceneTree
## Dumps the first and last key of every track in one retargeted clip.
## Usage: godot --headless --path . --script res://tools/dump_clip.gd -- <ClipName>

func _init() -> void:
	var clip := &"UAL_Death01"
	for arg in OS.get_cmdline_user_args():
		clip = StringName(arg)
	var lib := load("res://assets/animation/retargeted/UAL_Retargeted.tres") as AnimationLibrary
	if lib == null or not lib.has_animation(clip):
		print("dump_clip: missing ", clip)
		quit(1)
		return
	var anim := lib.get_animation(clip)
	print("dump_clip: ", clip, " length ", anim.length, " tracks ", anim.get_track_count())
	for i in anim.get_track_count():
		var path := anim.track_get_path(i)
		var keys := anim.track_get_key_count(i)
		var kind := anim.track_get_type(i)
		var head := "  %s (%d keys, type %d)" % [path, keys, kind]
		if keys == 0:
			print(head)
			continue
		if kind == Animation.TYPE_ROTATION_3D:
			print(head, " first ", anim.rotation_track_interpolate(i, 0.0),
				" last ", anim.rotation_track_interpolate(i, anim.length))
		elif kind == Animation.TYPE_POSITION_3D:
			print(head, " first ", anim.position_track_interpolate(i, 0.0),
				" last ", anim.position_track_interpolate(i, anim.length))
		else:
			print(head)
	quit()
