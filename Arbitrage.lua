-- Goonberg Terminal: arbitrage between your faction's auction house and the neutral one
-- (Booty Bay, Gadgetzan, Everlook). The two are separate markets: an item can sit
-- cheap in one while it sells for more in the other. Each row is a route: buy the
-- cheap listings in one market, carry them over, sell them in the other.
--
-- Per unit:
--   Nominal = what it sells for there - what it costs here
--   Actual  = what you receive there (after that AH's cut: 5% at your faction's, 15% at
--             the neutral one) - what it costs here. The deposit isn't taken off: it
--             comes back when the item sells (it's lost only on what expires unsold).
-- For the route:
--   Net     = the Actual of every unit worth buying (the cheap end of the listings, one
--             at a time, while each still pays), but only as many as the other market
--             buys in ARB.HORIZON days at its usual pace
--
-- The selling price is honest the same way Deals' is: the lowest of the other market's
-- usual (14-day) price, its last 3 days' and its last day's, and just under its cheapest
-- listing if someone's already listed below that. Prices nobody pays don't count:
--   - the other market must show buyers: units sold there (your scans) or listings
--     going (the quantity dropping between snapshots) in the last 3 days. One or two
--     listings sitting at a price for days is someone's asking price, not a market.
--   - where only one or two are listed there, or the spread is 5x or more, the price
--     is the lowest anyone listed it for there in the last 3 days, not their median:
--     a backtest on real prices found those were where nearly all the losses were
--     (a "usual" 700g that fell to 100g the moment one more seller showed up), and a
--     spread of 5x or more needs at least 5 listed there to be shown at all.
-- Spikes (a lone point far off its neighbours) are left out of every price, as everywhere. Both sides' prices come from scans (yours or a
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
local DAY = 86400
ARB.THIN = 2        -- this many listed or fewer where you'd sell: a thin market
ARB.WIDE = 5        -- a spread this many times the buying price: too good to take on trust
ARB.LOW_DAYS = 3    -- ...then priced at the lowest listing there in this many days
ARB.WIDE_DEPTH = 5  -- and a spread that wide needs at least this many listed there to count

-- Does anyone buy it there? true: sales (or listings going) in the last 3 days; false:
-- watched long enough and nothing went; nil: too little to tell
function ARB.Buyers(it, now)
  local h = it and it.h
  if not h then return nil end
  local sold, gone, points, first, prevQ, prevT = 0, 0, 0, nil, nil, nil
  for i = 1, #h, 4 do
    local t, q = h[i], h[i + 2]
    if now - t <= 3 * DAY and t <= now then
      points, first = points + 1, first or t
      sold = sold + math.max(0, h[i + 3] or 0)
      if prevQ and t - prevT <= 12 * 3600 and q < prevQ and h[i + 1] > 0 then gone = gone + (prevQ - q) end
    end
    prevQ, prevT = q, t
  end
  if sold > 0 or gone > 0 then return true end
  if points >= 4 and now - first >= 36 * 3600 then return false end
  return nil
end

-- The lowest anyone listed it for there on any of the last `days` days (spikes left out)
function ARB.RecentLow(it, now, days)
  local h = it and it.h
  if not h then return nil end
  local low
  for i = 1, #h, 4 do
    local t, m = h[i], h[i + 1]
    if m > 0 and now - t <= days * DAY and t <= now and not H.Spike(h, i) then
      if not low or m < low then low = m end
    end
  end
  return low
end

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
local function sellPrice(s, now, buy)
  local usual = H.FairValue(s.view, now)
  if not usual or usual <= 0 then return nil end
  local recent = H.RecentValue(s.view, now, 3)
  local p = usual
  if recent and recent > 0 and recent < p then p = recent end
  local d1 = H.RecentValue(s.view, now, 1)
  if d1 and d1 > 0 and d1 < p then p = d1 end
  -- thin there, or a spread too wide to trust: the lowest it was listed for lately
  if (s.listed or 0) <= ARB.THIN or p >= buy * ARB.WIDE then
    local low = ARB.RecentLow(s.view, now, ARB.LOW_DAYS)
    if low and low < p then p = low end
  end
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
  -- nobody's buying there: the price is just someone's asking price
  local buyers = ARB.Buyers(to.view, now)
  if buyers == false or (buyers == nil and (to.listed or 0) <= ARB.THIN) then return nil end
  local sell, usual, recent = sellPrice(to, now, buy)
  if not sell or sell <= buy then return nil end
  -- 5x the price in the other market, where only a few are listed: someone's copy of a
  -- cheap item put up at what they wish it sold for (the backtest's big misses: gear
  -- at 7x in Booty Bay that sold for barely more than at home the next day)
  if sell >= buy * ARB.WIDE and (to.listed or 0) < ARB.WIDE_DEPTH then return nil end
  local cut = FI:CutRate(to.which)
  local dep = FI.Auctions:DepositEach(id, to.which)
  local keep = sell * (1 - cut) -- (the deposit comes back when it sells)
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
