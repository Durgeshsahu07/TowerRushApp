extends RefCounted
## Bakes the stock sounds once into light, standalone PCM streams.

const RATE := 22050

static func effect(name: StringName) -> AudioStreamWAV:
	match name:
		&"tap": return _chime([330.0], 0.065, 0.30)
		&"land": return _chime([117.0, 69.0], 0.058, 0.25, 0.12)
		&"perfect": return _chime([523.25, 659.25, 784.0], 0.087, 0.28)
		_: return _chime([311.13, 246.94, 155.56], 0.17, 0.30)


static func music() -> AudioStreamWAV:
	var melody := [261.63, 329.63, 392.0, 523.25, 440.0, 392.0, 329.63, 293.66, 246.94, 293.66, 392.0, 493.88, 440.0, 392.0, 293.66, 329.63]
	var bass := [65.41, 55.0, 61.74, 49.0]
	var step := int(0.52 * RATE)
	var data := PackedByteArray()
	data.resize(melody.size() * step * 2)
	for note in melody.size():
		for i in step:
			var t := float(i) / RATE
			var progress := float(i) / step
			var envelope := minf(progress * 17.0, (1.0 - progress) * 4.0) * exp(-progress * 2.2)
			var lead := sin(TAU * melody[note] * t) * 0.15 + sin(TAU * melody[note] * t * 2.0) * 0.024
			var pad := sin(TAU * bass[note / 4] * t) * 0.12
			data.encode_s16((note * step + i) * 2, int((lead + pad) * envelope * 32767.0))
	return _stream(data, true)


static func _chime(notes: Array, length: float, gain: float, grit := 0.0) -> AudioStreamWAV:
	var samples := int(RATE * length)
	var data := PackedByteArray()
	data.resize(samples * notes.size() * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 47
	for note in notes.size():
		var frequency: float = notes[note]
		for i in samples:
			var t := float(i) / RATE
			var progress := float(i) / samples
			var envelope := minf(progress * 55.0, (1.0 - progress) * 4.0) * exp(-progress * 3.4)
			var tone := sin(TAU * frequency * t) + 0.17 * sin(TAU * frequency * 2.0 * t)
			tone = lerpf(tone, rng.randf_range(-1.0, 1.0), grit)
			data.encode_s16((note * samples + i) * 2, int(tone * envelope * gain * 32767.0))
	return _stream(data, false)


static func _stream(data: PackedByteArray, loop: bool) -> AudioStreamWAV:
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = data
	if loop:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_end = data.size() / 2
	return stream
