-- Goonberg Terminal: Looking for Group filters
-- The game's Looking for Group window (Browse) can't be filtered by role or class.
-- This adds a small panel beside it: tick any roles and classes (several at once) and
-- the list shows only the listings that fit. Nothing else changes: the game's own
-- list, buttons and tooltips are used as they are.
--   Roles: a player listed alone who'll play one of the ticked roles; a group that
--   still has room for one of them.
--   Classes: a player of one of the ticked classes; a group with one in it.
--   Both ticked: a listing has to fit both.
-- (The game doesn't say which spec anyone plays, so there's no spec filter: a
-- player's roles are as close as it gets.)
-- Settings: lfgFilters (on unless turned off); the picks in settings.lfg; lfgClosed
-- when the panel was closed with its X (a small Filters button brings it back).
---@type string, GoonbergTerminal
local _, FI = ...

---@class GT.GroupFinder
local GF = {}
FI.GroupFinder = GF

GF.ROLES = { { "tank", "Tank", "TANK_REMAINING" }, { "healer", "Healer", "HEALER_REMAINING" }, { "dps", "DPS", "DAMAGER_REMAINING" } }

local function enabled() return not FI.settings or FI.settings.lfgFilters ~= false end
local function open() return not (FI.settings and FI.settings.lfgClosed) end

-- The saved picks: { roles = { tank = true, ... }, classes = { PRIEST = true, ... },
-- players = true, groups = true }
function GF:Picks()
  local s = FI.settings
  if not s then return { roles = {}, classes = {}, players = true, groups = true } end
  s.lfg = s.lfg or {}
  local p = s.lfg
  p.roles = p.roles or {}
  p.classes = p.classes or {}
  if p.players == nil then p.players = true end
  if p.groups == nil then p.groups = true end
  return p
end

-- Any filter in use?
function GF:Active()
  local p = self:Picks()
  return next(p.roles) ~= nil or next(p.classes) ~= nil or not p.players or not p.groups
end

-- Does one listing fit the picks? Missing information never hides a listing: a role or a
-- class the game hasn't told us (yet) counts as fitting.
function GF:Fits(resultID, p)
  p = p or self:Picks()
  local L = C_LFGList
  local info = L.GetSearchResultInfo(resultID)
  if not info then return true end
  if info.hasSelf then return true end -- (your own listing always shows)
  local n = info.numMembers or 1
  local solo = n <= 1
  if solo and not p.players then return false end
  if not solo and not p.groups then return false end
  local player = L.GetSearchResultPlayerInfo

  if next(p.roles) then
    local fits = false
    if solo then
      local m = player and player(resultID, 1)
      local r = m and m.lfgRoles
      if type(r) ~= "table" then fits = true -- (roles unknown: kept)
      else
        for k in pairs(p.roles) do if r[k] then fits = true end end
      end
    else
      -- room for a role is only something to go by when the game counts any: a group it
      -- counts no room in at all (a raid, a quest group) isn't being counted by role
      local counts = L.GetSearchResultMemberCounts and L.GetSearchResultMemberCounts(resultID)
      local room = 0
      for _, role in ipairs(GF.ROLES) do
        local left = counts and counts[role[3]]
        if type(left) == "number" and left > 0 then
          room = room + left
          if p.roles[role[1]] then fits = true end
        end
      end
      if room == 0 then fits = true end
    end
    if not fits then return false end
  end

  if next(p.classes) then
    -- hidden only when every member's class is known and none is ticked
    if not player then return true end
    local fits, unknown = false, false
    for i = 1, math.min(n, 40) do
      local m = player(resultID, i)
      local class = m and m.classFilename
      if not class then unknown = true
      elseif p.classes[class] then fits = true; break end
    end
    if not fits and not unknown then return false end
  end
  return true
end

-- The game's list, narrowed to the picks. Kept: how many there were before.
function GF:Apply(frame)
  if not enabled() or not frame or type(frame.results) ~= "table" then return end
  local all = frame.results
  self.total = #all
  if not self:Active() then self.shown = #all; self:UpdateCount(); return end
  local p, kept = self:Picks(), {}
  for _, id in ipairs(all) do
    local ok, fits = pcall(self.Fits, self, id, p)
    if not ok or fits then kept[#kept + 1] = id end
  end
  frame.results = kept
  frame.totalResults = #kept
  self.shown = #kept
  self:UpdateCount()
  frame:UpdateResults()
end

-- Re-filters the list now (after a pick changed)
function GF:Refilter()
  local frame = _G.LFGBrowseFrame
  if frame and frame.UpdateResultList and frame:IsVisible() then frame:UpdateResultList() end
end

-- ---------------------------------------------------------------------------
-- The panel
-- ---------------------------------------------------------------------------
local function classColor(class)
  local c = (CUSTOM_CLASS_COLORS or RAID_CLASS_COLORS or {})[class]
  return c and c.r or 1, c and c.g or 1, c and c.b or 1
end

local function check(parent, label, r, g, b, get, set, tip)
  local cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
  cb:SetSize(22, 22)
  local text = cb.Text or cb.text
  if type(text) ~= "table" then text = cb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall") end
  text:ClearAllPoints()
  text:SetPoint("LEFT", cb, "RIGHT", 1, 1)
  text:SetFontObject("GameFontHighlightSmall")
  text:SetText(FI.Tr(label))
  if r then text:SetTextColor(r, g, b) end
  -- (the label clicks and hovers too)
  cb:SetHitRectInsets(0, -(math.ceil(text:GetStringWidth() or 0) + 2), 0, 0)
  cb.label = text
  cb.get = get
  cb:SetScript("OnClick", function(self)
    local on = self:GetChecked() and true or false
    if PlaySound and SOUNDKIT then
      PlaySound(on and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_OFF)
    end
    set(on)
    GF:Refilter()
  end)
  if tip then
    cb:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:AddLine(FI.Tr(label), 1, 1, 1)
      GameTooltip:AddLine(FI.Tr(tip), nil, nil, nil, true)
      GameTooltip:Show()
    end)
    cb:SetScript("OnLeave", function() GameTooltip:Hide() end)
  end
  return cb
end

-- The panel is a window of its own against the right of the game's Looking for Group
-- window, its height, like the right half of a profession window: the list on the
-- left, the filters on the right, nothing on top of anything. It goes past anything
-- the game hangs off that window's right edge, and its edges are the window's visible
-- ones (an old-style frame is bigger than its art: its hit insets say by how much).
GF.WIDTH = 236

-- How far past the window's right edge its own pieces reach (side tabs and the like)
local function overhang(host, insetR)
  local edge = host:GetRight()
  if not edge then return 0 end
  edge = edge - (insetR or 0)
  local most = edge
  for _, c in ipairs({ host:GetChildren() }) do
    if c ~= GF.panel and c:IsShown() then
      local l, r = c:GetLeft(), c:GetRight()
      if l and r and r > most and l > edge - 60 then most = r end
    end
  end
  return most - edge
end

function GF:Place()
  local f, host = self.panel, self.host
  if not f or not host then return end
  local _, insetR, insetT, insetB = 0, 0, 0, 0
  if host.GetHitRectInsets then _, insetR, insetT, insetB = host:GetHitRectInsets() end
  insetR, insetT, insetB = insetR or 0, insetT or 0, insetB or 0
  local x = -insetR + overhang(host, insetR) + 2
  f:ClearAllPoints()
  f:SetPoint("TOPLEFT", host, "TOPRIGHT", x, -insetT)
  f:SetPoint("BOTTOMLEFT", host, "BOTTOMRIGHT", x, insetB)
  f:SetWidth(GF.WIDTH)
  if self.reopen then
    self.reopen:ClearAllPoints()
    self.reopen:SetPoint("TOPLEFT", host, "TOPRIGHT", x, -insetT - 4)
  end
end

-- The panel, or (closed with its X) the small button that brings it back
function GF:ShowPanel()
  local frame = _G.LFGBrowseFrame
  if not enabled() or not (frame and frame:IsVisible()) then
    if self.panel then self.panel:Hide() end
    if self.reopen then self.reopen:Hide() end
    return
  end
  self:Build(self.host or _G.LFGParentFrame or frame)
  self:Place()
  self:SyncChecks()
  if open() then self.panel:Show(); self.reopen:Hide()
  else self.panel:Hide(); self.reopen:Show() end
  self:UpdateCount()
end

-- Closing the panel (its X) or opening it again (the Filters button). Closed, the
-- picks still narrow the list: the button says so.
function GF:SetOpen(on)
  if FI.settings then FI.settings.lfgClosed = (not on) or nil end
  if PlaySound and SOUNDKIT then
    PlaySound(on and SOUNDKIT.IG_CHARACTER_INFO_OPEN or SOUNDKIT.IG_CHARACTER_INFO_CLOSE)
  end
  self:ShowPanel()
end

function GF:Build(host)
  if self.panel then return self.panel end
  self.host = host
  -- the game's own window style when it has it (a frame with a title and an inset,
  -- no portrait), else a plain dark panel
  local ok, f = pcall(CreateFrame, "Frame", "GoonbergLFGFilters", host, "ButtonFrameTemplate")
  if not ok or not f then
    f = CreateFrame("Frame", "GoonbergLFGFilters", host, BackdropTemplateMixin and "BackdropTemplate" or nil)
    if f.SetBackdrop then
      f:SetBackdrop({ bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark",
        edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
        tile = true, tileSize = 32, edgeSize = 24, insets = { left = 6, right = 6, top = 6, bottom = 6 } })
      f:SetBackdropColor(0.08, 0.07, 0.06, 0.97)
    end
  else
    if ButtonFrameTemplate_HidePortrait then pcall(ButtonFrameTemplate_HidePortrait, f) end
    if ButtonFrameTemplate_HideButtonBar then pcall(ButtonFrameTemplate_HideButtonBar, f) end
    f.templated = true
  end
  -- the X closes it (the template's own, else one of ours)
  local close = f.CloseButton or _G["GoonbergLFGFiltersCloseButton"]
  if type(close) ~= "table" then
    close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -2, -2)
  end
  close:Show()
  close:SetScript("OnClick", function() GF:SetOpen(false) end)
  f.close = close
  -- closed: a small button against the window's right edge brings it back
  local reopen = CreateFrame("Button", "GoonbergLFGFiltersOpen", host, "UIPanelButtonTemplate")
  reopen:SetSize(96, 22)
  reopen:SetText(FI.Tr("Filters"))
  reopen:SetScript("OnClick", function() GF:SetOpen(true) end)
  reopen:SetScript("OnEnter", function(b)
    GameTooltip:SetOwner(b, "ANCHOR_RIGHT")
    GameTooltip:AddLine(FI.Tr("Filters"), 1, 1, 1)
    GameTooltip:AddLine(FI.Tr("Opens the role and class filters again."), nil, nil, nil, true)
    if GF:Active() then
      GameTooltip:AddLine(FI.Tr("Your filters still apply while they're closed: Clear them to see every listing."), 1, 0.82, 0, true)
    end
    GameTooltip:Show()
  end)
  reopen:SetScript("OnLeave", function() GameTooltip:Hide() end)
  reopen:Hide()
  self.reopen = reopen
  self.panel = f
  f:SetFrameStrata(host:GetFrameStrata())
  self:Place()
  -- the title in the window's title bar (or at the top)
  local tt = f.TitleText or (f.TitleContainer and f.TitleContainer.TitleText)
  if f.SetTitle then pcall(f.SetTitle, f, FI.Tr("Filters"))
  elseif type(tt) == "table" and tt.SetText then tt:SetText(FI.Tr("Filters")) end
  f.checks = {}
  -- (inside the template's inset, below its title bar; the plain panel has its own title)
  local y = -34
  if not f.templated then
    local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    title:SetPoint("TOP", 0, -14)
    title:SetText(FI.Tr("Filters"))
    y = -38
  end

  -- a section's heading, as the profession window's categories look: gold on a bar
  local function heading(text)
    local bar = f:CreateTexture(nil, "ARTWORK")
    bar:SetPoint("TOPLEFT", 12, y)
    bar:SetPoint("TOPRIGHT", -12, y)
    bar:SetHeight(18)
    bar:SetColorTexture(0.35, 0.25, 0.08, 0.45)
    local line = f:CreateTexture(nil, "ARTWORK")
    line:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT")
    line:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT")
    line:SetHeight(1)
    line:SetColorTexture(0.85, 0.65, 0.15, 0.7)
    local h = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    h:SetPoint("LEFT", bar, "LEFT", 6, 0)
    h:SetText(FI.Tr(text))
    y = y - 22
  end
  -- checkboxes in columns: cols per row
  local function grid(list, cols)
    local colW = (GF.WIDTH - 24) / cols
    for i, cb in ipairs(list) do
      local c = (i - 1) % cols
      local r = math.floor((i - 1) / cols)
      cb:SetPoint("TOPLEFT", 12 + c * colW, y - r * 20)
      f.checks[#f.checks + 1] = cb
    end
    y = y - math.ceil(#list / cols) * 20 - 6
  end

  heading("Roles")
  local roles = {}
  for _, role in ipairs(GF.ROLES) do
    local key = role[1]
    roles[#roles + 1] = check(f, role[2], nil, nil, nil,
      function() return GF:Picks().roles[key] == true end,
      function(on) GF:Picks().roles[key] = on or nil end,
      "Players listed alone who'll play it, and groups that still have room for it. Tick several for any of them.")
  end
  grid(roles, 3)

  heading("Show")
  grid({
    check(f, "Players", nil, nil, nil, function() return GF:Picks().players end,
      function(on) GF:Picks().players = on end, "Players looking for a group."),
    check(f, "Groups", nil, nil, nil, function() return GF:Picks().groups end,
      function(on) GF:Picks().groups = on end, "Groups looking for players."),
  }, 2)

  heading("Classes")
  local classes = CLASS_SORT_ORDER or { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }
  local names = LOCALIZED_CLASS_NAMES_MALE or {}
  local list = {}
  for _, class in ipairs(classes) do
    -- (only the classes this game has a name for)
    if next(names) == nil or names[class] then
      local r, g, b = classColor(class)
      list[#list + 1] = check(f, names[class] or class, r, g, b,
        function() return GF:Picks().classes[class] == true end,
        function(on) GF:Picks().classes[class] = on or nil end,
        "Players of this class, and groups with one in them. Tick several for any of them.")
    end
  end
  grid(list, 2)

  -- Clear, and how many are shown, along the bottom
  local clear = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
  clear:SetSize(80, 22)
  clear:SetPoint("BOTTOMLEFT", 12, f.templated and 10 or 12)
  clear:SetText(FI.Tr("Clear"))
  clear:SetScript("OnClick", function()
    local p = GF:Picks()
    p.roles, p.classes, p.players, p.groups = {}, {}, true, true
    GF:SyncChecks()
    GF:Refilter()
  end)
  f.count = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  f.count:SetPoint("LEFT", clear, "RIGHT", 8, 0)
  f.count:SetPoint("RIGHT", f, "RIGHT", -12, 0)
  f.count:SetJustifyH("RIGHT")
  self:SyncChecks()
  -- (the list was narrowed before there was a panel to say so: the first time the
  -- window opens after login, with picks saved from before)
  self:UpdateCount()
  return f
end

function GF:SyncChecks()
  if not self.panel then return end
  for _, cb in ipairs(self.panel.checks) do cb:SetChecked(cb.get() and true or false) end
end

function GF:UpdateCount()
  if self.reopen then
    -- (closed with filters in use: the button says they're on)
    self.reopen:SetText(FI.Tr(self:Active() and "Filters (on)" or "Filters"))
  end
  local f = self.panel
  if not f or not f.count then return end
  if self:Active() and (self.total or 0) > 0 then
    f.count:SetText(FI.Tr(("%d of %d shown"):format(self.shown or 0, self.total)))
  else
    f.count:SetText("")
  end
end

-- ---------------------------------------------------------------------------
-- Hooking the game's window (it's loaded on demand, often after login)
-- ---------------------------------------------------------------------------
local hooked = false
function GF:Hook()
  if hooked then return end
  local frame = _G.LFGBrowseFrame
  if not frame or not frame.UpdateResultList then return end
  hooked = true
  -- after the game fills its list (every search and update), narrow it
  hooksecurefunc(frame, "UpdateResultList", function(self) GF:Apply(self) end)
  local host = _G.LFGParentFrame or frame
  GF.host = host
  frame:HookScript("OnShow", function() GF:ShowPanel() end)
  frame:HookScript("OnHide", function()
    if GF.panel then GF.panel:Hide() end
    if GF.reopen then GF.reopen:Hide() end
  end)
  if frame:IsVisible() then GF:ShowPanel() end
end

-- Turned on or off in Settings
function GF:SetEnabled(on)
  FI.settings.lfgFilters = on and true or false
  if on then self:Hook() end
  self:ShowPanel()
  local frame = _G.LFGBrowseFrame
  if frame and frame:IsVisible() then
    if frame.UpdateResultList then frame:UpdateResultList() end
  end
end

FI:On("ADDON_LOADED", function(_, name)
  if name == "Blizzard_GroupFinder_VanillaStyle" then GF:Hook() end
end)
FI:On("PLAYER_LOGIN", function() GF:Hook() end)
