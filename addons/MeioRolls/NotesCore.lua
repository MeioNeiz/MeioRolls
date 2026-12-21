-- The player record (was Meio Notes, now part of MeioRolls): private notes on the players you
-- group with, shared by every character on the account. Your note and thumbs up or down,
-- plus what it saw: how often they needed on rolls with you, what they won, Need verdicts
-- (NotesEvents.lua), and whether they removed you from the group (and how soon after your
-- Ritual of Summoning). Shown on their tooltip, when they join your group, invite you or
-- list in the group finder. Nothing is sent to anyone.
local _, R = ...
R.N = R.N or {}
local ns = R.N
ns.R = R
ns.ParseLoot = R.ParseLoot

local SUMMON = 698 -- Ritual of Summoning
local SUMMON_WINDOW = 300 -- a kick this many seconds after your summon is "after your summon"
local KEEP_WINS, KEEP_KICKS = 5, 5
local KEEP_PLAIN = 1500 -- players we only grouped with (no note, thumb, rolls or kick)
local NEED_SEEN, NEED_SHARE = 5, 0.6 -- "needs a lot": at least this many rolls, this share

local DEFAULTS = { tooltip = true, join = true, invite = true, rolls = true, kicks = true,
    met = true, events = false, doors = false }

local db

local Say = R.Say
ns.Say = Say

local function Plain(v) return v ~= nil and not (issecretvalue and issecretvalue(v)) end
ns.Plain = Plain

-- a yes/no unit answer, nil when the game keeps it secret
function ns.Ask(fn, ...)
    local ok, v = pcall(fn, ...)
    if ok and Plain(v) then return v end
end

------------------------------------------------------------------------------- names

local myRealm
local function MyRealm()
    if not myRealm then
        local r = GetNormalizedRealmName and GetNormalizedRealmName()
        if not r or r == "" then r = (GetRealmName and GetRealmName() or ""):gsub("[%s%-]", "") end
        if r == "" then return "" end
        myRealm = r
    end
    return myRealm
end

function ns.Me() return UnitName("player") end

-- "Name-Realm" for any name we get: chat gives "Name" (our realm) or "Name-Realm", and
-- Forever's loot lines "Name Realm" (a space)
function ns.Key(name, realm)
    if not Plain(name) or name == "" then return end
    local n, r = name:match("^(%S+) (.+)$")
    if n then name, realm = n, r:gsub("[%s%-]", "") end
    if name:find("-", 1, true) then return name end
    if not Plain(realm) or realm == "" then realm = MyRealm() end
    return name .. "-" .. realm
end

function ns.UnitKey(unit)
    if not (Plain(unit) and UnitExists(unit) and UnitIsPlayer(unit)) then return end
    local name, realm = UnitName(unit)
    return ns.Key(name, realm)
end

-- our realm's players without "-Realm", as the game shows them
function ns.Display(key)
    local name, realm = key:match("^(.-)%-(.+)$")
    if not name or realm == MyRealm() then return name or key end
    return key
end

function ns.Get(key) return key and db.players[key] end

function ns.Record(key)
    if not key then return end
    local p = db.players[key]
    if not p then
        p = {}
        db.players[key] = p
    end
    return p
end

-- a player worth a line anywhere: something you set, or something they did to you
function ns.Notable(p)
    return p and (p.note or p.thumb or p.kicks or ns.NeedsALot(p) or ns.Flagged(p)) and true
        or false
end

-- the newest event of a kind on a player, and how many of that kind are kept
function ns.LastEvent(p, kind)
    local last, n = nil, 0
    for _, ev in ipairs(p and p.events or {}) do
        if ev.kind == kind and (kind ~= "ninja" or not ns.ObsoleteNeed(ev)) then
            last, n = ev, n + 1
        end
    end
    return last, n
end

-- a bad need or a vote kick (a leave alone is a neutral fact)
function ns.Flagged(p)
    return (ns.LastEvent(p, "ninja") or ns.LastEvent(p, "votekick")) and true or false
end

function ns.NeedsALot(p)
    local r = p and p.rolls
    return r and r.seen >= NEED_SEEN and r.need / r.seen >= NEED_SHARE or false
end

function ns.SetNote(key, text)
    local p = ns.Record(key)
    if not p then return end
    text = text and strtrim(text) or ""
    p.note = text ~= "" and text or nil
    p.noteAt = time()
    ns.Refresh()
end

-- 1 up, -1 down, nil clears; the same thumb again clears it
function ns.SetThumb(key, thumb)
    local p = ns.Record(key)
    if not p then return end
    if p.thumb == thumb then thumb = nil end
    p.thumb = thumb
    ns.Refresh()
    return thumb
end

function ns.Forget(key)
    db.players[key] = nil
    ns.Refresh()
end

