extends Node
## Suoni sintetizzati (autoload "Suoni"): nessun file audio.
const RATE := 22050
var banca := {}
var lettori := []
var muto := false

func _ready() -> void:
	for i in 10:
		var p := AudioStreamPlayer.new()
		add_child(p)
		lettori.append(p)
	var rn := RandomNumberGenerator.new()
	rn.seed = 77
	var st := [0.0, 0.0]   # filtro, fase
	_fai("laser", 0.32, func(t):
		st[1] += (240.0 + 1500.0 * exp(-t * 14.0)) / RATE
		return (sin(TAU * st[1]) * 0.5 + sin(TAU * st[1] * 1.51) * 0.25) * exp(-t * 11.0))
	_fai("missile", 1.0, func(t):
		st[0] += (rn.randf_range(-1, 1) - st[0]) * (0.1 + 0.25 * t)
		return st[0] * minf(1.0, t * 12.0) * exp(-t * 2.4) * 1.3)
	_fai("colpito", 0.4, func(t):
		return rn.randf_range(-1, 1) * exp(-t * 22.0) * 0.6 + sin(TAU * 140.0 * t) * exp(-t * 12.0) * 0.5 + sin(TAU * 613.0 * t) * exp(-t * 16.0) * 0.2)
	_fai("esplosione", 1.9, func(t):
		st[0] += (rn.randf_range(-1, 1) - st[0]) * (0.05 + 0.3 * exp(-t * 5.0))
		return (st[0] * 1.8 + sin(TAU * (58.0 - 18.0 * t) * t) * 0.8) * exp(-t * 2.3))
	_fai("motori", 1.7, func(t):
		st[0] += (rn.randf_range(-1, 1) - st[0]) * 0.05
		return (st[0] * 1.2 + sin(TAU * 48.0 * t) * 0.25) * sin(PI * t / 1.7) * 0.7)
	_fai("clic", 0.07, func(t): return sin(TAU * 720.0 * t) * exp(-t * 70.0) * 0.35)
	_fai("avviso", 0.5, func(t): return sin(TAU * (392.0 if t < 0.2 else 587.0) * t) * exp(-fmod(t, 0.2) * 8.0) * 0.28)

func _fai(nome: String, dur: float, f: Callable) -> void:
	var n := int(dur * RATE)
	var b := PackedByteArray()
	b.resize(n * 2)
	for i in n:
		b.encode_s16(i * 2, int(clampf(f.call(float(i) / RATE), -1.0, 1.0) * 30000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = b
	banca[nome] = w

func suona(nome: String, db := 0.0, tono := 1.0) -> void:
	if muto or not banca.has(nome):
		return
	for p in lettori:
		if not p.playing:
			p.stream = banca[nome]
			p.volume_db = db - 6.0
			p.pitch_scale = tono
			p.play()
			return
