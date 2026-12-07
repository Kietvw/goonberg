-- A list makes its rows when there's something to show in them: none for a list not yet
-- laid out, as many as fit the window once it is, more when the window grows, and
-- each one filled and shown the same as before.
-- From the repo root: lua5.1 tools/tests/test_list_rows_lazy.lua
local noop = function() end
local height = 0
local methods = {
  SetPoint = noop, SetAllPoints = noop, SetColorTexture = noop, SetWidth = noop,
  SetHeight = noop, SetFrameLevel = noop, EnableMouseWheel = noop, EnableMouse = noop,
  SetScript = noop, SetShown = noop, ClearAllPoints = noop, SetEnabled = noop, SetTexture = noop,
  SetTexCoord = noop, SetVertexColor = noop, GetFrameLevel = function() return 1 end,
  GetHeight = function() return height end,
}
function CreateFrame() return setmetatable({ shown = true }, { __index = methods }) end
methods.CreateTexture = CreateFrame
function methods:Hide() self.shown = false end
function methods:Show() self.shown = true end
local fi = { colors = { border = {}, muted = {} } }
assert(loadfile("UI/Widgets.lua"))("GoonbergTerminal", fi)
local W = fi.Widgets
W.Tex, W.RowHover = CreateFrame, noop

local made, filled = 0, {}
local list = W.List(nil, 40, 28, function()
  made = made + 1
  return CreateFrame()
end, function(row, i) row.index = i; filled[#filled + 1] = i end)
assert(made == 0, "rows made before the list has a size: " .. made)

height = 13 * 28 + 10 -- (13 rows fit)
list:SetCount(500)
assert(made == 13 and #list.rows == 13, "rows made: " .. made)
for i = 1, 13 do assert(list.rows[i].shown and list.rows[i].index == i) end
-- scrolling fills the same rows
list:ScrollTo(100)
assert(made == 13 and list.rows[1].index == 101 and list.rows[13].index == 113)
-- a bigger window: more rows, never more than asked for
height = 60 * 28
list:SetCount(500)
assert(made == 40 and #list.rows == 40, "rows made: " .. made)
-- fewer items than fit: only those rows shown
list:SetCount(3)
for i = 1, 40 do assert(list.rows[i].shown == (i <= 3), "row " .. i) end

-- an empty list makes nothing
made, height = 0, 0
local empty = W.List(nil, 40, 28, function() made = made + 1; return CreateFrame() end, noop)
empty:SetCount(0)
assert(made == 0)

print("ok")
