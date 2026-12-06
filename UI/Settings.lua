-- Goonberg Terminal: Settings tab. Every on/off option in one place, in two columns
-- that scroll: the look, the window, tooltips, data and sharing and gameplay on the left;
-- the Auction House, alerts, the worth panels, income and diagnostics on the right.
-- Each one is the same setting its slash command changes (named in its hover), and the
-- tab reads them again each time it's shown. An option that does nothing while another
-- is off is dimmed (it can still be set), and one that needs an addon you don't have
-- says so beside it.
---@type string, GoonbergTerminal
local _, FI = ...
---@class GT.SettingsTab
local S = {}
FI.SettingsTab = S
local W = FI.Widgets
local C = FI.colors

local PAD, ROW, INDENT, HEAD, GAP = 16, 26, 18, 22, 14
local HALF = 150  -- across to the second of two short options on a row
local DIM = 0.45  -- an option that does nothing right now

local function st() return FI.settings end
-- settings that are on unless turned off (nil = never touched = on)
local function onUnlessOff(key)
  return function() return st()[key] ~= false end
end
local function plain(key)
  return function(on) st()[key] = on end
end

-- The sections, column by column: { heading, { entries } }. An entry is a toggle
-- { label, hint, get, set, indent? }, a button { button = label, hint, onClick } or a
-- dropdown { dropdown = entries, label, width, note, hint, get, set }. A toggle or a
-- button can also have: needs (a function: false dims it, as it does nothing just now),
-- status (a function: a few words shown beside it, or nil), half (a toggle: two to a
-- row) and, on a button, done (what it says beside it for a moment once pressed).
local function sections()
  -- beside an option for an addon that isn't there
  local function missing(installed)
    return function() if not installed() then return "Not installed" end end
  end
  -- (on with the bank open: the panel shows now, not at the next visit)
  local function setBankPanel(on)
    st().bankValue = on
    local panel, bank = FI.BankValue, _G.BankFrame
    if not panel then return end
    if not on then panel:Hide() elseif bank and bank:IsShown() then panel:Show() end
  end
  local function tooltipOn() return st().tooltip and true or false end
  local tooltipLines = {}
  for _, line in ipairs(FI.TOOLTIP_LINES or {}) do
    tooltipLines[#tooltipLines + 1] = { line.label, line.hint,
      function()
        local lines = st().tooltipLines
        return not lines or lines[line.key] ~= false
      end,
      function(on)
        st().tooltipLines = st().tooltipLines or {}
        st().tooltipLines[line.key] = on
      end, true, half = true, needs = tooltipOn }
  end
  local tooltip = { { "Show Goonberg prices on item tooltips", "Off: Goonberg adds nothing to tooltips.\n\n/goon tooltip on|off",
    tooltipOn, plain("tooltip") } }
  for _, e in ipairs(tooltipLines) do tooltip[#tooltip + 1] = e end

  local left = {
    { "Appearance", {
      { dropdown = {
          { "The game's own", "classic" },
          { "Goonberg terminal", "goonberg" },
          { "Windows 95", "win95" },
          { "Windows 95, dark", "win95dark" },
        }, label = "Skin", width = 170, note = "Shows after a /reload.",
        hint = "The window's look.\n\nThe game's own: Blizzard's buttons, tabs and frames.\nGoonberg terminal: goonberg.io's style, IBM Plex Mono, amber labels, square everything.\nWindows 95: silver buttons with 3D edges, a navy title bar, white lists and black text.\nWindows 95, dark: the same in charcoal, with light text on near-black lists.\n\n/goon skin classic|goonberg|win95|win95dark",
        get = function() return FI:SkinName() end,
        set = function(v) FI:SetSkin(v) end },
      { dropdown = (function()
          -- (Locale.LIST is { code, name }; a dropdown wants { name, value })
          local list = {}
          for i, l in ipairs(FI.Locale.LIST) do list[i] = { l[2], l[1] } end
          return list
        end)(), label = "Language", width = 170, note = "Shows after a /reload.",
        hint = "The language Goonberg Terminal is shown in. Game language: the one your game is in, if Goonberg has it (Simplified Chinese, German and Spanish), else English. Item names always come from the game.\n\n/goon language auto|en|zh|de|es",
        get = function() return FI.settings.language or "auto" end,
        set = function(v) FI:SetLanguage(v) end },
    } },
    { "Window", {
      { "Minimap button", "The coin button under the minimap: click opens the window.\n\n/goon minimap on|off (reset puts it back under the minimap)",
        function() return st().minimapButton ~= false end,
        function(on) FI:SetMinimapButton(on) end },
      { button = "Reset window size and position", hint = "Back to the standard size, scale 1, in the middle of the screen (/goon scale reset).",
        onClick = function() FI.UI:ResetSize() end, done = "Back to default." },
      { button = "Reset panel positions", hint = "Everything of Goonberg's you've dragged somewhere goes back where it started: the bags and bank worth panels, the Quick sell and Quick search panels, the panel under the target frame, the AH popups, the casino and the minimap button.", done = "Back to default.",
        onClick = function() FI.UI:ResetPanels() end },
    } },
    { "Item Tooltip", tooltip },
    { "Price Data and Sharing", {
      { "Guild sync", "Swap scans with guildmates who run Goonberg: everyone's prices stay fresh from anyone's scan.\n\n/goon sync on|off",
        onUnlessOff("guildSync"), plain("guildSync") },
      { "Show my P&L on the guild leaderboard", "Guildmates see your P&L totals (today, 7 and 30 days), nothing else.\n\n/goon share on|off",
        function() return FI.Sync and FI.Sync:Sharing() and true or false end,
        function(on) FI.Sync:SetSharing(on) end, true, needs = function() return st().guildSync ~= false end },
      { "Goonberg Data (daily Blizzard prices)", "With the Goonberg Data addon installed, daily prices for every item on your market. Turning it back on may need a /reload.\n\n/goon data on|off",
        function() return st().pack ~= false end,
        function(on) FI.Pack:Command(on and "on" or "off") end, status = missing(function() return FI.Pack.Installed() end) },
      { "TradeSkillMaster prices", "With TSM installed: its market value on tooltips, and in crafting for anything Goonberg has no recent price for. Never saved or sent.\n\n/goon tsm on|off (or /goon tsm <price source>)",
        function() return st().tsm ~= false end,
        function(on) FI.TSM:Command(on and "on" or "off") end, status = missing(function() return FI.TSM:Installed() end) },
      { "Import Auctionator's history at login", function()
          if not FI.Import:Available() then return "Auctionator isn't loaded. With it installed, Goonberg adds every day of prices it remembers to your charts." end
          local last = FI.db.lastImport
          return "Adds every day of prices Auctionator remembers to your charts, never over a day you scanned yourself.\n\n/goon import on|off"
            .. (last and ("\n\nLast import: %s."):format(FI.Ago(last)) or "")
        end,
        onUnlessOff("importAuctionator"), plain("importAuctionator"), status = missing(function() return FI.Import:Available() end) },
      { button = "Import from Auctionator now", hint = "Reads Auctionator's price history again, every item (/goon import).",
        onClick = function() FI.Import:Run(true) end, needs = function() return FI.Import:Available() and true or false end, done = "See chat." },
      { button = "Import a shared history file", hint = "Fills your charts from someone else's history on your market.\n\n1. They type /goon share and log out.\n2. They send you WTF\\Account\\<account>\\SavedVariables\\GoonbergShare.lua.\n3. With the game closed, put it in that folder on your PC (replacing yours).\n4. Log in and click this (/goon import file).\n\nOnly prices for your market are read. Your own scans and current prices are kept.",
        onClick = function() FI.Import:RunFile() end, done = "See chat." },
    } },
    { "Gameplay", {
      { "I disenchant at an Arcane Salvager", function()
          local boost, n = FI.Disenchant:SalvagerBoost()
          return boost and ("Disenchant values count the Salvager's boost: %+d%% materials, measured on %d of your disenchants there."):format(math.floor((boost - 1) * 100 + 0.5), n)
            or ("The Salvager's boost isn't known yet: %d of %d disenchants there measured. Disenchant at one and Goonberg works it out; values stay normal until then."):format(n, FI.Disenchant.SALVAGER_MIN)
        end,
        function() return st().deSalvager and true or false end,
        function(on) st().deSalvager = on; FI.Disenchant:ForgetCache(); FI.Deals:Run() end },
      { "Turn in sealed crates automatically", "Talk to a Durotar Supply and Logistics or Azeroth Commerce Authority officer and every sealed crate you carry is handed in for its Merchant's Favor: the quest is picked, accepted, completed and its reward taken. Hold Shift while you talk to them to do it yourself.",
        onUnlessOff("autoCrates"), plain("autoCrates") },
      { "Offer the casino on flight paths", "A small banner when you take a flight path: Play opens Goon Slots, Blackjack and Roulette (play chips only, never gold). /goon casino opens it mid-flight too; it never opens on the ground.\n\n/goon casino on|off",
        onUnlessOff("casino"), plain("casino") },
      { "Casino sounds", "The reels, wins and the jackpot use the game's own sounds. Off: the casino is silent.",
        onUnlessOff("casinoSound"), plain("casinoSound"), true },
      { "Looking for Group role and class filters", "A panel beside the game's Looking for Group list: tick any roles (Tank, Healer, DPS) and classes, several at once, and the list shows only the listings that fit. Roles: players who'll play one of them, and groups with room for one. Classes: players of those classes, and groups with one in them.",
        onUnlessOff("lfgFilters"), function(on) FI.GroupFinder:SetEnabled(on) end },
    } },
  }

  local right = {
    { "Auction House", {
      { "Open beside the Auction House", "The window opens next to the AH when you open it, and closes with it.\n\n/goon dock on|off",
        function() return st().dock and true or false end, plain("dock") },
      { "Scan when the Auction House opens", "A full scan starts by itself whenever Blizzard's limit allows one (every 15 minutes).\n\n/goon autoscan on|off",
        function() return st().autoScan and true or false end, plain("autoScan") },
      { "Quick sell panel", "The panel beside the AH: one click posts an item at its saved price and stack size.\n\n/goon sell panel on|off",
        onUnlessOff("sellPanel"), function(on) st().sellPanel = on; FI:Fire("FI_SELL_PRESETS") end },
      { "Quick search panel", "The panel under Quick sell: one click runs a saved search.\n\n/goon search panel on|off",
        onUnlessOff("searchPanel"), function(on) st().searchPanel = on; FI:Fire("FI_QUICK_SEARCH") end },
      { "Quick buy without the popup", "On: /click GoonBuy buys outright, no Buy popup. Off: it opens the game's Buy popup and a second press confirms (needs the 4-line macro, see /goon quickbuy).\n\n/goon quickbuy mode direct|popup",
        function() return FI.QuickBuy:Mode() == "direct" end,
        function(on) FI.QuickBuy:SetMode(on and "direct" or "popup") end },
      { "Quick buy everything under the cap", "On: one press buys every listing at or under your cap (as much as your gold covers). Off: only the cheapest listing.\n\n/goon quickbuy sweep on|off",
        function() return FI.QuickBuy:SweepEnabled() end,
        function(on) FI.QuickBuy:SetSweep(on and "on" or "off") end, true, needs = function() return FI.QuickBuy:Mode() == "direct" end },
      { button = "Move the AH buy popup", hint = "A box you drag to where the Auction House's Buy popup should open; it opens there from then on (/goon buypopup move, and /goon buypopup reset puts it back).",
        onClick = function() FI.AuctionPopups:ShowPlacer() end },
    } },
    { "Alerts", {
      { "Alert sound", "A sound when a watched price or a deal alert fires.\n\n/goon sound on|off",
        function() return st().sound and true or false end, plain("sound") },
      { "Flash the screen", "The screen edge flashes when a watched price alert fires.",
        onUnlessOff("flash"), plain("flash") },
      { "Watchlist alerts in chat", "A chat line when an item you watch goes below or above your alert price.",
        onUnlessOff("chatAlerts"), plain("chatAlerts") },
      { "Sale messages in chat", "When one of your auctions sells, the chat line says how many and for how much.\n\n/goon sales on|off",
        onUnlessOff("saleAlerts"), plain("saleAlerts") },
      { "Deal pop-ups", "A pop-up after a scan when new deals add up to your threshold (/goon deals alert 10 sets it in gold).\n\n/goon deals alert on|off",
        onUnlessOff("dealAlerts"), plain("dealAlerts") },
      { "Also after a guildmate's scan", "Deal pop-ups for scans that come from guildmates too, not only your own.\n\n/goon deals guildalerts on|off",
        function() return st().guildDealAlerts and true or false end,
        function(on) st().guildDealAlerts = on or nil end, true, needs = function() return st().dealAlerts ~= false end },
      { "Rare find pop-ups", "A pop-up when a scan finds something far under its usual price (/goon rare sets how far).\n\n/goon rare on|off",
        onUnlessOff("rareAlerts"), plain("rareAlerts") },
    } },
    { "Worth Panels", {
      { "Bags worth panel", "What your bags are worth at market, beside your backpack (Alt + drag moves it).\n\n/goon bags on|off",
        onUnlessOff("bagValue"), function(on) st().bagValue = on; if FI.BagValue then FI.BagValue:Refresh() end end },
      { "Bank worth panel", "What your bank is worth at market, on the bank window (Alt + drag moves it).\n\n/goon bank on|off",
        onUnlessOff("bankValue"), setBankPanel },
    } },
    { "Income", {
      { "Last week's report at the first login of a week", "A summary of last week's gold in and out, shown once each week.",
        onUnlessOff("weekReport"), function(on) st().weekReport = on and true or false end },
      { "Show your dealings with a player", "What passed between you and a player you've traded with, on their tooltip and under the target frame.\n\n/goon player stats on|off",
        onUnlessOff("playerStats"), function(on) st().playerStats = on; if FI.Books then FI.Books:RefreshTarget() end end },
      { "Panel under the target frame", "The small panel when you target them. Alt + drag moves it; /goon player target reset puts it back. Off: their tooltip only.\n\n/goon player target on|off|reset",
        onUnlessOff("playerTargetPanel"), function(on) st().playerTargetPanel = on; if FI.Books then FI.Books:RefreshTarget() end end, true, needs = function() return st().playerStats ~= false end },
    } },
    { "Diagnostics", {
      { "Echo the diagnostic log in chat", "Every quick buy and auction read event also goes to chat as it happens.\n\n/goon log live on|off",
        function() return st().logLive and true or false end, plain("logLive") },
      { button = "Open the diagnostic log", hint = "What quick buy and your auction reads did, with the game's errors, ready to copy (/goon log).",
        onClick = function() FI.LogUI:Show() end },
    } },
  }
  return left, right
end

local function hover(region, hint)
  if not hint then return end
  region:HookScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine(FI.Tr(type(hint) == "function" and hint() or hint), 1, 1, 1, true)
    GameTooltip:Show()
  end)
  region:HookScript("OnLeave", GameTooltip_Hide)
