-- Goonberg Terminal: the Crates tab (Opportunities). Every Waylaid Crate: what the crate
-- costs on the AH, the cheapest bundle that fills it, the two together, and what that
-- comes to for each Merchant's Favor the sealed crate turns in for (Crates.lua). Click a
-- crate to open it: a row for each bundle that fills it, with its cost, the crate and
-- that bundle together, and the cost per Favor that way. `expanded`: the crates opened.
---@type string, GoonbergTerminal
local _, FI = ...
---@class GT.CratesTab
local T = { expanded = {} }
FI.CratesTab = T
local W = FI.Widgets
local C = FI.colors

T.sortState = { sort = "perFavor", dir = 1 }
local ROW_H = 34
local COLS = {
  { key = "level", label = "Level", r = -650, dir = 1 },
  { key = "price", label = "Crate", r = -530, dir = 1 },
  { key = "fill", label = "Cheapest fill", r = -385, dir = 1 },
  { key = "total", label = "Total", r = -240, dir = 1 },
  { key = "favor", label = "Favor", r = -165 },
  { key = "perFavor", label = "Per Favor", r = -16, dir = 1 },
}
local NAME_RIGHT = -700
local MONEY = { price = W.MoneyColumn(), fill = W.MoneyColumn(), total = W.MoneyColumn(), perFavor = W.MoneyColumn() }
local SORT_GET = { name = function(x) return x.name end }

local function setColor(fs, c) fs:SetTextColor(c[1], c[2], c[3]) end
local function grey(text) GameTooltip:AddLine("|cff9e998f" .. text .. "|r", 1, 1, 1, true) end
local function line2(a, b, col)
  local m = C.soft
  col = col or { 1, 1, 1 }
  GameTooltip:AddDoubleLine(a, b, m[1], m[2], m[3], col[1], col[2], col[3])
end
local function coins(n) return FI.Coins(math.floor(n + 0.5)) end

function T:IsOpen(x) return self.expanded[x.id] == true end

local function crateTip(x)
  GameTooltip:SetItemByID(x.id)
  GameTooltip:AddLine(" ")
  GameTooltip:AddLine("Fill it with any one of", 1, 0.82, 0)
  for _, b in ipairs(x.bundles) do
    local best = b == x.best
    line2(("   %s%d x %s"):format(best and "|cff66c761>|r " or "", b.qty, FI.Crates.ItemName(b.id)),
      b.cost and coins(b.cost) or "none listed", not b.cost and C.muted or best and C.up or nil)
  end
  GameTooltip:AddLine(" ")
  line2("The crate", x.price and coins(x.price) or "none listed", not x.price and C.muted or nil)
  line2("The cheapest fill", x.fill and coins(x.fill) or "no bundle priced", not x.fill and C.muted or nil)
  if x.total then
    line2("Together", coins(x.total))
    line2(("For %d Merchant's Favor"):format(x.favor), coins(x.perFavor) .. " each", C.up)
  end
  GameTooltip:AddLine(" ")
  grey(("Filled, it seals as a %s %s Crate: turn it in (\"A Sealed Crate\") to a Durotar Supply and Logistics or Azeroth Commerce Authority officer for %d Merchant's Favor.")
    :format(x.crafted and "green" or "white", x.tier, x.favor))
  if x.crafted then grey("Crafted goods: a green crate, worth double the Favor of a raw-goods crate of its tier.") end
  grey(T:IsOpen(x) and "Click: hide its fills. Right-click: find the crate on the AH."
    or "Click: show every fill and its cost. Right-click: find the crate on the AH.")
end

local function bundleTip(row)
  local b, x = row.bundle, row.crate
  GameTooltip:SetItemByID(b.id)
  GameTooltip:AddLine(" ")
  GameTooltip:AddLine(("To fill %s"):format(x.name), 1, 0.82, 0)
  line2("Need", ("%d x %s"):format(b.qty, FI.Crates.ItemName(b.id)))
  line2("Each", b.each and coins(b.each) or "none listed", not b.each and C.muted or nil)
  line2("All of them", b.cost and coins(b.cost) or "-", not b.cost and C.muted or nil)
  if row.total then
    line2("With the crate", coins(row.total))
    line2(("Per Merchant's Favor (%d)"):format(x.favor), coins(row.perFavor), C.up)
  end
  if b == x.best then grey("The cheapest way to fill this crate.")
  elseif b.cost and x.best then grey(("%s more than the cheapest fill."):format(coins(b.cost - x.best.cost))) end
  grey("Click: find it on the AH. Right-click: its profile. Shift-click: link.")
end

