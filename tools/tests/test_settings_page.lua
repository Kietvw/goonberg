-- The Settings page: every option once, tooltip lines two to a row, an option dimmed
-- while what it depends on is off, "Not installed" beside an addon's option, what a
-- button says once pressed, and a scroll bar in the looks that have no template.
-- From the repo root: lua5.1 tools/tests/test_settings_page.lua
local timers = {}
C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end }
local function runTimers()
  local due = timers
  timers = {}
  for _, fn in ipairs(due) do fn() end
end
GameTooltip_Hide = function() end
GameTooltip = {}

-- A widget that keeps what a test reads: where it was put, its text, alpha, scripts
local made = { toggles = {}, buttons = {}, dropdowns = {}, texts = {}, headings = {}, bars = 0 }
local function widget(kind, label)
  local w = { kind = kind, label = label, alpha = 1, scripts = {}, text = "" }
  function w:SetPoint(...) self.point = { ... } end
  function w:SetAllPoints() end
  function w:SetSize(a, b) self.w, self.h = a, b end
  function w:SetWidth(a) self.w = a end
  function w:SetHeight(b) self.h = b end
  function w:GetWidth() return self.w or 0 end
  function w:GetHeight() return self.h or 0 end
  function w:SetAlpha(a) self.alpha = a end
  function w:SetText(t) self.text = t end
  function w:GetStringWidth() return #(self.text or "") * 6 end
  function w:SetScript(k, fn) self.scripts[k] = fn end
  function w:HookScript(k, fn) self.scripts[k] = fn end
  function w:SetOn(on) self.on = on and true or false end
  function w:Select(v) self.value = v end
  function w:SetTooltip() end
  function w:SetScrollChild(c) self.child = c end
  function w:IsShown() return true end
  return w
end
CreateFrame = function(kind) return widget(kind) end

