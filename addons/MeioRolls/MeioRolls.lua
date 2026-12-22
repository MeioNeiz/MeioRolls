-- MeioRolls: who needed, greeded or passed on each group loot drop, and what they rolled,
-- from the loot chat lines. Shown beside the roll window (before you choose), in a short
-- chat summary when someone wins, on a live board once your window has closed (Live.lua),
-- and in a history (/rolls) with your roll luck (Stats.lua).
-- Roll windows can be moved.
--
-- Roll events and loot chat are plain: no combat lockdown or secret values involved.
local ADDON, ns = ...

local KEEP = 500 -- drops kept in the history (grouped into runs: Runs.lua)

local DEFAULTS = { beside = true, live = false, chat = true, move = true, selfcheck = false,
    really = true, callout = false, raidlog = false }

local db

local function Say(msg) print("|cffb090ffMeioRolls:|r " .. msg) end
ns.Say = Say

function ns.Me() return UnitName("player") end

local myRealm
local function MyRealm()
    if not myRealm then
        local r = GetNormalizedRealmName and GetNormalizedRealmName()
        if not r or r == "" then r = select(2, UnitFullName("player")) end
        if not r or r == "" then r = GetRealmName and GetRealmName() or "" end
        r = r:gsub("[%s%-]", "")
        if r == "" then return "" end
        myRealm = r
    end
    return myRealm
end

-- the saves are account-wide: each drop and your luck belong to the character who saw them
function ns.MeKey() return ns.Me() .. "-" .. MyRealm() end
function ns.Mine(d) return d.char == ns.MeKey() end

-- one key per player: Forever's loot lines say "Brom Stonemane" (name, space, realm) where
-- self lines and UnitName say "Brom"; our realm's players become "Name", others "Name-Realm"
function ns.Norm(name)
    if type(name) ~= "string" then return name end
    local n, realm = name:match("^(%S+) (.+)$")
    if not n then n, realm = name:match("^([^%-]+)%-(.+)$") end
    if not n then return name end
    realm = realm:gsub("[%s%-]", "")
    local mine = MyRealm()
    if realm == mine or (mine == "" and n == ns.Me()) then return n end
    return n .. "-" .. realm
end

local function ItemID(link) return link and tonumber(link:match("item:(%d+)")) end
ns.ItemID = ItemID

local function Zone()
    local name, kind = GetInstanceInfo()
    if kind and kind ~= "none" and name and name ~= "" then return name end
    local z = GetRealZoneText and GetRealZoneText()
    return z ~= "" and z or nil
end
ns.Zone = Zone

local function NewDrop(item)
    local inside = IsInInstance()
    local d = { item = item, itemID = ItemID(item), players = {}, at = time(), zone = Zone(),
        char = ns.MeKey(), inst = inside or nil }
    table.insert(db.drops, d)
    while #db.drops > KEEP do table.remove(db.drops, 1) end
    return d
end

local function Newest(test)
    for i = #db.drops, 1, -1 do
        if test(db.drops[i]) then return db.drops[i] end
    end
end

local function Oldest(test)
    for _, d in ipairs(db.drops) do
        if test(d) then return d end
    end
end

-- the drop a chat line is about: its history id, else the oldest open drop of that item
-- (a roll window opened before the first chat line carries no id yet; chat comes in the
-- order the rolls started)
local function DropFor(p)
    local itemID = ItemID(p.item)
    if p.id then
        local d = Newest(function(d) return d.id == p.id end)
        if d then return d end
    end
    local d = Oldest(function(d)
        return not d.done and d.itemID == itemID and (not p.id or not d.id)
    end)
    d = d or NewDrop(p.item)
    d.id = d.id or p.id
    return d
end

function ns.DropForRoll(rollID)
    return rollID and Newest(function(d) return d.rollID == rollID and not d.done end)
end

local function Player(d, name)
    local pl = d.players[name]
    if not pl then
        pl = {}
        d.players[name] = pl
    end
    return pl
end

------------------------------------------------------------------------------- words

local VERB = { need = "needed", greed = "greeded", de = "chose Disenchant",
    transmog = "rolled Transmog", pass = "passed" }
local LABEL = { need = "Need", greed = "Greed", de = "Disenchant", transmog = "Transmog",
    pass = "Passed" }