local function makeRow(parent)
  local r = CreateFrame("Button", nil, parent)
  r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  r.bg = W.Tex(r, C.raised, 1, "BACKGROUND")
  r.bg:SetAllPoints()
  local line = W.Tex(r, C.border, 0.6, "BORDER")
  line:SetPoint("BOTTOMLEFT"); line:SetPoint("BOTTOMRIGHT"); line:SetHeight(1)
  r.arrow = W.Expander(r)
  r.arrow:SetPoint("LEFT", 8, 0)
  r.icon = r:CreateTexture(nil, "ARTWORK")
  r.icon:SetSize(22, 22)
  r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  r.name = W.Text(r, 12, C.text)
  r.name:SetPoint("TOPLEFT", r.icon, "TOPRIGHT", 8, 2)
  r.name:SetPoint("RIGHT", r, "RIGHT", NAME_RIGHT, 0)
  r.sub = W.Text(r, 10, C.muted)
  r.sub:SetPoint("BOTTOMLEFT", r.icon, "BOTTOMRIGHT", 8, -2)
  r.sub:SetPoint("RIGHT", r, "RIGHT", NAME_RIGHT, 0)
  r.cells = {}
  for _, col in ipairs(COLS) do
    if MONEY[col.key] then
      r.cells[col.key] = W.MoneyCell(r, col.r, MONEY[col.key])
    else
      local fs = W.Text(r, W.SIZE.cell, C.text, true)
      fs:SetPoint("RIGHT", r, "RIGHT", col.r, 0)
      fs:SetJustifyH("RIGHT")
      r.cells[col.key] = fs
    end
  end
  r:SetScript("OnLeave", GameTooltip_Hide)
  r:SetScript("OnClick", function(self, button)
    local row = self.row
    if not row then return end
    local id = row.bundle and row.bundle.id or row.id
    if IsModifiedClick("CHATLINK") then
      local link = FI:ItemLink(id)
      if link then ChatEdit_InsertLink(link) end
    elseif not row.bundle and button == "LeftButton" then
      T.expanded[row.id] = not T:IsOpen(row) or nil
      T:Refresh()
    elseif row.bundle and button == "RightButton" then
      FI.ChartTab.view = "Profile"
      FI.UI:ShowItem(id)
    else
      FI.DealsTab:FindOnAH(id)
    end
  end)
  r:SetScript("OnEnter", function(self)
    local row = self.row
    if not row then return end
    GameTooltip:SetOwner(self, "ANCHOR_CURSOR_RIGHT")
    if row.bundle then bundleTip(row) else crateTip(row) end
    GameTooltip:Show()
  end)
  return r
end

