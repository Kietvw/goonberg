-- Goonberg Terminal: the Quick search panel, under Quick sell beside the Auction House.
-- One row per saved search: click it to run that search on the AH (Buy view), no
-- typing. Add keeps what's in the AH's search box (or the item open in the Buy
-- view). Shift + right-click a row removes it. Alt + drag moves it (when Quick sell
-- is hidden it stands on its own); /goon search panel off hides it.
---@type string, GoonbergTerminal
local _, FI = ...
local QS = {}
FI.QuickSearch = QS
local W = FI.Widgets
local C = FI.colors

local WIDTH, ROW, PAD, HEAD = 230, 24, 6, 24

-- saved searches, on your faction's market: [lowercase text] = text as typed
function QS:List()
  local realm = FI:Market("home")
  realm.quickSearches = realm.quickSearches or {}
  return realm.quickSearches
end

function QS:Sorted()
  local rows = {}
  for _, text in pairs(self:List()) do rows[#rows + 1] = text end
  table.sort(rows, function(a, b) return a:lower() < b:lower() end)
  return rows
end

local function clean(text)
  return ((text or ""):gsub("|c%x%x%x%x%x%x%x%x|H.-|h%[(.-)%]|h|r", "%1"):gsub("^%s+", ""):gsub("%s+$", ""))
end

function QS:Add(text)
  text = clean(text)
  if text == "" then return false end
  self:List()[text:lower()] = text
  FI:Print("Quick search saved: %s. Click it on the Quick search panel at the AH, or /goon search %s.", text, text)
  FI:Fire("FI_QUICK_SEARCH")
  return true
end

function QS:Remove(text)
  local key = clean(text):lower()
  local had = self:List()[key]
  if not had then return false end
  self:List()[key] = nil
  FI:Print("Removed the quick search for %s.", had)
  FI:Fire("FI_QUICK_SEARCH")
  return true
end

-- run a search on the open Auction House, like typing it and pressing Search
function QS:Search(text)
  local ok = false
  local AHF = _G.AuctionHouseFrame
  if AHF and AHF:IsShown() and AHF.SearchBar and AHF.SearchBar.SearchBox then
    ok = pcall(function()
      if AHF.SetDisplayMode and _G.AuctionHouseFrameDisplayMode then AHF:SetDisplayMode(_G.AuctionHouseFrameDisplayMode.Buy) end
      AHF.SearchBar.SearchBox:SetText(text)
      AHF.SearchBar:StartSearch()
    end)
  elseif _G.AuctionFrame and _G.AuctionFrame:IsShown() and _G.BrowseName then
    ok = pcall(function()
      BrowseName:SetText(text)
      AuctionFrameBrowse_Search()
    end)
  end
  if not ok then FI:Print("Open the Auction House to search for %s.", text) end
  return ok
end

-- what Add saves: the AH's search box, else the item open in the Buy view
function QS.Current()
  local AHF = _G.AuctionHouseFrame
  local box = AHF and AHF.SearchBar and AHF.SearchBar.SearchBox
  local text = box and box.GetText and clean(box:GetText()) or ""
  if text == "" and _G.BrowseName and _G.BrowseName.GetText then text = clean(_G.BrowseName:GetText()) end
  if text ~= "" then return text end
  local id = FI.QuickBuy and FI.QuickBuy:CurrentItem()
  if not id and AHF and AHF.ItemBuyFrame and AHF.ItemBuyFrame:IsVisible() and AHF.ItemBuyFrame.GetItemKey then
    local ok, key = pcall(AHF.ItemBuyFrame.GetItemKey, AHF.ItemBuyFrame)
    id = ok and key and key.itemID or nil
  end
  if id then
    local name, loading = FI:ItemName(id)
    if not loading then return name end
  end
end

-- /goon search <text>  |  search add [<text>]  |  remove <text>  |  list  |  panel on|off|reset
function QS:Command(text)
  text = (text or ""):gsub("^%s+", ""):gsub("%s+$", "")
  local sub, rest = text:match("^(%S+)%s*(.-)$")
  sub = sub and sub:lower()
  if sub == "add" or sub == "save" then
    if rest == "" then rest = QS.Current() or "" end
    if not self:Add(rest) then FI:Print("Type something in the AH's search box first, or name it: /goon search add Rugged Leather") end
    return
  end
  if (sub == "remove" or sub == "delete") and rest ~= "" then
    if not self:Remove(rest) then FI:Print("No quick search for \"%s\".", rest) end
    return
  end
  if sub == "list" and rest == "" then
    local rows = self:Sorted()
    if #rows == 0 then return FI:Print("No quick searches yet: /goon search add Rugged Leather, or Add on the Quick search panel at the AH.") end
    return FI:Print("Quick searches: %s", table.concat(rows, ", "))
  end
  if sub == "panel" and rest == "reset" then
    FI.settings.searchPanelPos = nil
    FI:Print("The Quick search panel goes back beside the AH.")
    if self.frame then self.frame:Hide() end
    return FI:Fire("FI_QUICK_SEARCH")
  end
  if sub == "panel" and (rest == "on" or rest == "off") then
    FI.settings.searchPanel = rest == "on"
    FI:Print("The Quick search panel at the AH is now %s.", rest)
    return FI:Fire("FI_QUICK_SEARCH")
  end
  if text == "" then
    return FI:Print("Usage: /goon search <item> runs it on the AH  |  search add [<item>]  |  remove <item>  |  list  |  panel on|off|reset")
  end
  self:Search(clean(text))
end

-- ---------------------------------------------------------------------------
-- The panel
-- ---------------------------------------------------------------------------
local function ahFrame()
  local f = _G.AuctionHouseFrame or _G.AuctionFrame
  return f and f:IsShown() and f or nil
end

local function makeRow(parent)
  local r = CreateFrame("Button", nil, parent)
  r:SetHeight(ROW)
  r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  r.icon = r:CreateTexture(nil, "ARTWORK")
  r.icon:SetSize(ROW - 6, ROW - 6)
  r.icon:SetPoint("LEFT", 2, 0)
  r.name = W.Text(r, 12, C.text)
  r.name:SetPoint("LEFT", r.icon, "RIGHT", 6, 0)
  r.name:SetPoint("RIGHT", -4, 0)
  r.name:SetJustifyH("LEFT")
  r.name:SetWordWrap(false)
  W.RowHover(r)
  r:SetScript("OnClick", function(self, button)
    if not self.text then return end
    if button == "RightButton" then
      if IsShiftKeyDown() then QS:Remove(self.text) end
      return
    end
    QS:Search(self.text)
  end)
  r:HookScript("OnEnter", function(self)
    if not self.text then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    if self.id and GameTooltip.SetItemByID then GameTooltip:SetItemByID(self.id) else GameTooltip:AddLine(FI.Tr(self.text)) end
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine(FI.Tr("|cffffd100Click:|r search the AH for " .. self.text), 1, 1, 1, true)
    GameTooltip:AddLine(FI.Tr("|cff8b95a3Shift + right-click removes it.|r"), 1, 1, 1, true)
    GameTooltip:Show()
  end)
  r:HookScript("OnLeave", GameTooltip_Hide)
  return r
end

function QS:Build()
  if self.frame then return self.frame end
  local f = W.Box(UIParent, C.panel, C.gold, 0.95)
  f:SetWidth(WIDTH)
  f:SetFrameStrata("HIGH")
  f:EnableMouse(true)
  f.title = W.Text(f, 12, C.gold)
  f.title:SetPoint("TOPLEFT", PAD + 2, -PAD - 1)
  f.title:SetText(FI.Tr("Quick search"))
  f.add = W.Button(f, "Add", 56, 22)
  f.add:SetPoint("TOPRIGHT", -PAD, -2)
  f.add:SetScript("OnClick", function() QS:Command("add") end)
  f.add:SetScript("OnEnter", function(self)
    if self.Refresh then self:Refresh() end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine(FI.Tr("Save a quick search"))
    GameTooltip:AddLine(FI.Tr("Saves what's in the AH's search box (or the item open in the Buy view). After that one click on its row searches for it."), 0.82, 0.82, 0.82, true)
    GameTooltip:AddLine(FI.Tr("|cff8b95a3Or type /goon search add Rugged Leather|r"), 1, 1, 1, true)
    GameTooltip:Show()
  end)
  f.add:SetScript("OnLeave", function(self)
    if self.Refresh then self:Refresh() end
    GameTooltip_Hide()
  end)
  f.empty = W.Text(f, 11, C.muted)
  f.empty:SetPoint("TOPLEFT", PAD + 2, -HEAD - 4)
  f.empty:SetPoint("RIGHT", -PAD, 0)
  f.empty:SetJustifyH("LEFT")
  f.empty:SetText(FI.Tr("Type a search in the AH's search box and press Add. Click its row here to search for it again."))
  f.rows = {}
  FI.BankValue.AltMovable(f, "searchPanelPos")
  f:Hide()
  self.frame = f
  return f
end

-- Unless you've moved it: right under the Quick sell panel; without that one, where
-- Quick sell would be (left of the AH, or under it when there's no room)
function QS:Place(ah)
  local f = self.frame
  f:ClearAllPoints()
  local p = FI.settings.searchPanelPos
  if p and p.moved then
    f:SetPoint("TOPLEFT", UIParent, "TOPLEFT", p.x, p.y)
    return
  end
  local sell = FI.SellPanel and FI.SellPanel.frame
  if sell and sell:IsShown() then
    f:SetPoint("TOPLEFT", sell, "BOTTOMLEFT", 0, -4)
    return
  end
  local left = ah:GetLeft()
  local room = left and left * ah:GetEffectiveScale() / f:GetEffectiveScale() or 0
  if room >= WIDTH + 8 then
    f:SetPoint("TOPRIGHT", ah, "TOPLEFT", -4, 0)
  else
    f:SetPoint("TOPLEFT", ah, "BOTTOMLEFT", 0, -34)
  end
end

function QS:Update()
  local ah = ahFrame()
  if not ah or not FI.ahOpen or FI.settings.searchPanel == false then
    if self.frame then self.frame:Hide() end
    return
  end
  local f = self:Build()
  local list = self:Sorted()
  for i, text in ipairs(list) do
    local r = f.rows[i]
    if not r then
      r = makeRow(f)
      r:SetPoint("TOPLEFT", PAD, -HEAD - (i - 1) * ROW)
      r:SetPoint("RIGHT", -PAD, 0)
      f.rows[i] = r
    end
    local id = FI:ItemIDFromLink(text) or FI.GetItemInfoInstant(text) -- (an exact item name the game knows)
    r.text, r.id = text, id
    r.icon:SetTexture(id and FI:ItemIcon(id) or "Interface\\Icons\\INV_Misc_Spyglass_03")
    r.name:SetText(FI.Tr(text))
    r:Show()
  end
  for i = #list + 1, #f.rows do
    f.rows[i].text = nil
    f.rows[i]:Hide()
  end
  f.empty:SetShown(#list == 0)
  local body = #list > 0 and #list * ROW or (f.empty:GetStringHeight() + 8)
  f:SetHeight(HEAD + body + PAD)
  self:Place(ah)
  f:Show()
end

local function later() FI:Debounce("quickSearch", 0.15, function() QS:Update() end) end
-- after the Quick sell panel has laid itself out (it debounces at 0.1 s)
for _, e in ipairs({ "FI_QUICK_SEARCH", "FI_SELL_PRESETS", "FI_ITEM_LOADED", "FI_AH_CLOSED" }) do
  FI:On(e, later)
end
FI:On("FI_AH_OPEN", function() C_Timer.After(0.7, function() QS:Update() end) end)
