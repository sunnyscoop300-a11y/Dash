#!/usr/bin/env python3
# drtv-mini/hent.py — hjælperen til DRTV Mini (eksempler/drtv-mini.Dash).
# Henter DRTV's katalog (det samme, som dr.dk/drtv selv bruger) og skriver det
# som simple tab-linjer, som Dash-appen kan læse. Kun Pythons standardbibliotek.
#
#   python3 hent.py side  /ultra                 UD.tsv   rækker og programmer
#   python3 hent.py serie /serie/kreabix_372190  UD.tsv   sæsoner og afsnit
#   python3 hent.py billeder ØNSKER.tsv                   url<TAB>png pr. linje
#   python3 hent.py stream https://www.dr.dk/drtv/se/... UD.txt MAPPE
#                       → OK / billed-url / lyd-url / undertekst-fil (til appens egen afspiller)
#
# Uden login giver DR's katalog en børneprofil, så Ultra, Ramasjang og
# Minisjang virker. Selve afspilningen klarer mpv + yt-dlp.
import json, os, re, sys, urllib.request

API = "https://production-cdn.dr-massive.com/api"
FÆLLES = "device=web_browser&item_detail_expand=all&lang=da"


def hent(url):
    req = urllib.request.Request(url, headers={"User-Agent": "DRTV-Mini/1.0", "Accept-Encoding": "identity"})
    with urllib.request.urlopen(req, timeout=20) as r:
        return r.read()


def side(sti):
    q = urllib.request.quote(sti, safe="/_-")
    return json.loads(hent(f"{API}/page?{FÆLLES}&max_list_prefetch=5&path={q}"))


def liste(lid, n=24):
    return json.loads(hent(f"{API}/lists/{lid}?{FÆLLES}&page=1&page_size={n}"))


def ren(s):
    return re.sub(r"[\t\r\n]+", " ", str(s or "")).strip()


def billed_url(item):
    b = item.get("images") or {}
    u = b.get("tile") or b.get("wallpaper") or b.get("poster") or ""
    # DR skalerer selv billedet: små kort er nok
    u = re.sub(r"Width=\d+", "Width=320", u)
    u = re.sub(r"Height=\d+", "Height=180", u)
    return u


def png_sti(data, item):
    return f"{data}/billeder/{item.get('id', 'x')}.png"


def kort(item, data):
    return "\t".join(["I", ren(item.get("type")), ren(item.get("title")), ren(item.get("path")),
                      ren(item.get("watchPath")), billed_url(item), png_sti(data, item),
                      ren(item.get("duration") or ""), ren(item.get("shortDescription"))])


def cmd_side(sti, ud, data):
    d = side(sti)
    linjer = ["OK\t" + ren(d.get("title"))]
    for e in d.get("entries", []):
        l = e.get("list")
        if not l:
            continue
        items = l.get("items") or []
        if not items and l.get("id"):
            try:
                items = liste(l["id"]).get("items") or []
            except Exception:
                items = []
        if not items:
            continue
        titel = ren(e.get("title")) or "Udvalgt"
        linjer.append("R\t" + titel)
        for it in items:
            linjer.append(kort(it, data))
    skriv(ud, linjer)


def afsnit_af(sæson_item):
    eps = (sæson_item.get("episodes") or {}).get("items") or []
    return eps


