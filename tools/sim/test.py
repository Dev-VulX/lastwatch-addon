"""Checks that have to hold before a release: python3 test.py [OLD_VERSION_FOLDER]"""
from sim import *
OLD = sys.argv[1] if len(sys.argv) > 1 else None
bad = 0
def check(what, ok, note=""):
    global bad
    if not ok: bad += 1
    print(("ok    " if ok else "WRONG ") + what + (("   " + str(note)) if note != "" else ""))
def world(n=40):
    g = Game(); g.do((HERE / "guild.lua").read_bytes()); g.do("GUILD(%d); G.roster[1].name = 'Teren Featherbrow'" % n)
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
# errors: off until switched on, and only ever to the one person who makes the add-ons
g.do('G.cur = B; B.env.DevVulxErrors.Record("error", "Interface/AddOns/LastWatch-Guild/Core.lua:12: attempt to index nil", "stack here", "LastWatch-Guild"); G.Advance(900)')
check("a member's error stays put until they switch it on", py(g.do('return #A.ns.ErrorShare.List() == 0 and #C2.ns.ErrorShare.List() == 0 and not B.ns.ErrorShare.On()')))
g.do('G.cur = B; B.ns.ErrorShare.Set(true); G.Advance(900)')
check("then it reaches him, with the right name", py(g.do('for _, e in ipairs(A.ns.ErrorShare.List()) do if e.m:find("attempt to index nil") and e.who[B.row.name] then return true end end return false')))
check("and nobody else, officers included", py(g.do('return #C2.ns.ErrorShare.List() == 0')))
check("an outsider can't put an error on the list", py(g.do('local n = #A.ns.ErrorShare.List(); G.Event(A, "CHAT_MSG_ADDON", "DVErrors", "1~P~0123456789abcdef~1~1~bad~~", "WHISPER", "Some One"); return #A.ns.ErrorShare.List() == n')))
check("the report has them", py(g.do('G.cur = A; return A.ns.DebugLog.Report():find("attempt to index nil", 1, true) ~= nil')))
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

# who signed up on the guild calendar
g = world()
g.do("""A = JOIN(1, "%s"); G.Advance(60); local e = A.env; WHO = { { name = "Teren Featherbrow", inviteStatus = 3 }, { name = "Some One-Realm", inviteStatus = 6 }, { name = "Third Person", inviteStatus = 6 }, { name = "May Be", inviteStatus = 8 }, { name = "Not Me", inviteStatus = 2 } }
  local now = e.date("*t", e.time()); OPENS, CLOSES = 0, 0
  e.C_DateAndTime = e.C_DateAndTime or {}; e.C_DateAndTime.GetCurrentCalendarTime = function() return { year = now.year, month = now.month, monthDay = now.day, hour = now.hour, minute = now.min } end
  e.C_Calendar = { GetNumDayEvents = function(o, d) return o == 0 and d == now.day and 1 or 0 end, GetMonthInfo = function() return { year = now.year, month = now.month, numDays = 31 } end,
    GetDayEvent = function() return { calendarType = "GUILD_EVENT", title = "Dungeon Night", eventID = "77", eventType = 1, startTime = { hour = 20, minute = 0 } } end,
    OpenEvent = function() OPENS = OPENS + 1; if not MUTE then G.Event(A, "CALENDAR_OPEN_EVENT", "GUILD_EVENT") end end, CloseEvent = function() CLOSES = CLOSES + 1 end,
    GetEventInfo = function() return { title = "Dungeon Night" } end, GetNumInvites = function() return #WHO end, EventGetInvite = function(i) return WHO[i] end }
  G.cur = A; G.Event(A, "CALENDAR_UPDATE_GUILD_EVENTS"); G.Advance(30); G.cur = A""" % ADDON)
e = js.loads(g.do('return (A.ns.Export.Build())'))["calendar"]["events"][0]
check("the website copy says who signed up in the game", e.get("guests", {}).get("goingN") == 3 and e["guests"]["going"] == ["Some One", "Teren Featherbrow", "Third Person"] and e["guests"]["maybe"] == ["May Be"] and e["time"] == "20:00", e)
check("every event opened is closed again", py(g.do('return OPENS > 0 and OPENS == CLOSES')))
g.do('A.env.CalendarFrame = { IsShown = function() return true end }; N = OPENS; G.Advance(900)')
check("nothing is opened while the calendar window is up", py(g.do('return OPENS == N')))
g.do('A.env.CalendarFrame = nil; WHO[4].inviteStatus = 6; G.Advance(900); G.cur = A')
check("a change is picked up", js.loads(g.do('return (A.ns.Export.Build())'))["calendar"]["events"][0]["guests"]["goingN"] == 4)
g.do('MUTE = true; G.Advance(900); G.cur = A')
check("a game that doesn't answer keeps the last list", js.loads(g.do('return (A.ns.Export.Build())'))["calendar"]["events"][0]["guests"]["goingN"] == 4, py(g.do('return A.ns.Calendar.Status()')))
noerr(g, "calendar sign-ups")

# where to go tonight: the website's dungeon list against who's on
import subprocess
def tonight(lines, at="G.base"):
    q = lambda s: '"' + "".join(c if 32 <= ord(c) < 127 and c not in '"\\' else "\\%03d" % ord(c) for c in s) + '"'
    return "{ v = 1, at = %s, lines = { %s } }" % (at, ", ".join(q(x) for x in lines))
