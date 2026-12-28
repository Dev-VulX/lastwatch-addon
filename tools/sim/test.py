"""Checks that have to hold before a release: python3 test.py [OLD_VERSION_FOLDER]"""
from sim import *
OLD = sys.argv[1] if len(sys.argv) > 1 else None
bad = 0
def check(what, ok, note=""):
    global bad
    if not ok: bad += 1
    print(("ok    " if ok else "WRONG ") + what + (("   " + str(note)) if note != "" else ""))
def world(n=40):
    g = Game(); g.do((HERE / "guild.lua").read_bytes()); g.do("GUILD(%d)" % n)
    g.do('''function JOIN(i, dir, saved) local me = G.Player(G.roster[i]); local r = RECORD(i); r.t = G.base - 3000
      for s = 1, 17 do me.gear[s] = 2000 + s * 13 + i end; saved = saved or {}; saved.members = saved.members or {}; saved.members[me.row.name] = saved.members[me.row.name] or r; saved.settings = saved.settings or {}; saved.account = saved.account or { chars = { [me.row.name] = "Last Watch" } }
      G.Load(me, dir, READ, { LastWatchGuildDB = saved }); G.RosterChanged(); return me end
    WEAR = function(p, slot, id) p.gear[slot] = id; G.cur = p; p.ns.Profile.UpdateAll() end
    ENC = function(p, x) return p.ns.Serialize.Encode(x) end''')
    return g
def noerr(g, what):
    e = g.errors()
    caught = py(g.do('local o = {}; for _, p in ipairs(G.players) do for _, e in ipairs(p.ns.db.debug.errors) do o[#o + 1] = e.where .. ": " .. e.text:sub(1, 200) end end return table.concat(o, "; ", 1, math.min(5, #o))'))
    check(what + ": no errors", not e and not caught, (list(e)[:3], caught) if e or caught else "")

g = world()
g.do('A = JOIN(1, "%s"); B = JOIN(11, "%s"); C2 = JOIN(2, "%s"); G.Advance(600)' % (ADDON, ADDON, ADDON))
same = '''local a, b = A.ns.db.members[B.row.name], B.ns.Profile.Mine(); for _, k in ipairs({ "class", "level", "gear", "gearInfo", "profs", "main" }) do if ENC(A, a and a[k] or "-") ~= ENC(B, b[k] or "-") then return k end end
  if ENC(A, a.stats.game) ~= ENC(B, b.stats.game) then return "game" end if ENC(A, a.stats.snaps) ~= ENC(B, b.stats.snaps) then return "snaps" end return "same"'''
