extends Node
## One-shot procedural audio generator for the weather and interior beds.
##
## Why code instead of sampled assets: the project has no budget for licensed
## recordings, and short synthesised loops keep the download tiny. Run it with
##   godot --headless --path . res://tools/audio_gen.tscn
## It overwrites the generated WAVs under assets/audio/ and quits. Re-import the
## project afterwards. Loops are crossfaded so AudioStreamWAV forward looping is
## seamless. This is a development tool: it is not part of the game runtime.

const RATE := 22050
const OUT_DIR := "res://assets/audio"

var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 20261108
	_write_wav("%s/wind_loop.wav" % OUT_DIR, normalize(crossfade(_wind(), 0.75), 0.62))
	_write_wav("%s/rain_loop.wav" % OUT_DIR, normalize(crossfade(_rain(), 0.4), 0.58))
	_write_wav("%s/hum_loop.wav" % OUT_DIR, normalize(_hum(), 0.3))
	_write_wav("%s/thunder.wav" % OUT_DIR, normalize(_thunder(), 0.88))
	_write_wav("%s/drip.wav" % OUT_DIR, normalize(_drip(), 0.5))
	_write_wav("%s/spark.wav" % OUT_DIR, normalize(_spark(), 0.55))
	print("audio_gen: wrote 6 streams to %s" % OUT_DIR)
	get_tree().quit()


func _make(length_s: float) -> PackedFloat32Array:
	var samples := PackedFloat32Array()
	samples.resize(int(length_s * RATE))
	return samples


func _wind() -> PackedFloat32Array:
	var out := _make(9.0)
	var noise := _make(9.0)
	for i in out.size():
		noise[i] = _rng.randf_range(-1.0, 1.0)
	var body := _lowpass(_lowpass(noise, 260.0), 110.0)
	var gusts := _lowpass(noise, 0.8)
	for i in out.size():
		var t := float(i) / RATE
		var slow := 0.55 + 0.25 * sin(TAU * 0.06 * t) + 0.20 * sin(TAU * 0.017 * t + 1.3)
		var gust := clampf(0.5 + gusts[i] * 1.8, 0.15, 1.0)
		out[i] = body[i] * slow * gust * 2.4
	return out


func _rain() -> PackedFloat32Array:
	var out := _make(6.5)
	var noise := _make(6.5)
	for i in out.size():
		noise[i] = _rng.randf_range(-1.0, 1.0)
	var hiss := _make(6.5)
	var low := _lowpass(noise, 900.0)
	for i in out.size():
		hiss[i] = noise[i] - low[i]
	var rumble := _lowpass(noise, 150.0)
	for i in out.size():
		out[i] = hiss[i] * 0.6 + rumble[i] * 0.35
	# Individual drops: short, bright, randomly spaced ticks.
	var t := 0.0
	while t < 6.5:
		t += _rng.randf_range(0.015, 0.09)
		var start := int(t * RATE)
		var length := int(_rng.randf_range(0.006, 0.018) * RATE)
		var freq := _rng.randf_range(1800.0, 5200.0)
		for i in length:
			var index := start + i
			if index >= out.size():
				break
			var env := exp(-float(i) / maxf(float(length) * 0.35, 1.0))
			out[index] += sin(TAU * freq * float(i) / RATE) * env * _rng.randf_range(0.08, 0.22)
	return out


func _hum() -> PackedFloat32Array:
	var out := _make(4.0)
	for i in out.size():
		var t := float(i) / RATE
		var wobble := 1.0 + 0.02 * sin(TAU * 0.25 * t)
		var value := 0.5 * sin(TAU * 50.0 * t)
		value += 0.3 * sin(TAU * 100.0 * t + 0.4)
		value += 0.14 * sin(TAU * 150.0 * t + 1.1)
		value += 0.07 * sin(TAU * 200.0 * t + 2.2)
		value += 0.012 * sin(TAU * 2400.0 * t + 0.7)
		out[i] = value * wobble
	return out


