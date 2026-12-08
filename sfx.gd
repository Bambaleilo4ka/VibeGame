class_name Sfx
extends Node
## Tiny synth: same tones/noise as the Web Audio version, baked once into AudioStreamWAV buffers.

const RATE := 24000
var sounds := {}
var players: Array = []
var nxt := 0

func _ready() -> void:
	for i in range(14):
		var p = AudioStreamPlayer.new()
		add_child(p)
		players.append(p)
	var rec = {
		"swing": [["n", 0.14, 0.22, 2600]], "heavy": [["n", 0.25, 0.3, 900]],
		"hit": [["n", 0.1, 0.4, 800], ["t", 140, 0.12, "square", 0.06, 0.5, 0]],
		"hurt": [["t", 200, 0.3, "sawtooth", 0.12, 0.4, 0], ["n", 0.2, 0.3, 500]],
		"dash": [["n", 0.12, 0.2, 1800], ["t", 300, 0.12, "sine", 0.05, 2.2, 0]],
		"heal": [["t", 523, 0.4, "sine", 0.1, 0, 0], ["t", 784, 0.5, "sine", 0.08, 0, 0.12]],
		"rest": [], "die": [["t", 98, 2.5, "sawtooth", 0.1, 0.4, 0], ["t", 147, 2.5, "sine", 0.08, 0.4, 0]],
		"slam": [["t", 55, 0.6, "sine", 0.45, 0.5, 0], ["n", 0.45, 0.5, 180]],
		"bell": [["t", 196, 3, "sine", 0.18, 0, 0], ["t", 294, 3, "sine", 0.07, 0, 0], ["t", 392, 2, "triangle", 0.04, 0, 0]],
		"fire": [["n", 0.7, 0.55, 420], ["n", 0.45, 0.35, 1500], ["t", 110, 0.55, "sawtooth", 0.1, 0.45, 0]],
		"ink": [["n", 0.4, 0.55, 700], ["n", 0.6, 0.4, 260], ["t", 340, 0.4, "sine", 0.14, 0.3, 0], ["t", 90, 0.45, "sine", 0.25, 0.6, 0.05]],
		"pick": [["t", 1046, 0.1, "triangle", 0.05, 1.4, 0]], "arrow": [["n", 0.1, 0.15, 3200]],
		"clang": [["t", 880, 0.25, "square", 0.05, 0.6, 0], ["n", 0.08, 0.3, 4000]], "win": [],
		"deny": [["t", 220, 0.12, "square", 0.04, 0.6, 0], ["t", 165, 0.16, "square", 0.04, 0.6, 0.09]],
		"coat": [["n", 0.35, 0.25, 500], ["t", 330, 0.45, "sine", 0.09, 0.35, 0]],
		"splat": [["n", 0.09, 0.22, 380], ["t", 160, 0.1, "sine", 0.06, 0.5, 0]],
		"ignite": [["n", 1.2, 0.18, 1200], ["t", 90, 1.4, "sawtooth", 0.05, 3.0, 0]],
		"blaze": [["n", 0.5, 0.4, 700], ["t", 660, 0.6, "triangle", 0.07, 0.6, 0], ["t", 990, 0.5, "sine", 0.04, 0.6, 0.05]],
	}
	var fs = [392, 523, 659, 784]
	for i in range(4): rec["rest"].append(["t", fs[i], 1.2, "sine", 0.07, 0, i * 0.15])
	var fw = [523, 659, 784, 1046]
	for i in range(4): rec["win"].append(["t", fw[i], 1.4, "triangle", 0.08, 0, i * 0.2])
	for k in rec: sounds[k] = _bake(rec[k])

func _bake(parts: Array) -> AudioStreamWAV:
	var total = 0.0
	for p in parts:
		total = maxf(total, (p[6] if p[0] == "t" else 0.0) + p[1 if p[0] == "n" else 2])
	var n = int(total * RATE) + 1
	var buf = PackedFloat32Array()
	buf.resize(n)
	for p in parts:
		if p[0] == "t":
			var f = p[1]; var dur = p[2]; var kind = p[3]; var vol = p[4]; var slide = p[5]; var delay = p[6]
			var i0 = int(delay * RATE)
			var cnt = int(dur * RATE)
			var ph = 0.0
			for i in range(cnt):
				var t = float(i) / RATE
				var fr = f * pow(maxf(20.0, f * slide) / f, t / dur) if slide != 0 else f
				ph += fr / RATE
				var x = ph - floor(ph)
				var w = 0.0
				match kind:
					"sine": w = sin(ph * TAU)
					"square": w = 1.0 if x < 0.5 else -1.0
					"sawtooth": w = 2.0 * x - 1.0
					_: w = 4.0 * absf(x - 0.5) - 1.0
				var g = vol * pow(0.001 / vol, t / dur)
				if i0 + i < n: buf[i0 + i] += w * g
		else:
			var dur2 = p[1]; var vol2 = p[2]; var fq = p[3]
			var cnt2 = int(dur2 * RATE)
			var w0 = TAU * fq / RATE
			var alpha = sin(w0) / 2.0
			var cs = cos(w0)
			var a0 = 1.0 + alpha
			var b0 = alpha / a0
			var a1 = -2.0 * cs / a0
			var a2 = (1.0 - alpha) / a0
			var x1 = 0.0; var x2 = 0.0; var y1 = 0.0; var y2 = 0.0
			for i in range(cnt2):
				var xn = (randf() * 2.0 - 1.0) * (1.0 - float(i) / cnt2)
				var yn = b0 * xn - b0 * x2 - a1 * y1 - a2 * y2
				x2 = x1; x1 = xn; y2 = y1; y1 = yn
				if i < n: buf[i] += yn * vol2 * 2.0
	var data = PackedByteArray()
	data.resize(n * 2)
	for i in range(n):
		data.encode_s16(i * 2, int(clampf(buf[i], -1.0, 1.0) * 32767.0))
	var s = AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = RATE
	s.stereo = false
	s.data = data
	return s

func play(nm: String) -> void:
	if not sounds.has(nm): return
	var p: AudioStreamPlayer = players[nxt]
	nxt = (nxt + 1) % players.size()
	p.stream = sounds[nm]
	p.play()
