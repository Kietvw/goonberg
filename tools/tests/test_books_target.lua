-- Books target panel: shows for a traded-with target, target off leaves tooltips on,
-- stats off stops both, moved position anchors to UIParent, target reset puts it back.
local events, printed, altMoved = {}, {}, {}
local realm = { items = {} }
local fi = {
  db = {},
  settings = {},
  Tr = function(s) return s end,
  Coins = function(c) return tostring(c) .. "c" end,
  Ago = function() return "just now" end,
}
function fi:Market() return realm end
function fi:Me() return "Tester" end
function fi:ValuePrice() return 100 end
function fi:On(event, fn)
  events[event] = events[event] or {}
  table.insert(events[event], fn)
end
function fi:Fire(event, ...)
  for _, fn in ipairs(events[event] or {}) do fn(event, ...) end
end
function fi:Print(msg, ...)
  if select("#", ...) > 0 then msg = msg:format(...) end
  printed[#printed + 1] = msg
end
fi.BankValue = {
  AltMovable = function(f, key)
    altMoved[#altMoved + 1] = { f = f, key = key }
  end,
}

time = function() return 1700000000 end
date = os.date
UIParent = { name = "UIParent" }
local targetShown = true
TargetFrame = { name = "TargetFrame", IsShown = function() return targetShown end }
UnitExists = function(u) return u == "target" or u == "mouseover" end
UnitIsPlayer = function(u) return u == "target" or u == "mouseover" end
UnitIsUnit = function() return false end
UnitName = function(u)
  if u == "target" or u == "mouseover" then return "Alice" end
  return "Tester"
end

local createdPanel
CreateFrame = function(_, _, parent)
  local f = { parent = parent, shown = false, points = {}, mouse = false }
  function f:Show() self.shown = true end
  function f:Hide() self.shown = false end
  function f:IsShown() return self.shown end
  function f:ClearAllPoints() self.points = {} end
  function f:SetPoint(...) self.points[#self.points + 1] = { ... } end
  function f:SetFrameStrata(s) self.strata = s end
  function f:EnableMouse(on) self.mouse = on end
  function f:SetScript(name, fn) self[name] = fn end
  function f:SetSize(w, h) self.w, self.h = w, h end
  function f:CreateFontString()
    local fs = { text = "" }
    function fs:SetPoint() end
    function fs:SetText(t) self.text = t end
    function fs:SetTextColor() end
    function fs:Show() self.shown = true end
    function fs:Hide() self.shown = false end
    function fs:GetStringWidth() return #self.text * 6 end
    return fs
  end
  createdPanel = f
  return f
end

local tipHook
GameTooltip = {
  HookScript = function(_, script, fn)
    if script == "OnTooltipSetUnit" then tipHook = fn end
  end,
}

assert(loadfile("Books.lua"))("GT", fi)
local B = fi.Books
fi:Fire("PLAYER_LOGIN")
assert(tipHook ~= nil, "unit tooltip hook installed")

local function hoverLines(unit)
  local lines = {}
  local tip = {
    GetUnit = function() return "Alice", unit end,
    AddLine = function(_, text) lines[#lines + 1] = text end,
    AddDoubleLine = function(_, l, r) lines[#lines + 1] = l .. ": " .. r end,
  }
  tipHook(tip)
  return lines
end

-- Record a trade with Alice and target her
B:RecordTrade({ who = "Alice", give = 10000, take = 15000, gave = {}, got = {} })
fi:Fire("PLAYER_TARGET_CHANGED")

assert(createdPanel ~= nil, "panel created for traded-with target")
assert(createdPanel.parent == UIParent, "panel parented to UIParent")
assert(createdPanel.mouse == true, "panel enables mouse")
assert(#altMoved == 1 and altMoved[1].f == createdPanel and altMoved[1].key == "playerTargetPos", "AltMovable registered once")
assert(createdPanel:IsShown(), "panel shows for a traded-with target")
assert(createdPanel.points[1][1] == "TOPLEFT" and createdPanel.points[1][2] == TargetFrame
  and createdPanel.points[1][3] == "BOTTOMLEFT" and createdPanel.points[1][4] == 10
  and createdPanel.points[1][5] == 4, "anchored under TargetFrame")
assert(#hoverLines("mouseover") > 0, "tooltip lines shown")

-- Not moved and TargetFrame hidden: keep hidden
targetShown = false
B:RefreshTarget()
assert(not createdPanel:IsShown(), "hidden when TargetFrame is hidden and not moved")
targetShown = true
B:RefreshTarget()
assert(createdPanel:IsShown(), "shown again when TargetFrame is shown")

-- target off hides panel, tooltip lines still come
B:Command("player", "target off")
assert(fi.settings.playerTargetPanel == false, "playerTargetPanel set to false")
assert(not createdPanel:IsShown(), "target off hides the panel")
assert(#hoverLines("mouseover") > 0, "target off leaves tooltip lines on")

-- target on restores panel
B:Command("player", "target on")
assert(fi.settings.playerTargetPanel == true, "playerTargetPanel set to true")
assert(createdPanel:IsShown(), "target on shows the panel")

-- stats off stops both panel and tooltip
B:Command("player", "stats off")
assert(fi.settings.playerStats == false, "playerStats set to false")
assert(not createdPanel:IsShown(), "stats off hides the panel")
assert(#hoverLines("mouseover") == 0, "stats off stops tooltip lines")

-- stats on restores both
B:Command("player", "stats on")
assert(createdPanel:IsShown(), "stats on restores panel")
assert(#hoverLines("mouseover") > 0, "stats on restores tooltip lines")

-- saved moved position anchors to UIParent even when TargetFrame is hidden
fi.settings.playerTargetPos = { x = 120, y = -240, moved = true }
targetShown = false
B:RefreshTarget()
assert(createdPanel:IsShown(), "moved panel shows without TargetFrame")
assert(createdPanel.points[1][1] == "TOPLEFT" and createdPanel.points[1][2] == UIParent
  and createdPanel.points[1][3] == "TOPLEFT" and createdPanel.points[1][4] == 120
  and createdPanel.points[1][5] == -240, "moved position anchors to UIParent")

-- target reset clears saved position and puts panel back under TargetFrame
targetShown = true
B:Command("player", "target reset")
assert(fi.settings.playerTargetPos == nil, "target reset clears playerTargetPos")
assert(createdPanel:IsShown(), "panel shows under TargetFrame after reset")
assert(createdPanel.points[1][1] == "TOPLEFT" and createdPanel.points[1][2] == TargetFrame
  and createdPanel.points[1][3] == "BOTTOMLEFT" and createdPanel.points[1][4] == 10
  and createdPanel.points[1][5] == 4, "panel back under TargetFrame")
assert(#altMoved == 1, "AltMovable only attached once at creation")
