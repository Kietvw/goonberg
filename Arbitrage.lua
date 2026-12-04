-- Goonberg Terminal: arbitrage between your faction's auction house and the neutral one
-- (Booty Bay, Gadgetzan, Everlook). The two are separate markets: an item can sit
-- cheap in one while it sells for more in the other. Each row is a route: buy the
-- cheap listings in one market, carry them over, sell them in the other.
--
-- Per unit:
--   Nominal = what it sells for there - what it costs here
--   Actual  = what you receive there (after that AH's cut and the deposit) - what it costs here
-- For the route:
--   Net     = the Actual of every unit worth buying (the cheap end of the listings, one
--             at a time, while each still pays), but only as many as the other market
--             buys in ARB.HORIZON days at its usual pace
--
-- The selling price is honest the same way Deals' is: the lower of the other market's
-- usual (14-day) price and its last 3 days', and just under its cheapest listing if
-- someone's already listed below that. Both sides' prices come from scans (yours or a
-- guildmate's) or Goonberg Data: each row says how old each side is, and the screen
-- leaves out what's older than you choose.
---@type string, GoonbergTerminal
local _, FI = ...
---@class GT.Arbitrage
local ARB = {}
FI.Arbitrage = ARB

ARB.HORIZON = 3          -- days: Net counts only what the other market buys in this long
ARB.MIN_PROFIT = 100     -- 1s a unit: ignore crumbs
ARB.MAX_DEPTH = 2000     -- units looked at on the buying side

local H = FI.History
local MARKETS = { "home", "neutral" }

-- One market's side of an item: its price, cheapest listing, listings (when known),
-- when it was seen and whether a guildmate's scan said so
local function side(id, which, realm, now)
  local own = realm.items[id]
  local view = FI:Item(id, realm)
  if not view then return nil end
  local price = FI:Price(id, realm)
  if not price or price <= 0 then return nil end
  local t = own and own.seen or nil
  local packT = view.packT
  local fromPack = packT and (not t or packT > t)
  if fromPack then t = packT end
  if not t then return nil end
  local listed = own and own.seen == t and own.qty or nil
  local depth = own and not fromPack and own.d and own.dt == own.seen and own.d or nil
  return {
    which = which, realm = realm, view = view, price = price, t = t,
    min = (not fromPack and own and own.min) or price,
    listed = listed, depth = depth,
    shared = own and own.shared and not fromPack or nil, pack = fromPack or nil,
  }
end

-- What one sells for in that market: the lower of its usual and recent price, and
-- just under the cheapest listing there when that's lower still. nil: no usual price.
local function sellPrice(s, now)
  local usual = H.FairValue(s.view, now)
  if not usual or usual <= 0 then return nil end
  local recent = H.RecentValue(s.view, now, 3)
  local p = usual
  if recent and recent > 0 and recent < p then p = recent end
  -- someone's listed there under it now: you'd have to go under them
  if s.listed and s.listed > 0 and s.min and s.min <= p then p = s.min - 1 end
  return p, usual, recent
end

---Every route worth a look, both ways. maxAge: leave out sides seen longer ago than
---this (seconds, nil = any).
---@return table[] rows
function ARB:Find(maxAge, now)
  now = now or time()
  local markets = {}
  for _, which in ipairs(MARKETS) do markets[which] = FI:Market(which) end
  -- every item either market knows (its own scans, and Goonberg Data's)
  local ids = {}
  for _, which in ipairs(MARKETS) do
    local realm = markets[which]
    for id in pairs(realm.items or {}) do ids[id] = true end
    local pack = FI.Pack and FI.Pack.Items and FI.Pack:Items(realm)
    if pack then for id in pairs(pack) do ids[id] = true end end
  end
  local rows = {}
  for id in pairs(ids) do
    -- prices of items with random suffixes mix every suffix: not comparable
    if not (FI.Suffix:Variants(markets.home, id) or FI.Suffix:Variants(markets.neutral, id)) then
      local a = side(id, "home", markets.home, now)
      local b = a and side(id, "neutral", markets.neutral, now)
      if a and b and (not maxAge or (now - a.t <= maxAge and now - b.t <= maxAge)) then
        local r1 = self:Route(id, a, b, now)
        if r1 then rows[#rows + 1] = r1 end
        local r2 = self:Route(id, b, a, now)
        if r2 then rows[#rows + 1] = r2 end
      end
    end
  end
  return rows
end

---One way: buy in `from`, sell in `to`. nil when it doesn't pay.
function ARB:Route(id, from, to, now)
  local buy = from.min
  -- quick look first: most items cost about the same in both
  if not buy or buy <= 0 or (to.price * 1.02 <= buy and to.min <= buy) then return nil end
  local sell, usual, recent = sellPrice(to, now)
  if not sell or sell <= buy then return nil end
  local cut = FI:CutRate(to.which)
  local dep = FI.Auctions:DepositEach(id, to.which)
  local keep = sell * (1 - cut) - (dep or 0)
  local actual = keep - buy
  if actual < ARB.MIN_PROFIT then return nil end
  -- how many the other market takes in HORIZON days
  local st = H.Stats(to.view, now)
  local spd = st and st.soldPerDay
  local cap = spd and spd > 0 and math.max(1, math.floor(spd * ARB.HORIZON)) or nil
  -- the units worth buying: the cheap end of the listings, while each still pays
  local units, cost, net, top = 0, 0, 0, buy
  local qtyKnown = from.depth ~= nil
  if from.depth then
    local d = from.depth
    for i = 1, #d, 2 do
      local p, q = d[i], d[i + 1]
      if keep - p < ARB.MIN_PROFIT then break end
      local take = math.min(q, ARB.MAX_DEPTH - units)
      if cap then take = math.min(take, cap - units) end
      if take <= 0 then break end
      units, cost, net, top = units + take, cost + p * take, net + (keep - p) * take, p
      if units >= ARB.MAX_DEPTH or (cap and units >= cap) then break end
    end
  else
    -- only the cheapest price is known (a guildmate's scan, Goonberg Data): one unit
    units, cost, net = 1, buy, actual
  end
  if units <= 0 then return nil end
  return {
    id = id, from = from.which, to = to.which,
    buy = buy, sell = sell, usual = usual, recent = recent, toMin = to.listed and to.listed > 0 and to.min or nil,
    nominal = sell - buy, actual = actual, margin = actual / buy * 100,
    cut = cut, deposit = dep,
    units = units, cost = cost, top = top, net = cap and net or nil, best = net,
    qtyKnown = qtyKnown, listedFrom = from.listed, listedTo = to.listed,
    soldPerDay = spd, cap = cap,
    tFrom = from.t, tTo = to.t, age = now - math.min(from.t, to.t),
    sharedFrom = from.shared, sharedTo = to.shared, packFrom = from.pack, packTo = to.pack,
  }
end
