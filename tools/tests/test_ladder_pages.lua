-- Gear listings that come in page by page for a search of ours: the book is read when
-- it's complete (or at most every L.PAGE_READ_EVERY, with one read just after), not all
-- of it again on every page; the book kept is the same. Another addon's search is read
-- as before, every page.
-- From the repo root: lua5.1 tools/tests/test_ladder_pages.lua
local handlers = {}
local fi = { ahOpen = true }
function fi:On(event, fn)
  handlers[event] = handlers[event] or {}
  handlers[event][#handlers[event] + 1] = fn
end
local fired = 0
function fi:Fire(event) if event == "FI_LADDER" then fired = fired + 1 end end
function fi:Print() end
function fi:Item() return nil end
local function emit(event, ...)
  for _, fn in ipairs(handlers[event] or {}) do fn(event, ...) end
end

local now = 100
function GetTime() return now end
local timers = {}
C_Timer = { After = function(sec, fn) timers[#timers + 1] = { at = now + sec, fn = fn } end }
local function runTimers()
  local due = timers
  timers = {}
  for _, t in ipairs(due) do if t.at <= now then t.fn() else timers[#timers + 1] = t end end
end

local gear = 13040
local key = { itemID = gear, itemLevel = 56, itemSuffix = 0, battlePetSpeciesID = 0 }
local rows, PAGES, PER = {}, 20, 50
local served, reads, pagesAsked = 0, 0, 0
local inside = true -- (the next page arrives inside the request, as the game can do)
local function addPage()
  served = served + 1
  for i = 1, PER do
    rows[#rows + 1] = { buyoutAmount = 1000 + (served * PER + i) % 37 * 10, quantity = 1, containsOwnerItem = false }
  end
end
C_AuctionHouse = {
  MakeItemKey = function(id) return { itemID = id, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 } end,
  SendSearchQuery = function() end,
  GetNumItemSearchResults = function() return #rows end,
  GetItemSearchResultInfo = function(_, i) reads = reads + 1; return rows[i] end,
  HasFullItemSearchResults = function() return served >= PAGES end,
  RequestMoreItemSearchResults = function()
    pagesAsked = pagesAsked + 1
    addPage()
    if inside then emit("ITEM_SEARCH_RESULTS_ADDED", key) end
  end,
}
assert(loadfile("Ladder.lua"))("GoonbergTerminal", fi)
local L = fi.Ladder

-- the whole book as one read gives it
local function wholeBook()
  local copy = {}
  for i, r in ipairs(rows) do copy[i] = { unitPrice = math.floor(r.buyoutAmount / r.quantity), quantity = r.quantity, numOwnerItems = 0 } end
  return L.Group(copy)
end
local function sameBook(live, what)
  local levels, listed = wholeBook()
  assert(live and live.listed == listed and #live.levels == #levels, what .. ": listed " .. tostring(live and live.listed))
  for i, lv in ipairs(levels) do
    assert(live.levels[i].price == lv.price and live.levels[i].qty == lv.qty, what .. ": level " .. i)
  end
end

-- our search: twenty pages arriving inside each request
assert(L:Load(gear))
addPage()
emit("ITEM_SEARCH_RESULTS_UPDATED", key)
assert(pagesAsked == PAGES - 1, "pages asked for: " .. pagesAsked)
sameBook(L:Live(gear), "inside the request")
-- (every page read again on every page: 50 + 100 + ... + 1000 = 10,500 rows)
assert(reads <= PER + PAGES * PER, "rows read: " .. reads)

-- pages arriving later, a tenth of a second apart: read every 0.2 s at most, then whole
rows, served, reads, pagesAsked = {}, 0, 0, 0
inside = false
now = now + 60
assert(L:Load(gear))
addPage()
emit("ITEM_SEARCH_RESULTS_UPDATED", key)
local last
repeat -- (each page asked for arrives a tenth of a second later)
  now = now + 0.1
  runTimers()
  last = served >= PAGES
  emit("ITEM_SEARCH_RESULTS_ADDED", key)
until last
sameBook(L:Live(gear), "later pages")
assert(reads < 5000, "rows read: " .. reads)

-- a page that never comes: the rows already in are read just after, all the same
rows, served, reads, pagesAsked = {}, 0, 0, 0
now = now + 60
assert(L:Load(gear))
addPage()
emit("ITEM_SEARCH_RESULTS_UPDATED", key)  -- read, then asks for page 2
emit("ITEM_SEARCH_RESULTS_ADDED", key)    -- page 2 in the same moment: not read yet
assert(served == 3 and L:Live(gear).listed == PER, "listed " .. L:Live(gear).listed)
C_AuctionHouse.RequestMoreItemSearchResults = function() pagesAsked = pagesAsked + 1 end -- (lost)
now = now + 0.25
runTimers()
sameBook(L:Live(gear), "caught up after a lost page")

-- another addon's search: never followed, every page read as before
C_AuctionHouse.RequestMoreItemSearchResults = function() error("followed another addon's search") end
rows, served, reads = {}, 0, 0
now = now + L.AUTO_EVERY + 1
addPage()
emit("ITEM_SEARCH_RESULTS_UPDATED", key)
assert(L:Live(gear).listed == PER)
addPage()
emit("ITEM_SEARCH_RESULTS_ADDED", key)
sameBook(L:Live(gear), "another addon's pages")

print("ok")
