-- Need verdicts (off by default, /notes events on): a Need on gear the roller's class can't
-- use or that is no better than what they wear, a player leaving your group inside a
-- dungeon, and a group vote kick. Kept on the player (p.events, newest 5); the roll history
-- is read once for needs from before. Shown beside the roll window and on the live board as
-- a muted hint, red once the record shows a pattern. Private: nothing is sent.
local _, R = ...
local ns = R.N

local KEEP = 5
local GEAR_FRESH = 1800 -- inspect data this old no longer says what they wear
local SAME_DROP = 600 -- a history drop and a live event this close are the same need

local ARMOUR, WEAPON = 4, 2

-- Forever includes one-handed axes for Rogues and polearms for Druids.
-- Plate and mail at 40 and "should wear the top armour" are left out: players disagree.
local A = { cloth = 1, leather = 2, mail = 3, plate = 4, shield = 6, libram = 7, idol = 8,
    totem = 9 }
local W = { axe = 0, axe2 = 1, bow = 2, gun = 3, mace = 4, mace2 = 5, polearm = 6, sword = 7,
    sword2 = 8, staff = 10, fist = 13, dagger = 15, thrown = 16, crossbow = 18, wand = 19 }

local function Set(list, names)
    local s = {}
    for _, n in ipairs(names) do s[list[n]] = true end
    return s
end

local CAN = {
    WARRIOR = { Set(A, { "cloth", "leather", "mail", "plate", "shield" }),
        Set(W, { "axe", "axe2", "bow", "gun", "mace", "mace2", "polearm", "sword", "sword2",
            "staff", "fist", "dagger", "thrown", "crossbow" }) },
    PALADIN = { Set(A, { "cloth", "leather", "mail", "plate", "shield", "libram" }),
        Set(W, { "axe", "axe2", "mace", "mace2", "sword", "sword2", "polearm" }) },
    HUNTER = { Set(A, { "cloth", "leather", "mail" }),
        Set(W, { "axe", "axe2", "sword", "sword2", "polearm", "staff", "fist", "dagger", "bow",
            "gun", "crossbow", "thrown" }) },
    ROGUE = { Set(A, { "cloth", "leather" }),
        Set(W, { "axe", "dagger", "sword", "mace", "fist", "bow", "gun", "crossbow", "thrown" }) },
    PRIEST = { Set(A, { "cloth" }), Set(W, { "mace", "staff", "dagger", "wand" }) },
    SHAMAN = { Set(A, { "cloth", "leather", "mail", "shield", "totem" }),
        Set(W, { "axe", "axe2", "mace", "mace2", "staff", "fist", "dagger" }) },
    MAGE = { Set(A, { "cloth" }), Set(W, { "sword", "staff", "dagger", "wand" }) },
    WARLOCK = { Set(A, { "cloth" }), Set(W, { "sword", "staff", "dagger", "wand" }) },
    DRUID = { Set(A, { "cloth", "leather", "idol" }),
        Set(W, { "mace", "mace2", "polearm", "staff", "fist", "dagger" }) },
}
-- only these can be "can't use": anything else (fishing poles, misc, new kinds) never is
local JUDGED = { [ARMOUR] = {}, [WEAPON] = {} }
for _, v in pairs(A) do JUDGED[ARMOUR][v] = true end
JUDGED[ARMOUR][A.cloth] = nil
for _, v in pairs(W) do JUDGED[WEAPON][v] = true end

-- slots worth comparing by item level (trinkets and weapons: effects and specs, not level)
local SLOTS = { INVTYPE_HEAD = { 1 }, INVTYPE_NECK = { 2 }, INVTYPE_SHOULDER = { 3 },
    INVTYPE_CHEST = { 5 }, INVTYPE_ROBE = { 5 }, INVTYPE_WAIST = { 6 }, INVTYPE_LEGS = { 7 },
    INVTYPE_FEET = { 8 }, INVTYPE_WRIST = { 9 }, INVTYPE_HAND = { 10 },
    INVTYPE_FINGER = { 11, 12 }, INVTYPE_CLOAK = { 15 } }

local function ClassName(class)
    local names = LOCALIZED_CLASS_NAMES_MALE
    return names and names[class] or class:sub(1, 1) .. class:sub(2):lower()
end

local function Zone()
    local name, kind = GetInstanceInfo()
    if ns.Plain(kind) and kind ~= "none" and ns.Plain(name) and name ~= "" then return name end
    local z = GetRealZoneText and GetRealZoneText()
    return ns.Plain(z) and z ~= "" and z or nil