end

-- What a toggle or a button says beside it: its status, or for a moment what it just did
local function sayBeside(w)
  local text = w.flash
  if not text and w.status then
    local ok, v = pcall(w.status)
    text = ok and v or nil
  end
  w.beside:SetText(FI.Tr(text or ""))
end

-- one column of sections; returns its height
local function buildColumn(col, list, widgets, dropdowns)
  local y = 0
  local probe = W.Text(col, 12, C.soft) -- (measures dropdown labels: a section's line up)
  for i, sec in ipairs(list) do
    if i > 1 then y = y - GAP end
    local head = W.Heading(col, sec[1])
    head:SetPoint("TOPLEFT", 0, y)
    y = y - HEAD
    local labelW = 0
    for _, e in ipairs(sec[2]) do
      if e.dropdown and e.label then
        probe:SetText(FI.Tr(e.label))
        labelW = math.max(labelW, math.ceil(probe:GetStringWidth() or 0))
      end
    end
    local open = false -- the first of two half-width toggles is on this row
    for _, e in ipairs(sec[2]) do
      if open and not e.half then y, open = y - ROW, false end
      local w
      if e.dropdown then
        local d = W.Dropdown(col, e.dropdown, function(v)
          e.set(v)
          C_Timer.After(0, function() if S.frame and S.frame:IsShown() then S:Refresh() end end)
        end, e.width or 160, e.label, nil, labelW)
        d:SetPoint("TOPLEFT", 0, y)
        d.get = e.get
        if e.hint then
          d:SetTooltip(function(tip) tip:AddLine(FI.Tr(e.hint), 1, 1, 1, true) end)
        end
        if e.note then
          local note = W.Text(col, W.SIZE.hint, C.muted)
          note:SetPoint("LEFT", d, "RIGHT", 10, 0)
          note:SetText(FI.Tr(e.note))
        end
        dropdowns[#dropdowns + 1] = d
        y = y - ROW - 6
      elseif e.button then
        w = W.Button(col, e.button, nil, 22)
        w:SetPoint("TOPLEFT", 0, y - 2)
        w:SetScript("OnClick", function(self)
          e.onClick()
          if not e.done then return end
          -- said beside the button for a moment: the click did something
          local stamp = {}
          self.flash, self.stamp = e.done, stamp
          sayBeside(self)
          C_Timer.After(3, function()
            if self.stamp ~= stamp then return end
            self.flash = nil
            sayBeside(self)
          end)
        end)
        hover(w, e.hint)
        y = y - ROW - 2
      else
        local get, set = e[3], e[4]
        w = W.Toggle(col, e[1], function(on)
          set(on)
          -- some settings refuse or print and change something else: show what's saved
          -- (and what this one dims)
          C_Timer.After(0, function() if S.frame and S.frame:IsShown() then S:Refresh() end end)
        end)
        local x = e[5] and INDENT or 0
        if e.half and open then
          w:SetPoint("TOPLEFT", x + HALF, y)
          y, open = y - ROW, false
        else
          w:SetPoint("TOPLEFT", x, y)
          if e.half then open = true else y = y - ROW end
        end
        w.get = get
        hover(w, e[2])
      end
      if w then
        w.needs, w.status = e.needs, e.status
        if e.status or e.done then
          w.beside = W.Text(col, W.SIZE.hint, C.muted)
          w.beside:SetPoint("LEFT", w, "RIGHT", 8, 0)
        end
        widgets[#widgets + 1] = w
      end
    end
    if open then y = y - ROW end
  end
  probe:SetText("")
  return -y
end

function S:Build(parent)
  local tab = CreateFrame("Frame", nil, parent)
  tab:SetAllPoints()
  self.frame = tab
  self.widgets = {}
  self.dropdowns = {}

  -- the note beside the title, or under it where the title is a band across the panel
  -- (muted text on the band can't be read)
  local banded = W.terminal or W.win95
  local title = W.PanelTitle(tab, "Settings")
  title:SetPoint("TOPLEFT", PAD, -PAD)
  local note = W.Text(tab, W.SIZE.hint, C.muted)
  if banded then
    note:SetPoint("TOPLEFT", PAD, -PAD - 24)
  else
    note:SetPoint("LEFT", title, "RIGHT", 14, 0)
  end
  note:SetText(FI.Tr("Hover an option for what it does and its slash command."))
  local top = -PAD - (banded and 44 or 30)

  -- the scrolling area under the title: the game's scroll frame with its bar where it
  -- has one, else a bar of the skin's own (there's more page than fits: it has to show)
  local scroll
  if W.HasTemplate("UIPanelScrollFrameTemplate") then
    scroll = CreateFrame("ScrollFrame", nil, tab, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", PAD, top)
    scroll:SetPoint("BOTTOMRIGHT", -PAD - 22, PAD)
  else
    scroll = CreateFrame("ScrollFrame", nil, tab)
    scroll:SetPoint("TOPLEFT", PAD, top)
    scroll:SetPoint("BOTTOMRIGHT", -PAD - 14, PAD)
    self.bar = W.ScrollBar(scroll)
  end
  self.scroll = scroll
  local child = CreateFrame("Frame", nil, scroll)
  child:SetSize(800, 100)
  scroll:SetScrollChild(child)
  self.child = child

  local left, right = sections()
  local colL = CreateFrame("Frame", nil, child)
  colL:SetPoint("TOPLEFT", 4, -4)
  local colR = CreateFrame("Frame", nil, child)
  colR:SetPoint("TOPLEFT", child, "TOP", 8, -4)
  local hL = buildColumn(colL, left, self.widgets, self.dropdowns)
  local hR = buildColumn(colR, right, self.widgets, self.dropdowns)
  colL:SetSize(1, hL)
  colR:SetSize(1, hR)
  self.contentHeight = math.max(hL, hR) + 12

  tab.Refresh = function() S:Refresh() end
  return tab
end

function S:Refresh()
  if not self.frame then return end
  local w = self.scroll:GetWidth()
  if w and w > 0 then self.child:SetWidth(w) end
  self.child:SetHeight(self.contentHeight)
  if self.bar then self.bar:Update() end
  -- shows what's saved each time (a slash command may have changed it)
  for _, t in ipairs(self.widgets) do
    if t.get then
      local ok, on = pcall(t.get)
      t:SetOn(ok and on)
    end
    if t.needs then
      local ok, on = pcall(t.needs)
      t:SetAlpha((not ok or on) and 1 or DIM)
    end
    if t.beside then sayBeside(t) end
  end
  for _, d in ipairs(self.dropdowns) do
    local ok, v = pcall(d.get)
    if ok then d:Select(v) end
  end
end
