-- WTBox: opt-in EN->ZH compose box on top of WoWTranslate's translation engine.
-- Normal chat is never touched. Open the box only when you want to say
-- something in Chinese: type English, Translate, review/edit, Send.
-- Styled via pfUI's API when pfUI is present, so it blends into the UI.

WTBoxDB = WTBoxDB or {}

local CHANNELS = {
    { key = "SAY",          label = "Say",     color = "|cffffffff" },
    { key = "YELL",         label = "Yell",    color = "|cffff4040" },
    { key = "PARTY",        label = "Party",   color = "|cffaaaaff" },
    { key = "RAID",         label = "Raid",    color = "|cffff7f00" },
    { key = "BATTLEGROUND", label = "BG",      color = "|cffff7f00" },
    { key = "GUILD",        label = "Guild",   color = "|cff40ff40" },
    { key = "WHISPER",      label = "Whisper", color = "|cffff80ff" },
}

local MAX_CHAT_BYTES = 255
local frame, inputBox, previewBox, statusText, channelButton, targetBox, translateButton
local verifyText, verifyButton
local translating = false
local verifying = false

-- ============================================================================
-- pfUI-aware styling helpers (fall back to plain style without pfUI)
-- ============================================================================

local function HasPfui()
    return pfUI and pfUI.api and pfUI.api.CreateBackdrop
end

