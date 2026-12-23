-- Last Watch: guild milestones (1.17.0). Running totals for the whole guild, added up from everyone's
-- Last Watch stats. The same numbers go on lastwatch.gg's Hall of Heroes with each officer upload.
local _, ns = ...
local GetNumGuildMembers = ns.GuildCount   -- Last Watch only (Core.lua)
local GL = ns.GuildLife
local GOLD, GREY = GL.GOLD, GL.GREY

local ROWS = {
  { "hordeSlain", "Horde slain" }, { "mobKills", "Monsters slain" }, { "quests", "Quests completed" },
  { "dungeonBosses", "Dungeon bosses defeated" }, { "raidBosses", "Raid bosses defeated" }, { "epicsWon", "Epics won" },
  { "level60", "Members at level 60" }, { "maxedProfessions", "Professions mastered" }, { "fish", "Fish caught" },
  { "miles", "Miles traveled" }, { "gold", "Gold looted" }, { "deaths", "Deaths (we got back up)" },
}

local function Big(n)
  n = math.floor(n or 0)
  local s = tostring(n)
  while true do local k; s, k = s:gsub("^(%d+)(%d%d%d)", "%1,%2"); if k == 0 then break end end
  return s
end

local function Totals()
  local roster, inGuild = {}, {}
  for i = 1, (GetNumGuildMembers() or 0) do
    local n, _, _, level = GetGuildRosterInfo(i)
    if n then local s = ns.Short(n); roster[#roster + 1] = { name = s, level = level }; inGuild[s] = true end
  end
  if #roster == 0 then inGuild[ns.Me()] = true; roster[1] = { name = ns.Me(), level = UnitLevel("player") } end
  return ns.Export.Milestones(roster, inGuild)
end

local ms = {}
GL.Add("milestones", "Milestones", "Interface\\Icons\\INV_Misc_Trophy_Argent", function(p)
  local h = GL.Text(p, "GameFontNormalLarge"); h:SetPoint("TOPLEFT", 4, -4); h:SetText("Guild milestones")
  ms.sub = GL.Text(p, "GameFontHighlightSmall", 0.85, 0.85, 0.85)
  ms.sub:SetPoint("TOPLEFT", h, "BOTTOMLEFT", 0, -6); ms.sub:SetPoint("RIGHT", -6, 0)
  ms.list = GL.List(p, 26, function(r)
    r.l = GL.Text(r, "GameFontHighlight"); r.l:SetPoint("LEFT", 10, 0)
    r.v = GL.Text(r, "GameFontNormalLarge"); r.v:SetPoint("RIGHT", -12, 0); r.v:SetJustifyH("RIGHT")
  end, function(r, it)
    r.l:SetText(it.label); r.v:SetText(GOLD .. it.value .. "|r")
  end)
  ms.list.panel:SetPoint("TOPLEFT", ms.sub, "BOTTOMLEFT", 0, -8)
  ms.list.panel:SetPoint("BOTTOMRIGHT", 0, 0)
end, function()
  local ok, t = pcall(Totals)
  if not ok then ns.LogError("milestones", t); return end
  ms.sub:SetText("Everything the guild has done together since installing Last Watch, from " .. t.counted ..
    " characters' stats. " .. GREY .. "The same totals show on lastwatch.gg's Hall of Heroes.|r")
  local items = {}
  for _, row in ipairs(ROWS) do items[#items + 1] = { label = row[2], value = Big(t[row[1]]) } end
  ms.list:SetData(items, "")
end, 80)