g = world()
names = py(g.do('local o = {}; for i = 1, 8 do o[i] = G.roster[i].name; G.roster[i].level = 33 end return o'))
me = names[0]
L = ["D\tGnomeregan\t29\t38", "P\t%s\t33\tDruid\ttank\t4\t101=Robe;102=Hat;103=Belt;104=Ring" % me] + ["P\t%s\t33\tMage\t%s\t%d\t201=Wand;202=Cape" % (names[i], r, n) for i, r, n in ((2, "dps", 3), (3, "heal", 2), (4, "", 5))]
L += ["D\tRazorfen Kraul\t30\t40", "P\t%s\t33\tDruid\ttank\t6\t111=A;112=B;113=C;114=D;115=E;116=F" % me, "P\t%s\t33\tRogue\tdps\t1\t211=Knife" % names[5]]
L += ["D\tUldaman\t42\t52", "P\t%s\t45\tRogue\tdps\t1\t211=Knife" % names[5], "junk"]
g.do("""A = G.Player(G.roster[1]); A.env.LastWatchTonight = %s; OWNED = {}; A.env.C_Item = A.env.C_Item or {}; A.env.C_Item.GetItemCount = function(id) return OWNED[id] or 0 end
  INVITED = {}; A.env.C_PartyInfo = A.env.C_PartyInfo or {}; A.env.C_PartyInfo.InviteUnit = function(n) INVITED[#INVITED + 1] = n end; SAID = nil; A.env.ChatFrameUtil = { OpenChat = function(t) SAID = t end }
  for i = 2, 8 do G.roster[i].online = false end
  G.Load(A, "%s", READ, { LastWatchGuildDB = { settings = {}, account = { chars = { [A.row.name] = "Last Watch" } } } }); G.RosterChanged(); G.Advance(90); G.cur = A; function UP() local b = A.env.LastWatchTonightFrame; return b ~= nil and b:IsShown() end""" % (tonight(L), ADDON))
SHOW = 'local o = {}; for i, e in ipairs(A.ns.Tonight.List()) do local n = {}; for k, p in ipairs(e.on) do n[k] = p.name end; o[i] = e.d.name .. " " .. #e.items .. " [" .. table.concat(n, ",") .. "] " .. e.off end return table.concat(o, "; ")'
check("only dungeons with something for me, most upgrades first when nobody's on", py(g.do(SHOW)) == "Razorfen Kraul 6 [] 1; Gnomeregan 4 [] 3", py(g.do(SHOW)))
check("nothing pops up while nobody's on", not py(g.do('return UP()')), py(g.do('return A.ns.Tonight.Status()')))
g.do('G.roster[3].online = true; G.roster[4].online = true; G.RosterChanged(); G.Advance(70); G.cur = A')
check("two guildies log on: the box says Gnomeregan, healer first", py(g.do('return UP() and A.env.LastWatchTonightFrame.title._text')) == "Gnomeregan?" and py(g.do(SHOW)).startswith("Gnomeregan 4 [%s,%s] 1" % (names[3], names[2])), py(g.do(SHOW)))
import os
if os.environ.get("LW_PIC"): picture(py(g.do('return G.Draw(A.env.LastWatchTonightFrame)')), os.environ["LW_PIC"] + "/tonight-box.png", crop=dict(x=440, y=130, width=490, height=270)); g.do('A.ns.ToggleWindow(); A.ns.GuildLife.Show("tonight"); G.Advance(1); G.cur = A'); picture(py(g.do('return G.Draw(A.env.LastWatchFrame)')), os.environ["LW_PIC"] + "/tonight-page.png", crop=dict(x=193, y=64, width=980, height=640)); g.do('A.ns.ToggleWindow()')
g.do('A.ns.Tonight.Invite(A.env.LastWatchTonightFrame.e)')
check("Invite asks the two who are on", py(g.do('return INVITED')) == [names[3], names[2]], py(g.do('return INVITED')))
g.do('A.ns.Tonight.Ask(A.ns.Tonight.List()[1])')
check("Ask only writes it in the chat box", (py(g.do('return SAID')) or "").startswith("/g Anyone up for Gnomeregan?"), py(g.do('return SAID')))
g.do('A.env.LastWatchTonightFrame:Hide(); G.Advance(1500); G.cur = A')
check("it doesn't say the same thing twice", not py(g.do('return UP()')) and py(g.do('return A.ns.Tonight.boxes')) == 1, py(g.do('return A.ns.Tonight.Status()')))
g.do('G.roster[6].online = true; G.RosterChanged(); G.Advance(70); G.cur = A')
check("somebody new for another dungeon: it says that one", py(g.do('return UP() and A.env.LastWatchTonightFrame.title._text')) == "Razorfen Kraul?")
g.do('A.env.LastWatchTonightFrame:Hide(); for _, i in ipairs({ 101, 102, 103, 104 }) do OWNED[i] = 1 end')
check("a dungeon I've got everything from drops off", py(g.do(SHOW)).startswith("Razorfen Kraul") and "Gnomeregan" not in py(g.do(SHOW)), py(g.do(SHOW)))
g.do('OWNED = {}; A.ns.Tonight.SetOn(false); G.roster[5].online = true; G.RosterChanged(); G.Advance(1500); G.cur = A')
check("switched off, it stays quiet", not py(g.do('return UP()')))
check("a line it can't read is skipped and counted", "1 lines couldn't be read" in py(g.do('return A.ns.Tonight.Status()')))
g.do('A.ns.Tonight.Test(); G.cur = A')
noerr(g, "tonight")
g = world(); g.do('B = JOIN(11, "%s"); G.Advance(120); G.cur = B' % ADDON)
check("without the Last Watch app there's no page and no switch", py(g.do('for _, s in ipairs(B.ns.GuildLife.Sections()) do if s.key == "tonight" then return false end end return not B.ns.Tonight.Has()')))
g.do('B.ns.ToggleWindow(); B.ns.GuildLife.Show("tonight"); B.ns.GuildLife.Show("settings"); B.ns.QuickMenu.Toggle()'); noerr(g, "no list")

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