local function updateCrate(r, x)
  r.bg:SetShown(T:IsOpen(x))
  r.arrow:Show()
  if T:IsOpen(x) then r.arrow:SetDown(true) else r.arrow:SetRight() end
  r.icon:ClearAllPoints()
  r.icon:SetPoint("LEFT", 28, 0)
  r.icon:SetTexture(FI:ItemIcon(x.id))
  r.name:SetText(x.name)
  r.name:SetTextColor(FI:ItemQualityColor(x.id))
  if x.best then
    r.sub:SetText(("Fill: %d %s  ·  %d ways  ·  click to see them all"):format(x.best.qty, FI.Crates.ItemName(x.best.id), #x.bundles))
    setColor(r.sub, C.muted)
  else
    r.sub:SetText(("No price for any of its %d fills yet  ·  click to see them"):format(#x.bundles))
    setColor(r.sub, C.down)
  end
  r.cells.level:SetText(tostring(x.level))
  setColor(r.cells.level, C.soft)
  r.cells.price:SetMoney(x.price)
  setColor(r.cells.price, x.price and C.soft or C.muted)
  r.cells.fill:SetMoney(x.fill)
  setColor(r.cells.fill, x.fill and C.soft or C.muted)
  r.cells.total:SetMoney(x.total)
  setColor(r.cells.total, x.total and C.text or C.muted)
  r.cells.favor:SetText(tostring(x.favor))
  setColor(r.cells.favor, C.gold)
  r.cells.perFavor:SetMoney(x.perFavor)
  setColor(r.cells.perFavor, x.perFavor and C.up or C.muted)
end

-- one bundle under its open crate: indented, its own cost in the fill column, and the
-- crate with it in Total and Per Favor
local function updateBundle(r, row)
  local b, x = row.bundle, row.crate
  local best = b == x.best
  r.bg:Hide()
  r.arrow:Hide()
  r.icon:ClearAllPoints()
  r.icon:SetPoint("LEFT", 52, 0)
  r.icon:SetTexture(FI:ItemIcon(b.id))
  r.name:SetText(("%d x %s"):format(b.qty, FI.Crates.ItemName(b.id)))
  r.name:SetTextColor(FI:ItemQualityColor(b.id))
  if b.each then
    r.sub:SetText(("%s each%s"):format(coins(b.each), best and "  ·  cheapest fill" or ""))
    setColor(r.sub, best and C.up or C.muted)
  else
    r.sub:SetText("none on the AH")
    setColor(r.sub, C.down)
  end
  r.cells.level:SetText("")
  r.cells.price:SetMoney(nil)
  r.cells.fill:SetMoney(b.cost)
  setColor(r.cells.fill, not b.cost and C.muted or best and C.up or C.soft)
  r.cells.total:SetMoney(row.total)
  setColor(r.cells.total, row.total and C.soft or C.muted)
  r.cells.favor:SetText("")
  r.cells.perFavor:SetMoney(row.perFavor)
  setColor(r.cells.perFavor, not row.perFavor and C.muted or best and C.up or C.soft)
end

local function updateRow(r, i)
  local row = T.rows[i]
  r.row = row
  if row.bundle then updateBundle(r, row) else updateCrate(r, row) end
end

function T:Build(parent)
  local f = CreateFrame("Frame", nil, parent)
  f:SetAllPoints()
  f:Hide()
  self.frame = f
  self.rows = {}

  local tbl = W.Box(f, C.panel, C.border)
  tbl:SetPoint("TOPLEFT", 16, -16)
  tbl:SetPoint("BOTTOMRIGHT", -16, 16)
  local head = W.TableHeader(tbl, 30)
  local all = { { key = "name", label = "Waylaid Crate", x = 12, dir = 1 } }
  for _, col in ipairs(COLS) do all[#all + 1] = { key = col.key, label = col.label, r = col.r, dir = col.dir or -1 } end
  W.SortHeaders(head, all, self.sortState, function() T:Refresh() end)
  local holder = CreateFrame("Frame", nil, tbl)
  holder:SetPoint("TOPLEFT", head, "BOTTOMLEFT")
  holder:SetPoint("BOTTOMRIGHT", tbl, "BOTTOMRIGHT", -1, 30)
  self.list = W.List(holder, #FI.Crates.CRATES, ROW_H, makeRow, updateRow)
  self.list:SetAllPoints(holder)
  -- open every crate at once (or close them all again)
  local fold = W.Button(tbl, "Expand all", nil, 20, "pill")
  fold:SetPoint("BOTTOMRIGHT", -8, 5)
  fold:SetScript("OnClick", function()
    local anyOpen = next(T.expanded) ~= nil
    T.expanded = {}
    if not anyOpen then for _, c in ipairs(FI.Crates.CRATES) do T.expanded[c.id] = true end end
    T:Refresh()
  end)
  self.fold = fold
  self.footer = W.Text(tbl, 10, C.muted)
  self.footer:SetPoint("BOTTOMLEFT", 12, 9)
  self.footer:SetPoint("RIGHT", fold, "LEFT", -12, 0)

  f.Refresh = function() T:Refresh() end
  return f
end

function T:Refresh()
  if not self.frame then return end
  local crates = FI.Crates:Rows()
  W.SortRows(crates, self.sortState.sort, self.sortState.dir, SORT_GET[self.sortState.sort])
  local rows = {}
  for _, x in ipairs(crates) do
    rows[#rows + 1] = x
    if self:IsOpen(x) then
      for _, b in ipairs(x.bundles) do
        local total = x.price and b.cost and x.price + b.cost
        rows[#rows + 1] = { bundle = b, crate = x, fill = b.cost, total = total, perFavor = total and total / x.favor }
      end
    end
  end
  for k, col in pairs(MONEY) do col:Fit(rows, k) end
  self.rows = rows
  self.list:SetCount(#rows)
  self.fold:SetLabel(next(self.expanded) and "Collapse all" or "Expand all")
  local best
  for _, x in ipairs(crates) do
    if x.perFavor and (not best or x.perFavor < best.perFavor) then best = x end
  end
  local home = FI:Market("home")
  self.footer:SetText(("Prices: %s scanned %s  ·  %s"):format(
    FI:MarketName("home"), (home.lastScan or 0) > 0 and FI.Ago(home.lastScan) or "never",
    best and ("cheapest Favor: %s at %s each"):format(best.name:gsub("^Waylaid Crate: ", ""), coins(best.perFavor))
      or "scan the AH to price the crates and their fills"))
end

-- new prices: show them if the tab's up
local function again() if T.frame and T.frame:IsVisible() then T:Refresh() end end
FI:On("FI_SCAN_DONE", again)
FI:On("FI_DATA_MERGED", again)
FI:On("FI_MARKET_CHANGED", again)
