#!/usr/bin/env python3
"""Makes LastWatch-Guild/PlacesData.lua. Where things are comes from pfQuest by Shagu (MIT license, github.com/shagu/pfQuest).
Run: python3 tools/places.py /path/to/pfQuest      Never edit PlacesData.lua by hand."""
import re, sys, pathlib
P = pathlib.Path(sys.argv[1]); OUT = pathlib.Path(__file__).parent.parent / "LastWatch-Guild/PlacesData.lua"
rd = lambda f: (P / "db" / f).read_text(encoding="utf8")
names = lambda f: {int(a): b.replace("\\'", "'") for a, b in re.findall(r'\[(\d+)\] = "((?:[^"\\]|\\.)*)"', rd(f))}
def body(f):
    o = {}
    for i, b in re.findall(r'\n  \[(\d+)\] = \{(.*?)\n  \}', rd(f), re.S):
        fac = re.search(r'\["fac"\] = "(\w+)"', b); lvl = re.search(r'\["lvl"\] = "([\d-]+)"', b)
        o[int(i)] = dict(at=[(float(x), float(y), int(z)) for x, y, z in re.findall(r'\{ ([\d.]+), ([\d.]+), (\d+), \d+ \}', b)], fac=fac and fac[1], lvl=lvl and lvl[1])
    return o
U, O, UN, ON = body("units.lua"), body("objects.lua"), names("enUS/units.lua"), names("enUS/objects.lua")
meta = {k: re.findall(r'\[(-?\d+)\] = "?(\w*)', b) for k, b in re.findall(r'\n  \["(\w+)"\] = \{(.*?)\n  \}', rd("meta.lua"), re.S)}
AREA = {14:1411,215:1412,17:1413,36:1416,45:1417,3:1418,4:1419,85:1420,130:1421,28:1422,139:1423,267:1424,47:1425,1:1426,51:1427,46:1428,12:1429,41:1430,
 10:1431,38:1432,44:1433,33:1434,8:1435,40:1436,11:1437,141:1438,148:1439,331:1440,400:1441,406:1442,405:1443,357:1444,15:1445,440:1446,16:1447,361:1448,
 490:1449,493:1450,1377:1451,618:1452,1519:1453,1637:1454,1537:1455,1638:1456,1657:1457,1497:1458}
# Forever draws these four maps to a different size than the old game did: new = old * a + b, across and down.
FIX = {1412: (.8316, 7.1454, .8401, 12.8234), 1423: (.9121, -2.628, .9007, -3.7987), 1433: (1, -5.06, 1, .03), 1453: (.7735, 19.7089, .7737, 24.4328)}
CITY = {1453, 1454, 1455, 1456, 1457, 1458, 1450}
out = {}
def add(kind, name, at, fac, extra="", near=0.0):
    for x, y, z in at:
        m = AREA.get(z)
        if not m: continue
        if m in FIX: a, b, c, d = FIX[m]; x, y = round(x * a + b, 1), round(y * c + d, 1)
        l = out.setdefault(m, [])
        if any(k == kind and (n == name or near) and abs(x - a) <= max(near, .6) and abs(y - b) <= max(near, .6) for k, a, b, n, f, e in l): continue
        l.append((kind, x, y, name, {"A": 1, "H": 2}.get(fac, 0), extra))
for kind, key in (("flight", "flight"), ("inn", "innkeeper"), ("mail", "mailbox"), ("bank", "banker"), ("auction", "auctioneer"), ("stable", "stablemaster"), ("repair", "repair"), ("rare", "rares")):
    for i, f in meta[key]:
        n = int(i); src, nm = (U, UN) if n > 0 else (O, ON); e = src.get(abs(n))
        if not e: continue
        fac = e["fac"] if kind == "rare" else (e["fac"] or (f if f in ("A", "H") else None))
        at = e["at"][:3] if kind == "rare" else e["at"]
        add(kind, "" if kind == "mail" else nm.get(abs(n), ""), at, None if kind == "rare" else fac, e["lvl"] or "" if kind == "rare" else "", 1.5 if kind in ("bank", "auction") else 0)
for i, n in ON.items():
    if i in O and re.search(r"(?<!Corrupted )(?:Anvil|Forge)$", n) and "Legion" not in n: add("forge", "Forge and anvil", O[i]["at"], None, "", 2.0)
