-- Last Watch: the camp helper. (1.30.0)
-- A campfire takes one thing from each person, and every profession brings something else. This says who in the guild brings what, who's
-- on right now, and what your own group already covers.
local _, ns = ...
local GL = ns.GuildLife
local GOLD, GREY, GREEN = GL.GOLD, GL.GREY, GL.GREEN
local Ca = {}
ns.Camp = Ca

-- profession, what it adds at skill 20, what that does, the class spell it doesn't stack with
local ADDS = {
  { "First Aid", "First Aid Kit", "Stamina", "Power Word: Fortitude" }, { "Fishing", "Fish Bowl", "All stats", "Blessing of Kings" },
  { "Enchanting", "Enchanted Lute", "Armor, stats and resistances", "Mark of the Wild" }, { "Herbalism", "Incense Candle", "Intellect", "Arcane Intellect" },
  { "Tailoring", "Faction Banner", "Spirit", "Divine Spirit" }, { "Alchemy", "Mana Well", "Mana every five seconds", "Blessing of Wisdom" },
  { "Mining", "Lodestone", "Attack power", "Blessing of Might" }, { "Blacksmithing", "Sharpening Wheel", "Strength", "Strength of Earth Totem" },
  { "Skinning", "Camp Chair", "Critical strike", "Moonkin Aura" }, { "Leatherworking", "Camp Tent", "Rested experience", nil },
  { "Engineering", "Reagent Bot", "Somewhere to buy reagents", nil },
}
local function InGroup()
  local s = { [ns.Me()] = true }
  for i = 1, 4 do local n = UnitExists and UnitExists("party" .. i) and ns.Guildie("party" .. i); if n then s[n] = true end end
  return s
end
-- { add, group = names, on = names, all = how many in the guild }
function Ca.List()
  local group, roster, out = InGroup(), ns.Announce.Roster(), {}
  for _, a in ipairs(ADDS) do
    local e = { add = a, group = {}, on = {}, all = 0 }
    for name, r in pairs(ns.db.members) do
      local p = r.profs and r.profs[a[1]]
      if p and (p.skill or 0) >= 20 and ns.Sync.InGuild(name) then
        e.all = e.all + 1
        if group[name] then table.insert(e.group, name) elseif roster[name] and roster[name].online then table.insert(e.on, name) end
      end
    end
    table.sort(e.group); table.sort(e.on)
    out[#out + 1] = e
  end
  return out
end
local ui = {}
GL.Add("camp", "Camp", "Interface\\Icons\\Spell_Fire_Fire", function(p)
  local h = GL.Text(p, "GameFontNormalLarge"); h:SetPoint("TOPLEFT", 4, -4); h:SetText("Around the campfire")
  local sub = GL.Text(p, "GameFontHighlightSmall", 0.85, 0.85, 0.85); sub:SetPoint("TOPLEFT", h, "BOTTOMLEFT", 0, -6); sub:SetPoint("RIGHT", -6, 0)
  sub:SetText("Each person adds one thing. A Basic Campfire holds three, a Journeyman five, an Expert ten. Sit by it for a minute and what it gives you lasts an hour.")
  ui.list = GL.List(p, 42, function(r)
    r.what = GL.Text(r, "GameFontHighlight"); r.what:SetPoint("TOPLEFT", 8, -4); r.what:SetWidth(250); r.what:SetWordWrap(false)
    r.does = GL.Text(r, "GameFontDisableSmall"); r.does:SetPoint("TOPLEFT", r.what, "BOTTOMLEFT", 0, -3); r.does:SetWidth(250); r.does:SetWordWrap(false)
    r.who = GL.Text(r, "GameFontHighlightSmall"); r.who:SetPoint("LEFT", 266, 0); r.who:SetPoint("RIGHT", -8, 0)
  end, function(r, e)
    local a = e.add
    r.what:SetText(GOLD .. a[3] .. "|r"); r.does:SetText(a[1] .. ": " .. a[2] .. (a[4] and ". Not on top of " .. a[4] or ""))
    r.who:SetText(#e.group > 0 and (GREEN .. "In your group: " .. table.concat(e.group, ", ") .. "|r")
      or #e.on > 0 and ("On now: " .. table.concat(e.on, ", ", 1, math.min(3, #e.on)) .. (#e.on > 3 and " and " .. (#e.on - 3) .. " more" or ""))
      or (GREY .. (e.all > 0 and e.all .. (e.all == 1 and " guildie has it, not on now" or " guildies have it, none on now") or "Nobody with the add-on has it yet") .. "|r"))
  end)
  ui.list.panel:SetPoint("TOPLEFT", sub, "BOTTOMLEFT", 0, -10); ui.list.panel:SetPoint("BOTTOMRIGHT", 0, 0)
end, function() ui.list:SetData(Ca.List()) end, 47)
function Ca.Status() local n = 0 for _, e in ipairs(Ca.List()) do if e.all > 0 then n = n + 1 end end return n .. " of " .. #ADDS .. " covered by guildies" end
