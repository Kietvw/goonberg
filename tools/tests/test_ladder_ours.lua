-- Gear listings: our own searches stay marked ours when the game answers inside the
-- call, another addon's refresh is noticed, and a market that sold out empties the book.
-- From the repo root: lua5.1 tools/tests/test_ladder_ours.lua
local handlers = {}
local fi = { ahOpen = true }
function fi:On(event, fn)
  handlers[event] = handlers[event] or {}
  handlers[event][#handlers[event] + 1] = fn
end
function fi:Fire() end
function fi:Print() end
function fi:Item() return nil end

local function emit(event, ...)
  for _, fn in ipairs(handlers[event] or {}) do fn(event, ...) end
end

local now = 100
function GetTime() return now end
C_Timer = { After = function() end }
-- like the game's: the hook runs after the call returns, before the caller goes on
function hooksecurefunc(t, name, fn)
  local orig = t[name]
  t[name] = function(...)
    local a, b = orig(...)
    fn(...)
    return a, b
  end
end

local gear = 13040
local rows = { { buyoutAmount = 1000, quantity = 1 }, { buyoutAmount = 2000, quantity = 1 } }
local full, cached = false, true
local queries, pages, refreshes = 0, 0, 0
local key56 = { itemID = gear, itemLevel = 56, itemSuffix = 0, battlePetSpeciesID = 0 }

C_AuctionHouse = {
  MakeItemKey = function(id) return { itemID = id, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 } end,
  -- the game answers before the call returns
  SendSearchQuery = function()
    queries = queries + 1
    emit("ITEM_SEARCH_RESULTS_UPDATED", key56)
  end,
  RequestMoreItemSearchResults = function()
    pages = pages + 1
    full = true
    emit("ITEM_SEARCH_RESULTS_ADDED", key56)
  end,
  RefreshItemSearchResults = function() refreshes = refreshes + 1 end,
  RefreshCommoditySearchResults = function() end,
  HasSearchResults = function() return cached end,
  HasFullItemSearchResults = function() return full end,
  GetNumItemSearchResults = function() return #rows end,
  GetItemSearchResultInfo = function(_, i) return rows[i] end,
}

assert(loadfile("Ladder.lua"))("GoonbergTerminal", fi)
local ladder = fi.Ladder

-- Our search, answered inside the call, with a second page asked for inside the answer:
-- none of it may look like another addon's search.
cached = false
assert(ladder:Load(gear, true), "first load")
assert(queries == 1 and pages == 1, "one search, one more page")
assert(ladder:Live(gear).listed == 2)
assert(ladder.ours == false, "ours left set")
assert(ladder.othersAt == nil, "our own search was noted as another addon's")

-- Another addon refreshing an item search is noticed, like its other searches.
C_AuctionHouse.RefreshItemSearchResults(key56)
assert(ladder.othersAt == now, "another addon's item refresh went unnoticed")
assert(refreshes == 1)

-- It sells out, and the game has dropped the search. The first empty answer is checked
-- with one more search; empty again is a market with nothing listed.
now = now + 60
rows, full = {}, true
queries = 0
assert(ladder:Load(gear, true), "load after selling out")
assert(queries == 2, "one search and one to check it, got " .. queries)
local book = ladder:Live(gear)
assert(book and book.listed == 0, "the sold-out book was never emptied")
assert(ladder.othersAt == now - 60, "checking our own empty answer was noted as another addon's")

-- A refresh that answers empty is still never taken at its word.
now = now + 60
rows = { { buyoutAmount = 500, quantity = 1 } }
C_AuctionHouse.SendSearchQuery = function() queries = queries + 1 end
emit("ITEM_SEARCH_RESULTS_UPDATED", key56)
assert(ladder:Live(gear).listed == 1)
cached = true
C_AuctionHouse.RefreshItemSearchResults = function()
  rows = {}
  emit("ITEM_SEARCH_RESULTS_UPDATED", key56)
end
now = now + 60
queries = 0
assert(ladder:Load(gear, true))
assert(ladder.live[gear].listed == 1, "an empty refresh emptied the book")
assert(queries == 1, "the empty refresh was not checked with a search")

print("ok")
