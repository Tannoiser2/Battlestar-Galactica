class_name IA
extends RefCounted
## Il computer: per ogni arrivo possibile confronta il fuoco che può fare e quello che rischia,
## contro un campione di mosse probabili degli avversari, con un occhio al carburante, agli asteroidi
## e alle torrette delle navi base. livello: 0 recluta, 1 veterano, 2 asso.

static func manovra(R: Regole, n: Dictionary, liv: int, rng: RandomNumberGenerator) -> Dictionary:
	var miei := R.piani(n)
	if miei.is_empty():
		return {"piano": "", "turbo": false}
	if n["dove"] == "tubo" and miei.size() == 1:
		return {"piano": "", "turbo": false}
	if miei[0].has("caso"):
		# stabilizzatore guasto: si sceglie solo quante mosse, meglio poche se ci sono ostacoli vicino
		return {"piano": miei[mini(1, miei.size() - 1)]["piano"], "turbo": false}
	var me := Regole.pos(n)
	var nemici := R.in_volo().filter(func(o): return o["lato"] != n["lato"])
	nemici.sort_custom(func(a, b): return Hex.distanza(me, Regole.pos(a)) < Hex.distanza(me, Regole.pos(b)))
	nemici = nemici.slice(0, 3)
	var campioni := []   # [nave, posto, prua, turbo]
	for o in nemici:
		var ps := R.piani(o)
		if ps.is_empty():
			campioni.append([o, Regole.pos(o), o["prua"], false])
			continue
		for _i in [2, 4, 6][liv]:
			var b: Dictionary = ps[0]
			var bv := -1e9
			for _j in [1, 3, 6][liv]:   # preferisce le mosse che portano il nemico a puntarci
				var x: Dictionary = ps[rng.randi() % ps.size()]
				if x["fuori"] or x.get("schianto", false):
					continue
				var v: float = -Hex.scarto(x["c"], x["p"], me) / 30.0 - x["rocce"] * 2.0 - absf(Hex.distanza(x["c"], me) - 4.0) * 0.2
				if v > bv:
					bv = v
					b = x
			campioni.append([o, b["c"], b["p"], b["turbo"]])
	var T: Dictionary = Regole.TIPI[n["mk"]]
	var nl := Regole.laser_ok(n)
	var ns := Regole.siluri_ok(n)
	var fus := Regole.fusoliera(n)
	var mia := R.madre_di(n["lato"])
	var sua := {}
	for m in R.S["madri"]:
		if m["lato"] != n["lato"] and m["viva"]:
			sua = m
	var attacco_base: bool = not sua.is_empty() and (R.S["modo"] == "campagna" or R.S["bersaglio"] == sua["lato"])
	var malconcio: bool = fus <= 12 or n["carb"] <= 8 or n["aria"] >= 0 or (n["lato"] == "L" and n["ferite"] >= 3) or (attacco_base and ns == 0 and n["mk"] > 1 and n["carb"] < 20)
	var bs := Regole.bersaglio_abilita(n)
	var urto := 1.0 - Regole.prob(bs)
	var meglio: Dictionary = miei[0]
	var mv := -1e9
	for x in miei:
		var v: float = rng.randf() * [2.2, 0.5, 0.12][liv]
		var turbo: bool = x["turbo"]
		var c: Vector2i = x["c"]
		v -= x["rocce"] * urto * (3.5 if turbo else 2.4)
		if turbo and n["dove"] == "volo":
			v -= float(T["turbo"]) * (0.32 if n["carb"] > 18 else 0.7)
		if x.get("schianto", false):
			v -= 60.0
			if v > mv:
				mv = v
				meglio = x
			continue
		if x["fuori"]:
			v += 6.0 if malconcio and mia.is_empty() else -30.0
			if v > mv:
				mv = v
				meglio = x
			continue
		var in_baia: bool = not R.madre_in(c).is_empty()
		if in_baia:
			v += 9.0 if malconcio else -6.0
			if v > mv:
				mv = v
				meglio = x
			continue
		var io := {"mk": n["mk"], "mira": n["mira"], "pil": n["pil"], "gun": n["gun"], "lato": n["lato"], "cyl": n["cyl"], "ruoli": n["ruoli"]}
		for s in campioni:
			var o: Dictionary = s[0]
			var peso := float(nemici.size()) / campioni.size()
			if s[1] == c:
				v -= peso * 0.4
				continue
			var vale := 1.6 if Regole.fusoliera(o) <= 10 else 1.0
			var pl := Regole.prob(R.soglia(io, "laser", c, x["p"], s[1], turbo, s[3])) if nl > 0 else 0.0
			v += peso * pl * nl * 1.5 * vale
			if ns > 0:
				var ps := Regole.prob(R.soglia(io, "siluro", c, x["p"], s[1], turbo, s[3]))
				v += peso * ps * mini(ns, 2) * (1.2 if not attacco_base else 0.5) * vale
			var suo := {"mk": o["mk"], "mira": o["mira"], "pil": o["pil"], "gun": o["gun"], "lato": o["lato"], "cyl": o["cyl"], "ruoli": o["ruoli"]}
			var pr := Regole.prob(R.soglia(suo, "laser", s[1], s[2], c, s[3], turbo)) * Regole.laser_ok(o)
			if Regole.siluri_ok(o) > 0:
				pr += Regole.prob(R.soglia(suo, "siluro", s[1], s[2], c, s[3], turbo)) * 1.4
			v -= peso * pr * (2.6 if malconcio else 1.6)
			# meglio restare fuori dall'arco nemico e prenderlo da dietro
			v -= peso * (absf(Hex.distanza(c, s[1]) - 4.0) * 0.06 + Hex.scarto(c, x["p"], s[1]) / 180.0 * 0.7)
		# torrette delle navi base nemiche
		if not sua.is_empty():
			for t in sua["torrette"]:
				if t["laser"] <= 0:
					continue
				var tc := Regole.pos(t)
				var d := Hex.distanza(tc, c)
				if d >= 1 and d <= 8:
					var dentro := 0
					for dd in t["dirs"]:
						if Regole.in_arco(tc, dd, c):
							dentro += 1
					if dentro > 0:
						v -= float(dentro) / t["dirs"].size() * Regole.prob(Regole.TIRO_TORRETTA[d]) * t["laser"] * (1.6 if malconcio else 1.0)
			if attacco_base and not malconcio:
				var mm := 0.0
				if ns > 0:
					for i in sua["baie"].size():
						var b: Dictionary = sua["baie"][i]
						for j in 3:
							var bc := Vector2i(b["hex"][j][0], b["hex"][j][1])
							mm = maxf(mm, Regole.prob(R.soglia(io, "siluro", c, x["p"], bc, turbo, false, 0, sua["id"])) * 3.0)
					for t in sua["tubi"]:
						if t["fuoco"] == 0:
							mm = maxf(mm, Regole.prob(R.soglia(io, "siluro", c, x["p"], Regole.pos(t), turbo, false, 0, sua["id"])) * 1.6)
				if nl > 0:
					for t in sua["torrette"]:
						if t["laser"] > 0:
							mm = maxf(mm, Regole.prob(R.soglia(io, "laser", c, x["p"], Regole.pos(t), turbo, false, 0, sua["id"])) * nl * 0.35)
				var vicino := 99
				for b in sua["baie"]:
					vicino = mini(vicino, Hex.distanza(c, Vector2i(b["hex"][0][0], b["hex"][0][1])))
				v += mm - vicino * (0.12 if ns > 0 else 0.05)
		# chi difende la propria nave base resta in zona
		if not mia.is_empty() and mia["viva"] and not attacco_base:
			var dd := Hex.distanza(c, Vector2i(mia["centro"][0], mia["centro"][1]))
			v -= maxf(0.0, dd - 10) * 0.05
		if malconcio and not mia.is_empty() and mia["viva"]:
			var vicino := 99
			for b in mia["baie"]:
				if Regole.fuochi(b) < 3:
					vicino = mini(vicino, Hex.distanza(c, Vector2i(b["hex"][0][0], b["hex"][0][1])))
			v -= vicino * 0.35
		elif nemici.is_empty() and not attacco_base:
			v -= Hex.distanza(c, Hex.vicino(c, x["p"])) * 0.0
		# bordi del tavolo: chi ci finisce contro deve uscire
		var col := Regole.colonna(c)
		var bordo := mini(mini(col, Regole.W - 1 - col), mini(c.y, Regole.H - 1 - c.y))
		if bordo < 3:
			v -= (3 - bordo) * 0.45
			if not Regole.dentro(c + Hex.DIR[x["p"]]):
				v -= 8.0   # il turno dopo si esce per forza
			elif not Regole.dentro(c + Hex.DIR[x["p"]] * 2):
				v -= 1.5
		# muso contro lo scafo di una nave base: il turno dopo ci si schianta per forza
		var davanti: Vector2i = c + Hex.DIR[x["p"]]
		var md := R.madre_in(davanti)
		if not md.is_empty() and not (md["lato"] == n["lato"] and Regole.baia_in(md, davanti) >= 0):
			v -= 40.0
		elif not md.is_empty():
			v -= 0.0 if malconcio else 3.0
		if v > mv:
			mv = v
			meglio = x
	return {"piano": meglio["piano"], "turbo": meglio["turbo"]}