local function SkinPanel(f, alpha)
    if HasPfui() then
        local ok = pcall(pfUI.api.CreateBackdrop, f, nil, nil, alpha or 0.85)
        if ok then return end
    end
    f:SetBackdrop({
        bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 16, edgeSize = 12,
        insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
    f:SetBackdropColor(0.06, 0.06, 0.06, alpha or 0.85)
    f:SetBackdropBorderColor(0.3, 0.3, 0.3, 1)
end

local function SkinButtonFrame(b)
    if HasPfui() and pfUI.api.SkinButton then
        local ok = pcall(pfUI.api.SkinButton, b)
        if ok then return end
    end
end

local function Status(msg, r, g, b)
    if statusText then
        statusText:SetText(msg or "")
        statusText:SetTextColor(r or 0.8, g or 0.8, b or 0.8)
    end
end

-- ============================================================================
-- Screen bounds guard: after UI scale / resolution changes a saved position
-- can be entirely off-screen. If so, forget it and center the box.
-- ============================================================================

local function EnsureOnScreen()
    if not frame or not frame:GetLeft() then return end
    local fs = frame:GetEffectiveScale()
    local us = UIParent:GetEffectiveScale()
    local sw = UIParent:GetWidth() * us
    local sh = UIParent:GetHeight() * us
    local l = frame:GetLeft() * fs
    local r = frame:GetRight() * fs
    local b = frame:GetBottom() * fs
    local t = frame:GetTop() * fs
    if l < 0 or b < 0 or r > sw or t > sh then
        WTBoxDB.posX = nil
        WTBoxDB.posY = nil
        frame:ClearAllPoints()
        frame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    end
end

-- ============================================================================
-- Core logic
-- ============================================================================

local function CurrentChannel()
    local i = WTBoxDB.channel or 1
    if not CHANNELS[i] then i = 1 end
    return CHANNELS[i], i
end

local function UpdateChannelButton()
    local ch = CurrentChannel()
    channelButton:SetText(ch.color .. ch.label .. "|r")
    if ch.key == "WHISPER" then
        targetBox:Show()
    else
        targetBox:Hide()
    end
end

local function CycleChannel()
    local _, i = CurrentChannel()
    i = i + 1
    if not CHANNELS[i] then i = 1 end
    WTBoxDB.channel = i
    UpdateChannelButton()
end

local function DoSend(text)
    if not text or text == "" then
        Status("Nothing to send.", 1, 0.4, 0.4)
        return
    end
    if string.len(text) > MAX_CHAT_BYTES then
        Status("Too long: " .. string.len(text) .. "/" .. MAX_CHAT_BYTES .. " bytes.", 1, 0.4, 0.4)
        return
    end
    local ch = CurrentChannel()
    local target = nil
    if ch.key == "WHISPER" then
        target = targetBox:GetText()
        if not target or target == "" then
            Status("Enter a whisper target.", 1, 0.4, 0.4)
            targetBox:SetFocus()
            return
        end
    end
    SendChatMessage(text, ch.key, nil, target)
    inputBox:SetText("")
    previewBox:SetText("")
    if verifyText then verifyText:SetText("") end
    Status("Sent to " .. ch.label .. ".", 0.4, 1, 0.4)
end

local function DoTranslate()
    if translating then return end
    local text = inputBox:GetText()
    if not text or text == "" then
        Status("Type something first.", 1, 0.4, 0.4)
        inputBox:SetFocus()
        return
    end

    if not WoWTranslate_API then
        Status("WoWTranslate addon not loaded.", 1, 0.4, 0.4)
        return
    end
    if not WoWTranslate_API.IsAvailable() then
        WoWTranslate_API.CheckDLL()
        if not WoWTranslate_API.IsAvailable() then
            Status("WoWTranslate.dll not responding.", 1, 0.4, 0.4)
            return
        end
    end

    -- Whole-message glossary hit needs no machine translation at all
    if WoWTranslate_CheckOutGlossaryExact then
        local exact = WoWTranslate_CheckOutGlossaryExact(text)
        if exact then
            previewBox:SetText(exact)
            Status("Glossary match - review & Send.", 0.4, 1, 0.4)
            return
        end
    end

    -- Substitute known WoW terms before machine translation, same as WoWTranslate does
    local toTranslate = text
    if WoWTranslate_CheckOutGlossaryPartial then
        local partial = WoWTranslate_CheckOutGlossaryPartial(text)
        if partial then toTranslate = partial end
    end

    translating = true
    translateButton:Disable()
    if verifyText then verifyText:SetText("") end
    Status("Translating...", 0.8, 0.8, 0.4)

    local ok = WoWTranslate_API.TranslateOutgoing(toTranslate, function(translation, err)
        translating = false
        translateButton:Enable()
        if err or not translation then
            Status("Error: " .. tostring(err), 1, 0.4, 0.4)
        else
            previewBox:SetText(translation)
            local bytes = string.len(translation)
            if bytes > MAX_CHAT_BYTES then
                Status(bytes .. "/" .. MAX_CHAT_BYTES .. " bytes - too long, shorten it!", 1, 0.4, 0.4)
            else
                Status(bytes .. "/" .. MAX_CHAT_BYTES .. " bytes. Review, then Send.", 0.4, 1, 0.4)
            end
        end
    end)

    if not ok then
        translating = false
        translateButton:Enable()
        Status("Queue full - try again.", 1, 0.4, 0.4)
    end
end

-- Back-translate the Chinese preview to English so the user can check it
-- in-game (the 1.12 client cannot copy Chinese to the clipboard).
local function DoVerify()
    if verifying then return end
    local text = previewBox:GetText()
    if not text or text == "" then
        Status("Nothing to verify - translate first.", 1, 0.4, 0.4)
        return
    end
    if not WoWTranslate_API or not WoWTranslate_API.IsAvailable() then
        Status("WoWTranslate.dll not responding.", 1, 0.4, 0.4)
        return
    end

    verifying = true
    verifyButton:Disable()
    verifyText:SetText("|cff888888verifying...|r")

    local ok = WoWTranslate_API.Translate(text, function(translation, err)
        verifying = false
        verifyButton:Enable()
        if err or not translation then
            verifyText:SetText("|cffff6060verify failed: " .. tostring(err) .. "|r")
        else
            verifyText:SetText("|cffaad8ffback: |r" .. translation)
        end
    end, "zh")

    if not ok then
        verifying = false
        verifyButton:Enable()
        verifyText:SetText("|cffff6060could not queue verify request|r")
    end
end

-- ============================================================================
-- UI
-- ============================================================================

local function MakeEditBox(name, width)
    local eb = CreateFrame("EditBox", name, frame)
    eb:SetWidth(width)
    eb:SetHeight(18)
    eb:SetFontObject(ChatFontNormal)
    eb:SetAutoFocus(false)
    eb:SetMaxLetters(255)
    SkinPanel(eb, 0.6)
    eb:SetTextInsets(5, 5, 0, 0)
    eb:SetScript("OnEscapePressed", function() this:ClearFocus() end)
    return eb
end

local function MakeButton(name, width, text, onClick)
    local b = CreateFrame("Button", name, frame, "UIPanelButtonTemplate")
    b:SetWidth(width)
    b:SetHeight(18)
    b:SetText(text)
    b:SetScript("OnClick", onClick)
    SkinButtonFrame(b)
    return b
end

local function CreateUI()
    frame = CreateFrame("Frame", "WTBoxFrame", UIParent)
    frame:SetWidth(300)
    frame:SetHeight(146)
    SkinPanel(frame, 0.85)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    if frame.SetClampedToScreen then frame:SetClampedToScreen(true) end
    frame:SetScript("OnDragStart", function() this:StartMoving() end)
    frame:SetScript("OnDragStop", function()
        this:StopMovingOrSizing()
        local x, y = this:GetCenter()
        local ux, uy = UIParent:GetCenter()
        WTBoxDB.posX = x - ux
        WTBoxDB.posY = y - uy
    end)
    frame:SetFrameStrata("DIALOG")
    if WTBoxDB.posX then
        frame:SetPoint("CENTER", UIParent, "CENTER", WTBoxDB.posX, WTBoxDB.posY)
    else
        -- default: bottom right, just above pfUI's right chat dock
        frame:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", -15, 235)
    end
    frame:SetScript("OnShow", EnsureOnScreen)
    frame:Hide()

    local title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    title:SetPoint("TOPLEFT", frame, "TOPLEFT", 8, -7)
    title:SetText("|cff33ffccWT|rBox  |cff666666EN>ZH|r")

    local close = MakeButton("WTBoxCloseButton", 16, "x", function() frame:Hide() end)
    close:SetHeight(16)
    close:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -5, -5)

    channelButton = MakeButton("WTBoxChannelButton", 54, "", CycleChannel)
    channelButton:SetPoint("TOPLEFT", frame, "TOPLEFT", 8, -24)

    targetBox = MakeEditBox("WTBoxTargetBox", 74)
    targetBox:SetPoint("LEFT", channelButton, "RIGHT", 4, 0)
    targetBox:SetMaxLetters(12)
    targetBox:SetScript("OnEnterPressed", function() inputBox:SetFocus() end)

    translateButton = MakeButton("WTBoxTranslateButton", 70, "Translate", DoTranslate)
    translateButton:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -8, -24)

    inputBox = MakeEditBox("WTBoxInputBox", 284)
    inputBox:SetPoint("TOPLEFT", frame, "TOPLEFT", 8, -46)
    inputBox:SetScript("OnEscapePressed", function() frame:Hide() end)
    inputBox:SetScript("OnEnterPressed", DoTranslate)

    previewBox = MakeEditBox("WTBoxPreviewBox", 284)
    previewBox:SetPoint("TOPLEFT", inputBox, "BOTTOMLEFT", 0, -4)
    previewBox:SetScript("OnEnterPressed", function() DoSend(previewBox:GetText()) end)

    verifyText = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    verifyText:SetPoint("TOPLEFT", previewBox, "BOTTOMLEFT", 2, -3)
    verifyText:SetWidth(280)
    verifyText:SetHeight(24)
    verifyText:SetJustifyH("LEFT")
    verifyText:SetJustifyV("TOP")

    local sendCN = MakeButton("WTBoxSendButton", 72, "Send CN", function() DoSend(previewBox:GetText()) end)
    sendCN:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 8, 7)

    local sendEN = MakeButton("WTBoxSendENButton", 72, "Send EN", function() DoSend(inputBox:GetText()) end)
    sendEN:SetPoint("LEFT", sendCN, "RIGHT", 4, 0)

    verifyButton = MakeButton("WTBoxVerifyButton", 56, "Verify", DoVerify)
    verifyButton:SetPoint("LEFT", sendEN, "RIGHT", 4, 0)

    statusText = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    statusText:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -26, -8)
    statusText:SetJustifyH("RIGHT")
    statusText:SetWidth(170)

    UpdateChannelButton()