local flat = false
local W = { SIZE = { hint = 11, label = 12 }, terminal = false, win95 = false }
function W.HasTemplate() return not flat end
function W.Text() local t = widget("text"); made.texts[#made.texts + 1] = t; return t end
function W.Heading(_, text) local h = widget("heading", text); made.headings[#made.headings + 1] = h; return h end
function W.PanelTitle(_, text) return widget("title", text) end
function W.Toggle(_, label, onToggle)
  local t = widget("toggle", label)
  t.click = function(on) t.on = on; onToggle(on) end
  made.toggles[#made.toggles + 1] = t
  return t
end
function W.Button(_, label)
  local b = widget("button", label)
  made.buttons[#made.buttons + 1] = b
  return b
end
function W.Dropdown(_, _, _, _, label, _, labelWidth)
  local d = widget("dropdown", label)
  d.labelWidth = labelWidth
  made.dropdowns[#made.dropdowns + 1] = d
  return d
end
function W.ScrollBar() made.bars = made.bars + 1; return { Update = function() end } end

local reset, bankShown, tsm, auctionator = 0, 0, false, false
local fi = {
  settings = { tooltip = true, sound = true, flash = true },
  db = {},
  colors = { muted = {}, soft = {} },
  Widgets = W,
  Tr = function(s) return s end,
  Ago = function() return "just now" end,
  TOOLTIP_LINES = {},
  Locale = { LIST = { { "auto", "Game language" }, { "enUS", "English" } } },
  UI = { ResetPanels = function() reset = reset + 1 end, ResetSize = function() end },
  Sync = { Sharing = function() return false end, SetSharing = function() end },
  Pack = { Installed = function() return true end, Command = function() end },
  TSM = { Installed = function() return tsm end, Command = function() end },
  Import = { Available = function() return auctionator end, Run = function() end, RunFile = function() end },
  QuickBuy = { Mode = function() return "popup" end, SetMode = function() end,
    SweepEnabled = function() return false end, SetSweep = function() end },
  Disenchant = { SALVAGER_MIN = 20, SalvagerBoost = function() return nil, 3 end, ForgetCache = function() end },
  Deals = { Run = function() end },
  GroupFinder = { SetEnabled = function() end },
  BankValue = { Show = function() bankShown = bankShown + 1 end, Hide = function() bankShown = bankShown - 100 end },
  AuctionPopups = { ShowPlacer = function() end },
  LogUI = { Show = function() end },
}
for _, key in ipairs({ "vendor", "vendorEach", "market", "marketEach", "usual", "tsm", "de", "cap", "qty" }) do
  fi.TOOLTIP_LINES[#fi.TOOLTIP_LINES + 1] = { key = key, label = "line " .. key, hint = "hint" }
end
function fi:SkinName() return "classic" end
function fi:SetSkin() end
function fi:SetLanguage() end
function fi:SetMinimapButton() end
function fi:Fire() end

assert(loadfile("UI/Settings.lua"))("GoonbergTerminal", fi)
local S = fi.SettingsTab
local function build()
  made = { toggles = {}, buttons = {}, dropdowns = {}, texts = {}, headings = {}, bars = 0 }
  S:Build(widget("parent"))
  S.scroll.w = 836
  S:Refresh()
end
local function find(list, label)
  local hit
  for _, w in ipairs(list) do
    if w.label == label then assert(not hit, "twice on the page: " .. label); hit = w end
  end
  return (assert(hit, "not on the page: " .. label))
end

build()
-- every option there was before, once each (31 switches, 9 tooltip lines, 4 buttons) and two new buttons
assert(#made.toggles == 31 + 9, "toggles: " .. #made.toggles)
assert(#made.buttons == 6, "buttons: " .. #made.buttons)
assert(#made.dropdowns == 2)
local heads = {}
for i, h in ipairs(made.headings) do heads[i] = h.label end
assert(table.concat(heads, ", ") == "Appearance, Window, Item Tooltip, Price Data and Sharing, Gameplay, "
  .. "Auction House, Alerts, Worth Panels, Income, Diagnostics", table.concat(heads, ", "))
-- the two dropdowns of a section share a label width, so their boxes line up
assert(made.dropdowns[1].labelWidth == made.dropdowns[2].labelWidth and made.dropdowns[1].labelWidth == #"Language" * 6)
-- what moved is where it belongs
for _, label in ipairs({ "Open beside the Auction House", "Scan when the Auction House opens", "Sale messages in chat",
  "Looking for Group role and class filters", "Turn in sealed crates automatically" }) do
  find(made.toggles, label)
end

-- tooltip lines: two to a row, indented under their switch
local a, b, c = find(made.toggles, "line vendor"), find(made.toggles, "line vendorEach"), find(made.toggles, "line market")
assert(a.point[2] == 18 and b.point[2] == 18 + 150, "the second of a row is across")
assert(a.point[3] == b.point[3] and c.point[3] == a.point[3] - 26, "rows of two")
-- an odd one out still takes its row: the next section starts below it
local last, data = find(made.toggles, "line qty"), find(made.toggles, "Guild sync")
assert(data.point[3] <= last.point[3] - 26 - 14 - 22, "the section after the tooltip lines overlaps them")

-- dimmed while what it depends on is off; still there to set
assert(a.alpha == 1)
find(made.toggles, "Show Goonberg prices on item tooltips").click(false)
runTimers()
assert(a.alpha < 1 and last.alpha < 1, "tooltip lines stay lit with tooltips off")
fi.settings.tooltip = true
S:Refresh()
assert(a.alpha == 1)
local sweep = find(made.toggles, "Quick buy everything under the cap")
assert(sweep.alpha < 1 and sweep.point[2] == 18, "buying everything needs the direct mode")
local guildPops = find(made.toggles, "Also after a guildmate's scan")
assert(guildPops.alpha == 1)
fi.settings.dealAlerts = false
S:Refresh()
assert(guildPops.alpha < 1 and find(made.toggles, "Rare find pop-ups").alpha == 1, "rare finds are their own switch")
fi.settings.dealAlerts = nil

-- an addon that isn't there says so beside its option, and its button is dimmed
local tsmRow, importNow = find(made.toggles, "TradeSkillMaster prices"), find(made.buttons, "Import from Auctionator now")
assert(tsmRow.beside.text == "Not installed" and importNow.alpha < 1)
assert(find(made.toggles, "Goonberg Data (daily Blizzard prices)").beside.text == "")
tsm, auctionator = true, true
S:Refresh()
assert(tsmRow.beside.text == "" and importNow.alpha == 1)

-- a button says what it did, for a moment
local panels = find(made.buttons, "Reset panel positions")
panels.scripts.OnClick(panels)
assert(reset == 1 and panels.beside.text == "Back to default.")
runTimers()
assert(panels.beside.text == "", "the note beside a button stays")

-- the bank worth panel shows at once when turned on with the bank open
local bank = find(made.toggles, "Bank worth panel")
BankFrame = { IsShown = function() return true end }
bank.click(true)
assert(bankShown == 1 and fi.settings.bankValue == true)
BankFrame = { IsShown = function() return false end }
bank.click(true)
assert(bankShown == 1)
bank.click(false)
assert(bankShown == -99 and fi.settings.bankValue == false)
runTimers()

-- the two columns come out about as long as each other
local function bottom(list)
  local low = 0
  for _, w in ipairs(list) do low = math.min(low, w.point[3] or 0) end
  return -low
end
local leftEnd = bottom({ find(made.toggles, "Looking for Group role and class filters") })
local rightEnd = bottom({ find(made.buttons, "Open the diagnostic log") })
assert(math.abs(leftEnd - rightEnd) < 80, ("columns: %d and %d"):format(leftEnd, rightEnd))
assert(made.bars == 0, "the game's look has its own scroll bar")

-- a look without the game's templates gets a scroll bar of its own, and the note goes
-- under the title's band
flat, W.terminal = true, true
build()
assert(made.bars == 1, "no scroll bar in a flat look")
local note
for _, t in ipairs(made.texts) do if t.text:find("^Hover an option") then note = t end end
assert(note and note.point[1] == "TOPLEFT" and note.point[3] < -16, "the note sits on the title band")

print("ok")
