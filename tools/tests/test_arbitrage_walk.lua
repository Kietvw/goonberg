-- Arbitrage's history readers walk from the newest point back and stop at their window
-- (they used to walk all 90 days from the oldest). Same answers: checked against the
-- forward walks on synthetic 90-day histories with dips, rebounds, spikes, sold-out
-- scans, price-pack points (sold -1) and points newer than "now". Also: the search
-- checks the clock before every item and always does at least one a frame.
local fi, env = dofile("tools/tests/addon.lua")
fi.load("History")
local H = fi.History
fi.Suffix = { Variants = function() return nil end }
fi.load("Arbitrage")
local ARB = fi.Arbitrage
local DAY = 86400

-- --- the forward walks, as they were (Buyers with today's rules: sales only where some
-- stayed listed, listings going only at daily / price pack points, H.SoldAt's rebound) ---
local function rebounds(h, i, drop, now)
  local j = i + 4
  while h[j] and h[j] - h[i] <= 3 * 3600 and h[j] <= now do
    if h[j + 3] ~= -1 and h[j + 2] >= h[i + 2] + drop * 0.9 then return true end
    j = j + 4
  end
  return false
end
local function oldBuyers(it, now)
  local h = it and it.h
  if not h then return nil end
  local sold, gone, points, first, prevQ, prevT = 0, 0, 0, nil, nil, nil
  for i = 1, #h, 4 do
    local t, q = h[i], h[i + 2]
    if now - t <= 3 * DAY and t <= now then
      points, first = points + 1, first or t
      if q > 0 then sold = sold + H.SoldAt(h, i, now) end
      if prevQ and h[i + 3] == -1 and t - prevT <= 12 * 3600 and q < prevQ and h[i + 1] > 0 and not rebounds(h, i, prevQ - q, now) then
        gone = gone + (prevQ - q)
      end
    end
    prevQ, prevT = q, t
  end
  local days = first and math.max(0.5, (now - first) / DAY) or nil
  if sold > 0 or gone > 0 then return true, (sold > 0 and sold or gone) / days end
  if points >= 4 and now - first >= 36 * 3600 then return false end
  return nil
end
local function oldBefore(it, now)
  local h = it and it.h
  if not h then return nil end
  local v = {}
  for i = 1, #h, 4 do
    local t, m = h[i], h[i + 1]
    if m > 0 and now - t <= 14 * DAY and now - t >= 36 * 3600 and not H.Spike(h, i) then v[#v + 1] = m end
  end
  if #v < 3 then return nil end
  table.sort(v)
  return v[math.floor((#v + 1) / 2)]
end
local function oldRecentLow(it, now, days)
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

-- --- synthetic histories ---------------------------------------------------------------
local seed = 12345
local function rnd(n) seed = (seed * 1103515245 + 12345) % 2147483648; return seed % n end
local function history(start, kind)
  local h, t, q = {}, start, 50 + rnd(100)
  while t < start + 90 * DAY do
    local price = 10000 + rnd(2000)
    local r = rnd(100)
    local newQ, sold = q, 0
    if r < 30 then sold = rnd(10); newQ = math.max(0, q - sold)
    elseif r < 40 then newQ = q + rnd(30)
    elseif r < 45 then sold = math.floor(q * 0.9); newQ = q - sold -- a dip (often comes back)
    elseif r < 48 then price = price * 6; newQ = rnd(3) + 1 -- a troll spike
    elseif r < 50 then price, newQ = 0, 0 -- sold out
    end
    if kind == "pack" and rnd(4) == 0 then sold = -1 end
    h[#h + 1], h[#h + 2], h[#h + 3], h[#h + 4] = t, price, newQ, sold
    if newQ > 0 then q = newQ elseif r < 45 then q = 50 + rnd(100) end
    -- gaps from half an hour to two days
    local gap = ({ 1800, 3600, 3600, 2 * 3600, 6 * 3600, 13 * 3600, DAY, 2 * DAY })[rnd(8) + 1]
    t = t + gap
  end
  return h
end

local start = 1700000000
local checked = 0
for n = 1, 60 do
  local it = { h = history(start, n % 3 == 0 and "pack" or nil) }
  local last = it.h[#it.h - 3]
  -- now at the end, inside (points newer than now), and past the end
  for _, now in ipairs({ last, last + 3600, last + 2 * DAY, last - 5 * DAY, start + 45 * DAY, last + 20 * DAY }) do
    local b1, p1 = oldBuyers(it, now)
    local b2, p2 = ARB.Buyers(it, now)
    assert(b1 == b2 and p1 == p2, ("Buyers differ (%d at %d): %s %s / %s %s"):format(n, now, tostring(b1), tostring(p1), tostring(b2), tostring(p2)))
    assert(oldBefore(it, now) == ARB.Before(it, now), "Before differs")
    for _, days in ipairs({ 1, 3 }) do
      assert(oldRecentLow(it, now, days) == ARB.RecentLow(it, now, days), "RecentLow differs")
    end
    checked = checked + 1
  end
end
assert(checked == 360)
-- ...and with buyers found, too (not only nil/false)
local anyTrue = false
for n = 1, 20 do
  local it = { h = history(start, nil) }
  local now = it.h[#it.h - 3]
  if ARB.Buyers(it, now) == true then anyTrue = true end
end
assert(anyTrue)

-- --- the search: the clock before every item, at least one a frame ----------------------
local clock = 0
env.debugprofilestop = function() return clock end
fi.markets = { home = { items = {} }, neutral = { items = {} } }
function fi:Market(w) return fi.markets[w] end
function fi:Item(id, realm) if realm == fi.markets.home then clock = clock + 1 end; return realm.items[id] end
function fi:Price(id, realm) local it = realm.items[id]; return it and it.mkt end
for id = 1, 10 do fi.markets.home.items[id] = { mkt = 100, seen = 1 } end
local job = ARB:Begin(nil, 100)
-- a budget already spent: still one item
clock = 50
assert(ARB:Step(job, 10) == false and job.i == 1, "one item a frame: " .. job.i)
-- room for exactly one more look-up before the budget
clock = 0
assert(ARB:Step(job, 1) == false and job.i == 3, "checked before each item: " .. job.i)
clock = 0
assert(ARB:Step(job, nil) == true and job.i == 10)

print("ok")
