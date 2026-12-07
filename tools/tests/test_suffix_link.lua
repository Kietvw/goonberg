-- The random suffix read off an item link while scanning: the new single-pattern read
-- must give what the old field-by-field split gave, for every shape of link, and the
-- names saved for each suffix stay the same.
local fi = dofile("tools/tests/addon.lua")
fi.GetItemInfoInstant = function() return nil, nil, nil, nil, nil, 4 end
fi.History = { MarketPrice = function(flat) return flat[1] end, Depth = function(flat) return flat end }
fi.load("Suffix")
local SX = fi.Suffix

-- the old code, as it was
local function oldFromLink(link)
  if type(link) ~= "string" then return nil end
  local fields = link:match("item:([%-%d:]+)")
  if not fields then return nil end
  local i, suffix = 0, nil
  for f in (fields .. ":"):gmatch("([^:]*):") do
    i = i + 1
    if i == 7 then suffix = tonumber(f); break end
  end
  if not suffix or suffix == 0 then return nil end
  return suffix, link:match("%[(.-)%]")
end
local function oldRead(acc, names, itemID, link, unit, count)
  local suffix, name = oldFromLink(link)
  if not suffix then return end
  local byItem = acc[itemID]
  if not byItem then byItem = {}; acc[itemID] = byItem end
  local e = byItem[suffix]
  if not e then e = {}; byItem[suffix] = e end
  e[#e + 1] = unit
  e[#e + 1] = count
  if name then names[itemID .. ":" .. suffix] = name end
end

local links = {
  "|cff1eff00|Hitem:15210:0:0:0:0:0:-18:1234567:60|h[Raider's Shortsword of the Monkey]|h|r",
  "|cff1eff00|Hitem:15210:0:0:0:0:0:1018:0:60|h[Raider's Shortsword of the Owl]|h|r",
  "|cffffffff|Hitem:2589:0:0:0:0:0:0:0:60|h[Linen Cloth]|h|r",
  "|cff1eff00|Hitem:15210::::::-18:1234567:60:::::::::|h[Shortsword of the Monkey]|h|r",
  "|cff1eff00|Hitem:15210:1900:0:0:0:0:-40:99:60|h[Enchanted of the Bear]|h|r",
  "|cff0070dd|Hitem:12345:0:3456:3457:0:0:7:0|h[Gemmed of the Tiger]|h|r",
  "|cff0070dd|Hitem:12345:0:3456:3457:0:0:-7|h[No trailing fields]|h|r",
  "item:15210:0:0:0:0:0:-18",
  "item:15210:0:0:0:0:0:",
  "item:15210:0:0:0:0:0",
  "item:15210:0:0",
  "item:15210",
  "item:",
  "item:::::::",
  "item::::::::5",
  "item:1:2:3:4:5:6:7a:8",
  "item:1:2:3:4:5:6:--7:8",
  "item:1:2:3:4:5:6:7-1:8",
  "item:1:2:3:4:5:6:-0",
  "item:1:2:3:4:5:6:-",
  "item:-5:2:3:4:5:6:77",
  "item:1:2:3:4:5:6:12345678901234567890",
  "item: 1:2:3:4:5:6:7",
  "|Hitem:x|h[odd]|h then item:1:0:0:0:0:0:9|h[Second of the Fox]|h",
  "|Hitem:1:0|h[short]|h item:2:0:0:0:0:0:9|h[later]|h",
  "item:1:2:3:4:5:6:7[No closing bracket",
  "[Name first] item:1:2:3:4:5:6:-3",
  "",
  "no link at all",
}
local function same(link)
  local a1, a2 = oldFromLink(link)
  local b1, b2 = SX.FromLink(link)
  assert(a1 == b1 and a2 == b2, ("FromLink differs for %q: %s/%s against %s/%s"):format(tostring(link), tostring(a1), tostring(a2), tostring(b1), tostring(b2)))
  assert(SX.SuffixOf(link) == a1, "SuffixOf differs for " .. tostring(link))
end
for _, link in ipairs(links) do same(link) end
same(nil); same(42); same({})
assert(SX.FromLink(links[1]) == -18 and select(2, SX.FromLink(links[1])) == "Raider's Shortsword of the Monkey")

-- random links built from the characters that matter
math.randomseed(7)
local chars = { "0", "1", "9", "-", ":", ":", ":", "|", "h", "[", "]", "x", "" }
for _ = 1, 20000 do
  local parts = { ({ "item:", "|Hitem:", "xitem:", "" })[math.random(4)] }
  for _ = 1, math.random(0, 30) do parts[#parts + 1] = chars[math.random(#chars)] end
  if math.random(3) == 1 then parts[#parts + 1] = "item:" .. math.random(0, 99999) .. ":0:0:0:0:0:" .. math.random(-200, 200) end
  if math.random(2) == 1 then parts[#parts + 1] = "|h[Thing of " .. math.random(9) .. "]|h" end
  same(table.concat(parts))
end

-- Reading a scan's gear: the same listings, and the same name saved for each suffix
local acc1, names1, acc2, names2 = {}, {}, {}, {}
local auctions = {}
for i = 1, 500 do
  local id = 15000 + i % 7
  local suffix = (i % 5) - 2
  auctions[#auctions + 1] = { id, ("|Hitem:%d:0:0:0:0:0:%d:%d|h[Item %d of %d]|h"):format(id, suffix, i, id, suffix), 100 + i, 1 + i % 3 }
end
auctions[#auctions + 1] = { 15001, "|Hitem:15001:0:0:0:0:0:-1:5|h|h", 50, 1 } -- (a link without its name)
for _, a in ipairs(auctions) do
  oldRead(acc1, names1, a[1], a[2], a[3], a[4])
  SX.Read(acc2, names2, a[1], a[2], a[3], a[4])
end
for id, bySuffix in pairs(acc1) do
  for suffix, e in pairs(bySuffix) do
    local e2 = acc2[id][suffix]
    assert(#e2 == #e)
    for k = 1, #e do assert(e[k] == e2[k]) end
    assert(names2[id][suffix] == names1[id .. ":" .. suffix], "a suffix's name differs")
  end
end
for id, bySuffix in pairs(acc2) do for suffix in pairs(bySuffix) do assert(acc1[id][suffix]) end end
-- and saved with it
local realm = { items = {} }
for id, bySuffix in pairs(acc2) do SX:SaveItem(realm, id, bySuffix, names2, 1700000000, true) end
for id, bySuffix in pairs(acc1) do
  for suffix in pairs(bySuffix) do assert(realm.sfx[id][suffix].n == names1[id .. ":" .. suffix]) end
end
print("ok")