check("a member's sheet arrives whole at an officer", py(g.do(same)) == "same", py(g.do(same)))
check("a member doesn't keep other people's statistics page", py(g.do('local r = B.ns.db.members[A.row.name]; return r and r.gear[5] ~= nil and not (r.stats.game and next(r.stats.game))')))
g.do('''SENT = B.byKind.i or 0; local r = B.ns.Profile.Mine(); WEAR(B, 5, 7777); r.stats.game[7] = 99999; local p = next(r.profs); r.profs[p].recipes["New One"] = 5; r.profs[p].mats["New One"] = { y = 1, r = { { id = 1, n = 2, nm = "Dust" } } }; r.t = B.env.time(); G.cur = B; B.ns.Sync.MineChanged(); G.Advance(1500)''')
check("changes arrive (gear, one statistic, one recipe)", py(g.do(same)) == "same", py(g.do(same)))
n = py(g.do('return (B.byKind.i or 0) - SENT'))
check("and take a handful of messages, not a hundred", n <= 25, "%d pieces" % n)
g.do('local r = B.ns.Profile.Mine(); local p = next(r.profs); r.profs[p] = nil; r.t = B.env.time(); G.cur = B; B.ns.Sync.MineChanged(); G.Advance(1500)')
check("a dropped profession goes away", py(g.do(same)) == "same", py(g.do(same)))
# errors
g.do('G.cur = B; B.env.DevVulxErrors.Record("error", "Interface/AddOns/Tendwell/Core.lua:12: attempt to index nil", "stack here", "Tendwell"); G.Advance(400)')
check("a member's error reaches the Guild Leader", py(g.do('for _, e in ipairs(A.ns.ErrorShare.List()) do if e.a == "Tendwell" and e.who[B.row.name] then return true end end return false')))
g.do('A.online = false; A.row.online = false; G.RosterChanged(); G.Advance(200); G.cur = B; B.env.DevVulxErrors.Record("error", "Interface/AddOns/LastWatch-Guild/Runs.lua:99: while the leader is away", "", "LastWatch-Guild"); G.Advance(500)')
check("with him away, an officer holds it", py(g.do('return #C2.ns.ErrorShare.List() == 1')))
g.do('A.online = true; A.row.online = true; B.online = false; B.row.online = false; G.RosterChanged(); A.reborn = true; G.cur = A; SAVED = A.env.LastWatchGuildDB; table.remove(G.players, 1); A = JOIN(1, "%s", SAVED); G.Advance(700)' % ADDON)
check("and passes it on when he's back, with the right name", py(g.do('for _, e in ipairs(A.ns.ErrorShare.List()) do if e.m:find("while the leader") and e.who[B.row.name] and not e.who[C2.row.name] then return true end end return false')))
check("sent once, not over and over", py(g.do('local n = C2.ns.ErrorShare.stats.passed; G.Advance(1800); return C2.ns.ErrorShare.stats.passed == n')))
check("an outsider can't put an error on the list", py(g.do('local n = #A.ns.ErrorShare.List(); G.Event(A, "CHAT_MSG_ADDON", "LastWatch", "z~1~1~1~" .. A.ns.Serialize.Encode({ e = { { a = "x", v = "1", m = "bad", t = 1.79e9, w = { ["Some One"] = 1 } } } }), "WHISPER", "Some One"); return #A.ns.ErrorShare.List() == n')))
check("the report has them", py(g.do('G.cur = A; return A.ns.DebugLog.Report():find("while the leader is away", 1, true) ~= nil')))
# saved file
g.do('G.cur = A; BEFORE = {}; for n, r in pairs(A.ns.db.members) do BEFORE[n] = ENC(A, r.profs or {}) end G.Event(A, "PLAYER_LOGOUT")')
check("recipe book leaves the lists out of the file", py(g.do('local r = A.env.LastWatchGuildDB.members[C2.row.name]; for _, p in pairs(r.profs) do if p.mats then return false end end return true')))
check("and puts them back", py(g.do('G.cur = A; A.ns.Sync.OpenBook(); for n, r in pairs(A.ns.db.members) do if ENC(A, r.profs or {}) ~= BEFORE[n] then return n end end return "all"')) == "all")
import json as js
d = js.loads(g.do('G.cur = A; return (A.ns.Export.Build())'))
check("the website copy reads as JSON, with everybody in it", len(d["members"]) == 40 and len(d["characters"]) >= 3, len(d["characters"]))
noerr(g, "three players")

# catching up on orders, bank requests and the board
g = world()
g.do('A = JOIN(1, "%s"); B = JOIN(11, "%s"); G.Advance(300)' % (ADDON, ADDON))
g.do('G.cur = A; A.ns.Board.Write("ran", "test:1", {}) ; for i = 1, 12 do A.ns.db.orders = A.ns.db.orders or {} end; ORD = 0')
g.do('''G.cur = B; local O = B.ns.Orders; for i = 1, 6 do local now = B.env.time(); local id = B.row.name .. "#" .. i; B.ns.db.orders[id] = O._Clean({ id = id, rev = 1, by = B.row.name, last = B.row.name, made = now, t = now, state = "open", recipe = "Recipe " .. i, prof = "Alchemy", qty = 1 }) end
  HAD = 0; for _ in pairs(B.ns.db.orders) do HAD = HAD + 1 end; C2 = JOIN(12, "%s"); G.Advance(300)''' % ADDON)
r = py(g.do('local n, m = 0, 0; for _ in pairs(C2.ns.db.orders) do n = n + 1 end for _ in pairs(A.ns.db.orders) do m = m + 1 end return { n, m, HAD }'))
check("someone logging in gets the orders they missed", r[2] > 0 and r[0] == r[2], r)
check("without anybody reading out the whole list", py(g.do('return (G.stats.C and G.stats.C.n or 0) == 0 and (G.stats.n and G.stats.n.n or 0) == 0')))
noerr(g, "catching up")

