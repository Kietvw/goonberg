-- Income's day numbers come from the local date itself. They must stay what they were
-- (local noon's UTC day) from UTC-11 to UTC+12, so the gold already filed by day keeps
-- its days; east of that (summer time in New Zealand) two days got one number.
-- Run with TZ=UTC: the test plays each time zone through date and time.
local events = {}
local fi = { db = {}, settings = {}, Tr = function(s) return s end, Coins = tostring, Print = function() end }
function fi:Market() return {} end
function fi:Me() return "Tester" end
function fi:On(event, fn) events[event] = events[event] or {}; table.insert(events[event], fn) end
function fi:Fire() end
local offset = 0
-- luacheck: push ignore 111 121 122
date = function(fmt, t)
  if fmt == "*t" then return os.date("!*t", (t or os.time()) + offset) end
  return os.date("!" .. fmt, (t or os.time()) + offset)
end
time = function(tbl)
  if not tbl then return os.time() end
  local copy = {}
  for k, v in pairs(tbl) do copy[k] = v end
  copy.isdst = false
  return os.time(copy) - offset -- (os.time reads it as UTC: TZ=UTC)
end
UIParent = {}
CreateFrame = function()
  local f = {}
  return setmetatable(f, { __index = function() return function() return f end end })
end
-- luacheck: pop
assert(os.time({ year = 1970, month = 1, day = 2, hour = 0 }) == 86400, "run with TZ=UTC")
assert(loadfile("Books.lua"))("GT", fi)
local B = fi.Books
local DAY = 86400
-- the day number as it was worked out before
local function oldDay(t)
  local d = date("*t", t)
  return math.floor((time({ year = d.year, month = d.month, day = d.day, hour = 12 }) + 0) / DAY)
end

local start = os.time({ year = 2023, month = 12, day = 25, hour = 0 })
for hours = -11, 12 do
  offset = hours * 3600
  for t = start, start + 800 * DAY, 3 * 3600 + 17 do
    local a, b = oldDay(t), B.LocalDay(t)
    assert(a == b, ("UTC%+d at %d: day %d, was %d"):format(hours, t, b, a))
  end
end
-- half-hour zones too (India, Newfoundland, Chatham)
for _, minutes in ipairs({ 330, 345, -210, 570 }) do
  offset = minutes * 60
  for t = start, start + 100 * DAY, 3 * 3600 + 17 do assert(oldDay(t) == B.LocalDay(t)) end
end

-- New Zealand going to summer time (UTC+12 to UTC+13 at 2:00 local on Sep 29, 2024):
-- the day before and the day of the change got one number
local switch = os.time({ year = 2024, month = 9, day = 28, hour = 14 }) -- (2:00 local, in UTC)
local function nz(t) return t >= switch and 13 * 3600 or 12 * 3600 end
local plainDate, plainTime = date, time
date = function(fmt, t) offset = nz(t); return plainDate(fmt, t) end -- luacheck: ignore 121
time = function(tbl) -- luacheck: ignore 121
  offset = 12 * 3600
  local guess = plainTime(tbl)
  offset = nz(guess)
  return plainTime(tbl)
end
local before = B.LocalDay(switch - 6 * 3600)
local after = B.LocalDay(switch + 6 * 3600)
assert(after == before + 1, "the day summer time starts had the day before's number")
date, time = plainDate, plainTime -- luacheck: ignore 121

-- UTC+13: consecutive dates have consecutive numbers, and each number's date is its own
offset = 13 * 3600
local prev
for t = start, start + 60 * DAY, 3600 do
  local day = B.LocalDay(t)
  local d = date("*t", t)
  local y, m, dd = B.DayDate(day)
  assert(y == d.year and m == d.month and dd == d.day, "a day number's date isn't its own")
  if prev then assert(day == prev or day == prev + 1) end
  prev = day
end
-- the dates of a range of day numbers round-trip
for day = 0, 30000, 7 do
  local y, m, d = B.DayDate(day)
  offset = 0
  assert(os.date("!%Y-%m-%d", day * DAY) == ("%04d-%02d-%02d"):format(y, m, d))
end
print("ok")