def cmd_serie(sti, ud, data):
    d = side(sti)
    it = (d.get("entries") or [{}])[0].get("item") or {}
    show = it.get("show") or (it.get("season") or {}).get("show") or it
    titel = ren(show.get("title") or it.get("title"))
    # seriens eget billede (ikke et afsnits)
    vis = next((x for x in (show, it.get("season") or {}, it) if billed_url(x)), {})
    vis_png = f"{data}/billeder/{vis.get('id', 'x')}-serie.png" if vis else ""
    linjer = ["OK\t" + titel + "\t" + ren(show.get("shortDescription") or it.get("shortDescription"))
              + "\t" + billed_url(vis) + "\t" + vis_png]
    sæsoner = ((show.get("seasons") or {}).get("items")) or []
    if not sæsoner:
        # en film eller et enkelt program: ét "afsnit"
        if it.get("watchPath"):
            linjer.append("S\t" + titel)
            linjer.append(afsnit_linje(it, data))
        skriv(ud, linjer)
        return
    kendt = it.get("season") or (it if it.get("episodes") else {})
    for s in sæsoner:
        linjer.append("S\t" + ren(s.get("title")))
        eps = afsnit_af(s)
        if not eps and kendt and s.get("id") == kendt.get("id"):
            eps = afsnit_af(kendt)
        if not eps and s.get("path"):
            try:
                sd = side(s["path"])
                si = (sd.get("entries") or [{}])[0].get("item") or {}
                eps = afsnit_af(si)
            except Exception:
                eps = []
        for e in eps:
            linjer.append(afsnit_linje(e, data))
        skriv(ud, linjer + ["..."])   # så appen kan vise noget, mens resten hentes
    skriv(ud, linjer)


def afsnit_linje(e, data):
    return "\t".join(["A", ren(e.get("episodeNumber") or ""), ren(e.get("episodeName") or e.get("title")),
                      ren(e.get("watchPath")), ren(e.get("duration") or ""), ren(e.get("shortDescription")),
                      billed_url(e), png_sti(data, e)])


def cmd_billeder(fil):
    import subprocess
    for l in open(fil, encoding="utf-8"):
        f = l.rstrip("\n").split("\t")
        if len(f) < 2 or not f[0] or os.path.exists(f[1]):
            continue
        try:
            b = hent(f[0])
            os.makedirs(os.path.dirname(f[1]), exist_ok=True)
            if not b.startswith(b"\x89PNG"):
                # DR sender somme tider JPEG/WebP: lav det om til PNG
                r = subprocess.run(["magick", "-", "png:-"], input=b, capture_output=True)
                if r.returncode != 0 or not r.stdout.startswith(b"\x89PNG"):
                    continue
                b = r.stdout
            with open(f[1] + ".tmp", "wb") as o:
                o.write(b)
            os.replace(f[1] + ".tmp", f[1])
        except Exception:
            pass


def cmd_stream(url, ud, mappe):
    # adresserne på billede og lyd (540p er rigeligt til appens vindue) og
    # de danske undertekster som en .vtt-fil, som ffmpeg kan brænde ind
    import glob, subprocess
    os.makedirs(mappe, exist_ok=True)
    for g in glob.glob(mappe + "/ut*"):
        os.remove(g)
    r = subprocess.run(["yt-dlp", "-g", "-f", "bv*[height<=720]+ba/b[height<=720]/b", url],
                       capture_output=True, text=True)
    lin = [l for l in r.stdout.splitlines() if l.startswith("http")]
    if r.returncode != 0 or not lin:
        fejl = (r.stderr.strip().splitlines() or ["ukendt fejl"])[-1]
        skriv(ud, ["ERR\t" + ren(fejl)])
        return
    video = lin[0]
    lyd = lin[1] if len(lin) > 1 else lin[0]
    subprocess.run(["yt-dlp", "--skip-download", "--write-subs", "--sub-langs", "da.*,da,dan",
                    "--sub-format", "vtt", "-o", mappe + "/ut", url], capture_output=True)
    ut = sorted(glob.glob(mappe + "/ut*.vtt"))
    skriv(ud, ["OK", video, lyd, ut[0] if ut else ""])


def skriv(ud, linjer):
    with open(ud + ".tmp", "w", encoding="utf-8") as o:
        o.write("\n".join(linjer) + "\n")
    os.replace(ud + ".tmp", ud)


def main():
    a = sys.argv[1:]
    data = os.environ.get("DRTV_DATA", os.path.expanduser("~/.local/share/drtv-mini"))
    try:
        if a[0] == "side":
            cmd_side(a[1], a[2], data)
        elif a[0] == "serie":
            cmd_serie(a[1], a[2], data)
        elif a[0] == "billeder":
            cmd_billeder(a[1])
        elif a[0] == "stream":
            cmd_stream(a[1], a[2], a[3])
    except Exception as e:
        if len(a) > 2:
            skriv(a[2], ["ERR\tDRTV svarede ikke: " + ren(e)])
        sys.exit(1)


main()
