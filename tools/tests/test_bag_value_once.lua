-- Opening every bag at once shows five or more bag frames in one frame: the "Bags worth"
-- panel values the bags once for them all, not once per bag frame.
-- From the repo root: lua5.1 tools/tests/test_bag_value_once.lua
local queue = {}
C_Timer = { After = function(_, fn) queue[#queue + 1] = fn end }
local function nextFrame() local q = queue; queue = {}; for _, fn in ipairs(q) do fn() end end
GameTooltip_Hide = function() end
NUM_CONTAINER_FRAMES = 13

local function frame(id)
  local f = { hooks = {}, shown = false, id = id }
  function f:HookScript(ev, fn) self.hooks[ev] = fn end
  function f:IsShown() return self.shown end
  function f:GetID() return self.id end
  function f:Show() self.shown = true; if self.hooks.OnShow then self.hooks.OnShow(self) end end
  function f:Hide() self.shown = false; if self.hooks.OnHide then self.hooks.OnHide(self) end end
  return setmetatable(f, { __index = function() return function() return 0 end end })
end
for i = 1, 13 do _G["ContainerFrame" .. i] = frame(i - 1) end
UIParent = frame()

local valued = 0
local function box()
  local b = frame()
  b.shown = false
  return b
end
local fi = {
  settings = {}, colors = setmetatable({}, { __index = function() return { 1, 1, 1 } end }),
  Widgets = { Box = box, Text = function() return frame() end },
  BankValue = { AltMovable = function() end },
  Ledger = { BagValue = function() valued = valued + 1; return 12345 end },
  Tr = function(s) return s end, Coins = tostring,
}
function fi:On() end
assert(loadfile("UI/BagValue.lua"))("GoonbergTerminal", fi)

-- the backpack and four bags open together
for i = 1, 5 do _G["ContainerFrame" .. i]:Show() end
nextFrame()
assert(valued == 1, "the bags were valued " .. valued .. " times")
assert(fi.BagValue.frame and fi.BagValue.frame:IsShown())
-- closing them all: the panel goes, nothing valued
for i = 1, 5 do _G["ContainerFrame" .. i]:Hide() end
nextFrame()
assert(valued == 1 and not fi.BagValue.frame:IsShown())
-- opened again later: valued again, once
for i = 1, 5 do _G["ContainerFrame" .. i]:Show() end
nextFrame()
assert(valued == 2, "the bags were valued " .. valued .. " times")

print("ok")
