extends Node
## Verifica delle risorse e navigazione, senza avviare una partita.
func _ready() -> void:
	verifica.call_deferred()

func verifica() -> void:
	var genitore := Control.new()
	add_child(genitore)
	genitore.theme = Tema.tema()
	genitore.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Scansioni.apri(genitore)
	await get_tree().process_frame
	var v := genitore.get_child(0) as Scansioni
	if v == null:
		push_error("Visore assente")
		get_tree().quit(1)
		return
	for i in Scansioni.PAGINE.size():
		v._vai(i)
		if v.immagine.texture == null or v.pagina != i:
			push_error("Scansione non disponibile: %d" % i)
			get_tree().quit(1)
			return
	v._vai(-1)
	if v.pagina != 0 or not v.precedente.disabled:
		get_tree().quit(1)
		return
	v._vai(999)
	if v.pagina != Scansioni.PAGINE.size() - 1 or not v.successiva.disabled:
		get_tree().quit(1)
		return
	print("OK: 12 scansioni, navigazione e limiti")
	get_tree().quit()
