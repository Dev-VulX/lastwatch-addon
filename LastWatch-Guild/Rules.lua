-- Last Watch: the guild rules, on their own tab in the Last Watch window.
-- Word for word from the Handbook on lastwatch.gg, so the add-on and the website always say the same thing.
-- To change a rule, change it here and on the website's Handbook page (desktop and phone).
local _, ns = ...
local R = {}
ns.RulesUI = R

R.SECTIONS = {
  { title = "The Last Watch code", intro = "How we look after each other, in Azeroth and on Discord. It's short, and it all comes down to being good company.",
    items = {
      "Watch each other's backs. If a guildie needs a hand, help where you can.",
      "Respect everyone. In guild chat, in groups and out in the world.",
      "Keep guild chat a happy place. If something's bothering you, an officer is always glad to help.",
      "People over parses. Every one of us was new once, so lend a hand to anyone learning.",
      "Represent the guild. How you act out there reflects on all of us.",
      "Have fun. That's the whole point.",
    } },
  { title = "Guild chat and Discord",
    items = {
      { "Keep it friendly", "We're 18 and over, so jokes and a little salty language are part of the fun. Everyone here should feel welcome and respected." },
      { "Keep it about us", "Guild chat is for Last Watch. Links and trades that look out for your guildmates are always welcome." },
      { "Politics and religion", "Guild chat is for the game and for fun. Deeper conversations are great in whispers." },
      { "Use the right channel", "Groups go in the LFG channel, trades in the market channel, memes in off-topic." },
    } },
  { title = "Out in the world",
    items = {
      { "Fair rolls", "In guild groups, gear goes to whoever it helps most, because that makes the whole guild stronger. In pickup groups, roll need on any upgrade for your main spec and greed on the rest. A real upgrade is yours to win." },
      { "Be a good neighbor", "Help out fellow Alliance whenever you can. This is a PvP server, and the Horde are fair game." },
      { "Trading", "Give guildies a fair deal, always. We look after our own." },
      { "Accounts", "Keep your account to yourself and turn on the authenticator. A safe account is a happy one." },
    } },
  { title = "Guild bank", intro = "We're saving up for our guild bank (it costs 100 gold). Until we have it, our banker holds donations, and the same rules apply. The bank belongs to everyone, so a few simple rules keep it fair.",
    items = {
      "Deposits are always welcome. Spare herbs, ore, cloth, potions and green gear all help someone.",
      "Withdrawals go through an officer. Ask in Discord or whisper an officer, and say what it's for.",
      "Raid supplies come first. Consumables and raid materials go to raiders before raid night.",
      "Bank items are for using. Take what helps you play, and pass extras back for the next person.",
      "Repairs. Members cover their own repairs for now. Once the bank can afford it, we'll cover raid repairs.",
      "Everything is logged. Officers keep a record of what goes in and out, and anyone can ask to see it.",
    } },
  { title = "Keeping it a good place",
    items = {
      { "1. A friendly chat", "If something comes up, an officer talks it over with you privately. That almost always settles it." },
      { "2. A second talk", "If it comes up again, the officers sit down with you, write it down, and work it out together." },
      { "3. Parting ways", "Last Watch is built on trust, so honest play, fair trades and kindness keep the guild what it is. Cheating, scamming a guildie, buying or selling gold, and harassment or hate speech end someone's time with us right away." },
    },
    outro = "We made this guild to make friends, and friends stick together, even on a bad night." },
}

function R.BuildPage(page)
  local U = ns.UI
  local G = U.GOLDC
  local panel = CreateFrame("Frame", nil, page, U.BT)
  panel:SetPoint("TOPLEFT", 18, -4); panel:SetPoint("BOTTOMRIGHT", -18, 0)
  U.Skin(panel, U.PANEL, G, 12)
  local scroll = CreateFrame("ScrollFrame", nil, panel, "UIPanelScrollFrameTemplate")
  scroll:SetPoint("TOPLEFT", 12, -12); scroll:SetPoint("BOTTOMRIGHT", -30, 12)
  local content = CreateFrame("Frame", nil, scroll)
  scroll:SetScrollChild(content)
  R.content, R.scroll = content, scroll

  local W = 600
  content:SetWidth(W)
  local y = -4
  local function Text(font, text, x, w, r, g, b)
    local fs = content:CreateFontString(nil, "OVERLAY", font)
    fs:SetPoint("TOPLEFT", x, y)
    fs:SetWidth(w); fs:SetJustifyH("LEFT"); fs:SetSpacing(2)
    fs:SetText(text)
    if r then fs:SetTextColor(r, g, b) end
    y = y - math.ceil(fs:GetStringHeight() or 14)
    return fs
  end

  for si, sec in ipairs(R.SECTIONS) do
    if si > 1 then y = y - 14 end
    Text("GameFontNormalLarge", sec.title, 0, W, G[1], G[2], G[3])
    local rule = content:CreateTexture(nil, "ARTWORK")
    rule:SetColorTexture(G[1], G[2], G[3], 0.3)
    rule:SetPoint("TOPLEFT", 0, y - 4); rule:SetSize(W, 1)
    y = y - 12
    if sec.intro then Text("GameFontHighlight", sec.intro, 0, W, 0.85, 0.85, 0.85); y = y - 8 end
    for _, item in ipairs(sec.items) do
      if type(item) == "table" then
        Text("GameFontNormal", item[1], 8, W - 8, 1, 0.92, 0.7)
        y = y - 2
        Text("GameFontHighlight", item[2], 8, W - 8)
      else
        local dot = content:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        dot:SetPoint("TOPLEFT", 6, y); dot:SetText("•"); dot:SetTextColor(G[1], G[2], G[3])
        Text("GameFontHighlight", item, 22, W - 22)
      end
      y = y - 8
    end
    if sec.outro then y = y - 4; Text("GameFontNormal", sec.outro, 0, W, G[1], G[2], G[3]) end
  end
  y = y - 16
  Text("GameFontDisableSmall", "The full handbook, ranks and loot rules are on lastwatch.gg.", 0, W)
  content:SetHeight(-y + 8)
end

function R.Refresh()
  if R.scroll then R.scroll:SetVerticalScroll(0) end
end
