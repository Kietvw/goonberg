-- Goonberg Terminal: the Crates tab (Opportunities). Every Waylaid Crate: what the crate
-- costs on the AH, the cheapest bundle that fills it, the two together, and what that
-- comes to for each Merchant's Favor the sealed crate turns in for (Crates.lua). Click a
-- crate to open it: a row for each bundle that fills it, with its cost, the crate and
-- that bundle together, and the cost per Favor that way. `expanded`: the crates opened.
-- Left-click always finds the row's item on the AH; the +/- (or a right-click) opens a crate.
-- Show: a profession instead lists what the Waylaid merchants sell for it (CrateShop.lua),
-- each item's Favor at the cheapest crate's price, its AH price, and the cheaper of the two.
---@type string, GoonbergTerminal
local _, FI = ...
---@class GT.CratesTab
local T = { expanded = {}, view = "Crates" }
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

-- the merchant's items, for one profession
T.shopSort = { sort = "skill", dir = 1 }
local SHOP_COLS = {
  { key = "skill", label = "Skill", r = -650, dir = 1 },
  { key = "favor", label = "Favor", r = -560, dir = 1 },
  { key = "viaFavor", label = "Via Favor", r = -400, dir = 1 },
  { key = "ah", label = "AH price", r = -235, dir = 1 },
  { key = "cost", label = "Expected cost", r = -16, dir = 1 },
}
local SHOP_MONEY = { viaFavor = W.MoneyColumn(), ah = W.MoneyColumn(), cost = W.MoneyColumn() }

local function setColor(fs, c) fs:SetTextColor(c[1], c[2], c[3]) end
local function grey(text) GameTooltip:AddLine(FI.Tr("|cff9e998f" .. text .. "|r"), 1, 1, 1, true) end
local function line2(a, b, col)
  local m = C.soft
  col = col or { 1, 1, 1 }
  GameTooltip:AddDoubleLine(FI.Tr(a), FI.Tr(b), m[1], m[2], m[3], col[1], col[2], col[3])
end
local function coins(n) return FI.Coins(math.floor(n + 0.5)) end
-- what a price that isn't counted says: none listed now, or too old (with the last one)
local function noPrice(why, last, t)
  if why == "unlisted" then return ("none listed now (last %s)"):format(coins(last)) end
  if why == "old" then return ("%s from %s: too old to count"):format(coins(last), FI.Ago(t)) end
  return "none listed"
end

-- Merchant's Favor's own icon (the gold coin in the currency tab), inline after a number
local FAVOR_CURRENCY = 3402
local favorTex
local function favorIcon()
  if not favorTex then
    local info = C_CurrencyInfo and C_CurrencyInfo.GetCurrencyInfo and C_CurrencyInfo.GetCurrencyInfo(FAVOR_CURRENCY)
    local icon = info and (info.iconFileID or info.icon)
    if not icon and GetCurrencyInfo then icon = select(3, GetCurrencyInfo(FAVOR_CURRENCY)) end
    favorTex = ("|T%s:0|t"):format(tostring(icon or "Interface\\Icons\\INV_Misc_Coin_17"))
  end
  return favorTex
end
-- n Favor, with the icon: "15 (icon)"
local function favor(n) return FI.Number(n) .. " " .. favorIcon() end

function T:IsOpen(x) return self.expanded[x.id] == true end

local function crateTip(x)
  GameTooltip:SetItemByID(x.id)
  GameTooltip:AddLine(" ")
  GameTooltip:AddLine(FI.Tr("Fill it with any one of"), 1, 0.82, 0)
  for _, b in ipairs(x.bundles) do
    local best = b == x.best
    line2(("   %s%d x %s"):format(best and "|cff66c761>|r " or "", b.qty, FI.Crates.ItemName(b.id)),
      b.cost and (b.short and ("%s, not enough listed"):format(coins(b.cost)) or coins(b.cost))
        or noPrice(b.why, b.last and b.last * b.qty, b.t),
      (not b.cost or b.short) and C.muted or best and C.up or nil)
  end
  GameTooltip:AddLine(" ")
  line2("The crate", x.price and coins(x.price) or noPrice(x.priceWhy, x.priceLast, x.priceT), not x.price and C.muted or nil)
  line2("The cheapest fill", x.fill and coins(x.fill) or "no bundle priced", not x.fill and C.muted or nil)
  if x.total then
    line2("Together", coins(x.total))
    line2(("For %d Merchant's Favor"):format(x.favor), coins(x.perFavor) .. " each", C.up)
  end
  GameTooltip:AddLine(" ")
  grey(("Filled, it seals as a %s %s Crate: turn it in (\"A Sealed Crate\") to a Durotar Supply and Logistics or Azeroth Commerce Authority officer for %d Merchant's Favor.")
    :format(x.crafted and "green" or "white", x.tier, x.favor))
  if x.crafted then grey("Crafted goods: a green crate, worth double the Favor of a raw-goods crate of its tier.") end
  grey(T:IsOpen(x) and "Click: find the crate on the AH. Right-click or +/-: hide its fills."
    or "Click: find the crate on the AH. Right-click or +/-: show every fill and its cost.")
