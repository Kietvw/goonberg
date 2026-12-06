-- Looking for Group filters: which listings fit the picks, the game's list narrowed to
-- them, and the "N of M shown" line there from the first time the window opens.
-- From the repo root: lua5.1 tools/tests/test_lfg_filters.lua
local handlers = {}
local fi = { settings = {}, Tr = function(s) return s end }
function fi:On(event, fn)
  handlers[event] = handlers[event] or {}
  handlers[event][#handlers[event] + 1] = fn
end
local function emit(event, ...)
  for _, fn in ipairs(handlers[event] or {}) do fn(event, ...) end
end

-- A frame that takes any call: Create* and Get* hand back another, the rest do nothing.
-- What a test reads is kept: text, shown, checked, scripts.
local function stub(name)
  local f = { name = name, shown = false, scripts = {} }
  function f:Show() self.shown = true end
  function f:Hide() self.shown = false end
  function f:IsShown() return self.shown end
  function f:IsVisible() return self.shown end
  function f:SetText(t) self.text = t end
  function f:GetText() return self.text end
  function f:SetChecked(on) self.checked = on end
  function f:GetChecked() return self.checked end
  function f:SetScript(k, fn) self.scripts[k] = fn end
  function f:HookScript(k, fn)
    local was = self.scripts[k]
    self.scripts[k] = function(...) if was then was(...) end; fn(...) end
  end
  function f:GetChildren() end
  function f:GetRight() return 400 end
  function f:GetFrameStrata() return "MEDIUM" end
  function f:GetHitRectInsets() return 0, 34, 0, 75 end
  -- (methods only: a field like CloseButton or TitleText is not there)
  return setmetatable(f, { __index = function(_, k)
    if type(k) ~= "string" then return nil end
    if k:find("^Create") then return function() return stub(k) end end
    for _, verb in ipairs({ "Set", "Get", "Clear", "Enable", "Add", "Register" }) do
      if k:find("^" .. verb) then return function() end end
    end
  end })
end
CreateFrame = function(_, name) return stub(name) end
function hooksecurefunc(t, name, fn)
  local orig = t[name]
  t[name] = function(...) orig(...); fn(...) end
end
GameTooltip = stub("GameTooltip")
CLASS_SORT_ORDER = { "WARRIOR", "PRIEST", "MAGE" }
LOCALIZED_CLASS_NAMES_MALE = { WARRIOR = "Warrior", PRIEST = "Priest", MAGE = "Mage" }

-- The listings: 1 a priest alone who heals, 2 a warrior alone who tanks or hits,
-- 3 a group (warrior, mage) with room for a healer, 4 a group (priest) with room for a
-- tank, 5 our own listing, 6 one the game knows nothing more about.
local infos = {
  [1] = { numMembers = 1 }, [2] = { numMembers = 1 }, [3] = { numMembers = 2 },
  [4] = { numMembers = 1 + 1 }, [5] = { numMembers = 1, hasSelf = true }, [6] = { numMembers = 1 },
}
local players = {
  [1] = { { classFilename = "PRIEST", lfgRoles = { healer = true } } },
  [2] = { { classFilename = "WARRIOR", lfgRoles = { tank = true, dps = true } } },
  [3] = { { classFilename = "WARRIOR" }, { classFilename = "MAGE" } },
  [4] = { { classFilename = "PRIEST" }, { classFilename = "PRIEST" } },
  [5] = { { classFilename = "MAGE", lfgRoles = { dps = true } } },
}
local counts = {
  [3] = { TANK_REMAINING = 0, HEALER_REMAINING = 1, DAMAGER_REMAINING = 2 },
  [4] = { TANK_REMAINING = 1, HEALER_REMAINING = 0, DAMAGER_REMAINING = 3 },
}
C_LFGList = {
  GetSearchResultInfo = function(id) return infos[id] end,
  GetSearchResultPlayerInfo = function(id, i) return players[id] and players[id][i] end,
  GetSearchResultMemberCounts = function(id) return counts[id] end,
}

-- The game's window: its list is read again on every UpdateResultList
local browse = stub("LFGBrowseFrame")
local drawn
function browse:UpdateResultList()
  self.results, self.totalResults = { 1, 2, 3, 4, 5, 6 }, 6
  self:UpdateResults()
end
function browse:UpdateResults() drawn = table.concat(self.results, ",") end
browse.scripts.OnShow = function(self) self:UpdateResultList() end
LFGBrowseFrame = browse
LFGParentFrame = stub("LFGParentFrame")

assert(loadfile("GroupFinder.lua"))("GoonbergTerminal", fi)
local gf = fi.GroupFinder
emit("PLAYER_LOGIN")

local function shown(picks)
  local p = gf:Picks()
  p.roles, p.classes = picks.roles or {}, picks.classes or {}
  p.players = picks.players ~= false
  p.groups = picks.groups ~= false
  browse:UpdateResultList()
  return drawn
end

-- nothing ticked: the game's list as it is
assert(shown({}) == "1,2,3,4,5,6")
-- a role: players who'll play it and groups with room for it; ours and the unknown stay
assert(shown({ roles = { healer = true } }) == "1,3,5,6", drawn)
assert(shown({ roles = { tank = true } }) == "2,4,5,6", drawn)
-- several roles: any of them
assert(shown({ roles = { tank = true, healer = true } }) == "1,2,3,4,5,6", drawn)
-- a class: players of it, groups with one in them
assert(shown({ classes = { PRIEST = true } }) == "1,4,5,6", drawn)
assert(shown({ classes = { MAGE = true } }) == "3,5,6", drawn)
-- both: a listing has to fit both
assert(shown({ roles = { healer = true }, classes = { WARRIOR = true } }) == "3,5,6", drawn)
-- players only, groups only
assert(shown({ groups = false }) == "1,2,5,6", drawn)
assert(shown({ players = false }) == "3,4,5", drawn)
assert(browse.totalResults == 3, "the game's count follows the narrowed list")

-- Picks saved from before, and the window opened for the first time: the list is
-- narrowed before the panel exists, and the panel still says how many are shown.
assert(gf.panel == nil, "the panel is built when the window first shows")
local p = gf:Picks()
p.roles, p.classes, p.players, p.groups = { healer = true }, {}, true, true
browse.shown = true
browse.scripts.OnShow(browse)
assert(drawn == "1,3,5,6", drawn)
assert(gf.panel and gf.panel.shown, "the panel shows with the window")
assert(gf.panel.count.text == "4 of 6 shown", "the count was blank on the first open: " .. tostring(gf.panel.count.text))

-- Clear: everything back, and no count
gf:Picks().roles = {}
browse:UpdateResultList()
assert(drawn == "1,2,3,4,5,6" and gf.panel.count.text == "")

-- Turned off in Settings: the game's list as it is, the panel gone
gf:Picks().roles = { tank = true }
gf:SetEnabled(false)
assert(drawn == "1,2,3,4,5,6", drawn)
assert(not gf.panel.shown)
gf:SetEnabled(true)
assert(drawn == "2,4,5,6" and gf.panel.shown, drawn)

print("ok")