end

local function ToggleBox(prefill)
    if not frame then return end
    if frame:IsVisible() and (not prefill or prefill == "") then
        frame:Hide()
        return
    end
    frame:Show()
    EnsureOnScreen()
    if prefill and prefill ~= "" then
        inputBox:SetText(prefill)
        DoTranslate()
    else
        inputBox:SetFocus()
    end
end

-- Chat logging for later glossary mining (writes Logs\WoWChatLog.txt)
local function ApplyChatLogging()
    if WTBoxDB.chatlog == nil then WTBoxDB.chatlog = true end
    if LoggingChat then
        LoggingChat(WTBoxDB.chatlog and 1 or nil)
    end
end

local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("VARIABLES_LOADED")
eventFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
eventFrame:SetScript("OnEvent", function()
    if event == "VARIABLES_LOADED" then
        CreateUI()
        local n = 0
        if WTBox_MergeGlossaries then n = WTBox_MergeGlossaries() end
        DEFAULT_CHAT_FRAME:AddMessage("|cff33ffccWTBox|r loaded. /wtb to open the translate box." ..
            (n > 0 and (" Merged " .. n .. " custom glossary entries.") or ""))
    elseif event == "PLAYER_ENTERING_WORLD" then
        ApplyChatLogging()
    end
end)

SLASH_WTBOX1 = "/wtb"
SLASH_WTBOX2 = "/tbox"
SlashCmdList["WTBOX"] = function(msg)
    if msg == "log on" then
        WTBoxDB.chatlog = true
        ApplyChatLogging()
        DEFAULT_CHAT_FRAME:AddMessage("WTBox: chat logging ON (Logs\\WoWChatLog.txt)")
    elseif msg == "log off" then
        WTBoxDB.chatlog = false
        if LoggingChat then LoggingChat(nil) end
        DEFAULT_CHAT_FRAME:AddMessage("WTBox: chat logging OFF")
    elseif msg == "reset" then
        WTBoxDB.posX = nil
        WTBoxDB.posY = nil
        if frame then
            frame:ClearAllPoints()
            frame:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", -15, 235)
            frame:Show()
        end
    else
        ToggleBox(msg)
    end
end
