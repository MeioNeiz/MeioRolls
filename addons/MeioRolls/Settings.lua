-- Options panel: Esc > Options > AddOns > MeioRolls, or /rolls settings.
local _, ns = ...

local category, layout

local function Checkbox(key, name, tip, default)
    local setting = Settings.RegisterAddOnSetting(category, "MEIOROLLS_" .. key:upper(), key,
        ns.db, Settings.VarType.Boolean, name, default)
    Settings.CreateCheckbox(category, setting, tip)
    if Settings.SetOnValueChangedCallback then
        Settings.SetOnValueChangedCallback("MEIOROLLS_" .. key:upper(), ns.Refresh)
    end
end

local function Register()
    if category or not (Settings and Settings.RegisterVerticalLayoutCategory) then return end
    category, layout = Settings.RegisterVerticalLayoutCategory("MeioRolls")
    if CreateSettingsListSectionHeaderInitializer then
        layout:AddInitializer(CreateSettingsListSectionHeaderInitializer("Who rolled what",
            "From the loot lines in chat: works for any group roll, in or out of combat."))
    end
    Checkbox("beside", "Show who chose", "Next to each roll window, who has "
        .. "already chosen Need, Greed or Pass, and their number. /rolls beside on||off", true)
    Checkbox("live", "Live board", "Your roll window closes when you choose: a small "
        .. "board keeps each roll up with who chose what, their numbers, who the group "
        .. "still waits for, and who won. Shift-drag to move it. /rolls live on||off", false)
    Checkbox("chat", "Winner in chat", "One line: who won, how, and "
        .. "everyone's choice. /rolls chat on||off", true)
    Checkbox("move", "Shift-drag moves", "Hold Shift and drag any roll "
        .. "window: they all move and stay there. /rolls move on||off", true)
    if CreateSettingsButtonInitializer then
        layout:AddInitializer(CreateSettingsButtonInitializer("Window position", "Reset",
            function() ns.ResetPosition() end, "Put roll windows back where the game puts "
            .. "them (/rolls reset).", true))
        layout:AddInitializer(CreateSettingsButtonInitializer("History", "Open",
            function() ns.ToggleHistory() end, "The last drops and who rolled what "
            .. "(/rolls).", true))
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