------------------------------------------------------------------------------- words

local function Ago(t)
    local s = time() - (t or 0)
    if s < 3600 then return math.max(1, math.floor(s / 60)) .. " min ago" end
    if s < 86400 then return math.floor(s / 3600) .. " h ago" end
    local d = math.floor(s / 86400)
    return d == 1 and "yesterday" or d .. " days ago"
end
ns.Ago = Ago

local function Minutes(s)
    if s < 60 then return math.max(1, math.floor(s)) .. " s" end
    return math.floor(s / 60 + 0.5) .. " min"
end

-- "needed 9 of 10 rolls with you"
function ns.RollsLine(p)
    local r = p and p.rolls
    if not r or r.seen == 0 then return end
    return ("needed %d of %d rolls with you"):format(r.need, r.seen)
end

-- "removed you 1 min after your summon" / "removed you from the group"
function ns.KickLine(p)
    local k = p and p.kicks and p.kicks[#p.kicks]
    if not k then return end
    local s = k.afterSummon and ("removed you " .. Minutes(k.afterSummon)
        .. " after your summon") or "removed you from the group"
    if #p.kicks > 1 then s = s .. " (" .. #p.kicks .. " times)" end
    return s
end

-- "Thrash Blade, Cruel Barb" (newest first, names without links)
function ns.WinsLine(p, max)
    if not p or not p.wins then return end
    local names = {}
    for i = #p.wins, math.max(1, #p.wins - (max or 3) + 1), -1 do
        local w = p.wins[i]
        names[#names + 1] = w.item:match("%[(.-)%]") or w.item
    end
    return table.concat(names, ", ")
end

-- "grouped 3 times, last with Elowen 2 days ago"
function ns.MetLine(p)
    if not p or not p.met then return end
    local s = p.met == 1 and "grouped once" or "grouped " .. p.met .. " times"
    if p.metLast then
        s = s .. ", last"
        if p.metBy then s = s .. " with " .. p.metBy end
        s = s .. " " .. Ago(p.metLast)
    end
    return s
end

-- one chat line for a notable player: thumb, note, needs, kick
function ns.Summary(p)
    local parts = {}
    if p.thumb == 1 then parts[#parts + 1] = "|cff80ff80thumbs up|r"
    elseif p.thumb == -1 then parts[#parts + 1] = "|cffff8080thumbs down|r" end
    if p.note then parts[#parts + 1] = '"' .. p.note .. '"' end
    if ns.NeedsALot(p) then parts[#parts + 1] = ns.RollsLine(p) end
    local kick = ns.KickLine(p)
    if kick then parts[#parts + 1] = "|cffff8080" .. kick .. "|r" end
    for _, kind in ipairs({ "ninja", "votekick" }) do
        local ev, n = ns.LastEvent(p, kind)
        if ev then
            local c = (kind == "votekick" or n >= 2) and "|cffff8080" or "|cff999999"
            parts[#parts + 1] = c .. ns.EventLine(ev):gsub("^%u", string.lower) .. "|r"
        end
    end
    return table.concat(parts, " - ")
end

------------------------------------------------------------------------------- rolls

-- One drop's lines arrive spread over many chat messages; count each player once per drop.
-- Same joining as MeioRolls: the history id, else the oldest open drop of that item.
local drops = {}

local function DropFor(p)
    if p.id then
        for _, d in ipairs(drops) do
            if d.id == p.id then return d end
        end
    end
    for _, d in ipairs(drops) do
        if not d.done and d.item == p.item and (not p.id or not d.id) then
            d.id = d.id or p.id
            return d
        end
    end
    local d = { item = p.item, id = p.id, counted = {}, choices = {} }
    table.insert(drops, d)
    while #drops > 20 do table.remove(drops, 1) end
    return d
end

local COUNTED = { need = true, greed = true, pass = true, de = true, transmog = true }

local function Count(d, name, choice)
    local key = ns.Key(name)
    if not COUNTED[choice] or not key or d.counted[key] then return end
    local p = ns.Record(key)
    if not p then return end
    d.counted[key] = true
    p.rolls = p.rolls or { seen = 0, need = 0 }
    p.rolls.seen = p.rolls.seen + 1
    if choice == "need" then p.rolls.need = p.rolls.need + 1 end
end

function ns.OnLoot(msg)
    if not (db.rolls or db.events) then return end
    local p = ns.ParseLoot(msg)
    if not p or not p.item then return end
    local d = DropFor(p)
    local key = p.name and ns.Key(p.name)
    if key == ns.Key(ns.Me()) then key = nil end
    -- the won line may not say how they rolled: an earlier line about this drop did
    if key and p.choice then d.choices[key] = p.choice end
    local choice = key and d.choices[key]
    if (p.kind == "choice" or p.kind == "roll") and key then
        if db.rolls then Count(d, p.name, p.choice) end
        if db.events then ns.OnRollEvent(d, key, choice, p.item) end
    elseif p.kind == "won" then
        d.done = true
        if key and db.rolls then
            Count(d, p.name, p.choice)
            local rec = ns.Record(key)
            rec.wins = rec.wins or {}
            table.insert(rec.wins, { item = p.item, choice = p.choice, at = time() })
            while #rec.wins > KEEP_WINS do table.remove(rec.wins, 1) end
        end
        if db.events then
            if key then ns.OnRollEvent(d, key, choice, p.item, true) end
            ns.OnDropDone(d)
        end
    elseif p.kind == "allpassed" then
        d.done = true
        if db.events then ns.OnDropDone(d) end
    end
    ns.Refresh()
end

------------------------------------------------------------------------------- group

local inGroup = {} -- key -> true for the group as last seen
local leader, lastSummon, primed

local function GroupUnits()
    local units = {}
    if IsInRaid and IsInRaid() then
        for i = 1, GetNumGroupMembers() do units[#units + 1] = "raid" .. i end
    elseif IsInGroup and IsInGroup() then
        for i = 1, 4 do units[#units + 1] = "party" .. i end
    end
    return units
end

function ns.GroupKeys()
    local keys = {}
    for key in pairs(inGroup) do keys[#keys + 1] = key end
    table.sort(keys)
    return keys
end

local function Joined(key, unit)
    local p = ns.Get(key)
    if db.met then
        p = ns.Record(key)
        p.met = (p.met or 0) + 1
        p.metLast, p.metBy = time(), ns.Me()
        local zone = GetRealZoneText and GetRealZoneText()
        p.metZone = Plain(zone) and zone ~= "" and zone or nil
    end
    if p then
        local _, class = UnitClass(unit)
        if Plain(class) then p.class = class end
        local level = UnitLevel(unit)
        if Plain(level) and level > 0 then p.level = level end
    end
    if primed and db.join and ns.Notable(p) then
        Say(ns.Display(key) .. " joined your group: " .. ns.Summary(p))
    end
end

function ns.OnRoster()
    -- after a /reload or relog the group is the one we already counted
    if not primed then inGroup = db.groupNow[ns.Me()] or {} end
    local now = {}
    for _, unit in ipairs(GroupUnits()) do
        local key = ns.UnitKey(unit)
        if key and key ~= ns.Key(ns.Me()) then
            now[key] = true
            if not inGroup[key] then Joined(key, unit) end
            if UnitIsGroupLeader and ns.Ask(UnitIsGroupLeader, unit) then leader = key end
        end
    end
    if UnitIsGroupLeader and ns.Ask(UnitIsGroupLeader, "player") then leader = nil end
    inGroup = now
    db.groupNow[ns.Me()] = now
    -- the group you log in to is not news: no join lines for it
    primed = true
    ns.Refresh()
end

-- You have been removed from the group: the leader did it (only a leader can, outside
-- group finder votes)
function ns.OnSystem(msg)
    if db.events and Plain(msg) then ns.OnEventSystem(msg) end
    if not (db.kicks and Plain(msg) and msg == ERR_UNINVITE_YOU and leader) then return end
    local p = ns.Record(leader)
    local k = { at = time(), by = ns.Me() }
    if lastSummon and GetTime() - lastSummon <= SUMMON_WINDOW then
        k.afterSummon = math.floor(GetTime() - lastSummon + 0.5)
    end
    p.kicks = p.kicks or {}
    table.insert(p.kicks, k)
    while #p.kicks > KEEP_KICKS do table.remove(p.kicks, 1) end
    Say(ns.Display(leader) .. " " .. ns.KickLine(p) .. ". Noted: "
        .. "|cffffd100/notes|r to add your own words.")
    ns.Refresh()
end

function ns.OnSpell(unit, spellID)
    if unit == "player" and Plain(spellID) and spellID == SUMMON then lastSummon = GetTime() end
end

------------------------------------------------------------------------------- invites

function ns.OnInvite(name)
    if not db.invite then return end
    local key = ns.Key(name)
    local p = ns.Get(key)
    if not ns.Notable(p) then return end
    Say(ns.Display(key) .. " invited you: " .. ns.Summary(p))
    if ns.ShowInviteNote then ns.ShowInviteNote(key, p) end
end

------------------------------------------------------------------------------- upkeep

-- drop the oldest players we only grouped with once the list gets long
local function Prune()
    local plain = {}
    for key, p in pairs(db.players) do
        if not (p.note or p.thumb or p.kicks or p.rolls or p.wins or p.events) then
            plain[#plain + 1] = { key = key, at = p.metLast or 0 }
        end
    end
    if #plain <= KEEP_PLAIN then return end
    table.sort(plain, function(a, b) return a.at < b.at end)
    for i = 1, #plain - KEEP_PLAIN do db.players[plain[i].key] = nil end
end

-- saves from before Key knew "Name Realm": "Brom Logjammer-Logjammer" next to "Brom-Logjammer",
-- and you yourself as "Elowen Logjammer-Logjammer". Join them once; a drop was counted under
-- both keys, so rolls take the larger count rather than the sum
local function JoinNames()
    db.namesJoined = true
    local me = ns.Key(ns.Me())
    for old, p in pairs(db.players) do
        local spaced = old:find(" ", 1, true) and old:match("^(.-)%-[^%-]*$")
        local key = spaced and ns.Key(spaced)
        if key and key ~= old then
            db.players[old] = nil
            local into = db.players[key]
            if key == me then
                -- your own rolls: not a note on anyone
            elseif not into then
                db.players[key] = p
            else
                for k, v in pairs(p) do if into[k] == nil then into[k] = v end end
                if p.rolls and into.rolls and into.rolls ~= p.rolls then
                    into.rolls.seen = math.max(into.rolls.seen, p.rolls.seen)
                    into.rolls.need = math.max(into.rolls.need, p.rolls.need)
                end
                if p.wins and into.wins and into.wins ~= p.wins then
                    for _, w in ipairs(p.wins) do table.insert(into.wins, w) end
                    table.sort(into.wins, function(a, b) return (a.at or 0) < (b.at or 0) end)
                    while #into.wins > KEEP_WINS do table.remove(into.wins, 1) end
                end
            end
        end
    end
end

-- Meio Notes' saves (its old addon, or its last version that only carries them) move into
-- MeioRollsDB.notes once. MeioNotesDB then names the same table: MeioSummons reads it.
local function Import(rdb)
    local old = _G.MeioNotesDB
    if type(old) ~= "table" or old == rdb.notes or rdb.notesImported then return end
    rdb.notesImported = true
    local fresh = not next(rdb.notes.players or {})
    for k, v in pairs(old) do
        if fresh or rdb.notes[k] == nil then rdb.notes[k] = v end
    end
    if not fresh then
        for key, p in pairs(old.players or {}) do
            if not rdb.notes.players[key] then rdb.notes.players[key] = p end
        end
    end
    return true
end

-- at load, and again at login in case Meio Notes loaded after us
local function Adopt()
    if Import(R.db) then ns.imported = true end
    _G.MeioNotesDB = R.db.notes
end

-- the old Meio Notes still loaded this session would note everything twice: it keeps its
-- job until the next login, when it is off
local function RetireNotes()
    local get = C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded
    if not (get and get("MeioNotes")) then return end
    ns.inert = _G.MeioNotes_OnAddonCompartmentClick ~= nil
    local disable = C_AddOns and C_AddOns.DisableAddOn or DisableAddOn
    if disable then pcall(disable, "MeioNotes") end
    Say("Meio Notes is now part of MeioRolls" .. (ns.imported and ": your notes moved over"
        or "") .. ". Meio Notes is off from your next login.")
end

-- MeioRolls' own Init calls this once its saves are in
function ns.Init()
    local rdb = R.db
    rdb.notes = rdb.notes or {}
    db = rdb.notes
    Adopt()
    for k, v in pairs(DEFAULTS) do if db[k] == nil then db[k] = v end end
    db.players = db.players or {}
    db.groupNow = db.groupNow or {}
    ns.db = db
    Prune()
end

function ns.Refresh()
    if ns.RefreshWindow then ns.RefreshWindow() end
    if R.Refresh then R.Refresh() end
end

local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
f:RegisterEvent("PLAYER_ENTERING_WORLD")
f:RegisterEvent("GROUP_ROSTER_UPDATE")
f:RegisterEvent("CHAT_MSG_LOOT")
f:RegisterEvent("CHAT_MSG_SYSTEM")
f:RegisterEvent("PARTY_INVITE_REQUEST")
f:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
f:SetScript("OnEvent", function(_, event, arg1, arg2, arg3)
    if event == "PLAYER_LOGIN" and db then
        Adopt()
        RetireNotes()
    end
    if not db or ns.inert then
        return
    elseif event == "GROUP_ROSTER_UPDATE" or event == "PLAYER_ENTERING_WORLD" then
        if not db.namesJoined then JoinNames() end
        ns.OnRoster()
    elseif event == "CHAT_MSG_LOOT" then
        ns.OnLoot(arg1)
    elseif event == "CHAT_MSG_SYSTEM" then
        ns.OnSystem(arg1)
    elseif event == "PARTY_INVITE_REQUEST" then
        ns.OnInvite(arg1)
    elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
        ns.OnSpell(arg1, arg3)
    end
end)
