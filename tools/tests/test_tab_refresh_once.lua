-- The Darkmoon and Crates tabs redraw once per scan, merge or market switch: the main
-- window's debounced refresh (UI/Main.lua) does it, and the tabs no longer listen too.
local fi, env = dofile("tools/tests/addon.lua")
function fi:Price() return nil end
function fi:ItemName() return nil end
function fi:CutRate() return 0.05 end
function fi:CutText() return "5%" end
local function stub()
  return setmetatable({}, { __index = function(_, k)
    if k == "GetHeight" then return function() return 30 end end
    if not k:match("^%u") then return nil end
    return function() return stub() end
  end })
end
env.CreateFrame = function() return stub() end
fi.colors = setmetatable({}, { __index = function() return { 1, 1, 1, 1 } end })
fi.Widgets = setmetatable({ SIZE = { cell = 13 } }, { __index = function() return function() return stub() end end })
fi.load("Darkmoon")
fi.load("Crates")
fi.load("CrateShop")
fi.load("UI/Darkmoon")
fi.load("UI/Crates")
local calls = 0
local visible = { IsVisible = function() return true end, IsShown = function() return true end }
fi.DarkmoonTab.frame, fi.CratesTab.frame = visible, visible
fi.DarkmoonTab.Refresh = function() calls = calls + 1 end
fi.CratesTab.Refresh = function() calls = calls + 1 end
for _, e in ipairs({ "FI_SCAN_DONE", "FI_DATA_MERGED", "FI_MARKET_CHANGED" }) do fi:Fire(e) end
assert(calls == 0, "the tab redrew itself as well as from the main window: " .. calls)
print("ok")
