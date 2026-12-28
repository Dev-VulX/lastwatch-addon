"""A guild of any size: python3 scale.py MEMBERS ONLINE MINUTES [ADDON_FOLDER]
Everybody online runs the whole add-on. Says how much it talks, how long people take to catch up, and what broke."""
import sys, time
from sim import *
members, online, minutes = (int(x) for x in sys.argv[1:4])
folder = sys.argv[4] if len(sys.argv) > 4 and sys.argv[4] != "-v" else ADDON
g = Game(); g.do((HERE / "guild.lua").read_bytes())
g.do("GUILD(%d)" % members)
t0 = time.time()
g.do('''
local n, on, dir = %d, %d, "%s"
-- officers first, the rest spread through the roster
local pick = {}
for i = 1, math.min(8, on) do pick[#pick + 1] = i end
local step = math.floor((n - 10) / math.max(1, on - #pick))
for i = 11, n, step do if #pick < on then pick[#pick + 1] = i end end
for k, i in ipairs(pick) do
  G.After(k * 1.5, function()                                    -- people log in one after the other
    local me = G.Player(G.roster[i])
    local mine = RECORD(i); mine.t = G.base - 3000
    local db = { members = { [me.row.name] = mine }, settings = {}, account = { chars = { [me.row.name] = "Last Watch" } } }
    -- everybody already knows most of the guild from last night, but a tenth of it is out of date or missing
    KNOW(db.members, i, n, me.row)
    for s = 1, 17 do me.gear[s] = 2000 + s * 13 + i %% 50 end
    G.Load(me, dir, READ, { LastWatchGuildDB = db })
    G.RosterChanged()
    me.play = function()                                          -- and plays: kills, miles, now and then a new piece or a recipe
      if not me.online then return end
      G.cur = me
      local r = me.ns.Profile.Mine()
      r.stats.mobKills = (r.stats.mobKills or 0) + 5; r.stats.game[7] = (r.stats.game[7] or 0) + 5; r.stats.game[14] = (r.stats.game[14] or 0) + 1
      if math.random() < .1 then me.gear[5] = 5000 + math.random(500); me.ns.Profile.UpdateAll() end
      r.t = me.env.time(); me.ns.Sync.MineChanged()
      G.After(300 + math.random() * 300, me.play)
    end
    G.After(120 + math.random() * 300, me.play)
  end)
end
''' % (members, online, folder))
last = {}
for m in range(minutes):
    g.do("G.Advance(60); G.RosterChanged()")
    if m % 10 == 9 or m == minutes - 1:
        r = py(g.do('''local s, d, b, r, wait, mx = 0, 0, 0, 0, 0, 0; for _, x in pairs(G.stats) do s = s + x.n; d = d + x.del; b = b + x.bytes end
          for _, p in ipairs(G.players) do r = r + p.refused; local w = p.ns.Comm.Pending(); wait = wait + w; mx = math.max(mx, w) end
          return { n = s, del = d, refused = r, wait = wait, most = mx, players = #G.players }'''))
        dn = {k: r[k] - last.get(k, 0) for k in ("n", "del", "refused")}; span = 600 if m >= 10 else (m + 1) * 60
        span = 60 * (10 if m % 10 == 9 else m % 10 + 1)
        print("minute %3d: %d on, each hears %.1f a second, sends %.2f a second, turned away %d, waiting to go out: %d (most for one %d)" % (m + 1, r["players"], dn["del"] / r["players"] / span, dn["n"] / r["players"] / span, dn["refused"], r["wait"], r["most"]))
        last = r
print("by kind:", ", ".join("%s %d" % (k, v["n"]) for k, v in sorted(py(g.do("return G.stats")).items(), key=lambda x: -x[1]["n"])))
print(py(g.do('''
-- is everybody's copy of everybody online right?
local ok, bad, none, partial = 0, 0, 0, 0
for _, a in ipairs(G.players) do for _, b in ipairs(G.players) do if a ~= b then
  local r = a.ns.db.members[b.row.name]; local want = b.ns.db.members[b.row.name]
  if not r or not r.stats then none = none + 1 elseif r.gear[5] == want.gear[5] then ok = ok + 1 else bad = bad + 1 end
end end end
local f = G.players[1]
return ("sheets: %d right, %d behind, %d missing"):format(ok, bad, none)''')))
print("memory for each: %.1f MB" % (py(g.do("collectgarbage(); return collectgarbage('count')")) / 1024 / online))
print("gave up on: %d" % py(g.do("local n = 0; for _, p in ipairs(G.players) do n = n + p.ns.Comm.stats.gaveUp end return n")))
print("took %.0f s" % (time.time() - t0))
for k, v in sorted(g.errors().items(), key=lambda x: -x[1])[:12]: print("ERROR x%d  %s" % (v, k))
if "-v" in sys.argv:
    print(py(g.do('''local o = {}; for _, i in ipairs({ 1, 5, 12 }) do local p = G.players[i]; if p then o[#o+1] = "== " .. p.row.name; for _, l in ipairs(p.ns.db.debug.log) do if l:find("sync") or l:find("errors") or l:find("relay") or l:find("catchup") then o[#o + 1] = l:sub(1, 170) end end end end
      o[#o+1] = "== caught"; for _, e in ipairs(G.players[1].ns.ErrorShare and G.players[1].ns.ErrorShare.List() or {}) do o[#o+1] = e.a .. " " .. e.m:sub(1, 300) .. " x" .. select(2, G.players[1].ns.ErrorShare.People(e)) end
      return table.concat(o, "\\n")''')))