# Dungeon and raid entrances (hand-kept: the way in on the zone's map, and the levels it's for)
for m, x, y, n, l in ((1454,52,49,"Ragefire Chasm","13-18"),(1413,46,36,"Wailing Caverns","17-24"),(1436,42.5,71.7,"The Deadmines","17-26"),(1421,44.8,67.8,"Shadowfang Keep","22-30"),
  (1440,14.1,14.2,"Blackfathom Deeps","24-32"),(1453,52.5,70.1,"The Stockade","24-32"),(1426,24.3,39.8,"Gnomeregan","29-38"),(1413,42.3,89.9,"Razorfen Kraul","29-38"),(1420,82.6,33.8,"Scarlet Monastery","34-45"),
  (1413,49,93.9,"Razorfen Downs","37-46"),(1418,44.4,12.2,"Uldaman","41-51"),(1446,38.7,20.1,"Zul'Farrak","44-54"),(1443,29.1,62.6,"Maraudon","46-55"),(1435,69.9,53.6,"Sunken Temple","50-56"),
  (1428,29.4,38.3,"Blackrock Mountain","52-60"),(1427,34.8,85.3,"Blackrock Mountain","52-60"),(1444,58.9,41.5,"Dire Maul","55-60"),(1423,25.9,10.3,"Stratholme","58-60"),(1422,69.7,73.2,"Scholomance","58-60"),
  (1445,52.6,76.8,"Onyxia's Lair","60, raid")):
    out.setdefault(m, []).append(("dungeon", x, y, n, 0, l))
# Trainers, Alliance. pfQuest knows where these people stand but not that they teach, so the names are kept here and each one is
# looked up there. A name it doesn't know is reported and left out, never guessed.
T = """WARRIOR: Llane Beshere, Lyria Du Lac, Wu Shen, Ilsa Corbin, Thran Khorman, Granis Swiftaxe, Bilban Tosslespanner, Kelstrum Stonebreaker, Kelv Sternhammer, Alyissia, Kyra Windblade, Sildanair, Arias'ta Bladesinger, Darnath Bladesinger
PALADIN: Brother Sammuel, Brother Wilhelm, Arthur the Faithful, Lord Grayson Shadowbreaker, Katherine the Pure, Bromos Grummner, Azar Stronghammer, Brandur Ironhammer, Beldruk Doombrow, Valgar Highforge
HUNTER: Einris Brightspear, Thorfin Stoneshield, Ulfir Ironbeard, Thorgas Grimson, Grif Wildheart, Regnus Thundergranite, Daera Brightspear, Olmin Burningbeard, Ayanna Everstride, Dazalar, Jocaste, Dorion, Jeen'ra Nightrunner
ROGUE: Jorik Kerridan, Keryn Sylvius, Osborne the Night Man, Solm Hargrin, Hogral Bakkan, Hulfdan Blackbeard, Fenthwick, Ormyr Flinteye, Frahun Shadewhisper, Jannok Breezesong, Syurna, Erion Shadewhisper, Anishar
PRIEST: Priestess Anetta, Priestess Josetta, Brother Benjamin, Brother Joshua, High Priestess Laurena, Branstock Khalder, Maxan Anvol, Toldren Deepiron, High Priest Rohan, Theodrus Frostbeard, Braenna Flintcrag, Shanda, Laurna Morninglight, Jandria, Astarii Starseeker, Lariia
MAGE: Khelden Bremen, Zaldimar Wefhellt, Jennea Cannon, Elsharin, Marryk Nurribit, Magis Sparkmantle, Dink, Bink, Juli Stormkettle, Nittlebur Sparkfizzle
WARLOCK: Drusilla La Salle, Maximillian Crowe, Ursula Deline, Demisette Cloyce, Sandahl, Alamar Grimm, Gimrizz Shadowcog, Thistleheart, Briarthorn, Alexander Calder
DRUID: Mardant Strongoak, Kal, Mathrengyl Bearwalker, Denatharion, Fylerian Nightwing, Sheldras Moontree, Maldryn, Theridran, Loganaar"""
J = """Alchemy: Alchemist Mallory, Lilyssia Nightbreeze, Tally Berryfizz, Vosur Brakthel, Ainethil, Milla Fairancora, Sylvanna Forestmoon, Cyndra Kindwhisper, Alchemist Narett, Ghak Healtouch
Blacksmithing: Smith Argus, Therum Deepforge, Tognus Flintfire, Bengus Deepforge, Groum Stonebeard, Delfrum Flintbeard, Clarise Gnarltree, Rotgath Stonebeard
Enchanting: Lucan Cordell, Betty Quin, Gimble Thistlefuzz, Thonys Pillarstone, Taladan, Lalina Summermoon, Alanna Raveneye, Kitta Firewind
Engineering: Lilliam Sparkspindle, Sprite Jumpsprocket, Bronk Guzzlegear, Springspindle Fizzlegear, Jemma Quikswitch, Trixie Quikswitch, Jenna Lemkenilli, Finbus Geargrind
Leatherworking: Adele Fielder, Simon Tanner, Randal Worth, Fimble Finespindle, Gretta Finespindle, Telonis, Darianna, Faldron, Nadyia Maneweaver, Aayndia Floralwind
Tailoring: Eldrin, Georgio Bolero, Sellandus, Lawrence Schneider, Jormund Stonebrow, Uthrar Threx, Me'lynn, Trianna, Timothy Worthington, Grondal Moonbreeze
Herbalism: Herbalist Pomeroy, Tannysa, Shylamiir, Reyna Stonebranch, Firodren Mooncaller, Malorne Bladeleaf, Brant Jasperbloom, Kali Healtouch, Telurinon Moonshadow
Mining: Gelman Stonehand, Geofram Bouldertoe, Yarr Hammerstone, Dank Drizzlecut, Kurdram Stonehammer, Brock Stoneseeker, Matt Johnson
Skinning: Helene Peltskinner, Maris Granger, Balthus Stoneflayer, Eladriel, Radnaal Maneweaver, Jayla
Cooking: Tomas, Stephen Ryback, Gremlock Pilsnor, Daryl Riknussun, Alegorn, Zarrin, Cook Ghilm
First Aid: Michelle Belle, Shaina Fuller, Thamner Pol, Nissa Firestone, Dannelor, Byancie, Fremal Doohickey
Fishing: Lee Brown, Arnold Leland, Paxton Ganter, Grimnur Stonebrand, Astaia, Gwennyth Bly'Leggonde, Matthew Hooper, Myizz Luckycatch, Harold Riggs
Weapons: Woo Ping, Bixi Wobblebonk, Buliwyf Stonehand, Ilyenia Moonfire
Riding: Randal Hunter, Ultham Ironhorn, Jartsam, Binjy Featherwhistle"""
by = {}
for i, n in UN.items(): by.setdefault(n, []).append(i)
missing = []
for kind, text in (("class", T), ("prof", J)):
    for line in text.splitlines():
        what, who = line.split(": ", 1)
        for n in who.split(", "):
            hit = [i for i in by.get(n, []) if U.get(i, {}).get("at") and (U[i]["fac"] or "A") != "H"]
            if not hit: missing.append(f"{n} ({what})"); continue
            add(kind, n, U[hit[0]]["at"], "A" if n != "Loganaar" else None, what)