end

local function bundleTip(row)
  local b, x = row.bundle, row.crate
  GameTooltip:SetItemByID(b.id)
  GameTooltip:AddLine(" ")
  GameTooltip:AddLine(FI.Tr(("To fill %s"):format(x.name)), 1, 0.82, 0)
  line2("Need", ("%d x %s"):format(b.qty, FI.Crates.ItemName(b.id)))
  line2("Each", b.each and coins(b.each) or noPrice(b.why, b.last, b.t), not b.each and C.muted or nil)
  line2("All of them", b.cost and coins(b.cost) or "-", not b.cost and C.muted or nil)
  if b.short then
    grey(("Not enough listed: fewer than %d on the AH now, so it isn't counted as the crate's fill."):format(b.qty))
  end
  if row.total then
    line2("With the crate", coins(row.total))
    line2(("Per Merchant's Favor (%d)"):format(x.favor), coins(row.perFavor), C.up)
  end
  if b == x.best then grey("The cheapest way to fill this crate.")
  elseif b.cost and x.best and b.cost >= x.best.cost then grey(("%s more than the cheapest fill."):format(coins(b.cost - x.best.cost))) end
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
  -- the +/-: opens or closes the crate (left-click on the row finds it on the AH)
  r.toggle = CreateFrame("Button", nil, r)
  r.toggle:SetPoint("TOPLEFT")
  r.toggle:SetPoint("BOTTOMLEFT")
  r.toggle:SetWidth(26)
  r.toggle:SetScript("OnClick", function(self)
    local row = self:GetParent().row
    if not row or row.bundle then return end
    T.expanded[row.id] = not T:IsOpen(row) or nil
    T:Refresh()
  end)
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
    elseif not row.bundle and button == "RightButton" then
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
  r.toggle:Show()
  if T:IsOpen(x) then r.arrow:SetDown(true) else r.arrow:SetRight() end
  r.icon:ClearAllPoints()
  r.icon:SetPoint("LEFT", 28, 0)
  r.icon:SetTexture(FI:ItemIcon(x.id))
  r.name:SetText(FI.Tr(x.name))
  r.name:SetTextColor(FI:ItemQualityColor(x.id))
  if x.best then
    r.sub:SetText(FI.Tr(("Fill: %d %s  ·  %d ways  ·  +/- to see them all"):format(x.best.qty, FI.Crates.ItemName(x.best.id), #x.bundles)))
    setColor(r.sub, C.muted)
  else
    local priced = false
    for _, b in ipairs(x.bundles) do if b.cost then priced = true end end
    r.sub:SetText(FI.Tr((priced and "Not enough listed of any of its %d fills  ·  +/- to see them"
      or "No price for any of its %d fills yet  ·  +/- to see them"):format(#x.bundles)))
    setColor(r.sub, C.down)
  end
  r.cells.level:SetText(FI.Tr(tostring(x.level)))
  setColor(r.cells.level, C.soft)
  r.cells.price:SetMoney(x.price)
  setColor(r.cells.price, x.price and C.soft or C.muted)
  r.cells.fill:SetMoney(x.fill)
  setColor(r.cells.fill, x.fill and C.soft or C.muted)
  r.cells.total:SetMoney(x.total)
  setColor(r.cells.total, x.total and C.text or C.muted)
  r.cells.favor:SetText(FI.Tr(favor(x.favor)))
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
  r.toggle:Hide()
  r.icon:ClearAllPoints()
  r.icon:SetPoint("LEFT", 52, 0)
  r.icon:SetTexture(FI:ItemIcon(b.id))
  r.name:SetText(FI.Tr(("%d x %s"):format(b.qty, FI.Crates.ItemName(b.id))))
  r.name:SetTextColor(FI:ItemQualityColor(b.id))
  if b.each then
    r.sub:SetText(FI.Tr(("%s each%s"):format(coins(b.each),
      b.short and "  ·  not enough listed" or best and "  ·  cheapest fill" or "")))
    setColor(r.sub, b.short and C.down or best and C.up or C.muted)
  elseif b.why == "old" then
    -- (a price too old to count isn't "none on the AH": the tooltip says how old)
    r.sub:SetText(FI.Tr(("%s from %s: too old to count"):format(coins(b.last), FI.Ago(b.t))))
    setColor(r.sub, C.down)
  else
    r.sub:SetText(FI.Tr("none on the AH"))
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


-- ---------------------------------------------------------------------------
-- A profession: what the merchants sell for it
-- ---------------------------------------------------------------------------
local function crateName(x) return (x.name:gsub("^Waylaid Crate: ", "")) end

local function makeShopRow(parent)
  local r = CreateFrame("Button", nil, parent)
  r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  local line = W.Tex(r, C.border, 0.6, "BORDER")
  line:SetPoint("BOTTOMLEFT"); line:SetPoint("BOTTOMRIGHT"); line:SetHeight(1)
  r.icon = r:CreateTexture(nil, "ARTWORK")
  r.icon:SetSize(22, 22)
  r.icon:SetPoint("LEFT", 12, 0)
  r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  r.name = W.Text(r, 12, C.text)
  r.name:SetPoint("TOPLEFT", r.icon, "TOPRIGHT", 8, 2)
  r.name:SetPoint("RIGHT", r, "RIGHT", NAME_RIGHT, 0)
  r.sub = W.Text(r, 10, C.muted)
  r.sub:SetPoint("BOTTOMLEFT", r.icon, "BOTTOMRIGHT", 8, -2)
  r.sub:SetPoint("RIGHT", r, "RIGHT", NAME_RIGHT, 0)
  r.cells = {}
  for _, col in ipairs(SHOP_COLS) do
    if SHOP_MONEY[col.key] then
      r.cells[col.key] = W.MoneyCell(r, col.r, SHOP_MONEY[col.key])
    else
      local fs = W.Text(r, W.SIZE.cell, C.text, true)
      fs:SetPoint("RIGHT", r, "RIGHT", col.r, 0)
      fs:SetJustifyH("RIGHT")
      r.cells[col.key] = fs
    end
  end
  r:SetScript("OnLeave", GameTooltip_Hide)
  r:SetScript("OnClick", function(self, button)
    local x = self.row
    if not x then return end
    if IsModifiedClick("CHATLINK") then
      local link = FI:ItemLink(x.id)
      if link then ChatEdit_InsertLink(link) end
    elseif button == "RightButton" then
      -- the cheapest crate: find it on the AH
      if T.best then FI.DealsTab:FindOnAH(T.best.id) end
    else
      FI.DealsTab:FindOnAH(x.id)
    end
  end)
  r:SetScript("OnEnter", function(self)
    local x = self.row
    if not x then return end
    local best = T.best
    GameTooltip:SetOwner(self, "ANCHOR_CURSOR_RIGHT")
    GameTooltip:SetItemByID(x.id)
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine(FI.Tr("From the Waylaid merchants"), 1, 0.82, 0)
    line2("Price", favor(x.favor) .. " Merchant's Favor", C.gold)
    if x.skill then line2("Needs " .. x.prof, tostring(x.skill)) end
    if best then
      line2(("   at %s a Favor"):format(coins(best.perFavor)), coins(x.viaFavor))
      line2(("   about %d x %s"):format(x.crates, crateName(best)), favor(best.favor) .. " each")
    else
      line2("Via Favor", "scan the AH to price the crates", C.muted)
    end
    line2("On the AH", x.ah and coins(x.ah) or noPrice(x.ahWhy, x.ahLast, x.ahT), not x.ah and C.muted or nil)
    if x.cost then
      line2("Cheapest way", (x.how == "ah" and "buy it on the AH: " or "earn the Favor: ") .. coins(x.cost), C.up)
    end
    GameTooltip:AddLine(" ")
    grey("Via Favor: its price in Merchant's Favor, at what Favor costs right now through the cheapest Waylaid Crate (its crate and cheapest fill).")
    grey("Click: find it on the AH. Right-click: find the cheapest crate.")
    GameTooltip:Show()
  end)
  return r
end

local function updateShopRow(r, i)
  local x = T.shopRows[i]
  r.row = x
  r.icon:SetTexture(FI:ItemIcon(x.id))
  r.name:SetText(FI.Tr(x.name))
  r.name:SetTextColor(FI:ItemQualityColor(x.id))
  if x.how == "ah" then
    r.sub:SetText(FI.Tr("Cheaper on the AH than " .. favor(x.favor)))
    setColor(r.sub, C.up)
  elseif x.crates then
    r.sub:SetText(FI.Tr(("%s  ·  about %d x %s"):format(favor(x.favor), x.crates, crateName(T.best))))
    setColor(r.sub, C.muted)
  else
    r.sub:SetText(FI.Tr(("%s  ·  scan the AH to price it"):format(favor(x.favor))))
    setColor(r.sub, C.muted)
  end
  r.cells.skill:SetText(FI.Tr(x.skill and tostring(x.skill) or "-"))
  setColor(r.cells.skill, C.soft)
  r.cells.favor:SetText(FI.Tr(favor(x.favor)))
  setColor(r.cells.favor, C.gold)
  r.cells.viaFavor:SetMoney(x.viaFavor)
  setColor(r.cells.viaFavor, not x.viaFavor and C.muted or x.how == "favor" and C.text or C.soft)
  r.cells.ah:SetMoney(x.ah)
  setColor(r.cells.ah, not x.ah and C.muted or x.how == "ah" and C.text or C.soft)
  r.cells.cost:SetMoney(x.cost)
  setColor(r.cells.cost, x.cost and C.up or C.muted)
end

local function table_(f, cols, state, nameLabel, count, makeRow_, updateRow_)
  local tbl = W.Box(f, C.panel, C.border)
  tbl:SetPoint("TOPLEFT", 16, -54)
  tbl:SetPoint("BOTTOMRIGHT", -16, 16)
  local head = W.TableHeader(tbl, 30)
  local all = { { key = "name", label = nameLabel, x = 12, dir = 1 } }
  for _, col in ipairs(cols) do all[#all + 1] = { key = col.key, label = col.label, r = col.r, dir = col.dir or -1 } end
  W.SortHeaders(head, all, state, function() T:Refresh() end)
  local holder = CreateFrame("Frame", nil, tbl)
  holder:SetPoint("TOPLEFT", head, "BOTTOMLEFT")
  holder:SetPoint("BOTTOMRIGHT", tbl, "BOTTOMRIGHT", -1, 30)
  local list = W.List(holder, count, ROW_H, makeRow_, updateRow_)
  list:SetAllPoints(holder)
  local footer = W.Text(tbl, 10, C.muted)
  footer:SetPoint("BOTTOMLEFT", 12, 9)
  return tbl, list, footer
end

function T:Build(parent)
  local f = CreateFrame("Frame", nil, parent)
  f:SetAllPoints()
  f:Hide()
  self.frame = f
  self.rows = {}

  -- Show: the crates, or what the merchants sell for one profession
  local entries = { { "Waylaid Crates", "Crates" } }
  for _, p in ipairs(FI.Crates.PROFESSIONS) do entries[#entries + 1] = { p == "Other" and "Other merchant goods" or p, p } end
  local show = W.Dropdown(f, entries, function(v) T.view = v; T:Refresh() end, 190, "Show")
  show:SetPoint("TOPLEFT", 16, -16)
  show:Select(self.view)
  self.show = show

  local tbl, list, footer = table_(f, COLS, self.sortState, "Waylaid Crate", #FI.Crates.CRATES, makeRow, updateRow)
  self.crateTable, self.list = tbl, list
  footer:Hide()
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

  -- W.List makes only this many rows: enough for the longest list (it shows what fits)
  local most = 1
  for _, items in pairs(FI.Crates.SHOP) do most = math.max(most, #items) end
  local stbl, slist, sfooter = table_(f, SHOP_COLS, self.shopSort, "Merchant item", most, makeShopRow, updateShopRow)
  sfooter:SetPoint("RIGHT", -12, 0)
  self.shopTable, self.shopList, self.shopFooter = stbl, slist, sfooter
  self.shopRows = {}

  f.Refresh = function() T:Refresh() end
  return f
end

function T:Refresh()
  if not self.frame then return end
  local shop = self.view ~= "Crates"
  self.crateTable:SetShown(not shop)
  self.shopTable:SetShown(shop)
  if shop then return self:RefreshShop() end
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
  -- (the market on screen: its prices are the ones used)
  local shown = FI:Market(FI.market)
  self.footer:SetText(FI.Tr(("Prices: %s scanned %s, none over a week old  ·  %s"):format(
    FI:MarketName(FI.market), (shown.lastScan or 0) > 0 and FI.Ago(shown.lastScan) or "never",
    best and ("cheapest Favor: %s at %s each"):format(best.name:gsub("^Waylaid Crate: ", ""), coins(best.perFavor))
      or "scan the AH to price the crates and their fills")))
end

function T:RefreshShop()
  local CR = FI.Crates
  local best = CR:CheapestFavor()
  self.best = best
  local rows = CR:ShopRows(self.view, best)
  W.SortRows(rows, self.shopSort.sort, self.shopSort.dir, SORT_GET[self.shopSort.sort])
  for k, col in pairs(SHOP_MONEY) do col:Fit(rows, k) end
  self.shopRows = rows
  self.shopList:SetCount(#rows)
  local total = 0
  for _, x in ipairs(rows) do total = total + x.favor end
  self.shopFooter:SetText(FI.Tr(best
    and ("%d items, %s for all  ·  Favor at %s each through %s (crate and cheapest fill)"):format(
      #rows, favor(total), coins(best.perFavor), crateName(best))
    or ("%d items, %s for all  ·  scan the AH to price the crates (and so the Favor)"):format(#rows, favor(total))))
end

-- (new prices and a market switch redraw the open tab from the main window, once: a
-- listener here as well drew it twice)