end

------------------------------------------------------------------------------- who wears what

local function GroupUnit(key)
    local units = { "target", "focus", "mouseover" }
    if IsInRaid and IsInRaid() then
        for i = 1, GetNumGroupMembers() do units[#units + 1] = "raid" .. i end
    else
        for i = 1, 4 do units[#units + 1] = "party" .. i end
    end
    for _, unit in ipairs(units) do
        if ns.UnitKey(unit) == key then return unit end
    end
end

local function ClassOf(key)
    local unit = GroupUnit(key)
    if unit then
        local _, class = UnitClass(unit)
        if ns.Plain(class) then return class end
    end
    local p = ns.Get(key)
    return p and p.class
end

local function Level(link)
    if not link then return end
    local ok, lvl = pcall(C_Item.GetDetailedItemLevelInfo, link)
    return ok and ns.Plain(lvl) and lvl > 0 and lvl or nil
end

-- item levels per slot from the last inspect of a group member (Blizzard's inspect window
-- or any addon asking): this session only, never asked for by us
local gear = {}

function ns.OnInspect(guid)
    if not ns.Plain(guid) then return end
    for _, unit in ipairs({ "target", "mouseover", "party1", "party2", "party3", "party4" }) do
        local g = UnitGUID(unit)
        if ns.Plain(g) and g == guid then
            local key = ns.UnitKey(unit)
            if not key then return end
            local worn = { at = GetTime() }
            for _, slots in pairs(SLOTS) do
                for _, slot in ipairs(slots) do
                    worn[slot] = Level(GetInventoryItemLink(unit, slot))
                end
            end
            gear[key] = worn
            return
        end
    end
end

local function Wears(key, equipLoc)
    local worn, slots = gear[key], SLOTS[equipLoc]
    if not (worn and slots and GetTime() - worn.at <= GEAR_FRESH) then return end
    local low
    for _, slot in ipairs(slots) do
        if not worn[slot] then return end
        low = math.min(low or worn[slot], worn[slot])
    end
    return low
end

------------------------------------------------------------------------------- the need flag

-- false when the class can't use this armour or weapon kind, else true (not judged too)
local function CanUse(class, classID, subID)
    local can, judged = CAN[class], JUDGED[classID]
    if not (can and judged and judged[subID]) then return true end
    return (classID == ARMOUR and can[1] or can[2])[subID] or false
end

local function Info(link)
    local ok, _, _, sub, equipLoc, _, classID, subID = pcall(C_Item.GetItemInfoInstant, link)
    if ok and classID then return classID, subID, (sub or "that"):lower(), equipLoc end
end

-- Ignore old proficiency warnings without deleting the original notes.
function ns.ObsoleteNeed(ev)
    if not (ev.item and ev.why) then return false end
    -- the class is in the text: the record itself may not hold one
    local function By(class)
        return ev.why:find("a " .. ClassName(class) .. " can't use ", 1, true) ~= nil
    end
    local classID, subID = Info(ev.item)
    return classID == WEAPON and (subID == W.axe and By("ROGUE")
        or subID == W.polearm and By("DRUID"))
end

-- why a Need by this player on this item is out of line, or nil: "a Mage can't use plate",
-- "already wears item level 30 there"; then the short form for the roll rows
local function Why(key, link, class)
    local classID, subID, sub, equipLoc = Info(link)
    if not classID then return end
    class = class or ClassOf(key)
    if class and not CanUse(class, classID, subID) then
        return ("a %s can't use %s"):format(ClassName(class), sub), "can't use " .. sub
    end
    local worn, lvl = Wears(key, equipLoc), Level(link)
    if worn and lvl and worn >= lvl then
        return ("already wears item level %d there"):format(worn), "wears better"
    end
end

------------------------------------------------------------------------------- records

local function Add(key, ev)
    local p = ns.Record(key)
    if not p then return end
    p.events = p.events or {}
    table.insert(p.events, ev)
    table.sort(p.events, function(a, b) return (a.at or 0) < (b.at or 0) end)
    while #p.events > KEEP do table.remove(p.events, 1) end
    ns.Refresh()
    return ev
end

local function Named(link) return link and link:match("%[(.-)%]") or link or "?" end

-- tooltip and window words for one event
function ns.EventLine(ev)
    local zone = ev.zone and " in " .. ev.zone or ""
    if ev.kind == "ninja" then
        return "Needed " .. Named(ev.item) .. " (" .. (ev.why or "?") .. ")"
            .. (ev.won and " and won it" or "") .. ", " .. ns.Ago(ev.at)
    elseif ev.kind == "votekick" then
        return "Vote-kicked from your group" .. zone .. (ev.why and ' ("' .. ev.why .. '")'
            or "") .. ", " .. ns.Ago(ev.at)
    elseif ev.kind == "left" then
        return "Left your group" .. zone .. ", " .. ns.Ago(ev.at)
    end
end

-- each roll line about a player in a drop (Core: choice known from this or an earlier line)
function ns.OnRollEvent(d, key, choice, item, won)
    if key == ns.Key(ns.Me()) then return end
    d.flags = d.flags or {}
    local ev = d.flags[key]
    if not ev and choice == "need" then
        local why = Why(key, item)
        if why then
            ev = Add(key, { kind = "ninja", item = item, why = why, zone = Zone(), at = time(),
                by = ns.Me() })
            d.flags[key] = ev or false
        else
            d.flags[key] = false
        end
    end
    if ev and won then ev.won = true end
end

-- the drop is over: one line per flagged need
function ns.OnDropDone(d)
    for key, ev in pairs(d.flags or {}) do
        if ev then
            ns.Say(ns.Display(key) .. " needed " .. (ev.item or "?") .. " (" .. ev.why .. ")"
                .. (ev.won and " and won" or "") .. ". Noted.")
        end
    end
    d.flags = nil
end

------------------------------------------------------------------------------- system lines

-- "%s leaves the party." -> "^(.+) leaves the party%.$"
local function Pattern(fmt)
    if type(fmt) ~= "string" then return end
    local s = fmt:gsub("%%%d*%$?s", "\1"):gsub("[%(%)%.%+%-%*%?%[%]%^%$%%]", "%%%0")
    return "^" .. s:gsub("\1", "(.+)") .. "$"
end

-- a name, or the name inside a player link
local function Unlinked(name)
    return name:match("|h%[?(.-)%]?|h") or name
end

local LEFT, VOTED
local boot -- the running vote kick: { key, why }

function ns.OnBootProposal()
    if not GetLFGBootProposal then return end
    local inProgress, _, _, target, _, _, _, reason = GetLFGBootProposal()
    if inProgress and ns.Plain(target) then
        boot = { key = ns.Key(target), why = ns.Plain(reason) and reason ~= "" and reason or nil }
    end
end

local function DungeonGroup()
    local inside, kind = IsInInstance()
    return ns.Plain(inside) and inside and (kind == "party" or kind == "raid")
end

function ns.OnEventSystem(msg)
    if not LEFT then
        LEFT = {}
        for _, fmt in pairs({ ERR_LEFT_GROUP_S, ERR_RAID_MEMBER_REMOVED_S }) do
            LEFT[#LEFT + 1] = Pattern(fmt)
        end
    end
    VOTED = VOTED or Pattern(ERR_PARTY_LFG_BOOT_VOTE_SUCCEEDED)
    local me = ns.Key(ns.Me())
    local name = VOTED and msg:match(VOTED)
    if name then
        local key = ns.Key(Unlinked(name))
        if not key or key == me then return end
        local p = ns.Record(key)
        -- the kicked player's own "leaves the party" line is the vote, not a choice
        for i = #(p.events or {}), 1, -1 do
            local ev = p.events[i]
            if ev.kind == "left" and time() - ev.at < 30 then table.remove(p.events, i) end
        end
        local why = boot and boot.key == key and boot.why or nil
        boot = nil
        Add(key, { kind = "votekick", why = why, zone = Zone(), at = time(), by = ns.Me() })
        ns.Say(ns.Display(key) .. " was vote-kicked from your group. Noted.")
        return
    end
    if not DungeonGroup() then return end
    for _, pattern in ipairs(LEFT) do
        name = msg:match(pattern)
        if name then
            local key = ns.Key(Unlinked(name))
            if not key or key == me then return end
            local p = ns.Get(key)
            local last = p and p.events and p.events[#p.events]
            if last and last.kind == "votekick" and time() - last.at < 30 then return end
            Add(key, { kind = "left", zone = Zone(), at = time(), by = ns.Me() })
            return
        end
    end
end

------------------------------------------------------------------------------- MeioRolls

-- needs in MeioRolls' history (any character on the account) by players whose class we
-- know; silent, once per drop
function ns.ReadRollsHistory()
    local rolls = MeioRollsDB
    if not (ns.db.events and type(rolls) == "table" and type(rolls.drops) == "table") then
        return 0
    end
    local since, found = ns.db.rollsRead or 0, 0
    for _, d in ipairs(rolls.drops) do
        if (d.at or 0) > since and d.item and d.players then
            for name, pl in pairs(d.players) do
                local key = ns.Key(name)
                local p = pl.choice == "need" and key and ns.Get(key)
                local why = p and p.class and key ~= ns.Key(ns.Me())
                    and (Why(key, d.item, p.class))
                -- only "can't use": what they wore then is not known
                if why and not why:find("^already") then
                    local seen
                    for _, ev in ipairs(p.events or {}) do
                        if ev.kind == "ninja" and ev.item == d.item
                            and math.abs((ev.at or 0) - d.at) < SAME_DROP then seen = true end
                    end
                    if not seen then
                        Add(key, { kind = "ninja", item = d.item, why = why, zone = d.zone,
                            at = d.at, by = d.char and d.char:match("^[^%-]+"),
                            won = d.winner == name or nil })
                        found = found + 1
                    end
                end
            end
            ns.db.rollsRead = math.max(ns.db.rollsRead or 0, d.at)
        end
    end
    return found
end

-- turned on or off (slash or Settings): history needs now, and the window's Flagged filter
function ns.EventsChanged(say)
    local found = ns.ReadRollsHistory()
    if say and found > 0 then
        ns.Say(("%d need%s on gear they can't use, from your roll history. Noted.")
            :format(found, found == 1 and "" or "s"))
    end
    ns.Refresh()
end

------------------------------------------------------------------------------- verdicts

-- a hint the first time, a pattern once their record holds two or more
function ns.Pattern(p)
    local _, n = ns.LastEvent(p, "ninja")
    return n >= 2
end

-- beside the roll window and on the live board: the short verdict on a Need, and whether
-- their record makes it a pattern; nil when verdicts are off or the Need looks fine
function ns.Verdict(name, link)
    if not (ns.db and ns.db.events and not ns.inert and ns.Plain(name) and ns.Plain(link)) then
        return
    end
    local key = ns.Key(name)
    if not key or key == ns.Key(ns.Me()) then return end
    local _, short = Why(key, link)
    if short then return short, ns.Pattern(ns.Get(key)) end
end

-- your own roll window: "You can't use mail - a Hunter here can" or "You wear item
-- level 30 there"; nil when nothing speaks against a Need. Works without verdicts on.
function ns.SelfCheck(link)
    local classID, subID, sub, equipLoc = Info(link)
    if not classID then return end
    local _, class = UnitClass("player")
    if class and not CanUse(class, classID, subID) then
        local s = "You can't use " .. sub
        local raid = IsInRaid and IsInRaid()
        for i = 1, raid and GetNumGroupMembers() or 4 do
            local _, c = UnitClass(raid and "raid" .. i or "party" .. i)
            if c and canaccessvalue(c) and c ~= class and CanUse(c, classID, subID) then
                return s .. " - a " .. ClassName(c) .. " here can"
            end
        end
        return s
    end
    local slots, lvl = SLOTS[equipLoc], Level(link)
    if not (slots and lvl) then return end
    local low
    for _, slot in ipairs(slots) do
        local worn = Level(GetInventoryItemLink("player", slot))
        if not worn then return end
        low = math.min(low or worn, worn)
    end
    if low >= lvl then return ("You wear item level %d there"):format(low) end
end

-- for Really.lua (the drops that went to the wrong class)
function ns.KnownClass(class) return CAN[class] ~= nil end
ns.CanUse, ns.ItemKind, ns.ClassName, ns.ClassOf = CanUse, Info, ClassName, ClassOf

local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
f:RegisterEvent("INSPECT_READY")
f:RegisterEvent("LFG_BOOT_PROPOSAL_UPDATE")
f:SetScript("OnEvent", function(_, event, arg1)
    if not (ns.db and ns.db.events) or ns.inert then return end
    if event == "PLAYER_LOGIN" then
        ns.ReadRollsHistory()
    elseif event == "INSPECT_READY" then
        ns.OnInspect(arg1)
    elseif event == "LFG_BOOT_PROPOSAL_UPDATE" then
        ns.OnBootProposal()
    end
end)
