-- Right-click a player (target, party frame, chat name, raid, guild): thumbs up or down and
-- a note, at the bottom of Blizzard's menu. With "More warnings" on, a noted player's record
-- also sits at the top, above Invite, so you see it before inviting them.
local _, R = ...
local ns = R.N

local TAGS = { "PLAYER", "PARTY", "RAID_PLAYER", "RAID", "FRIEND", "TARGET", "FOCUS",
    "CHAT_ROSTER", "GUILD", "COMMUNITIES_GUILD_MEMBER", "COMMUNITIES_WOW_MEMBER",
    "RECENT_ALLY", "ENEMY_PLAYER" }

local function KeyFor(data)
    if not data then return end
    local unit = data.unit
    if ns.Plain(unit) and UnitExists(unit) then
        if not UnitIsPlayer(unit) or ns.Ask(UnitIsUnit, unit, "player") ~= false then return end
        return ns.UnitKey(unit)
    end
    if not ns.Plain(data.name) or data.name == ns.Me() and not data.server then return end
    return ns.Key(data.name, data.server)
end

-- the one fact that matters most, kept short: a menu grows as wide as its widest line
local function Short(p)
    local kick = ns.KickLine(p)
    local ev = ns.LastEvent(p, "votekick") or ns.LastEvent(p, "ninja")
    local s = kick or ev and ns.EventLine(ev) or ns.NeedsALot(p) and ns.RollsLine(p)
    if not s and p.note then
        s = #p.note > 40 and '"' .. p.note:sub(1, 37) .. '..."' or '"' .. p.note .. '"'
    end
    s = s or (p.thumb == 1 and "thumbs up" or "thumbs down")
    return (s:gsub("^%l", string.upper))
end

-- under the menu's name, above Invite: "Removed you 1 min after your summon"
local function Warn(root, p)
    if not (ns.db.doors and ns.Notable(p) and MenuUtil and MenuUtil.CreateTitle) then return end
    pcall(root.Insert, root, MenuUtil.CreateTitle(ns.ThumbIcon(p.thumb) .. Short(p)), 2)
end

local function Add(_, root, data)
    if not ns.db or ns.inert then return end
    local key = KeyFor(data)
    if not key then return end
    local p = ns.Get(key)
    Warn(root, p)
    root:CreateDivider()
    root:CreateTitle("MeioRolls")
    local up = p and p.thumb == 1
    local down = p and p.thumb == -1
    root:CreateButton(ns.ThumbIcon(1) .. (up and "Clear thumbs up" or "Thumbs up"),
        function() ns.SetThumb(key, 1) end)
    root:CreateButton(ns.ThumbIcon(-1) .. (down and "Clear thumbs down" or "Thumbs down"),
        function() ns.SetThumb(key, -1) end)
    root:CreateButton(p and p.note and "Edit note" or "Add a note",
        function() ns.OpenFor(key) end)
end

function ns.SetUpMenus()
    if not (Menu and Menu.ModifyMenu) then return end
    for _, tag in ipairs(TAGS) do Menu.ModifyMenu("MENU_UNIT_" .. tag, Add) end
end

local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
f:SetScript("OnEvent", function()
    local ok, err = pcall(ns.SetUpMenus)
    if not ok then geterrorhandler()(err) end
end)
