-- Goonberg Terminal: Waylaid Crates (Opportunities). A Waylaid Crate (bought on the AH or
-- dropped by monsters) is filled with any one bundle from its list, which seals it; the
-- sealed crate turns in to the Durotar Supply and Logistics or Azeroth Commerce Authority
-- officers for Merchant's Favor. What the crate and its cheapest bundle cost, against the
-- Favor it brings, is the cost per Favor.
--   Raw goods (herbs, ore, textiles, curiosities): a white crate, it seals white:
--     5 / 10 / 15 / 20 Favor (Apprentice / Journeyman / Expert / Artisan).
--   Crafted goods (fabrics, ingots, parts): a green crate, it seals green: double that.
-- Item and quest data from Wowhead's WoW Forever database ("A Sealed Crate" quests).
---@type string, GoonbergTerminal
local _, FI = ...
---@class GT.Crates
local CR = {}
FI.Crates = CR

CR.UNLABELED = 248549 -- Waylaid Crate (read the label: it becomes one of the crates below)
CR.FAVOR = { Apprentice = 5, Journeyman = 10, Expert = 15, Artisan = 20 }
CR.CRAFTED_MULT = 2 -- a green (crafted goods) crate seals green: double the Favor
CR.LEVEL = { Apprentice = 10, Journeyman = 10, Expert = 20, Artisan = 35 }

