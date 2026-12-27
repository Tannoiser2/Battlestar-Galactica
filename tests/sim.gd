extends SceneTree
## Partite automatiche IA contro IA: godot --headless --path . -s tests/sim.gd
func _init() -> void:
	var t0 := Time.get_ticks_msec()
	var prove := [
		["duello", "C", ["viper1"], ["raider1"], 0, 0, 20],
		["duello", "C", ["viper2", "viper1"], ["raider2", "raider1"], 12, 1, 12],
		["duello", "C", ["viper3", "viper2", "viper1"], ["raider3", "raider2", "raider1"], 15, 0, 8],
		["attacco", "C", ["viper3", "viper2", "viper3", "viper1"], ["raider1", "raider2", "raider1"], 10, 0, 6],
		["attacco", "L", ["viper1", "viper2"], ["raider3", "raider3", "raider2", "raider1"], 0, 0, 6],
		["campagna", "C", ["viper3", "viper2", "viper1", "viper3"], ["raider3", "raider2", "raider1", "raider3"], 12, 1, 3],
	]
	for prova in prove:
		var vit := {"L": 0, "C": 0, "P": 0}
		var turni := 0
		var mot := {}
		var colpi := 0
		var urti := 0
		var tot: int = prova[6]
		for i in tot:
			var R := Regole.new()
			var navi := []
			for k in prova[2]: navi.append({"lato": "L", "classe": k})
			for k in prova[3]: navi.append({"lato": "C", "classe": k})
			R.nuova({"modo": prova[0], "bersaglio": prova[1], "navi": navi, "asteroidi": prova[4], "avanzate": prova[5], "esperti": prova[5], "seme": i + 1})
			while R.S["fase"] != "fine":
				var o := {}
				for n in R.vive():
					var x := IA.manovra(R, n, 1, R.rng)
					o[n["id"]] = x
					if n["dove"] == "volo" and Regole.a_caso(n) == "" and R.percorso(n, x["piano"], x["turbo"]).is_empty():
						print("PIANO NON VALIDO ", n["id"], " ", x, " cond ", n["cond"], " max ", Regole.massimo(n, x["turbo"]), " dove ", n["dove"], " pos ", Regole.pos(n), " p ", n["prua"])
						quit(1)
						return
				R.risolvi_manovra(o)
				urti += R.S["storia"][-1]["urti"].size()
				if R.S["fase"] == "fuoco":
					o = {}
					for n in R.vive():
						o[n["id"]] = IA.fuoco(R, n)
					R.risolvi_fuoco(o)
					colpi += R.S["storia"][-1]["colpi"].size()
				for n in R.in_volo():
					if not Regole.dentro(Regole.pos(n)):
						print("FUORI MAPPA ", n)
						quit(1)
						return
					if not R.madre_in(Regole.pos(n)).is_empty():
						print("DENTRO LA NAVE BASE ", n["id"])
						quit(1)
						return
				var S2 = Regole.interi(JSON.parse_string(JSON.stringify(R.S)))
				if JSON.stringify(S2) != JSON.stringify(Regole.interi(R.S.duplicate(true))):
					print("JSON DIVERSO")
					quit(1)
					return
				R.S = S2
			vit[R.S["vincitore"]] += 1
			turni += R.S["turno"]
			mot[R.S["motivo"]] = mot.get(R.S["motivo"], 0) + 1
		print(prova[0], " ", prova[2], " vs ", prova[3], " vittorie ", vit, " turni medi ", turni / float(tot), " colpi/partita ", colpi / float(tot), " urti ", urti, " ", mot)
	print("ms ", Time.get_ticks_msec() - t0)
	quit()
