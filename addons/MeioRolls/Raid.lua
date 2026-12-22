-- Raid loot survives a reload, including the last boss and unmatched wins.
local _, ns = ...

local GAP = 4 * 3600
local RECEIPT = 120
local MAX_NIGHTS, MAX_LOOT, MAX_TOTAL = 30, 300, 1500

local function Secret(v)
    return issecretvalue and issecretvalue(v)
end

function ns.RaidZone()
    local name, kind = GetInstanceInfo()
    if Secret(kind) or Secret(name) then return end
    if kind == "raid" and name and name ~= "" then return name end
end

local function Trim(current)
    local raids = ns.db.raids
    -- a night of kills alone shows nowhere, so it may not push out one with loot
    for i = #raids, 1, -1 do
        if raids[i] ~= current and #raids[i].loot == 0 then table.remove(raids, i) end
    end
    local limit = MAX_NIGHTS + (#current.loot == 0 and 1 or 0)
    while #current.loot > MAX_LOOT do table.remove(current.loot, 1) end
    local total = 0
    for _, night in ipairs(raids) do total = total + #night.loot end
    while #raids > limit or total > MAX_TOTAL do
        local old = table.remove(raids, raids[1] == current and 2 or 1)
        total = total - #old.loot
    end
end

local function Night(zone, now)
    local raids, char = ns.db.raids, ns.MeKey()
    for i = #raids, 1, -1 do
        local night = raids[i]
        if night.char == char and night.zone == zone and now - night.last <= GAP then
            -- back from another raid: the list stays in order of last use
            table.remove(raids, i)
            raids[#raids + 1] = night
            return night
        end
    end
    local night = { zone = zone, char = char, start = now, last = now,
        bosses = {}, loot = {} }
    raids[#raids + 1] = night
    return night
end

-- The two events can arrive in either order, even across a reload.
local function AddBoss(night, kill)
    local bosses = night.bosses
    for i = #bosses, 1, -1 do
        if kill.at - bosses[i].at > 30 then break end
        if bosses[i].id == kill.id then return end
    end
    bosses[#bosses + 1] = { id = kill.id, name = kill.name, at = kill.at }
end

-- kept with the log off too, so switching it on after a kill still names the boss
local lastKill

local f = CreateFrame("Frame")
f:RegisterEvent("ENCOUNTER_END")
f:RegisterEvent("BOSS_KILL")
f:SetScript("OnEvent", function(_, event, id, name, _, _, success)
    if not ns.db then return end
    if Secret(event) or Secret(id) or Secret(name) or Secret(success) then return end
    if event == "ENCOUNTER_END" and success ~= 1 then return end
    if not id or not name or name == "" then return end
    local zone = ns.RaidZone()
    if not zone then return end
    local now = time()
    lastKill = { id = id, name = name, at = now, zone = zone }
    if not ns.db.raidlog then return end
    local night = Night(zone, now)
    AddBoss(night, lastKill)
    night.last = now
    Trim(night)
    ns.RefreshHistory()
end)

local function Quality(link, itemID)
    local quality = tonumber(link:match("|cnIQ(%d):"))
    if not quality and C_Item and C_Item.GetItemQualityByID then
        quality = C_Item.GetItemQualityByID(itemID)
    end
    return not Secret(quality) and quality or nil
end

-- the master looter only hands out items at or above the group's threshold
local function Method(quality)
    local threshold = GetLootThreshold and GetLootThreshold()
    if quality and threshold and not Secret(threshold) and quality < threshold then
        return "loot"
    end
    local master = Enum and Enum.LootMethod and Enum.LootMethod.Masterlooter
    if master and C_PartyInfo and C_PartyInfo.GetLootMethod then
        local method = C_PartyInfo.GetLootMethod()
        if not Secret(method) and method == master then return "ml" end
    end
    return "loot"
end

-- A plain "won" line may give a history id without saying how they rolled.
local function Rolled(e)
    return e.id or (e.how ~= "ml" and e.how ~= "loot")
end

function ns.RecordRaidLoot(zone, p, winner)
    if not p or not p.name or p.name == "" then return end
    local itemID = ns.ItemID(p.item)
    if not itemID then return end
    local quality = Quality(p.item, itemID)
    if quality and quality < 3 then return end
    local now = time()
    local night = Night(zone, now)
    if lastKill and lastKill.zone == zone and now - lastKill.at <= GAP then
        local newest = night.bosses[#night.bosses]
        if not newest or lastKill.at > newest.at then AddBoss(night, lastKill) end
    end
    local loot = night.loot
    local entry
    if winner then
        for i = #loot, 1, -1 do
            local e = loot[i]
            if e.itemID == itemID then
                if p.id and e.id == p.id then return end
                if not entry and e.who == p.name and not Rolled(e)
                    and now - e.at <= 15 then
                    entry = e
                end
            end
        end
    else
        -- Two identical wins can be waiting for their receipts. Match in order. With full
        -- bags the item is picked up much later: still that win until another boss dies.
        for _, e in ipairs(loot) do
            if not e.got and e.itemID == itemID and e.who == p.name
                and Rolled(e)
                and (now - e.at <= RECEIPT or e.boss == #night.bosses) then
                entry = e
                break
            end
        end
    end
    if not entry then
        entry = { item = p.item, itemID = itemID, who = p.name, at = now,
            boss = #night.bosses }
        loot[#loot + 1] = entry
        Trim(night)
    end
    night.last = now
    if winner then
        entry.how = ns.ORDER[winner.choice] and winner.choice ~= "pass"
            and winner.choice or "loot"
        entry.id, entry.roll = p.id, winner.roll
    else
        entry.how = entry.how or Method(quality)
        entry.got = true
        entry.n = p.count > 1 and p.count or nil
    end
    return true
end

function ns.ClearRaids()
    local raids = ns.db.raids
    for i = #raids, 1, -1 do
        if ns.Mine(raids[i]) then table.remove(raids, i) end
    end
end

function ns.RaidNights()
    local nights, char = {}, ns.MeKey()
    for _, night in ipairs(ns.db.raids) do
        if night.char == char and #night.loot > 0 then nights[#nights + 1] = night end
    end
    return nights
end

-- Include the other rollers when checking for namesakes in this night's loot.
function ns.RaidDetails(night)
    local names, ids, drops = {}, {}, {}
    local function Remember(key)
        local short = key:match("^[^%-]+")
        if names[short] == nil then names[short] = key
        elseif names[short] ~= key then names[short] = false end
    end
    for _, e in ipairs(night.loot) do
        Remember(e.who)
        if e.id then
            ids[e.id] = ids[e.id] or {}
            ids[e.id][e.itemID] = e
        end
    end
    for _, d in ipairs(ns.db.drops) do
        local e = ids[d.id] and ids[d.id][d.itemID]
        if e and d.char == night.char then
            drops[e] = d
            for key in pairs(d.players) do Remember(key) end
        end
    end
    local function Name(key, copy)
        if not copy and key == ns.Me() then return "You" end
        local short = key:match("^[^%-]+")
        return names[short] == false and key or short
    end
    return Name, drops
end

local function Boss(night, e)
    local boss = night.bosses[e.boss]
    return boss and "After " .. boss.name or "Before the first boss seen"
end

local function Stack(e) return e.n and " x" .. e.n or "" end

function ns.RaidRow(night, e, name)
    local who = name(e.who)
    local headline
    if Rolled(e) then
        headline = ns.WinLine(who, e.how, e.roll)
    elseif e.how == "ml" then
        headline = who .. " got it by master loot"
    else
        headline = who .. " looted it"
    end
    return e.item .. Stack(e), headline, Boss(night, e) .. ", " .. date("%H:%M", e.at)
end

function ns.RaidText(night)
    local name = ns.RaidDetails(night)
    local lines = { night.zone .. ", " .. date("%d %b %Y %H:%M", night.start) }
    local boss
    for _, e in ipairs(night.loot) do
        if e.boss ~= boss then
            lines[#lines + 1] = Boss(night, e)
            boss = e.boss
        end
        local item = e.item:match("%[(.-)%]") or ("Item " .. e.itemID)
        local how = e.how == "ml" and "master loot" or "loot"
        if Rolled(e) then
            how = (ns.LABEL[e.how] or "roll") .. (e.roll and " " .. e.roll or "")
        end
        lines[#lines + 1] = ("- %s%s: %s (%s)"):format(item, Stack(e), name(e.who, true),
            how)
    end
    return table.concat(lines, "\n")
end
