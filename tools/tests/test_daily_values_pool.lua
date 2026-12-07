-- dailyValues reuses its tables (opus-perf-scan #2): RecentValue, FairValue and
-- LongTerm must give exactly what they gave with new tables on every call. The
-- reference below is the function as it was, built on H.Spike like it.
local fi = dofile("tools/tests/addon.lua")
fi.load("History")
local H = fi.History
local DAY, HR = 86400, 3600
local now = 20000 * DAY + 15 * HR

local function refDaily(it, now, days)
  local h = it.h
  if not h then return {} end
  local byDay, order = {}, {}
  for i = #h - 3, 1, -4 do
    local t, m = h[i], h[i + 1]
    if now - t > days * DAY then break end
    if m > 0 and t ~= it.seen and t ~= it.packT and not H.Spike(h, i) then
      local d = math.floor(t / DAY)
      local e = byDay[d]
      if not e then e = { day = d, sum = 0, n = 0, low = m }; byDay[d] = e; order[#order + 1] = e end
      e.sum, e.n = e.sum + m, e.n + 1
      if m < e.low then e.low = m end
    end
  end
  for _, e in ipairs(order) do e.value = e.sum / e.n end
  if #order >= 3 then
    local vals = {}
    for i, e in ipairs(order) do vals[i] = e.value end
    table.sort(vals)
    local med = vals[math.floor((#vals + 1) / 2)]
    local kept = {}
    for _, e in ipairs(order) do if e.value <= med * 4 and e.value * 4 >= med then kept[#kept + 1] = e end end
    order = kept
  end
  return order
end
local function refRecent(it, now, days)
  local list = refDaily(it, now, days or 3)
  if #list == 0 then return nil end
  local v = {}
  for i, e in ipairs(list) do v[i] = e.value end
  table.sort(v)
  return v[math.floor((#v + 1) / 2)], #v
end
local function refFair(it, now)
  local h = it.h
  local first, last, points = nil, nil, 0
  for i = #h - 3, 1, -4 do
    local t = h[i]
    if now - t > 14 * DAY then break end
    if h[i + 1] > 0 and t ~= it.seen and t ~= it.packT and not H.Spike(h, i) then
      last = last or t; first = t; points = points + 1
    end
  end
  if points < 3 or (last - first) < 12 * HR then return nil end
  local today = math.floor(now / DAY)
  local sum, weight = 0, 0
  for _, e in ipairs(refDaily(it, now, 14)) do
    local w = (today - e.day <= 2) and 3 or 1
    sum, weight = sum + e.value * w, weight + w
  end
  return weight > 0 and sum / weight or nil
end
local function refMedian(list)
  local n = #list
  if n == 0 then return nil end
  table.sort(list)
  local mid = math.floor((n + 1) / 2)
  if n % 2 == 1 then return list[mid] end
  return (list[mid] + list[mid + 1]) / 2
end
local function refLong(it, now)
  local days = refDaily(it, now, 60)
  if #days == 0 then return nil end
  local values, lows = {}, {}
  for _, e in ipairs(days) do values[#values + 1] = e.value; lows[#lows + 1] = e.low end
  table.sort(lows)
  return { historical = refMedian(values), typicalLow = lows[math.max(1, math.floor(#lows * 0.10 + 0.5))],
    days = #days, market = refFair(it, now) }
end

-- histories: random scans over 70 days, with troll listings, sell-outs and gaps
local seed = 12345
local function rnd(n) seed = (seed * 1103515245 + 12345) % 2147483648; return seed % n end
local items = {}
for k = 1, 300 do
  local h, t, base = {}, now - 70 * DAY + rnd(DAY), 1000 + rnd(100000)
  while t <= now do
    local m, q = base + rnd(base) - math.floor(base / 2), 1 + rnd(200)
    local r = rnd(40)
    if r == 0 then m, q = base * 10, 1 elseif r == 1 then m, q = 0, 0 elseif r == 2 then m, q = math.floor(base / 9), 2 end
    local n = #h
    h[n + 1], h[n + 2], h[n + 3], h[n + 4] = t, m, q, 0
    t = t + (rnd(5) == 0 and rnd(4 * DAY) or rnd(8 * HR)) + 60
  end
  items[k] = { h = h, seen = (k % 2 == 0) and h[#h - 3] or nil, packT = (k % 3 == 0) and h[#h - 7] or nil }
end
local function same(a, b, what)
  assert(a == b, what .. ": " .. tostring(a) .. " ~= " .. tostring(b))
end
local checked = 0
for k, it in ipairs(items) do
  for _, d in ipairs({ 1, 3, 14 }) do
    local a, an = H.RecentValue(it, now, d)
    local b, bn = refRecent(it, now, d)
    same(a, b, "RecentValue " .. d); same(an, bn, "days")
  end
  same(H.FairValue(it, now), refFair(it, now), "FairValue")
  local a, b = H.LongTerm(it, now), refLong(it, now)
  same(a == nil, b == nil, "LongTerm")
  if a then
    same(a.historical, b.historical, "historical"); same(a.typicalLow, b.typicalLow, "typicalLow")
    same(a.days, b.days, "days"); same(a.market, b.market, "market")
    -- what LongTerm returned stays as it was after more calls
    local other = items[k % #items + 1]
    H.RecentValue(other, now, 60); H.LongTerm(other, now)
    same(a.historical, b.historical, "kept"); same(a.days, b.days, "kept days")
    checked = checked + 1
  end
end
assert(checked > 200)
print("ok")
