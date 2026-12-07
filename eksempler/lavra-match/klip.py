#!/usr/bin/env python3
"""Klipper grafikken til LAVRA & ALARMO Galaxy Match 3 ud af mockuppen og GIF'en.

    python3 klip.py mockup.png lavra.gif kort.png [udmappe] [sang:seh=cover.gif …]

mockup.png er "Neon Galaxy Bridal Match-3 Game UI" (1672x941),
lavra.gif er den animerede LAVRA med Alarmo (436x390, 9 billeder),
kort.png er eventyrkortet "Lavra and Alarmo's Galaxy Adventure Map" (1672x941).
"""
import sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

MOCK, GIF, KORT = sys.argv[1], sys.argv[2], sys.argv[3]
UD = sys.argv[4] if len(sys.argv) > 4 else "."
u = Image.open(MOCK).convert("RGB")
SK = 1136 / u.width            # spillets vindue er 1136x640

# ── brikkerne: brættets gitter i mockuppen (8 søjler, 7 rækker) ──
XS = [764, 846, 919, 1003, 1077, 1155, 1239, 1313, 1391]
YS = [178, 249, 319, 396, 468, 538, 611, 681]


def frilæg(im, t0=38, t1=55, str=96):
    """Fjerner den lilla flise bag en brik: alt der ligner kanten bliver gennemsigtigt."""
    a = np.asarray(im.convert("RGB")).astype(float)
    kant = np.concatenate([a[:4].reshape(-1, 3), a[-4:].reshape(-1, 3),
                           a[:, :4].reshape(-1, 3), a[:, -4:].reshape(-1, 3)])
    bg = np.median(kant, axis=0)
    d = np.sqrt(((a - bg) ** 2).sum(axis=2))
    al = Image.fromarray((np.clip((d - t0) / t1, 0, 1) * 255).astype("uint8")).filter(ImageFilter.GaussianBlur(0.6))
    ud = im.convert("RGBA")
    ud.putalpha(al)
    w, h = ud.size
    s = max(w, h)
    sq = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    sq.alpha_composite(ud, ((s - w) // 2, (s - h) // 2))
    return sq.resize((str, str), Image.LANCZOS)


def celle(r, c, pad=3):
    return u.crop((XS[c] + pad, YS[r] + pad, XS[c + 1] - pad, YS[r + 1] - pad))


for navn, (r, c) in {"bamse": (2, 5), "regnbue": (0, 1), "krystal": (0, 2),
                     "hjerte": (0, 3), "stjerne": (0, 4), "slik": (0, 6)}.items():
    frilæg(celle(r, c)).save(f"{UD}/{navn}.png")

# ── boosterne: hammeren frilægges, bomben og hvirvlen er runde ──
frilæg(u.crop((1504, 484, 1568, 560)), t0=45, t1=50).save(f"{UD}/hammer.png")


def rund(box, ud, str=96):
    im = u.crop(box).convert("RGBA").resize((str * 4, str * 4), Image.LANCZOS)
    m = Image.new("L", im.size, 0)
    ImageDraw.Draw(m).ellipse((6, 6, im.width - 6, im.height - 6), fill=255)
    im.putalpha(m)
    im.resize((str, str), Image.LANCZOS).save(f"{UD}/{ud}.png")


rund((1502, 578, 1568, 644), "bombe")
rund((1500, 656, 1572, 728), "hvirvel")


# ── baggrunden: mockuppen uden tal, brikker og mål (dem tegner spillet selv) ──
bg = u.copy()
d = ImageDraw.Draw(bg)


def farve(x, y):
    return u.getpixel((x, y))


def visk(x0, y0, x1, y1):
    """Visker et felt ud: hver række blandes jævnt fra venstre til højre kant."""
    for y in range(y0, y1):
        a = np.array(u.getpixel((x0 - 1, y)), float)
        b = np.array(u.getpixel((x1 + 1, y)), float)
        for x in range(x0, x1 + 1):
            t = (x - x0) / max(1, x1 - x0)
            bg.putpixel((x, y), tuple(int(v) for v in a * (1 - t) + b * t))


# tallene i topbjælken
visk(1020, 60, 1078, 114)    # LEVEL 01
visk(1112, 64, 1268, 116)    # 1,200
visk(1374, 58, 1462, 116)    # 24
# brættet: mørk flade (spillet tegner fliserne)
d.rectangle((XS[0] - 2, YS[0] - 2, XS[-1] + 2, YS[-1] + 2), fill=(26, 10, 52))
# målene
d.rectangle((1436, 192, 1640, 398), fill=farve(1438, 300))
# tallene i booster-mærkerne: hvide cirkler uden "3"
for cy in (533, 615, 700):
    d.ellipse((1580, cy - 17, 1616, cy + 17), fill=(250, 250, 255))
bg.resize((1136, 640), Image.LANCZOS).save(f"{UD}/bg.png")

# startskærmens baggrund: mockuppen sløret og mørkere
from PIL import ImageEnhance
st = ImageEnhance.Brightness(u.filter(ImageFilter.GaussianBlur(18))).enhance(0.45)
st.resize((1136, 640), Image.LANCZOS).save(f"{UD}/start.png")

def blød_kant(im, r=26):
    """Bløde kanter, så billedet glider ind i baggrunden."""
    im = im.convert("RGBA")
    m = Image.new("L", im.size, 0)
    ImageDraw.Draw(m).rounded_rectangle((r, r, im.width - r, im.height - r), radius=r, fill=255)
    im.putalpha(m.filter(ImageFilter.GaussianBlur(r / 2)))
    return im


# logoet til startskærmen
blød_kant(u.crop((400, 0, 885, 196)), 22).save(f"{UD}/logo.png")
# Alarmo-knappen til startskærmen
u.crop((848, 726, 1312, 906)).save(f"{UD}/hug.png")

# ── LAVRA-animationen ──
g = Image.open(GIF)
for i in range(g.n_frames):
    g.seek(i)
    blød_kant(g.convert("RGB"), 30).save(f"{UD}/lavra{i}.png")
# eventyrkortet i spillets størrelse
Image.open(KORT).convert("RGB").resize((1136, 640), Image.LANCZOS).save(f"{UD}/kort.png")

# animerede sang-covers: python3 klip.py … sang:seh=cover.gif sang:strand=cover2.gif
for a in sys.argv[5:]:
    if a.startswith("sang:") and "=" in a:
        navn, fil = a[5:].split("=", 1)
        sg = Image.open(fil)
        for i in range(sg.n_frames):
            sg.seek(i)
            sg.convert("RGB").save(f"{UD}/sang-{navn}{i}.png")

print(f"klippet {g.n_frames} billeder af LAVRA og grafikken til {UD}")