## Fuoco: concentra le armi sul bersaglio migliore; i siluri solo se il colpo vale la pena.
static func fuoco(R: Regole, n: Dictionary, _liv := 1) -> Dictionary:
	var tiri := []
	var bs := R.bersagli(n)
	if bs.is_empty():
		return {"tiri": tiri}
	var nl := Regole.laser_ok(n)
	var ns := Regole.siluri_ok(n)
	var valore := func(b: Dictionary, arma: String) -> float:
		var p := Regole.prob(b[arma])
		var id: String = b["id"]
		if id.begins_with("A:"):
			return 0.0
		if ":B" in id:
			return p * 2.2
		if ":U" in id:
			return p * 1.2
		if ":T" in id:
			return p * (0.9 if arma == "siluro" else 0.6)
		var o := R.nave(id)
		return p * (1.6 if Regole.fusoliera(o) <= 10 else 1.0)
	var primo := ""
	var bl := 0.0
	for b in bs:
		var x: float = valore.call(b, "laser")
		if x > bl:
			bl = x
			primo = b["id"]
	if primo != "" and nl > 0:
		for _i in nl:
			tiri.append({"a": primo, "arma": "laser"})
	var sua := {}
	for m in R.S["madri"]:
		if m["lato"] != n["lato"] and m["viva"]:
			sua = m
	var conserva: bool = not sua.is_empty() and (R.S["modo"] == "campagna" or R.S["bersaglio"] == sua["lato"])
	if ns > 0:
		var bsil := ""
		var vs := 0.0
		for b in bs:
			var x: float = valore.call(b, "siluro")
			if conserva and not ":" in b["id"] and Regole.prob(b["siluro"]) < 0.6:
				x = 0.0   # i siluri servono per le baie della nave base
			if b["id"] != primo and primo != "":
				x *= 0.85   # un secondo bersaglio costa un punto di mira
			if x > vs:
				vs = x
				bsil = b["id"]
		if bsil != "" and vs >= (0.22 if n["mk"] == 3 else 0.3):
			var quanti := ns if n["mk"] == 3 and vs > 0.5 else mini(ns, 2 if vs > 0.45 else 1)
			for _i in quanti:
				tiri.append({"a": bsil, "arma": "siluro"})
	return {"tiri": tiri}