-- each crate: its item, its tier and kind, crafted (green), and the bundles that fill it
-- (fills: { item, how many }, any one of them)
CR.CRATES = {
  { id = 248682, name = "Waylaid Crate: Apprentice Herbs", tier = "Apprentice", kind = "Herbs",
    fills = { { 2447, 20 }, { 765, 20 }, { 2449, 10 }, { 785, 10 }, { 2450, 10 } } },
  { id = 248683, name = "Waylaid Crate: Apprentice Ore", tier = "Apprentice", kind = "Ore",
    fills = { { 2770, 20 }, { 2771, 20 } } },
  { id = 248684, name = "Waylaid Crate: Apprentice Textiles", tier = "Apprentice", kind = "Textiles",
    fills = { { 2589, 40 }, { 2318, 20 } } },
  { id = 248685, name = "Waylaid Crate: Apprentice Curiosities", tier = "Apprentice", kind = "Curiosities",
    fills = { { 10940, 20 }, { 10939, 4 }, { 10978, 6 }, { 11084, 2 } } },
  { id = 248686, name = "Waylaid Crate: Journeyman Herbs", tier = "Journeyman", kind = "Herbs",
    fills = { { 3820, 10 }, { 2453, 10 }, { 3355, 10 }, { 3369, 10 }, { 3356, 10 } } },
  { id = 248687, name = "Waylaid Crate: Journeyman Ore", tier = "Journeyman", kind = "Ore",
    fills = { { 2775, 10 }, { 2772, 20 } } },
  { id = 248688, name = "Waylaid Crate: Journeyman Textiles", tier = "Journeyman", kind = "Textiles",
    fills = { { 2592, 20 }, { 4306, 40 }, { 2319, 20 } } },
  { id = 248689, name = "Waylaid Crate: Journeyman Curiosities", tier = "Journeyman", kind = "Curiosities",
    fills = { { 11083, 20 }, { 11082, 4 }, { 11138, 6 }, { 11139, 2 } } },
  { id = 248690, name = "Waylaid Crate: Earthly Expert Herbs", tier = "Expert", kind = "Herbs",
    fills = { { 3357, 20 }, { 3818, 10 }, { 3821, 10 }, { 3358, 10 } } },
  { id = 248691, name = "Waylaid Crate: Flowering Expert Herbs", tier = "Expert", kind = "Herbs",
    fills = { { 3819, 10 }, { 4625, 10 }, { 8831, 20 }, { 8836, 10 } } },
  { id = 248692, name = "Waylaid Crate: Expert Ore", tier = "Expert", kind = "Ore",
    fills = { { 2776, 10 }, { 3858, 20 } } },
  { id = 248693, name = "Waylaid Crate: Expert Textiles", tier = "Expert", kind = "Textiles",
    fills = { { 4338, 40 }, { 4234, 20 } } },
  { id = 248694, name = "Waylaid Crate: Expert Curiosities", tier = "Expert", kind = "Curiosities",
    fills = { { 11137, 20 }, { 11135, 4 }, { 11177, 6 }, { 11178, 2 } } },
  { id = 248695, name = "Waylaid Crate: Earthly Artisan Herbs", tier = "Artisan", kind = "Herbs",
    fills = { { 13464, 10 }, { 8838, 20 }, { 8839, 10 }, { 8845, 10 }, { 8846, 10 } } },
  { id = 248696, name = "Waylaid Crate: Flowering Artisan Herbs", tier = "Artisan", kind = "Herbs",
    fills = { { 13463, 20 }, { 13465, 20 }, { 13466, 20 }, { 13467, 20 } } },
  { id = 248697, name = "Waylaid Crate: Artisan Ore", tier = "Artisan", kind = "Ore",
    fills = { { 7911, 10 }, { 10620, 20 }, { 11370, 20 } } },
  { id = 248698, name = "Waylaid Crate: Artisan Textiles", tier = "Artisan", kind = "Textiles",
    fills = { { 14047, 40 }, { 4304, 20 }, { 8170, 20 } } },
  { id = 248699, name = "Waylaid Crate: Artisan Curiosities", tier = "Artisan", kind = "Curiosities",
    fills = { { 11176, 20 }, { 11175, 4 }, { 14343, 6 }, { 14344, 2 } } },
  { id = 248702, name = "Waylaid Crate: Apprentice Fabrics", tier = "Apprentice", kind = "Fabrics", crafted = true,
    fills = { { 4231, 2 }, { 2996, 20 } } },
  { id = 248703, name = "Waylaid Crate: Apprentice Ingots", tier = "Apprentice", kind = "Ingots", crafted = true,
    fills = { { 2840, 20 }, { 3576, 20 }, { 2841, 10 } } },
  { id = 248704, name = "Waylaid Crate: Apprentice Parts", tier = "Apprentice", kind = "Parts", crafted = true,
    fills = { { 4359, 16 }, { 4361, 16 }, { 4363, 4 } } },
  { id = 248705, name = "Waylaid Crate: Journeyman Fabrics", tier = "Journeyman", kind = "Fabrics", crafted = true,
    fills = { { 2997, 6 }, { 4305, 10 }, { 4233, 2 } } },
  { id = 248706, name = "Waylaid Crate: Journeyman Ingots", tier = "Journeyman", kind = "Ingots", crafted = true,
    fills = { { 2842, 10 }, { 3575, 20 } } },
  { id = 248707, name = "Waylaid Crate: Journeyman Parts", tier = "Journeyman", kind = "Parts", crafted = true,
    fills = { { 4371, 8 }, { 4375, 7 }, { 4382, 4 }, { 10558, 45 } } },
  { id = 248708, name = "Waylaid Crate: Expert Fabrics", tier = "Expert", kind = "Fabrics", crafted = true,
    fills = { { 4339, 8 }, { 4236, 2 } } },
  { id = 248709, name = "Waylaid Crate: Expert Ingots", tier = "Expert", kind = "Ingots", crafted = true,
    fills = { { 3860, 20 }, { 3859, 15 }, { 3577, 10 } } },
  { id = 248710, name = "Waylaid Crate: Expert Parts", tier = "Expert", kind = "Parts", crafted = true,
    fills = { { 4387, 8 }, { 10559, 5 }, { 10560, 12 }, { 10561, 5 } } },
  { id = 248711, name = "Waylaid Crate: Artisan Fabrics", tier = "Artisan", kind = "Fabrics", crafted = true,
    fills = { { 14048, 8 }, { 8172, 2 } } },
  { id = 248712, name = "Waylaid Crate: Artisan Ingots", tier = "Artisan", kind = "Ingots", crafted = true,
    fills = { { 11371, 2 }, { 6037, 10 }, { 12359, 20 } } },
  { id = 248713, name = "Waylaid Crate: Artisan Parts", tier = "Artisan", kind = "Parts", crafted = true,
    fills = { { 15994, 5 }, { 18631, 5 }, { 16000, 2 } } },
}

