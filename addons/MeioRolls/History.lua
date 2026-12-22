-- The history window (/rolls): one run (the group you rolled with) at a time, < and > for
-- earlier ones; its drops newest first (mouse wheel for more), each with the item, the
-- headline ("Tankguy needed (rolled 87) and won") and everyone's choice and number; your
-- roll luck underneath, the detail on hover; Share luck posts the run's luck to the group.
local _, ns = ...

local WIDTH, HEIGHT, ROWS, ROW_H, HEAD_H = 460, 512, 7, 48, 40
local MAX_HOVER = 20
local window, rows = nil, {}
local runIndex, offset -- runIndex nil: the newest run
local raidView, raidName, raidDrops, copy

local function CopyBox()
    local box = CreateFrame("Frame", "MeioRollsCopy", window, "ButtonFrameTemplate")
    ButtonFrameTemplate_HidePortrait(box)
    if box.SetTitle then box:SetTitle("Raid loot") end
    box:SetSize(420, 300)
    box:SetPoint("CENTER")
    box:SetFrameStrata("FULLSCREEN_DIALOG")
    box:EnableMouse(true)
    tinsert(UISpecialFrames, box:GetName())

    box.Inset:ClearAllPoints()
    box.Inset:SetPoint("TOPLEFT", 8, -30)
    box.Inset:SetPoint("BOTTOMRIGHT", -8, 30)
    local scroll = CreateFrame("ScrollFrame", nil, box.Inset,
        "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 8, -6)
    scroll:SetPoint("BOTTOMRIGHT", -30, 6)
    local edit = CreateFrame("EditBox", nil, scroll)
    edit:SetMultiLine(true)
    edit:SetAutoFocus(false)
    edit:SetFontObject(GameFontHighlight)
    edit:SetWidth(366)
    edit:SetScript("OnEscapePressed", function() box:Hide() end)
    scroll:SetScrollChild(edit)
    box.edit, box.scroll = edit, scroll
    box:SetScript("OnHide", function()
        edit:ClearFocus()
        box.night = nil
    end)
    local hint = box:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    hint:SetPoint("BOTTOM", 0, 10)
    hint:SetText("Ctrl+C to copy")
    return box
end

local function Copy(night)
    if not night then return end
    copy = copy or CopyBox()
    copy.night = night
    copy:Show()
    copy.edit:SetText(ns.RaidText(night))
    copy.edit:SetCursorPosition(0)
    copy.edit:SetFocus()
    copy.edit:HighlightText()
    copy.scroll:SetVerticalScroll(0)
end

local function Row(i)
    local r = CreateFrame("Frame", nil, window.Inset)
    r:SetSize(WIDTH - 32, ROW_H)
    r:SetPoint("TOPLEFT", 8, -6 - HEAD_H - (i - 1) * ROW_H)
    r.icon = r:CreateTexture(nil, "ARTWORK")
    r.icon:SetSize(32, 32)
    r.icon:SetPoint("TOPLEFT", 0, -4)
    r.item = r:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    r.item:SetPoint("TOPLEFT", r.icon, "TOPRIGHT", 6, 0)
    r.item:SetPoint("RIGHT")
    r.item:SetJustifyH("LEFT")
    r.item:SetWordWrap(false)
    r.headline = r:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    r.headline:SetPoint("TOPLEFT", r.item, "BOTTOMLEFT", 0, -2)
    r.headline:SetPoint("RIGHT")
    r.headline:SetJustifyH("LEFT")
    r.choices = r:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    r.choices:SetPoint("TOPLEFT", r.headline, "BOTTOMLEFT", 0, -2)
    r.choices:SetPoint("RIGHT")
    r.choices:SetJustifyH("LEFT")
    r.choices:SetWordWrap(false)
    r.choices:SetTextColor(0.75, 0.75, 0.75)
    r:SetScript("OnEnter", function(self)
        if not self.drop then return end
        -- down from the window's top: from the row, a raid's list runs off the screen
        GameTooltip:SetOwner(self, "ANCHOR_NONE")
        GameTooltip:SetPoint("TOPLEFT", window, "TOPRIGHT", 2, 0)
        GameTooltip:SetHyperlink(self.drop.item)
        local drop = self.drop
        if raidView then drop = raidDrops[drop] end
        if not drop then GameTooltip:Show() return end
        GameTooltip:AddLine(" ")
        local list, rest = ns.TopRolls(drop, MAX_HOVER)
        for _, p in ipairs(list) do
            local right = p.roll and p.choice ~= "pass" and tostring(p.roll) or ""
            local icon = "|T" .. (ns.ICON[p.choice] or ns.ICON.pass) .. ":14|t "
            local win = p.name == drop.winner
            local name
            if raidView then
                name = icon .. raidName(p.name)
            else
                local mark, need = ns.NotesMark(p.name)
                name = icon .. mark .. ns.Display(p.name)
                    .. ns.NeedTag(drop, p.name, p.choice)
                if need then name = name .. " |cffff8080" .. need .. "|r" end
            end
            GameTooltip:AddDoubleLine(name, right, win and 0.25 or 1, 1, win and 0.25 or 1,
                1, 1, 1)
        end
        if rest then GameTooltip:AddLine(rest, 0.6, 0.6, 0.6) end
        local really = not raidView and ns.ReallyDetail(drop)
        if really then GameTooltip:AddLine(really, 1, 0.5, 0.5, true) end
        GameTooltip:Show()
    end)
    r:SetScript("OnLeave", GameTooltip_Hide)
    rows[i] = r
    return r
end

local function RefreshLuck()
    local first, second = ns.LuckLines()
    window.luck:SetShown(first ~= nil)
    window.luck.first:SetText(first and "|cffffd100Your luck:|r " .. first or "")
    window.luck.second:SetText(second or "")
end

local function Shown(nights)
    local runs = raidView and (nights or ns.RaidNights()) or ns.Runs()
    local i = runIndex and math.min(runIndex, #runs) or #runs
    return runs[i], i, #runs
end

local function RefreshHeader(run, i, n)
    local head = window.head
    head:SetShown(run ~= nil)
    window.share:SetEnabled(run ~= nil and (raidView or ns.ShareLines(run) ~= nil))
    if not run then return end
    local drops = #(run.loot or run.drops)
    local range = ""
    if drops > ROWS then
        range = (" (%d-%d)"):format(offset + 1, math.min(offset + ROWS, drops))
    end
    local plural = drops == 1 and "" or "s"
    local unit = raidView and "item" or "drop"
    head.title:SetText(("%s - %d %s%s%s"):format(ns.RunTitle(run), drops, unit,
        plural, range))
    local with = raidView and "" or ns.RunWith(run)
    local kind = raidView and "raid " or "group "
    local count = "|cff999999" .. kind .. i .. " of " .. n .. "|r"
    head.with:SetText((with ~= "" and with .. "  " or "") .. count)
    head.prev:SetEnabled(i > 1)
    head.next:SetEnabled(i < n)
end

function ns.RefreshHistory()
    if not window or not window:IsShown() then return end
    local nights = ns.RaidNights()
    local canView = ns.db.raidlog or #nights > 0
    window.switch:SetShown(canView)
    window.switch:SetText(raidView and "Rolls" or "Raid loot")
    window.share:SetText(raidView and "Copy" or "Share luck")
    window.hint:SetText(raidView and "Mouse wheel for more items."
        or canView and "Hover for rolls. Wheel for more."
        or "Hover a drop for everyone's roll. Mouse wheel: more drops.")
    if window.SetTitle then
        window:SetTitle("Meio Rolls: " .. (raidView and "raid loot" or "who rolled what"))
    end
    window.empty:SetText(raidView
        and "No raid loot yet. Items show up here as your raid gets them."
        or "No rolls yet. Drops your group rolls on show up here.")
    local run, i, n = Shown(nights)
    raidName, raidDrops = nil, nil
    if raidView then
        window.luck:Hide()
        if run then raidName, raidDrops = ns.RaidDetails(run) end
    else
        RefreshLuck()
    end
    if copy and copy.night ~= run then copy:Hide() end
    local drops = run and (run.loot or run.drops) or {}
    offset = math.max(0, math.min(offset or 0, #drops - ROWS))
    RefreshHeader(run, i, n)
    window.empty:SetShown(#drops == 0)
    for i = 1, ROWS do
        local d = drops[#drops - offset - i + 1]
        local r = rows[i] or Row(i)
        r.drop = d
        if d and raidView then
            local item, headline, when = ns.RaidRow(run, d, raidName)
            r.icon:SetTexture(C_Item.GetItemIconByID(d.itemID) or 134400)
            r.item:SetText(item)
            r.headline:SetText(headline)
            r.headline:SetTextColor(1, 1, 1)
            r.choices:SetText(when)
            r:Show()
        elseif d then
            r.icon:SetTexture(d.itemID and C_Item.GetItemIconByID(d.itemID) or 134400)
            r.item:SetText(d.item)
            local really = ns.ReallyTag(d, true)
            r.headline:SetText(ns.Headline(d) .. (really ~= "" and "," .. really or ""))
            if d.winner then r.headline:SetTextColor(0.25, 1, 0.25)
            else r.headline:SetTextColor(1, 1, 1) end
            r.choices:SetText(ns.ChoicesLine(d))
            r:Show()
        else
            r:Hide()
        end
    end
end

local function View(raid)
    raidView, runIndex, offset = raid, nil, 0
    if window:IsShown() then ns.RefreshHistory() else window:Show() end
end

local function Create()
    window = CreateFrame("Frame", "MeioRollsHistory", UIParent, "ButtonFrameTemplate")
    ButtonFrameTemplate_HidePortrait(window)
    window:SetSize(WIDTH, HEIGHT)
    window:SetPoint("CENTER")
    window:SetFrameStrata("DIALOG")
    window:SetToplevel(true)
    window:SetClampedToScreen(true)
    window:EnableMouse(true)
    window:SetMovable(true)
    window:RegisterForDrag("LeftButton")
    window:SetScript("OnDragStart", function(self) self:StartMoving() end)
    window:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
    tinsert(UISpecialFrames, window:GetName())

    window.Inset:ClearAllPoints()
    window.Inset:SetPoint("TOPLEFT", 8, -30)
    window.Inset:SetPoint("BOTTOMRIGHT", -8, 30)

    local luck = CreateFrame("Frame", nil, window.Inset)
    luck:SetPoint("BOTTOMLEFT", 8, 6)
    luck:SetPoint("BOTTOMRIGHT", -8, 6)
    luck:SetHeight(46)
    local rule = luck:CreateTexture(nil, "ARTWORK")
    rule:SetColorTexture(1, 1, 1, 0.15)
    rule:SetPoint("TOPLEFT")
    rule:SetPoint("TOPRIGHT")
    rule:SetHeight(1)
    luck.first = luck:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    luck.first:SetPoint("TOPLEFT", 0, -8)
    luck.first:SetPoint("RIGHT")
    luck.first:SetJustifyH("LEFT")
    luck.first:SetWordWrap(false)
    luck.second = luck:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    luck.second:SetPoint("TOPLEFT", luck.first, "BOTTOMLEFT", 0, -5)
    luck.second:SetPoint("RIGHT")
    luck.second:SetJustifyH("LEFT")
    luck.second:SetWordWrap(false)
    luck.second:SetTextColor(0.75, 0.75, 0.75)
    luck:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine("Your roll luck")
        for _, r in ipairs(ns.LuckDetail()) do
            GameTooltip:AddDoubleLine(r[1], r[2], NORMAL_FONT_COLOR.r, NORMAL_FONT_COLOR.g,
                NORMAL_FONT_COLOR.b, 1, 1, 1)
        end
        GameTooltip:AddLine("Fair roll: nobody outranked your choice (a Need beats every "
            .. "Greed), so your chance was 1 in however many chose the same.", 0.6, 0.6, 0.6,
            true)
        GameTooltip:Show()
    end)
    luck:SetScript("OnLeave", GameTooltip_Hide)
    luck:Hide()
    window.luck = luck

    local head = CreateFrame("Frame", nil, window.Inset)
    head:SetPoint("TOPLEFT", 8, -4)
    head:SetPoint("TOPRIGHT", -8, -4)
    head:SetHeight(HEAD_H - 4)
    local function Arrow(text, step)
        local b = CreateFrame("Button", nil, head, "UIPanelButtonTemplate")
        b:SetSize(24, 22)
        b:SetText(text)
        b:SetScript("OnClick", function()
            local _, i, n = Shown()
            runIndex = math.max(1, math.min(n, i + step))
            if runIndex == n then runIndex = nil end
            offset = 0
            ns.RefreshHistory()
        end)
        return b
    end
    head.prev = Arrow("<", -1)
    head.prev:SetPoint("TOPLEFT", 0, -2)
    head.next = Arrow(">", 1)
    head.next:SetPoint("TOPRIGHT", 0, -2)
    head.title = head:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    head.title:SetPoint("TOPLEFT", head.prev, "TOPRIGHT", 8, 0)
    head.title:SetPoint("RIGHT", head.next, "LEFT", -8, 0)
    head.title:SetJustifyH("LEFT")
    head.title:SetWordWrap(false)
    head.with = head:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    head.with:SetPoint("TOPLEFT", head.title, "BOTTOMLEFT", 0, -3)
    head.with:SetPoint("RIGHT", head.next, "LEFT", -8, 0)
    head.with:SetJustifyH("LEFT")
    head.with:SetWordWrap(false)
    local line = head:CreateTexture(nil, "ARTWORK")
    line:SetColorTexture(1, 1, 1, 0.15)
    line:SetPoint("BOTTOMLEFT")
    line:SetPoint("BOTTOMRIGHT")
    line:SetHeight(1)
    window.head = head

    window.Inset:EnableMouseWheel(true)
    window.Inset:SetScript("OnMouseWheel", function(_, delta)
        offset = (offset or 0) - delta
        ns.RefreshHistory()
    end)

    local share = CreateFrame("Button", nil, window, "UIPanelButtonTemplate")
    share:SetSize(96, 22)
    share:SetPoint("BOTTOMRIGHT", -10, 5)
    share:SetScript("OnClick", function()
        if raidView then Copy((Shown())) else ns.Share((Shown())) end
    end)
    share:SetScript("OnEnter", function(self)
        if raidView then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine("Share luck")
        GameTooltip:AddLine("Post this group's roll luck to the group's chat: who won the most and "
            .. "the fewest of their fair rolls against chance, and the best roll.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    share:SetScript("OnLeave", GameTooltip_Hide)
    window.share = share

    local switch = CreateFrame("Button", nil, window, "UIPanelButtonTemplate")
    switch:SetSize(86, 22)
    switch:SetPoint("RIGHT", share, "LEFT", -4, 0)
    switch:SetScript("OnClick", function() View(not raidView) end)
    window.switch = switch

    window.empty = window.Inset:CreateFontString(nil, "ARTWORK", "GameFontDisable")
    window.empty:SetPoint("CENTER")
    window.empty:SetWidth(WIDTH - 36)

    local hint = window:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    hint:SetPoint("BOTTOMLEFT", 14, 10)
    window.hint = hint

    window:SetScript("OnShow", ns.RefreshHistory)
    window:SetScript("OnHide", function()
        if copy then copy:Hide() end
    end)
    window:Hide()
end

function ns.ToggleHistory()
    if not window then Create() end
    if window:IsShown() and not raidView then window:Hide() else View(false) end
end

function ns.OpenRaid()
    if not window then Create() end
    View(true)
end