# Someone near a border is on two maps in the old data. Keep the city, or else the map they're further inside of.
HOME = {"Gorrik": 1418, "Innkeeper Shul'kar": 1418, "Greth": 1418, "Zarise": 1424, "Innkeeper Shay": 1424, "Theodore Mont Claire": 1424,
        "Baritanas Skyriver": 1443, "Innkeeper Lyshaerya": 1443, "Shelgrayn": 1443, "Shaethis Darkoak": 0, "Sulhasa": 0}
seen = {}
for m, l in out.items():
    for p in l:
        if p[0] not in ("mail", "forge", "rare", "dungeon"): seen.setdefault((p[0], p[3]), []).append((m, p))
for (k, n), l in seen.items():
    if len({m for m, _ in l}) < 2: continue
    if HOME.get(n) == 0: best = 0          # flight masters who only stood there in the old game
    elif n in HOME and any(m == HOME[n] for m, _ in l): best = HOME[n]
    else: best = max(l, key=lambda e: (e[0] in CITY, min(e[1][1], 100 - e[1][1], e[1][2], 100 - e[1][2])))[0]
    for m, p in l:
        if m != best: out[m].remove(p)
q = lambda s: '"' + s.replace('\\', '').replace('"', '') + '"'
L = ["-- Made by tools/places.py. Don't edit by hand.", "-- Where things are: pfQuest by Shagu (Eric Mauser), MIT license, github.com/shagu/pfQuest. See CREDITS.md.",
     "-- [map] = { kind, x, y, name, side (0 both, 1 Alliance, 2 Horde), and for trainers what they teach, for rares and dungeons the level }", "local _, ns = ...", "ns.PlacesData = {"]
for m in sorted(out):
    L.append(f"  [{m}] = {{")
    for k, x, y, n, f, e in sorted(out[m]): L.append(f"    {{ {q(k)}, {x:g}, {y:g}, {q(n)}, {f}, {q(e)} }},")
    L.append("  },")
L.append("}"); OUT.write_text("\n".join(L) + "\n")
import collections
print(collections.Counter(k for l in out.values() for k, *_ in l)); print("not found:", missing); print(OUT.stat().st_size, "bytes")