# the permanent record
g = world()
g.do('''local function Rec(who, a, b) local db = {}; for i = a, b do local t = G.base - 86400 * (i %% 25) - i * 60; local id = t .. ":" .. who .. ":" .. (100000 + i); db[id] = { id = id, k = "join", n = "Newcomer " .. i, t = t, lv = 5 } end return db end
  local x = Rec(G.roster[1].name, 1, 400); local y = {}; for k, v in pairs(x) do y[k] = {}; for a, b in pairs(v) do y[k][a] = b end end
  local extra = Rec(G.roster[2].name, 401, 403); for k, v in pairs(extra) do y[k] = v end
  A = JOIN(1, "%s", { records = x }); B = JOIN(2, "%s", { records = y }); G.Advance(900)''' % (ADDON, ADDON))
r = py(g.do('local n = 0; for _, e in pairs(A.ns.db.records) do if e.k == "join" and e.n:find("^Newcomer") then n = n + 1 end end return n'))
check("the permanent record fills in what's missing", r == 403, r)
r = py(g.do('return G.stats.r and G.stats.r.n or 0'))
check("by sending the days that differ, not the month", r < 150, "%d pieces" % r)
noerr(g, "records")

# people who left, and the size of things
g = world()
g.do('''local m = {}; m["Gone Longago"] = RECORD(5); m["Gone Longago"].name = "Gone Longago"; m["Gone Lately"] = RECORD(6); m["Gone Lately"].name = "Gone Lately"
  A = JOIN(1, "%s", { members = m, goneSince = { ["Gone Longago"] = G.base - 70 * 86400 } }); G.Advance(200)''' % ADDON)
check("a sheet from someone gone two months is put away, a recent one stays", py(g.do('return A.ns.db.members["Gone Longago"] == nil and A.ns.db.members["Gone Lately"] ~= nil')))
g.do('G.cur = A; FILL(A); A.ns.Export._SetRoom(600000); A.ns.Export.SaveUpload("logout"); SEEN = {}; TIMES = 0')
g.do('''for k = 1, 30 do G.cur = A; G.Event(A, "PLAYER_LOGOUT"); for n in A.ns.db.upload:match('"characters":(.*)'):gmatch('"level":%d+,"name":"([^"]+)"') do SEEN[n] = true end A.ns.Sync.OpenBook() end''')
r = py(g.do('local w, s = 0, 0; for n, r in pairs(A.ns.db.members) do if A.ns.RosterMap()[n] and r.level then w = w + 1; if SEEN[n] then s = s + 1 end end end return { s, w }'))
check("when the copy is too small for everybody, everybody still gets a turn", r[0] == r[1], r)
noerr(g, "leavers and copies")

if OLD:
    g = world()
    g.do('A = JOIN(1, "%s"); B = JOIN(11, "%s"); C2 = JOIN(2, "%s"); D = JOIN(12, "%s"); G.Advance(1500)' % (ADDON, OLD, OLD, ADDON))
    pairs_ = [("new officer", "A", "old member", "B"), ("old member", "B", "new officer", "A"), ("old officer", "C2", "new member", "D"), ("new member", "D", "old officer", "C2"), ("old member", "B", "new member", "D")]
    for a, x, b, y in pairs_:
        check("%s has the %s's sheet" % (a, b), py(g.do('local r = %s.ns.db.members[%s.row.name]; return r ~= nil and r.gear[5] == %s.ns.Profile.Mine().gear[5] and next(r.profs) ~= nil' % (x, y, y))))
    g.do('for _, p in ipairs({ A, B }) do WEAR(p, 5, 8888); p.ns.Profile.Mine().t = p.env.time(); G.cur = p; p.ns.Sync.MineChanged() end G.Advance(1200)')
    check("a change on the old version reaches the new", py(g.do('return A.ns.db.members[B.row.name].gear[5]:match("^%d+") == "8888"')))
    noerr(g, "old and new together")
print("\n%s" % ("ALL GOOD" if not bad else "%d WRONG" % bad)); sys.exit(bad > 0)
