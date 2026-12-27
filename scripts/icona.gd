class_name Icona
extends Button
## Pulsante di manovra: l'icona è disegnata, niente simboli presi dai font. Le caselle in alto sono i movimenti che costa.
var k := "A"
var costo := 1

func _init(q := "A") -> void:
	k = q
	costo = Regole.MOSSE.get(q, 0)
	custom_minimum_size = Vector2(92, 82)
	focus_mode = FOCUS_NONE

func _draw() -> void:
	var c := Color("4e6368") if disabled else Tema.TESTO
	var o := size / 2 + Vector2(0, 2)
	var p := PackedVector2Array()
	var d := Vector2.UP
	match k:
		"A": p = [o + Vector2(0, 24), o + Vector2(0, -18)]
		"S", "D":
			var s := -1.0 if k == "S" else 1.0
			p = [o + Vector2(-8 * s, 24), o + Vector2(-8 * s, 0), o + Vector2(12 * s, -13)]
			d = Vector2(s * 0.87, -0.5)
		"X", "Y":
			var s := -1.0 if k == "X" else 1.0
			p = [o + Vector2(-12 * s, 24), o + Vector2(-12 * s, -8), o + Vector2(-2 * s, -17), o + Vector2(10 * s, -8), o + Vector2(15 * s, 4)]
			d = Vector2(s * 0.5, 0.87)
		"L", "R":
			var s := -1.0 if k == "L" else 1.0
			p = [o + Vector2(-10 * s, 24), o + Vector2(-10 * s, 10), o + Vector2(10 * s, -2), o + Vector2(10 * s, -14)]
		"V":
			p = [o + Vector2(-12, 22), o + Vector2(-12, -8), o + Vector2(0, -20), o + Vector2(12, -8), o + Vector2(12, 12)]
			d = Vector2.DOWN
	draw_polyline(p, c, 6.0, true)
	var e: Vector2 = p[-1]
	draw_colored_polygon(PackedVector2Array([e + d * 14, e + d.orthogonal() * 11, e - d.orthogonal() * 11]), c)
	for i in costo:
		draw_rect(Rect2(8 + i * 10, 8, 7, 7), Tema.GIALLO if not disabled else c)
