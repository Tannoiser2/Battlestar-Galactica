#!/usr/bin/env python3
"""Disegna le tavole di Orlo Nero: copertina, mappe, pedine e schede.

Tutto nasce da qui e dalle pedine originali in assets/img. Uso: python3 tools/tavole_originali.py (serve Pillow).
"""
import math, random
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

R = Path(__file__).resolve().parent.parent
FONDO, TESTO, TENUE = (7, 16, 19), (226, 234, 230), (143, 165, 168)
LINEA, LEGA, CORO, GIALLO = (47, 76, 86), (238, 125, 40), (79, 214, 180), (242, 193, 78)
S3 = math.sqrt(3)
RAGGIO = 46.04  # come scripts/mappa_scansione.gd
NAVI = {"L": [("cesello", 9, 4, 2, 0, "caccia agile, solo laser"), ("maglio", 11, 3, 2, 2, "caccia tuttofare"),
              ("trivella", 13, 3, 1, 4, "lanciamissili corazzato")],
        "C": [("eco", 9, 4, 2, 0, "scheggia veloce, solo laser"), ("canone", 11, 3, 2, 2, "equilibrato"),
              ("requiem", 13, 3, 1, 4, "portatore di missili")]}


def font(nome, n):
    return ImageFont.truetype(str(R / "assets/font" / f"{nome}.ttf"), n)


def pezzo(nome, lato):
    return Image.open(R / "assets/img" / f"{nome}.png").convert("RGBA").resize((lato, lato), Image.LANCZOS)


def posa(tela, img, x, y, ang=0):
    if ang:
        img = img.rotate(ang, Image.BICUBIC, expand=True)
    tela.alpha_composite(img, (int(x - img.width / 2), int(y - img.height / 2)))