local ORDER = { need = 1, transmog = 2, greed = 3, de = 4, pass = 5 }
ns.ORDER = ORDER
ns.LABEL = LABEL

-- other realms' players by name alone: the history and chat lines stay short
function ns.Display(name)
    if name == ns.Me() then return "You" end
    return type(name) == "string" and name:match("^[^%-]+") or name
end

-- the player record's thumb before a name, and "needed 5/6" for a heavy needer
function ns.NotesMark(name)
    if name == ns.Me() then return "" end
    local icon, need = ns.N.Mark(name, 12)
    return icon or "", need
end

-- " - can't use plate" after a Need: muted the first time, red on a pattern
function ns.VerdictTag(d, name, choice)
    if choice ~= "need" then return "" end
    local short, pattern = ns.N.Verdict(name, d.item)
    if not short then return "" end
    return (pattern and " |cffff8080" or " |cff999999") .. short .. "|r"
end

-- players by choice (need first), highest roll first: { name, choice, roll }
function ns.Sorted(d)
    local list = {}
    for name, pl in pairs(d.players) do
        list[#list + 1] = { name = name, choice = pl.choice, roll = pl.roll }
    end
    table.sort(list, function(a, b)
        local oa, ob = ORDER[a.choice] or 9, ORDER[b.choice] or 9
        if oa ~= ob then return oa < ob end
        if (a.roll or -1) ~= (b.roll or -1) then return (a.roll or -1) > (b.roll or -1) end
        return a.name < b.name
    end)
    return list
end

-- the first max of ns.Sorted, always with the winner and you, and the rest counted ("and 25
-- more: 5 Need, 20 Passed"; nil when everyone fits): 40 raiders don't fit a screen
function ns.TopRolls(d, max)
    local list = ns.Sorted(d)
    if #list <= max then return list end
    local out, counts, rest = {}, {}, 0
    local me = ns.Me()
    local spare = max
    for _, p in ipairs(list) do
        if p.name == d.winner or p.name == me then spare = spare - 1 end
    end
    for _, p in ipairs(list) do
        if p.name == d.winner or p.name == me then
            out[#out + 1] = p
        elseif spare > 0 then
            out[#out + 1], spare = p, spare - 1
        else
            local label = LABEL[p.choice] or "?"
            if not counts[label] then
                counts[label] = 0
                counts[#counts + 1] = label
            end
            counts[label], rest = counts[label] + 1, rest + 1
        end
    end
    local parts = {}
    for _, label in ipairs(counts) do parts[#parts + 1] = counts[label] .. " " .. label end
    return out, ("and %d more: %s"):format(rest, table.concat(parts, ", "))
end

function ns.WinLine(name, choice, roll)
    local how = VERB[choice]
    if not how then return name .. " won" end
    local number = roll and " (rolled " .. roll .. ")" or ""
    return name .. " " .. how .. number .. " and won"
end

-- "Tankguy needed (rolled 87) and won" / "Everyone passed" / "Waiting for 2 choices"
function ns.Headline(d)
    if d.allPassed then return "Everyone passed" end
    if d.winner then
        local pl = d.players[d.winner] or {}
        return ns.WinLine(ns.Display(d.winner), pl.choice, pl.roll)
    end
    return "Rolling..."
end

-- "Need: Tankguy 87, Brom 42 | Greed: Ann 12 | Passed: Cael"
function ns.ChoicesLine(d)
    local groups, order = {}, {}
    for _, p in ipairs(ns.Sorted(d)) do
        local key = p.choice or "?"
        if not groups[key] then
            groups[key] = {}
            order[#order + 1] = key
        end
        local s = ns.Display(p.name)
        if p.roll and key ~= "pass" then s = s .. " " .. p.roll end
        table.insert(groups[key], s)
    end
    local parts = {}
    for _, key in ipairs(order) do
        parts[#parts + 1] = (LABEL[key] or "?") .. ": " .. table.concat(groups[key], ", ")
    end
    return table.concat(parts, " | ")
end

------------------------------------------------------------------------------- events

local function Refresh()
    if ns.RefreshBeside then ns.RefreshBeside() end
    if ns.RefreshHistory then ns.RefreshHistory() end
    if ns.RefreshLive then ns.RefreshLive() end
end
ns.Refresh = Refresh

function ns.OnLoot(msg)
    local p = ns.ParseLoot(msg)
    if not p then
        local zone = db.raidlog and ns.RaidZone()
        if zone and ns.RecordRaidLoot(zone, ns.ParseReceived(msg)) then
            ns.RefreshHistory()
        end
        return
    end
    if not p.item then return end
    local d = DropFor(p)
    if p.kind == "choice" or p.kind == "roll" then
        local pl = Player(d, p.name)
        pl.choice = p.choice or pl.choice
        pl.roll = p.roll or pl.roll
    elseif p.kind == "won" then
        local pl = Player(d, p.name)
        pl.choice = p.choice or pl.choice
        pl.roll = p.roll or pl.roll
        d.winner, d.done = p.name, true
        local zone = db.raidlog and ns.RaidZone()
        if zone then ns.RecordRaidLoot(zone, p, pl) end
        d.really, d.reallyRules = ns.Really(d), ns.REALLY_RULES
        ns.Ended(d)
        ns.Tally(d)
        ns.Callout()
        if db.chat then
            local really = ns.ReallyTag(d)
            Say(d.item .. " " .. ns.Headline(d) .. (really ~= "" and ", " .. really or "")
                .. ". " .. ns.ChoicesLine(d))
        end
    elseif p.kind == "allpassed" then
        d.allPassed, d.done = true, true
        ns.Ended(d)
    end
    Refresh()
end

function ns.OnStartRoll(rollID)
    local link = GetLootRollItemLink and GetLootRollItemLink(rollID)
    if not link then return end
    local d = Newest(function(d) return not d.done and not d.rollID and d.itemID == ItemID(link) end)
    d = d or NewDrop(link)
    d.rollID = rollID
    Refresh()
end

local function Init()
    MeioRollsDB = MeioRollsDB or {}
    db = MeioRollsDB
    for k, v in pairs(DEFAULTS) do if db[k] == nil then db[k] = v end end
    db.drops = db.drops or {}
    db.raids = db.raids or {}
    -- a reload ends every roll in flight: their windows and chat are gone
    for _, d in ipairs(db.drops) do d.rollID = nil d.done = true end
    ns.db = db
    ns.N.Init()
end

-- saves from before ns.Norm: "Brom" (your choice) and "Brom Stonemane" (your roll) split
-- one player in two, and your luck never saw your rolls or wins; join them
local function MergeNames()
    if db.namesJoined then return end
    db.namesJoined = true
    for _, d in ipairs(db.drops) do
        local joined = {}
        for name, pl in pairs(d.players) do
            local key = ns.Norm(name)
            local into = joined[key]
            if into then
                into.choice = into.choice or pl.choice
                into.roll = into.roll or pl.roll
            else
                joined[key] = pl
            end
        end
        d.players = joined
        d.winner = d.winner and ns.Norm(d.winner)
    end
end

-- saves from before drops knew their character: a drop with your own row (self lines name
-- you) is yours; then your luck is counted once from your drops alone (the old shared
-- stats mixed characters)
local function ClaimDrops()
    local me, key = ns.Me(), ns.MeKey()
    for _, d in ipairs(db.drops) do
        if not d.char and d.players[me] then d.char = key end
    end
    db.stats = nil
    db.recounted = db.recounted or {}
    if db.recounted[key] then return end
    db.recounted[key] = true
    ns.ClearStats()
    local s, first = ns.MyStats(), nil
    for _, d in ipairs(db.drops) do
        if d.char == key then
            d.counted = nil
            ns.Tally(d)
            first = first or d.at
        end
    end
    if first then s.since = first end
end

------------------------------------------------------------------------------- commands

local function OnOff(v) return v and "|cff80ff80on|r" or "|cffff8080off|r" end
local function Cmd(text) return "|cffffd100" .. text .. "|r" end

local TOGGLES = {
    beside = "Show choices beside the roll window",
    live = "Live board of rolls after your window closes",
    chat = "Chat summary when someone wins",
    move = "Shift-drag a roll window to move them all",
    selfcheck = "Check your own Need on your roll window",
    really = "Mark drops that went to the wrong class",
    callout = "Post unlikely luck (roll average, wins) to the group's chat",
    raidlog = "Raid loot log: who got what after each boss",
}
local ROLL_TOGGLES = { "beside", "live", "chat", "move", "really", "selfcheck",
    "callout", "raidlog" }

local function Help()
    Say("who rolled what on each drop, and a private record of the players you group with")
    local function Line(cmd, text) print("  " .. Cmd(cmd) .. " - " .. text) end
    print("|cff999999Rolls|r")
    Line("/rolls", "the last drops and who rolled what")
    Line("/rolls raid", "view and copy this character's raid loot")
    Line("/rolls stats", "your roll luck: wins against chance, average rolls")
    Line("/rolls share", "post this group's roll luck to the group's chat")
    Line("/rolls card", "this group's run card: drops that went to the wrong class")
    for _, key in ipairs(ROLL_TOGGLES) do
        Line("/rolls " .. key .. " on||off",
            TOGGLES[key] .. " (now " .. OnOff(db[key]) .. ")")
    end
    Line("/rolls reset", "roll windows and the live board back where they start")
    Line("/rolls clear", "empty the history")
    Line("/rolls clearraids", "empty this character's raid loot log")
    Line("/rolls clearstats", "start your roll luck from zero")
    print("|cff999999Player record|r")
    ns.N.HelpLines(Line)
    print("  Settings: Esc > Options > AddOns > MeioRolls (" .. Cmd("/rolls settings")
        .. ", " .. Cmd("/notes settings") .. ")")
end
ns.Help = Help

SLASH_MEIOROLLS1 = "/rolls"
SLASH_MEIOROLLS2 = "/meiorolls"
SlashCmdList.MEIOROLLS = function(msg)
    local cmd, arg = strtrim(msg or ""):lower():match("^(%S*)%s*(.-)$")
    if cmd == "" then
        ns.ToggleHistory()
    elseif cmd == "raid" then
        ns.OpenRaid()
    elseif cmd == "clearraids" then
        ns.ClearRaids()
        ns.RefreshHistory()
        Say("raid loot log emptied for this character")
    elseif TOGGLES[cmd] and (arg == "on" or arg == "off") then
        db[cmd] = arg == "on"
        Say(TOGGLES[cmd] .. ": " .. OnOff(db[cmd]))
        Refresh()
    elseif cmd == "reset" then
        ns.ResetPosition()
        ns.ResetLive()
        Say("roll windows and the live board are back where they start")
    elseif cmd == "clear" then
        wipe(db.drops)
        Refresh()
        Say("history emptied")
    elseif cmd == "stats" then
        ns.PrintStats()
    elseif cmd == "share" then
        ns.Share()
    elseif cmd == "card" then
        ns.PrintCard()
    elseif cmd == "clearstats" then
        ns.ClearStats()
        Refresh()
        Say("roll luck starts from zero")
    elseif cmd == "settings" or cmd == "options" then
        if not ns.OpenSettings() then Help() end
    elseif cmd == "help" or cmd == "?" then
        Help()
    elseif TOGGLES[cmd] then
        Say(('"%s" needs on or off'):format(cmd))
        Help()
    else
        Say(('unknown command "%s"'):format(cmd))
        Help()
    end
end

function MeioRolls_OnAddonCompartmentClick() ns.ToggleHistory() end

-- MeioHub's launcher line: this group's drops and your wins
_G.MeioHubSummaries = _G.MeioHubSummaries or {}
_G.MeioHubSummaries.MeioRolls = function()
    if not db then return end
    local runs = ns.Runs()
    local run = runs[#runs]
    if not run then return "no group rolls yet" end
    local won = 0
    for _, d in ipairs(run.drops) do
        if d.winner == ns.Me() then won = won + 1 end
    end
    local plural = #run.drops == 1 and "" or "s"
    return ("%s: %d drop%s, you won %d"):format(run.zone or "last group", #run.drops, plural,
        won)
end

local f = CreateFrame("Frame")
f:RegisterEvent("ADDON_LOADED")
f:RegisterEvent("PLAYER_LOGIN")
f:RegisterEvent("START_LOOT_ROLL")
f:RegisterEvent("CHAT_MSG_LOOT")
f:SetScript("OnEvent", function(_, event, arg1)
    if event == "ADDON_LOADED" then
        if arg1 == ADDON then Init() end
    elseif event == "PLAYER_LOGIN" then
        if db then
            MergeNames()
            ClaimDrops()
        end
    elseif not db then
        return
    elseif event == "START_LOOT_ROLL" then
        ns.OnStartRoll(arg1)
    elseif event == "CHAT_MSG_LOOT" then
        ns.OnLoot(arg1)
    end
end)