func _thunder() -> PackedFloat32Array:
	var out := _make(6.0)
	var noise := _make(6.0)
	for i in out.size():
		noise[i] = _rng.randf_range(-1.0, 1.0)
	var rumble := _lowpass(_lowpass(noise, 190.0), 90.0)
	var crack := _make(6.0)
	var low := _lowpass(noise, 800.0)
	for i in out.size():
		crack[i] = noise[i] - low[i]
	for i in out.size():
		var t := float(i) / RATE
		var body_env := exp(-t / 1.55) * clampf(t / 0.05, 0.0, 1.0)
		var crack_env := exp(-t / 0.09)
		# Second, softer rumble roll a little later, like a distant echo.
		var echo := 0.45 * exp(-maxf(t - 1.15, 0.0) / 1.3) * (1.0 if t > 1.15 else 0.0)
		out[i] = rumble[i] * (body_env + echo) * 3.2 + crack[i] * crack_env * 0.55
		out[i] += sin(TAU * 42.0 * t) * body_env * 0.2
	return out


func _drip() -> PackedFloat32Array:
	var out := _make(1.2)
	var phase := 0.0
	for i in out.size():
		var t := float(i) / RATE
		var freq := 1450.0 * exp(-t / 0.09) + 430.0
		phase += TAU * freq / RATE
		var env := exp(-t / 0.11)
		out[i] = sin(phase) * env * 0.7
		if t < 0.012:
			out[i] += _rng.randf_range(-1.0, 1.0) * 0.25
	# A couple of quiet reflections in the shed's metal walls.
	for repeat in 2:
		var offset := int((0.11 + 0.13 * float(repeat)) * RATE)
		var gain := 0.3 / float(repeat + 1)
		for i in out.size() - offset:
			out[i + offset] += out[i] * gain
	return out


func _spark() -> PackedFloat32Array:
	var out := _make(0.6)
	var noise := _make(0.6)
	for i in out.size():
		noise[i] = _rng.randf_range(-1.0, 1.0)
	var low := _lowpass(noise, 1400.0)
	for i in out.size():
		var t := float(i) / RATE
		var env := exp(-t / 0.14)
		var crackle := 0.55 + 0.45 * sin(TAU * _rng.randf_range(28.0, 34.0) * t)
		out[i] = (noise[i] - low[i]) * env * crackle
	return out


func _lowpass(source: PackedFloat32Array, cutoff: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(source.size())
	var alpha := exp(-TAU * cutoff / RATE)
	var state := 0.0
	for i in source.size():
		state = source[i] * (1.0 - alpha) + state * alpha
		out[i] = state
	return out


## Blends the tail of a buffer into its head so forward looping has no click.
func crossfade(source: PackedFloat32Array, fade_s: float) -> PackedFloat32Array:
	var fade := int(fade_s * RATE)
	var length := source.size() - fade
	var out := PackedFloat32Array()
	out.resize(length)
	for i in length:
		out[i] = source[i]
	for i in fade:
		var blend := float(i) / float(fade)
		out[i] = out[i] * blend + source[length + i] * (1.0 - blend)
	return out


func normalize(source: PackedFloat32Array, target_peak: float) -> PackedFloat32Array:
	var peak := 0.0
	for value in source:
		peak = maxf(peak, absf(value))
	if peak < 0.0001:
		return source
	var gain := target_peak / peak
	for i in source.size():
		source[i] *= gain
	return source


func _write_wav(path: String, samples: PackedFloat32Array) -> void:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32767.0))
	var header := PackedByteArray()
	header.append_array("RIFF".to_ascii_buffer())
	_append_u32(header, 36 + data.size())
	header.append_array("WAVE".to_ascii_buffer())
	header.append_array("fmt ".to_ascii_buffer())
	_append_u32(header, 16)
	_append_u16(header, 1)  # PCM
	_append_u16(header, 1)  # mono
	_append_u32(header, RATE)
	_append_u32(header, RATE * 2)
	_append_u16(header, 2)  # block align
	_append_u16(header, 16)  # bits per sample
	header.append_array("data".to_ascii_buffer())
	_append_u32(header, data.size())
	header.append_array(data)
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_error("audio_gen: cannot write %s" % path)
		return
	file.store_buffer(header)
	file.close()
	print("audio_gen: %s (%.2f s)" % [path, float(samples.size()) / RATE])


func _append_u16(buffer: PackedByteArray, value: int) -> void:
	buffer.append(value & 0xFF)
	buffer.append((value >> 8) & 0xFF)


func _append_u32(buffer: PackedByteArray, value: int) -> void:
	buffer.append(value & 0xFF)
	buffer.append((value >> 8) & 0xFF)
	buffer.append((value >> 16) & 0xFF)
	buffer.append((value >> 24) & 0xFF)