-- the fill items' names (shown until the game has the item cached)
CR.NAMES = {
  [2447] = "Peacebloom", [765] = "Silverleaf", [2449] = "Earthroot", [785] = "Mageroyal", [2450] = "Briarthorn",
  [2770] = "Copper Ore", [2771] = "Tin Ore", [2589] = "Linen Cloth", [2318] = "Light Leather",
  [10940] = "Strange Dust", [10939] = "Greater Magic Essence", [10978] = "Small Glimmering Shard", [11084] = "Large Glimmering Shard",
  [3820] = "Stranglekelp", [2453] = "Bruiseweed", [3355] = "Wild Steelbloom", [3369] = "Grave Moss", [3356] = "Kingsblood",
  [2775] = "Silver Ore", [2772] = "Iron Ore", [2592] = "Wool Cloth", [4306] = "Silk Cloth", [2319] = "Medium Leather",
  [11083] = "Soul Dust", [11082] = "Greater Astral Essence", [11138] = "Small Glowing Shard", [11139] = "Large Glowing Shard",
  [3357] = "Liferoot", [3818] = "Fadeleaf", [3821] = "Goldthorn", [3358] = "Khadgar's Whisker",
  [3819] = "Wintersbite", [4625] = "Firebloom", [8831] = "Purple Lotus", [8836] = "Arthas' Tears",
  [2776] = "Gold Ore", [3858] = "Mithril Ore", [4338] = "Mageweave Cloth", [4234] = "Heavy Leather",
  [11137] = "Vision Dust", [11135] = "Greater Mystic Essence", [11177] = "Small Radiant Shard", [11178] = "Large Radiant Shard",
  [13464] = "Golden Sansam", [8838] = "Sungrass", [8839] = "Blindweed", [8845] = "Ghost Mushroom", [8846] = "Gromsblood",
  [13463] = "Dreamfoil", [13465] = "Mountain Silversage", [13466] = "Plaguebloom", [13467] = "Icecap",
  [7911] = "Truesilver Ore", [10620] = "Thorium Ore", [11370] = "Dark Iron Ore",
  [14047] = "Runecloth", [4304] = "Thick Leather", [8170] = "Rugged Leather",
  [11176] = "Dream Dust", [11175] = "Greater Nether Essence", [14343] = "Small Brilliant Shard", [14344] = "Large Brilliant Shard",
  [4231] = "Cured Light Hide", [2996] = "Bolt of Linen Cloth", [2840] = "Copper Bar", [3576] = "Tin Bar", [2841] = "Bronze Bar",
  [4359] = "Handful of Copper Bolts", [4361] = "Copper Tube", [4363] = "Copper Modulator",
  [2997] = "Bolt of Woolen Cloth", [4305] = "Bolt of Silk Cloth", [4233] = "Cured Medium Hide",
  [2842] = "Silver Bar", [3575] = "Iron Bar", [4371] = "Bronze Tube", [4375] = "Whirring Bronze Gizmo",
  [4382] = "Bronze Framework", [10558] = "Gold Power Core", [4339] = "Bolt of Mageweave", [4236] = "Cured Heavy Hide",
  [3860] = "Mithril Bar", [3859] = "Steel Bar", [3577] = "Gold Bar", [4387] = "Iron Strut", [10559] = "Mithril Tube",
  [10560] = "Unstable Trigger", [10561] = "Mithril Casing", [14048] = "Bolt of Runecloth", [8172] = "Cured Thick Hide",
  [11371] = "Dark Iron Bar", [6037] = "Truesilver Bar", [12359] = "Thorium Bar", [15994] = "Thorium Widget",
  [18631] = "Truesilver Transformer", [16000] = "Thorium Tube",
}

