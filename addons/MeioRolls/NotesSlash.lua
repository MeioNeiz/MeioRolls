-- /notes: the player record's commands (Settings and help live with /rolls).
local _, R = ...
local ns = R.N

-- { key, label, Settings tooltip, default (nil: on) }: the order of /rolls help
local TOGGLES = {
    { "tooltip", "Player tooltips",
        "Your note, thumbs up or down, need rate, verdicts and kicks on a player's tooltip and "
        .. "their group finder listing." },
    { "join", "Noted player joins",
        "When someone you noted, gave a thumb or who kicked you joins your group: one chat line." },
    { "invite", "Notes on invites",
        "When a noted player invites you: their record under the invite and one chat line." },
    { "rolls", "Count need rolls",
        "Count Need, Greed and Pass on group rolls with you, and what each player won." },
    { "kicks", "Who removed you",
        "When the leader removes you, note it on them, with how soon after your summon." },
    { "met", "Remember groups",
        "Keep who you grouped with, how often, when and on which character." },
    { "events", "Need verdicts",
        "Judge each Need: gear the roller's class can't use, or no better than what they wear "
        .. "(once someone inspected them). A muted hint beside the roll window and on the live "
        .. "board, red once their record shows a pattern; kept on their record. Also notes a "
        .. "player leaving inside a dungeon, and vote kicks. New extras start off.", false },
    { "doors", "More warnings",
        "A noted player's record at the top of their right-click menu, above Invite, and a mark "
        .. "on their whispers with one line the first time. New extras start off.", false },
}
ns.TOGGLES = TOGGLES
local TEXT = {}
for _, t in ipairs(TOGGLES) do TEXT[t[1]] = t[2] end

local function OnOff(v) return v and "|cff80ff80on|r" or "|cffff8080off|r" end
local function Cmd(text) return "|cffffd100" .. text .. "|r" end

function ns.HelpLines(Line)
    Line("/notes", "players you met and your notes")
    Line("/notes add <name>", "write a note (no name: your target)")
    Line("/notes up <name>", "thumbs up (no name: your target)")
    Line("/notes down <name>", "thumbs down (no name: your target)")
    for _, t in ipairs(TOGGLES) do
        Line("/notes " .. t[1] .. " on||off", t[2] .. " (now " .. OnOff(ns.db[t[1]]) .. ")")
    end
    Line("/notes reset", "put the players window back in the middle")
end

local function Help() R.Help() end

-- "Tankguy", "tankguy-Realm" or nothing (your target)
local function Who(arg)
    if arg == "" or arg == "target" then
        local key = ns.UnitKey("target")
        if key and key ~= ns.Key(ns.Me()) then return key end
        ns.Say("target a player or give a name: " .. Cmd("/notes up Tankguy"))
        return
    end
    local name, realm = arg:match("^(.-)%-(.+)$")
    name = name or arg
    name = name:sub(1, 1):upper() .. name:sub(2):lower()
    return ns.Key(name, realm)
end

SLASH_MEIOROLLSNOTES1 = "/notes"
SLASH_MEIOROLLSNOTES2 = "/meionotes"
SlashCmdList.MEIOROLLSNOTES = function(msg)
    local cmd, arg = strtrim(msg or ""):match("^(%S*)%s*(.-)$")
    cmd = cmd:lower()
    if cmd == "" then
        ns.ToggleWindow()
    elseif cmd == "add" or cmd == "note" then
        local key = Who(arg)
        if key then ns.OpenFor(key) end
    elseif cmd == "up" or cmd == "down" then
        local key = Who(arg)
        if not key then return end
        local thumb = ns.SetThumb(key, cmd == "up" and 1 or -1)
        ns.Say(ns.Display(key) .. ": " .. (thumb == 1 and "|cff80ff80thumbs up|r"
            or thumb == -1 and "|cffff8080thumbs down|r" or "thumb cleared"))
    elseif TEXT[cmd] and (arg == "on" or arg == "off") then
        ns.db[cmd] = arg == "on"
        ns.Say(TEXT[cmd] .. ": " .. OnOff(ns.db[cmd]))
        if cmd == "events" then ns.EventsChanged(true) else R.Refresh() end
    elseif cmd == "reset" then
        ns.ResetWindow()
        ns.Say("players window is back in the middle")
    elseif cmd == "settings" or cmd == "options" then
        if not R.OpenSettings() then Help() end
    elseif cmd == "help" or cmd == "?" then
        Help()
    elseif TEXT[cmd] then
        ns.Say(('"%s" needs on or off'):format(cmd))
        Help()
    else
        ns.Say(('unknown command "%s"'):format(cmd))
        Help()
    end
end
