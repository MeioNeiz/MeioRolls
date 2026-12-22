-- Options panel: Esc > Options > AddOns > MeioRolls, or /rolls settings.
local _, ns = ...

local category, layout

local function Checkbox(key, name, tip, default, tbl, onChange)
    local var = "MEIOROLLS_" .. (tbl and "NOTES_" or "") .. key:upper()
    local setting = Settings.RegisterAddOnSetting(category, var, key, tbl or ns.db,
        Settings.VarType.Boolean, name, default)
    Settings.CreateCheckbox(category, setting, tip)
    if Settings.SetOnValueChangedCallback then
        Settings.SetOnValueChangedCallback(var, onChange or ns.Refresh)
    end
end

local function Header(name, tip)
    if CreateSettingsListSectionHeaderInitializer then
        layout:AddInitializer(CreateSettingsListSectionHeaderInitializer(name, tip))
    end
end

local function Register()
    if category or not (Settings and Settings.RegisterVerticalLayoutCategory) then return end
    category, layout = Settings.RegisterVerticalLayoutCategory("MeioRolls")
    Header("Who rolled what",
        "From the loot lines in chat: works for any group roll, in or out of combat.")
    Checkbox("beside", "Show who chose", "Next to each roll window, who has "
        .. "already chosen Need, Greed or Pass, and their number. /rolls beside on||off", true)
    Checkbox("live", "Live board", "Your roll window closes when you choose: a small "
        .. "board keeps each roll up with who chose what, their numbers, who the group "
        .. "still waits for, and who won. Shift-drag to move it. /rolls live on||off", false)
    Checkbox("chat", "Winner in chat", "One line: who won, how, and "
        .. "everyone's choice. /rolls chat on||off", true)
    Checkbox("move", "Shift-drag moves", "Hold Shift and drag any roll "
        .. "window: they all move and stay there. /rolls move on||off", true)
    Checkbox("really", "Wrong class", "When a player wins on Need and their class "
        .. "can't equip the item (armour, weapon, class restriction), while a "
        .. "class that can rolled for it: \"really for a Warrior\" after the winner in the chat "
        .. "line and the history, and a run card when you leave the dungeon (/rolls card). "
        .. "Only you see it. /rolls really on||off", true)
    Checkbox("selfcheck", "Check your Need", "On your own roll window, before you click: "
        .. "a line when your class can't use the item (and which class in the group can), or "
        .. "you already wear a higher item level there. New extras start off. "
        .. "/rolls selfcheck on||off", false)
    Checkbox("callout", "Call out luck", "After a drop is won, one line to the group's "
        .. "chat when someone's luck this group is unlikely with fair dice (1 in 25 or "
        .. "rarer): "
        .. "their roll average, or how many fair rolls they won, too many or too few. Each "
        .. "player once, again only when it gets five times rarer. Solo: only you see it. "
        .. "New extras start off. /rolls callout on||off", false)
    Checkbox("raidlog", "Raid loot log", "In raids only: who got each Rare or better item, by "
        .. "roll or master loot, and after which boss (/rolls raid). Read from your loot "
        .. "chat, so an item you get no line for (a raider far away) is missing, and one "
        .. "traded on stays with whoever got it first. Only you see it. "
        .. "New extras start off. /rolls raidlog on||off", false)
    Header("Player record", "Only you see it: nothing is sent to anyone. Shared by all your "
        .. "characters.")
    local N = ns.N
    for _, t in ipairs(N.TOGGLES) do
        Checkbox(t[1], t[2], t[3] .. " /notes " .. t[1] .. " on||off", t[4] ~= false, N.db,
            t[1] == "events" and function() N.EventsChanged() end or ns.Refresh)
    end
    if CreateSettingsButtonInitializer then
        layout:AddInitializer(CreateSettingsButtonInitializer("Window position", "Reset",
            function()
                ns.ResetPosition()
                N.ResetWindow()
            end, "Put roll windows and the players window back where they start "
            .. "(/rolls reset, /notes reset).", true))
        layout:AddInitializer(CreateSettingsButtonInitializer("History", "Open",
            function() ns.ToggleHistory() end, "The last drops and who rolled what "
            .. "(/rolls).", true))
        layout:AddInitializer(CreateSettingsButtonInitializer("Players", "Open",
            function() N.ToggleWindow() end, "Players you met and your notes (/notes).", true))
    end
    Settings.RegisterAddOnCategory(category)
end

local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
f:SetScript("OnEvent", function()
    local ok, err = pcall(Register)
    if not ok then geterrorhandler()(err) end
end)

function ns.OpenSettings()
    if not category then return false end
    Settings.OpenToCategory(category:GetID())
    return true
end
