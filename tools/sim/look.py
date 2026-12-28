"""Draws the window's pages: python3 look.py OUT_DIR [members]"""
import sys
from sim import *
out = pathlib.Path(sys.argv[1]); out.mkdir(parents=True, exist_ok=True)
n = int(sys.argv[2]) if len(sys.argv) > 2 else 80
g = Game()
g.do((HERE / "guild.lua").read_bytes())
g.do('GUILD(%d, %d)' % (n, 0))
g.do('ME = G.Player(G.roster[1]); G.Load(ME, "%s", READ); FILL(ME); G.RosterChanged(); G.Advance(30); G.cur = ME; ME.ns.ToggleWindow(); G.Advance(2)' % ADDON)
tabs = dict(crafter=1, members=2, mychar=3, raid=4, officers=5, orders=6, bank=7, rules=8, party=9, life=10)
for name, i in tabs.items():
    g.do('G.cur = ME; ME.ns.UI.ShowTab(%d); G.Advance(1)' % i)
    items = py(g.do('return G.Draw(ME.env.LastWatchFrame)'))
    picture(items, str(out / (name + ".png")), crop=dict(x=193, y=64, width=980, height=640))
g.do('G.cur = ME; ME.ns.UI.ShowMember(G.roster[11].name); G.Advance(1)')
picture(py(g.do('return G.Draw(ME.env.LastWatchFrame)')), str(out / "member.png"), crop=dict(x=193, y=64, width=980, height=640))
g.do('G.cur = ME; ME.env.SlashCmdList.LASTWATCH("testerror"); ME.ns.GuildLife.Show("settings"); G.Advance(1)')
picture(py(g.do('return G.Draw(ME.env.LastWatchFrame)')), str(out / "settings.png"), crop=dict(x=193, y=64, width=980, height=640))
import re as _re
g.do('G.cur = ME; ME.ns.UI.ShowTab(5); for _, c in ipairs(ME.env.LastWatchFrame.pages[5]._ch) do if c.label and c.label._text == "Tests" then c:Click() end end G.Advance(1)')
picture(py(g.do('return G.Draw(ME.env.LastWatchFrame)')), str(out / "tests.png"), crop=dict(x=193, y=64, width=980, height=640))
print(py(g.do('local o = {}; for _, e in ipairs(ME.ns.db.debug.errors) do o[#o + 1] = e.where .. ": " .. e.text .. " x" .. e.count end return table.concat(o, "\\n")')))
for k, v in g.errors().items(): print(v, k)
import time
for name, i in tabs.items():
    t = time.time(); g.do('G.cur = ME; ME.ns.UI.lastSearch = nil; ME.ns.UI.ShowTab(%d)' % i); d = (time.time() - t) * 1000
    if d > 25: print("slow page: %s %.0f ms" % (name, d))
for s in py(g.do('local o = {}; for _, s in ipairs(ME.ns.GuildLife.Sections()) do o[#o + 1] = s.key end return o')):
    g.do('G.cur = ME; ME.ns.GuildLife.Show("%s"); G.Advance(1)' % s)
print("pages opened, errors:", len(g.errors()), py(g.do('return #ME.ns.db.debug.errors')))
print(py(g.do('local o = {}; for _, e in ipairs(ME.ns.db.debug.errors) do o[#o + 1] = e.where .. ": " .. e.text .. " x" .. e.count end return table.concat(o, "\\n")')))
