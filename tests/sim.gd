extends SceneTree
## Partite automatiche IA contro IA: godot --headless --path . -s tests/sim.gd
func _init() -> void:
	var t0 := Time.get_ticks_msec()
	for prova in [["duello", ["cesello"], ["eco"], 0], ["duello", ["maglio", "cesello"], ["canone", "eco"], 14], ["duello", ["trivella", "maglio", "cesello"], ["requiem", "canone", "eco"], 18],
			["assalto", ["trivella", "maglio", "trivella", "cesello"], ["eco", "canone"], 0], ["guerra", ["trivella", "maglio", "cesello"], ["requiem", "canone", "eco"], 6]]:
		var vit := {"L": 0, "C": 0, "P": 0}
		var turni := 0
		var tot := 30 if prova[0] == "duello" else 10
		var mot := {}
		for i in tot:
			var R := Regole.new()
			var navi := []
			for k in prova[1]: navi.append({"lato": "L", "classe": k})
			for k in prova[2]: navi.append({"lato": "C", "classe": k})
			R.nuova({"modo": prova[0], "navi": navi, "rocce": prova[3], "seme": i + 1})
			while R.S["fase"] != "fine":
				var o := {}
				for n in R.vive():
					o[n["id"]] = IA.manovra(R, n, 1, R.rng)
					if o[n["id"]].get("piano", "") != "" and R.percorso(n, o[n["id"]]["piano"], o[n["id"]]["turbo"]).is_empty(): print('PIANO NON VALIDO ', o[n["id"]]); quit(1); return
				R.risolvi_manovra(o)
				if R.S["fase"] == "fuoco":
					o = {}
					for n in R.vive(): o[n["id"]] = IA.fuoco(R, n)
					R.risolvi_fuoco(o)
				for n in R.in_volo(): if not R.dentro(Regole.pos(n)): print('FUORI MAPPA'); quit(1); return
				# andata e ritorno dal JSON
				var S2 = Regole.interi(JSON.parse_string(JSON.stringify(R.S)))
				if JSON.stringify(S2) != JSON.stringify(Regole.interi(R.S.duplicate(true))): print('JSON DIVERSO'); quit(1); return
				R.S = S2
			vit[R.S["vincitore"]] += 1
			turni += R.S["turno"]
			mot[R.S["motivo"]] = mot.get(R.S["motivo"], 0) + 1
		print(prova[0], prova[1], prova[2], " vittorie ", vit, " turni medi ", turni / float(tot), " ", mot)
	print("ms ", Time.get_ticks_msec() - t0)
	quit()
