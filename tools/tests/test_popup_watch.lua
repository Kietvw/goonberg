-- The AH popup mover watches the mouse only while an Auction House window shows (it ran
-- every frame all session): woken by the AH opening, by the AH window showing (a
-- /reload at the AH, when the open event has passed), asleep again once it's gone.
-- From the repo root: lua5.1 tools/tests/test_popup_watch.lua
local frames = {}
local function frame()
  local f = { shown = true, scripts = {}, hooks = {} }
  function f:SetScript(ev, fn) self.scripts[ev] = fn end
  function f:HookScript(ev, fn) self.hooks[ev] = fn end
  function f:Show() self.shown = true; if self.hooks.OnShow then self.hooks.OnShow(self) end end
  function f:Hide() self.shown = false end
  function f:IsShown() return self.shown end
  frames[#frames + 1] = f
  return f
end
CreateFrame = frame
IsMouseButtonDown = function() return false end
IsAltKeyDown = function() return false end
GetCursorPosition = function() return 0, 0 end

local function load(fi)
  frames = {}
  local handlers = {}
  function fi:On(ev, fn) handlers[ev] = handlers[ev] or {}; table.insert(handlers[ev], fn) end
  function fi:Fire(ev) for _, fn in ipairs(handlers[ev] or {}) do fn(ev) end end
  fi.settings = fi.settings or {}
  assert(loadfile("UI/AuctionPopups.lua"))("GoonbergTerminal", fi)
  return frames[1]
end
local function tick(w) if w.shown then w.scripts.OnUpdate(w, 0.016) end end

-- an ordinary session: asleep, the AH opens, closes
AuctionHouseFrame = nil
local fi = {}
local watch = load(fi)
assert(not watch.shown, "the watcher runs with no AH in sight")
local restored = 0
fi.AuctionPopups.Restore = function() restored = restored + 1 end
fi.ahOpen = true
AuctionHouseFrame = frame()
fi:Fire("FI_AH_OPEN")
assert(watch.shown, "not woken by the AH opening")
restored = 0 -- (the AH-open event puts them back too)
tick(watch)
assert(watch.shown and restored == 1, "the saved spots weren't put back")
fi.ahOpen = false
AuctionHouseFrame:Hide()
tick(watch)
assert(not watch.shown, "still watching after the AH closed")
-- the AH window shows again: woken by the window itself too
AuctionHouseFrame:Show()
assert(watch.shown)
tick(watch)
assert(restored == 2, "the saved spots weren't put back on the next open")

-- a /reload standing at the AH: the window is up, the open event long gone
local fi2 = {}
AuctionHouseFrame = frame()
local watch2 = load(fi2)
assert(watch2.shown, "not watching after a /reload at the AH")
local restored2 = 0
fi2.AuctionPopups.Restore = function() restored2 = restored2 + 1 end
tick(watch2)
assert(watch2.shown and restored2 == 1)

-- the AH window's add-on loads later in the session: found then
AuctionHouseFrame = nil
local fi3 = {}
local watch3 = load(fi3)
assert(not watch3.shown)
AuctionHouseFrame = frame()
AuctionHouseFrame:Hide()
fi3:Fire("ADDON_LOADED")
assert(not watch3.shown)
AuctionHouseFrame:Show()
assert(watch3.shown, "the AH window's own show didn't wake it")

print("ok")
