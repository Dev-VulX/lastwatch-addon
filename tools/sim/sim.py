"""Runs the add-on in a pretend game (game.lua). See README.md."""
import json, pathlib, html, re, sys
from lupa import lua51
HERE = pathlib.Path(__file__).parent
ADDON = str(HERE.parent.parent / "LastWatch-Guild")

def read(p): return pathlib.Path(p.decode() if isinstance(p, bytes) else p).read_bytes()

class Game:
    def __init__(self, seed=7):
        self.lua = lua51.LuaRuntime(encoding=None, unpack_returned_tuples=True)
        self.lua.execute(b"math.randomseed(%d)" % seed)
        self.G = self.lua.execute((HERE / "game.lua").read_bytes())
        self.lua.globals()[b"G"] = self.G
        self.lua.globals()[b"READ"] = read
    def do(self, code, *a):
        return self.lua.execute(code.encode() if isinstance(code, str) else code, *a)
    def errors(self):
        return {k.decode(errors="replace"): v for k, v in dict(self.G[b"errors"]).items()}

def py(v):
    if isinstance(v, bytes): return v.decode(errors="replace")
    if lua51.lua_type(v) == "table":
        k = list(v.keys())
        if k and all(isinstance(i, int) for i in k): return [py(v[i]) for i in sorted(k)]
        return {py(i): py(v[i]) for i in k}
    return v

def rgba(c, a=1):
    c = list(c) + [1] * (4 - len(c))
    return "rgba(%d,%d,%d,%.3f)" % (c[0] * 255, c[1] * 255, c[2] * 255, c[3] * a)

def rich(s):
    out, open_ = "", 0
    for part in re.split(r"(\|c[0-9a-fA-F]{8}|\|r|\|T.*?\|t|\|H.*?\|h|\|h)", s):
        if part.startswith("|c"): out += ("</span>" * open_) + '<span style="color:#%s">' % part[4:]; open_ = 1
        elif part == "|r": out += "</span>" * open_; open_ = 0
        elif part.startswith("|T"): out += "▪"
        elif part.startswith("|H") or part == "|h": pass
        else: out += html.escape(part.replace("||", "|"))
    return out + "</span>" * open_

def picture(items, path, w=1366, h=768, crop=None):
    b = ['<!doctype html><meta charset=utf-8><style>body{margin:0;background:#26303a;width:%dpx;height:%dpx;position:relative;overflow:hidden;font-family:"Liberation Sans Narrow","DejaVu Sans Condensed",Arial}div{position:absolute;box-sizing:border-box}</style>' % (w, h)]
    for i in items:
        st = "left:%.1fpx;top:%.1fpx;width:%.1fpx;height:%.1fpx;" % (i["x"], i["y"], max(0, i["w"]), max(0, i["h"]))
        if i.get("clip"):
            cx, cy, cw, ch = i["clip"]
            t, r, bo, l = cy - i["y"], i["x"] + i["w"] - cx - cw, i["y"] + i["h"] - cy - ch, cx - i["x"]
            if t >= i["h"] or bo >= i["h"]: continue
            st += "clip-path:inset(%.1fpx %.1fpx %.1fpx %.1fpx);" % (max(t, 0), max(r, 0) if i["t"] != "text" or i.get("fixed") else -400, max(bo, 0), max(l, 0))
        if i["t"] == "box":
            st += "background:%s;border:1px solid %s;border-radius:4px;" % (rgba(i.get("bg") or [0, 0, 0, 0]), rgba(i.get("edge") or [1, 1, 1, .5]))
            b.append('<div style="%s"></div>' % st)
        elif i["t"] == "tex":
            if i.get("grad"): st += "background:linear-gradient(%s,%s);" % (rgba(i["grad"][1]), rgba(i["grad"][0]))
            else: st += "background:%s;" % rgba(i["fill"], i["a"])
            b.append('<div style="%s"></div>' % st)
        elif i["t"] == "img":
            b.append('<div style="%sbackground:#8a6a20;border-radius:5px;opacity:.7"></div>' % st)
        elif i["t"] == "x": b.append('<div style="%scolor:#ddd;text-align:center">×</div>' % st)
        else:
            j = i.get("jh") or ("LEFT" if i.get("fixed") else i.get("al", "CENTER"))
            st += "color:%s;font-size:%spx;line-height:%.1fpx;text-align:%s;white-space:%s;overflow:%s;padding-left:%dpx;" % (rgba(i["col"]), i["size"], i["size"] * 1.2 + (i.get("sp") or 0), j.lower(), "pre-wrap" if i.get("fixed") and i.get("wrap") is not False else "pre", "hidden" if i.get("wrap") is False else "visible", i.get("pad", 0))
            b.append('<div style="%s">%s</div>' % (st, rich(i["s"])))
    from playwright.sync_api import sync_playwright
    with sync_playwright() as p:
        br = p.chromium.launch(); pg = br.new_page(viewport={"width": w, "height": h}); pg.set_content("".join(b))
        pg.screenshot(path=path, **({"clip": crop} if crop else {})); br.close()