-- An AH price is only used while it's recent, and only while some are listed: the
-- last price of something nobody has listed for weeks isn't what it costs today
-- (FI:Price keeps it however old).
CR.MAX_PRICE_AGE = 7 * 86400 -- (as Crafting's)

---What buying one on the AH costs now: price, when it's from. With none listed in the
---latest scan or a price older than MAX_PRICE_AGE: nil, when, the last price, why
---("unlisted" or "old").
function CR.PriceNow(id)
  local p = FI:Price(id)
  if not p or p <= 0 then return nil end
  local it = FI.Item and FI:Item(id)
  if not it then return p end
  local t = math.max(it.seen or 0, it.imported or 0)
  -- (an import newer than the scan that found none says it was listed that day)
  if (it.qty or 1) == 0 and (it.packT or not (it.imported and it.imported > FI.History.StockTime(it))) then
    return nil, t, p, "unlisted"
  end
  -- only Auctionator's price (no scan of yours ever saw it), and a full scan of yours
  -- since didn't see it either: none listed now (that scan had no count to mark gone)
  local realm = FI.Realm and FI:Realm()
  if it.qty == nil and not it.seen and not it.packT and it.imported and realm and (realm.lastFull or 0) > it.imported then
    return nil, t, p, "unlisted"
  end
  if t > 0 and time() - t > CR.MAX_PRICE_AGE then return nil, t, p, "old" end
  return p, t
end
local price = CR.PriceNow

-- What buying `qty` of an item costs on the AH now (p, t: its price and when it's from,
-- as PriceNow gives them). Its price is the cheapest 15%'s average, and a bundle can take
-- far more than that: 2 listed at 10s and 50 at 50s made 45 Gold Power Cores cost 4g 50s,
-- when buying them costs 21g 70s. So the listings of the scan the price is from are
-- walked, cheapest first (as Crafting's reagents are), while they're under 6 hours old;
-- never under the price times qty. Returns the cost and short: true when fewer than qty
-- are listed.
local LISTINGS_FRESH = 6 * 3600
function CR.BundleCost(id, qty, p, t)
  local cost = p * qty
  local it = FI.Item and FI:Item(id)
  if not it then return cost end
  local listed = it.qty
  local short = listed ~= nil and listed < qty or nil
  local d = it.d
  if d and #d >= 2 and it.dt and it.dt == t and time() - it.dt < LISTINGS_FRESH and (listed or 0) > 0 then
    local got, sum, last = 0, 0, nil
    for i = 1, #d, 2 do
      local take = math.min(d[i + 1], qty - got)
      sum, got, last = sum + take * d[i], got + take, d[i]
      if got >= qty then break end
    end
    -- past the levels kept: no cheaper than the last one or the price
    if got < qty then sum = sum + (qty - got) * math.max(last or p, p) end
    if sum > cost then cost = sum end
  end
  return cost, short
end

function CR.ItemName(id) return FI:ItemName(id) or CR.NAMES[id] or ("item " .. id) end

---What a crate brings in Merchant's Favor
function CR.Favor(c) return CR.FAVOR[c.tier] * (c.crafted and CR.CRAFTED_MULT or 1) end

---The crates as rows: the crate's fields plus name, level, favor, price (the crate on the
---AH), bundles ({ id, qty, each, cost, short }: cost nil with no price; short: fewer listed
---than it takes), best (the cheapest priced bundle there are enough of), fill (its cost),
---total (crate + fill) and perFavor. A crate with no price
---still shows its fill; total and perFavor need both.
function CR:Rows()
  local rows = {}
  for _, c in ipairs(self.CRATES) do
    local p, pt, last, why = price(c.id)
    local x = setmetatable({ name = FI:ItemName(c.id) or c.name, level = CR.LEVEL[c.tier], favor = CR.Favor(c),
      price = p, priceT = pt, priceLast = last, priceWhy = why, bundles = {} }, { __index = c })
    for i, b in ipairs(c.fills) do
      local each, t, lastEach, whyEach = price(b[1])
      local bundle = { id = b[1], qty = b[2], each = each, t = t, last = lastEach, why = whyEach }
      if each then bundle.cost, bundle.short = CR.BundleCost(b[1], b[2], each, t) end
      x.bundles[i] = bundle
      -- (a bundle with fewer listed than it takes can't be bought: it's shown, not picked)
      if bundle.cost and not bundle.short and (not x.best or bundle.cost < x.best.cost) then x.best = bundle end
    end
    x.fill = x.best and x.best.cost
    if x.price and x.fill then
      x.total = x.price + x.fill
      x.perFavor = x.total / x.favor
    end
    rows[#rows + 1] = x
  end
  return rows
end

-- ---------------------------------------------------------------------------
-- Turning sealed crates in: at the Durotar Supply and Logistics (or Azeroth Commerce
-- Authority) officer, each "A Sealed Crate" quest is picked from the NPC's list, accepted,
-- completed and its reward taken, one after another until no sealed crate is left.
-- Settings: autoCrates (on unless turned off). Shift held while talking: hands off.
-- ---------------------------------------------------------------------------
CR.TURN_IN_TITLE = "Sealed Crate" -- in every "A Sealed Crate" quest's title

function CR.IsTurnIn(title)
  return type(title) == "string" and title:find(CR.TURN_IN_TITLE, 1, true) ~= nil
end

local function auto()
  return FI.settings and FI.settings.autoCrates ~= false and not (IsShiftKeyDown and IsShiftKeyDown())
end

-- the NPC's gossip window: a finished crate quest first, then one it offers
local function gossip()
  if not auto() then return end
  local G = C_GossipInfo
  if G and G.GetActiveQuests then
    for _, q in ipairs(G.GetActiveQuests() or {}) do
      if q.isComplete and CR.IsTurnIn(q.title) then return G.SelectActiveQuest(q.questID) end
    end
    for _, q in ipairs(G.GetAvailableQuests and G.GetAvailableQuests() or {}) do
      if CR.IsTurnIn(q.title) then return G.SelectAvailableQuest(q.questID) end
    end
  end
end

-- an NPC with a quest list but no gossip (the "greeting" window)
local function greeting()
  if not auto() then return end
  for i = 1, (GetNumActiveQuests and GetNumActiveQuests() or 0) do
    local title, complete = GetActiveTitle(i)
    if CR.IsTurnIn(title) and complete ~= false then return SelectActiveQuest(i) end
  end
  for i = 1, (GetNumAvailableQuests and GetNumAvailableQuests() or 0) do
    if CR.IsTurnIn(GetAvailableTitle(i)) then return SelectAvailableQuest(i) end
  end
end

local function ours() return auto() and CR.IsTurnIn(GetTitleText and GetTitleText()) end

FI:On("GOSSIP_SHOW", gossip)
FI:On("QUEST_GREETING", greeting)
FI:On("QUEST_DETAIL", function() if ours() then AcceptQuest() end end)
FI:On("QUEST_PROGRESS", function()
  if ours() and IsQuestCompletable() then CompleteQuest() end
end)
FI:On("QUEST_COMPLETE", function()
  if not ours() then return end
  -- a reward to choose between is the player's to pick
  local choices = GetNumQuestChoices and GetNumQuestChoices() or 0
  if choices > 1 then return end
  CR.turnedIn = (CR.turnedIn or 0) + 1
  GetQuestReward(choices)
end)