def cielo(w, h, seme):
    rng = random.Random(seme)
    tela = Image.new("RGBA", (w, h), FONDO + (255,))
    d = ImageDraw.Draw(tela)
    for _ in range(w * h // 2500):
        x, y, v = rng.randrange(w), rng.randrange(h), rng.randrange(60, 200)
        d.ellipse((x, y, x + rng.choice((1, 1, 2)), y + rng.choice((1, 1, 2))), fill=(v, v, v + 20, 255))
    return tela


def esagono(x, y, r, giro=0.0):
    return [(x + r * math.cos(math.radians(giro + 60 * k)), y + r * math.sin(math.radians(giro + 60 * k))) for k in range(6)]


def scritta(d, xy, t, f, c=TESTO, ancora="mm"):
    d.text(xy, t, font=f, fill=c, anchor=ancora)


def mappa(madre, w, h, cx, cy, seme):
    """Reticolo registrato su CENTRI: esagoni a lato piatto nell'immagine, la prua guarda in alto."""
    tela = cielo(w, h, seme)
    griglia = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(griglia)
    for q in range(-30, 31):
        for r in range(-30, 31):
            wx, wy = S3 * (q + r / 2), 1.5 * r
            x, y = cx + wy * RAGGIO, cy - wx * RAGGIO
            if -RAGGIO < x < w + RAGGIO and -RAGGIO < y < h + RAGGIO:
                d.polygon(esagono(x, y, RAGGIO), outline=(120, 150, 160, 150), width=2)
    tela.alpha_composite(griglia)
    # filigrana: lo sfondo non deve sembrare un ostacolo del motore
    emblema = pezzo(madre, int(16 * RAGGIO))
    emblema.putalpha(emblema.getchannel("A").point(lambda a: a // 5))
    posa(tela, emblema, cx, cy, 90)
    return tela


def copertina():
    w, h = 1198, 1550
    tela = cielo(w, h, 7)
    d = ImageDraw.Draw(tela)
    d.rectangle((28, 28, w - 29, h - 29), outline=LINEA, width=4)
    scritta(d, (w / 2, 150), "ORLO NERO", font("Titolo", 150))
    scritta(d, (w / 2, 265), "duelli di caccia ai margini del buio", font("TestoForte", 40), GIALLO)
    posa(tela, pezzo("guglia", 620), 850, 620, 15)
    posa(tela, pezzo("cantiere", 620), 340, 1090)
    for nome, x, y, a, n in [("trivella", 250, 520, -22, 300), ("maglio", 430, 700, -22, 230), ("cesello", 170, 730, -22, 200),
                             ("requiem", 940, 1080, 158, 300), ("canone", 780, 920, 158, 230), ("eco", 1010, 890, 158, 200)]:
        posa(tela, pezzo(nome, n), x, y, a)
    d = ImageDraw.Draw(tela)
    for x0, x1, c in [(520, 700, LEGA), (760, 650, CORO)]:
        d.line((x0, 640 if c == LEGA else 1000, x1, 800 if c == LEGA else 830), fill=c, width=6)
    scritta(d, (90, 1440), "LEGA DELL'ORLO", font("Titolo", 46), LEGA, "lm")
    scritta(d, (w - 90, 1440), "IL CORO", font("Titolo", 46), CORO, "rm")
    return tela


def pedine():
    w, h = 1097, 1550
    tela = Image.new("RGBA", (w, h), (255, 255, 255, 255))
    d = ImageDraw.Draw(tela)
    scritta(d, (w / 2, 70), "ORLO NERO - pedine", font("Titolo", 60), FONDO)
    righe = [["cesello", "maglio", "trivella", "cesello", "maglio", "trivella"]] * 2 + \
            [["eco", "canone", "requiem", "eco", "canone", "requiem"]] * 2 + [["roccia0", "roccia1", "roccia2"] * 2] * 2
    for j, riga in enumerate(righe):
        for i, nome in enumerate(riga):
            x, y = 110 + i * 175, 240 + j * 210
            bordo = LEGA if j < 2 else CORO if j < 4 else LINEA
            d.polygon(esagono(x, y, 92, 30), fill=FONDO, outline=bordo, width=6)
            posa(tela, pezzo(nome, 160), x, y)
            d = ImageDraw.Draw(tela)
            if j < 4:
                scritta(d, (x, y + 106), nome.capitalize(), font("TestoForte", 22), FONDO)
    return tela


def scheda(lato):
    w, h = 1198, 1550
    colore = LEGA if lato == "L" else CORO
    tela = Image.new("RGBA", (w, h), FONDO + (255,))
    d = ImageDraw.Draw(tela)
    scritta(d, (w / 2, 80), "LEGA DELL'ORLO" if lato == "L" else "IL CORO", font("Titolo", 72), colore)
    scritta(d, (w / 2, 145), "scheda di volo", font("Testo", 34), TENUE)
    for j, (nome, scafo, spinta, laser, missili, ruolo) in enumerate(NAVI[lato]):
        y = 200 + j * 440
        d.rounded_rectangle((40, y, w - 40, y + 410), 14, outline=colore, width=4)
        posa(tela, pezzo(nome, 340), 215, y + 215)
        d = ImageDraw.Draw(tela)
        scritta(d, (420, y + 55), nome.upper(), font("Titolo", 52), TESTO, "lm")
        scritta(d, (420, y + 105), ruolo, font("Testo", 30), TENUE, "lm")
        for k, (voce, n) in enumerate([("Scafo", scafo), ("Spinta", spinta), ("Laser", laser), ("Missili", missili), ("Calore", 10)]):
            yy = y + 165 + k * 50
            scritta(d, (420, yy), voce, font("TestoForte", 30), TESTO, "lm")
            for i in range(n):
                d.ellipse((570 + i * 42, yy - 15, 600 + i * 42, yy + 15), outline=colore, width=3)
            if n == 0:
                scritta(d, (570, yy), "-", font("Testo", 30), TENUE, "lm")
    return tela


def salva(img, percorso, lato=None, q=88):
    if lato:
        img = img.resize(lato, Image.LANCZOS)
    img.convert("RGB").save(R / percorso, **({} if percorso.endswith(".png") else {"quality": q}))


cop = copertina()
salva(cop, "assets/scansioni/copertina.jpg")
salva(cop, "assets/skin/splash.png", (742, 960))
salva(cop, "web/img/splash.webp", (742, 960))
salva(cop, "ludoteca/copertina.webp", (720, 932))
for k, (madre, w, h, cx, cy) in enumerate([("cantiere", 1256, 1654, 625.5, 846.0),
                                                   ("guglia", 1250, 1656, 625.0, 845.0)]):
    m = mappa(madre, w, h, cx, cy, 11 + k)
    salva(m, f"assets/mappe/{madre}.webp")
    for i in range(4):
        x, y = (i % 2) * w // 2, (i // 2) * h // 2
        salva(m.crop((x, y, x + w // 2, y + h // 2)), f"assets/scansioni/mappa_{k * 4 + i + 1:02d}.jpg", (1198, 1550))
salva(pedine(), "assets/scansioni/pedine.jpg")
salva(scheda("L"), "assets/scansioni/scheda_01.jpg")
salva(scheda("C"), "assets/scansioni/scheda_02.jpg")
