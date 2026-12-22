-- Pawnder: the Companion Frame, a little mood ring for the companion that's out with you.
-- Optional (Settings > Companion widget, or /pawnder widget). Shows its
-- portrait in a ring of its needs, its mood and a mood face; its thoughts float above it now and
-- then. Move it in Edit Mode (or drag it), click to open Pawboy,
-- right-click for care.
-- Shows only while a companion is out, and stays up in combat (it just can't be clicked until it's over).
local _, NS = ...
local A = NS.api
if not A or not NS.companions then return end
local hooks = A.hooks
local C = NS.companions
local MEDIA = "Interface\\AddOns\\Pawnder\\Media\\"
local function DB() return A.db() end
local function Box(f, bg, edge, size, radius) return NS.kit.Box(f, bg, edge, size, radius) end -- (the kit's rounded box)

-- The mood ring: the portrait in a ring of its four needs, its name, a big mood face and what it's after.
-- Art (Kelly's pixel panels, one for each Pawboy design; cut by art/widget3/make_themes.py and
-- make_pawboy_widget_v2.py for the Default):
--   pw3_<theme> 512x256: the panel at 2x. Its portrait window is clear (the portrait shows through);
--                        the ring's corners are an empty track the fill goes over.
--   pw3_ring    512x512: each corner of the ring in 16 fill steps, 64px frames, 8 a row
--   pw_faces    512x128: Kelly's 12 mood faces (see FACES)
-- It wears the theme of the Pawboy design you have on, or one picked in Edit Mode (db.widgetTheme).
local W, H = 201, 80
local RING = { hunger = { 0, 37.2, 12.6 }, fun = { 1, 37.2, 39.6 }, energy = { 2, 10.2, 39.6 }, love = { 3, 10.2, 12.6 } } -- frame row, x, y
local RING_W, RING_H = 27, 27
-- Companion Frame themes, one per Pawboy design (Kelly's art; art/widget3/make_themes.py cut these).
-- tex: Media/pw3_<id>, tw x th used of 512x256; x, y, w, h: where the art sits on the frame (it can reach past it:
-- ears, crystals, stickers); pr: the portrait window; l1, l2: the tops of the two lines; x2: where the short line
-- starts; bg: the face behind the text (text colours are checked against it, for contrast); light: a light face.
local THEMES = {
    default = { tw = 402, th = 160, x = 0.0, y = 0.0, w = 201.0, h = 80.0, pr = { 18.0, 20.6, 38.4, 38.0 }, l1 = 35.7, l2 = 47.5, x2 = 114.9, bg = { 0.20, 0.05, 0.27 } },
    lavender = { tw = 405, th = 160, x = -1.2, y = 0.8, w = 202.6, h = 79.8, pr = { 18.0, 20.8, 38.6, 38.2 }, l1 = 35.5, l2 = 47.3, x2 = 114.6, bg = { 0.22, 0.05, 0.31 } },
    horde = { tw = 408, th = 160, x = -1.4, y = 0.6, w = 204.1, h = 80.1, pr = { 17.7, 20.6, 39.0, 39.0 }, l1 = 35.7, l2 = 47.4, x2 = 114.9, bg = { 0.22, 0.01, 0.07 } },
    alliance = { tw = 406, th = 160, x = -1.1, y = 0.7, w = 203.1, h = 80.1, pr = { 17.9, 20.9, 38.7, 38.8 }, l1 = 35.8, l2 = 47.5, x2 = 115.0, bg = { 0.00, 0.10, 0.37 } },
    indigo = { tw = 408, th = 161, x = -1.3, y = 0.3, w = 204.1, h = 80.6, pr = { 17.9, 20.6, 38.9, 39.2 }, l1 = 35.5, l2 = 47.4, x2 = 115.3, bg = { 0.18, 0.06, 0.29 } },
    spiral = { tw = 413, th = 163, x = -2.8, y = -1.2, w = 206.7, h = 81.5, pr = { 17.9, 20.3, 38.7, 39.2 }, l1 = 35.3, l2 = 47.2, x2 = 114.9, bg = { 0.99, 0.90, 0.79 }, light = true },
    lime = { tw = 414, th = 166, x = -1.4, y = -2.6, w = 207.1, h = 82.9, pr = { 17.9, 20.6, 38.8, 38.5 }, l1 = 34.8, l2 = 46.8, x2 = 116.9, bg = { 0.05, 0.26, 0.02 } },
    atomic_purple = { tw = 418, th = 171, x = -2.5, y = -2.6, w = 209.0, h = 85.3, pr = { 17.8, 20.4, 38.8, 39.2 }, l1 = 34.8, l2 = 46.9, x2 = 115.2, bg = { 0.21, 0.05, 0.29 } },
    glacier = { tw = 420, th = 188, x = -3.7, y = -11.3, w = 210.1, h = 94.2, pr = { 18.0, 20.2, 38.7, 38.7 }, l1 = 35.1, l2 = 46.4, x2 = 115.4, bg = { 0.03, 0.22, 0.49 } },
    watermelon = { tw = 415, th = 177, x = -3.1, y = -7.5, w = 207.7, h = 88.4, pr = { 18.1, 20.6, 38.4, 39.1 }, l1 = 35.1, l2 = 46.8, x2 = 114.4, bg = { 0.95, 0.21, 0.36 } },
    tangerine_pop = { tw = 418, th = 174, x = -3.4, y = -5.8, w = 209.0, h = 86.8, pr = { 18.2, 20.8, 38.2, 38.1 }, l1 = 35.2, l2 = 46.5, x2 = 114.4, bg = { 0.99, 0.43, 0.09 }, light = true },
    smoke = { tw = 420, th = 166, x = -3.5, y = -3.6, w = 209.8, h = 83.0, pr = { 17.9, 20.5, 38.6, 38.1 }, l1 = 34.8, l2 = 46.4, x2 = 115.4, bg = { 0.17, 0.14, 0.24 } },
    bubblegum = { tw = 428, th = 170, x = -4.7, y = -4.3, w = 214.1, h = 85.0, pr = { 18.0, 20.8, 38.6, 38.9 }, l1 = 36.3, l2 = 47.4, x2 = 108.7, bg = { 0.98, 0.38, 0.66 }, light = true },
    kiwi = { tw = 421, th = 172, x = -3.3, y = -5.5, w = 210.4, h = 85.9, pr = { 18.1, 20.3, 38.3, 38.0 }, l1 = 34.3, l2 = 45.1, x2 = 115.8, bg = { 0.60, 0.80, 0.02 }, light = true },
    ocean = { tw = 417, th = 174, x = -2.6, y = -6.7, w = 208.3, h = 87.0, pr = { 18.3, 21.0, 38.1, 37.8 }, l1 = 34.6, l2 = 45.8, x2 = 115.4, bg = { 0.00, 0.34, 0.61 } },
    starfall = { tw = 417, th = 185, x = -2.5, y = -10.0, w = 208.5, h = 92.5, pr = { 18.2, 20.6, 38.4, 38.7 }, l1 = 34.9, l2 = 45.8, x2 = 115.7, bg = { 0.12, 0.11, 0.37 } },
    stickerbomb = { tw = 428, th = 190, x = -5.8, y = -11.4, w = 214.1, h = 95.0, pr = { 18.8, 21.5, 37.0, 36.4 }, l1 = 34.8, l2 = 45.4, x2 = 115.4, bg = { 0.38, 0.18, 0.57 } },
}
local THEME_ORDER = { "default", "lavender", "horde", "alliance", "indigo", "spiral", "lime", "atomic_purple", "glacier", "watermelon", "tangerine_pop", "smoke", "bubblegum", "kiwi", "ocean", "starfall", "stickerbomb" }
-- Text that stays readable on every theme: colours are checked against the theme's face (WCAG
-- contrast; 5:1, past the 4.5:1 small text needs) and pushed toward white, or toward deep ink on light faces,
-- until they pass. Every line sits on a shaded pill, which they're checked against.
local function Lum(c)
    local function ch(v) return v <= 0.03928 and v / 12.92 or ((v + 0.055) / 1.055) ^ 2.4 end
    return 0.2126 * ch(c[1]) + 0.7152 * ch(c[2]) + 0.0722 * ch(c[3])
end
local function Contrast(a, b)
    local la, lb = Lum(a), Lum(b)
    if la < lb then la, lb = lb, la end
    return (la + 0.05) / (lb + 0.05)
end
local INK, WHITE = { 0.16, 0.05, 0.2 }, { 1, 1, 1 }
local function Readable(col, bg)
    local to = Contrast(WHITE, bg) >= Contrast(INK, bg) and WHITE or INK
    local c = { col[1], col[2], col[3] }
    for k = 0, 10 do
        if Contrast(c, bg) >= 5 then break end
        local t = k / 10
        c = { col[1] + (to[1] - col[1]) * t, col[2] + (to[2] - col[2]) * t, col[3] + (to[3] - col[3]) * t }
    end
    return c, to == WHITE
end
-- the shaded pill behind the words, laid over a theme's face: what the text is really read against
local PILL_RGBA = { 0.06, 0.02, 0.1, 0.62 }
local function PillOver(bg)
    local a = PILL_RGBA[4]
    return { bg[1] * (1 - a) + PILL_RGBA[1] * a, bg[2] * (1 - a) + PILL_RGBA[2] * a, bg[3] * (1 - a) + PILL_RGBA[3] * a }
end

-- Kelly's 12 mood faces (Media/pw_faces; art/faces/make_faces.py), from the core: sheet place, word, line, colour
local FACES = NS.moods.faces

local widget, Refresh
-- moved in the game's Edit Mode, like the other frames (or by dragging, unlocked, without it)
local HAS_EDIT = EditModeManagerFrame ~= nil
local editing = false

-- where it starts: left side, just above the chat window
local function DefaultPoint(f)
    f:ClearAllPoints()
    if ChatFrame1 then f:SetPoint("BOTTOMLEFT", ChatFrame1, "TOPLEFT", -4, 40)
    else f:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 20, 270) end
end

---------------------------------------------------------------------------
-- A little CareCoin and "+10" floating up when you earn some (over Pawboy's
-- screen, or over the status widget while Pawboy is put away)
local function CoinPop(parent, dx, dy, level)
    local pop = CreateFrame("Frame", nil, parent)
    pop:SetFrameLevel(level or (parent:GetFrameLevel() + 10))
    pop:SetSize(60, 14)
    pop:Hide()
    local coin = pop:CreateTexture(nil, "OVERLAY")
    coin:SetSize(12, 12); coin:SetPoint("LEFT")
    local text = pop:CreateFontString(nil, "OVERLAY")
    if not pcall(text.SetFont, text, MEDIA .. "Fredoka.ttf", 11, "") or not text:GetFont() then text:SetFontObject("GameFontHighlightSmall") end
    text:SetPoint("LEFT", coin, "RIGHT", 2, 0)
    text:SetTextColor(0.95, 0.78, 0.2); text:SetShadowOffset(1, -1); text:SetShadowColor(0.2, 0.1, 0.25, 1)
    local t0 = 0
    pop:SetScript("OnUpdate", function(self)
        local t = (GetTime() - t0) / 1.4
        if t >= 1 then self:Hide() return end
        self:ClearAllPoints(); self:SetPoint("CENTER", parent, "CENTER", dx, dy + t * 22)
        self:SetAlpha(t < 0.7 and 1 or (1 - (t - 0.7) / 0.3))
    end)
    return function(n)
        local art = NS.SHOP_ART and NS.SHOP_ART.coin_s
        if art then coin:SetTexture(MEDIA .. art[1]); coin:SetTexCoord(art[2], art[3], art[4], art[5]) end
        text:SetText("+" .. n)
        t0 = GetTime(); pop:Show()
    end
end

-- colour in the bubbles: the message pipeline's (Pawnder_Core.lua)
local ColorLine = NS.msg.Color

-- Which theme: the one picked in Edit Mode (if it's yours), else the Pawboy design you have on
local function Owned(id)
    if id == "default" then return true end
    local Wl = NS.wallet
    local w = Wl and Wl.Wallet and Wl.Wallet()
    return w and w.designs and w.designs[id] and true or false
end
local function ThemeWanted()
    local pick = DB() and DB().widgetTheme
    if pick and pick ~= "auto" and THEMES[pick] and Owned(pick) then return pick end
    local Wl = NS.wallet
    local on = Wl and Wl.Wearing and Wl.Wearing() or "default"
    return THEMES[on] and on or "default"
end

local function Build()
    if widget then return widget end
    local CARE = NS.care
    local f = CreateFrame("Button", "PawnderCompanionWidget", UIParent)
    widget = f
    f:SetSize(W, H)
    f:SetFrameStrata("MEDIUM")
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:RegisterForDrag("LeftButton")
    f:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    f:Hide()
    local L = f:GetFrameLevel() or 1

    -- the portrait, under the panel: it shows through the panel's window
    local back = f:CreateTexture(nil, "BACKGROUND", nil, 0)
    back:SetColorTexture(0, 0, 0, 1)
    local flat = f:CreateTexture(nil, "BACKGROUND", nil, 1)
    flat:SetAllPoints(back)
    local th = THEMES.default
    local function FitSquare()
        -- the game's portraits come round: show the square inside the circle, cropped to the window
        local half = 0.354
        local vHalf = half * (th.pr[4] / th.pr[3])
        flat:SetTexCoord(0.5 - half, 0.5 + half, 0.5 - vHalf, 0.5 + vHalf)
    end
    -- the panel (its art can reach past the frame: ears, crystals, stickers)
    local panel = f:CreateTexture(nil, "BORDER")
    -- the ring: a corner for each need
    local ring = {}
    for need, q in pairs(RING) do
        local t = f:CreateTexture(nil, "ARTWORK")
        t:SetTexture(MEDIA .. "pw3_ring")
        t:SetSize(RING_W, RING_H); t:SetPoint("TOPLEFT", f, "TOPLEFT", q[2], -q[3])
        ring[need] = function(v)
            local step = math.floor(math.max(0, math.min(100, v or 0)) / 100 * 15 + 0.5)
            local n = q[1] * 16 + step
            local x, y = (n % 8) * 64, math.floor(n / 8) * 64
            t:SetTexCoord(x / 512, (x + 64) / 512, y / 512, (y + 64) / 512)
        end
    end

    local over = CreateFrame("Frame", nil, f)
    over:SetAllPoints()
    over:SetFrameLevel(L + 2)
    local function Font(fs, size)
        pcall(fs.SetFont, fs, MEDIA .. "Fredoka.ttf", size, "")
        if not fs:GetFont() then fs:SetFontObject("GameFontNormal") end
        fs:SetShadowOffset(1, -1); fs:SetShadowColor(0.04, 0.02, 0.07, 0.9)
        fs:SetJustifyH("LEFT"); fs:SetWordWrap(false)
    end
    local TEXT_X, TEXT_W = 72, 110
    -- a soft shaded pill behind each line of text, so it reads on every theme, however busy
    local PILL = PILL_RGBA
    local function Pill()
        local p = CreateFrame("Frame", nil, f)
        p:SetFrameLevel(L + 1)
        Box(p, PILL, { 0, 0, 0, 0 }, 1, 6)
        return p
    end
    local namePill, linePill = Pill(), Pill()
    local function FitPill(p, fs, padX, h)
        local w = fs:GetStringWidth()
        if type(w) ~= "number" or w <= 0 or not fs:IsShown() then p:Hide() return end
        p:ClearAllPoints()
        p:SetPoint("LEFT", fs, "LEFT", -padX, 0)
        p:SetSize(w + padX * 2, h)
        p:Show()
    end
    local name = over:CreateFontString(nil, "OVERLAY")
    Font(name, 12)
    -- (placed by ApplyTheme, just above the first line)
    -- long names ("Baby Crocolisk") shrink to fit rather than being cut short
    local lastName, lastLine -- (skip the re-fit when nothing changed: it refreshes every second)
    local function SetName(text)
        if text == lastName then return end
        lastName = text
        name:SetText(text)
        NS.kit.FitText(name, TEXT_W, 12, 8, 0.5)
        FitPill(namePill, name, 5, 15)
    end
    -- the mood: a big face in the space under the name, and what it's after on the short line
    -- beside it ("[face] Wants a snack"); the mood's word is in the tooltip
    local face = over:CreateTexture(nil, "OVERLAY")
    face:SetTexture(MEDIA .. NS.moods.FACE_FILE)
    face:SetSize(30, 30)
    local LINE_END, LINE_W = 184, 68
    local moodLine = over:CreateFontString(nil, "OVERLAY")
    Font(moodLine, 9)
    local function SetLine(text)
        if text == lastLine then return end
        lastLine = text
        moodLine:SetText(text)
        NS.kit.FitText(moodLine, LINE_W, 9, 7, 0.5)
        FitPill(linePill, moodLine, 4, 11)
    end
    local function SetMood(key)
        local m = FACES[key] or FACES.content
        face:SetTexCoord(NS.moods.FaceCoords(key))
        local col = Readable(m[4], PillOver(th.bg))
        moodLine:SetTextColor(col[1], col[2], col[3])
        SetLine(m[3])
        f.moodWord, f.moodKey = m[2], key -- (the word, for the tooltip)
    end

    -- put on a theme: the art, the portrait window, and the text where its lines are
    local function ApplyTheme(id)
        th = THEMES[id] or THEMES.default
        f.theme = THEMES[id] and id or "default"
        panel:SetTexture(MEDIA .. "pw3_" .. f.theme)
        panel:SetTexCoord(0, th.tw / 512, 0, th.th / 256)
        panel:ClearAllPoints()
        panel:SetPoint("TOPLEFT", f, "TOPLEFT", th.x, -th.y); panel:SetSize(th.w, th.h)
        back:ClearAllPoints()
        back:SetPoint("TOPLEFT", f, "TOPLEFT", th.pr[1], -th.pr[2]); back:SetSize(th.pr[3], th.pr[4])
        face:ClearAllPoints()
        face:SetPoint("TOPLEFT", f, "TOPLEFT", 71 + (th.x2 - 71 - 30) / 2, -(th.l1 + 1.3))
        LINE_W = LINE_END - th.x2 - 1.5
        -- the name sits on the first line; what it's after, centred between the lines
        name:ClearAllPoints()
        name:SetPoint("BOTTOMLEFT", f, "TOPLEFT", TEXT_X, -(th.l1 - 0.5))
        moodLine:ClearAllPoints()
        moodLine:SetPoint("LEFT", f, "TOPLEFT", th.x2 + 1.5, -((th.l1 + 1.8 + th.l2) / 2))
        name:SetTextColor(1, 1, 1) -- (on its pill: white reads on every theme)
        lastName, lastLine = nil, nil
        if f.moodKey then SetMood(f.moodKey) end
    end
    f.ApplyTheme = ApplyTheme
    ApplyTheme("default")

    -- its thoughts, floating above for a few seconds (not while Pawboy is open: it shows them)
    local bubble = CreateFrame("Frame", nil, f)
    bubble:SetFrameLevel(L + 8)
    bubble:SetPoint("BOTTOMLEFT", f, "TOPLEFT", 40, 4)
    bubble:SetWidth(220)
    bubble:Hide()
    local bText = bubble:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    pcall(bText.SetFont, bText, MEDIA .. "Fredoka.ttf", 10, "")
    bText:SetWordWrap(true); bText:SetMaxLines(3)
    bText:SetPoint("LEFT", 10, 0)
    bText:SetWidth(200)
    bText:SetJustifyH("LEFT")
    bText:SetTextColor(0.27, 0.15, 0.3)
    bText:SetShadowOffset(0, 0)
    local dot = bubble:CreateTexture(nil, "OVERLAY")
    dot:SetTexture(MEDIA .. "dot"); dot:SetSize(8, 8)
    dot:SetPoint("TOPLEFT", bubble, "BOTTOMLEFT", 6, -1)
    local shownThought, hideAt = nil, 0
    -- the same as Pawboy's bubble: names and treats coloured, sized to the words, gone in a few seconds
    local BUBBLE_EDGE = { 0.45, 0.25, 0.5, 1 }
    local function SetBubble(text, edge)
        Box(bubble, { 1, 0.97, 0.9, 0.98 }, edge or BUBBLE_EDGE, 2)
        bText:SetWidth(200)
        bText:SetText(ColorLine(text) or "")
        local w = math.min(200, (bText:GetStringWidth() or 180) + 2)
        bText:SetWidth(w)
        bubble:SetWidth(w + 20)
        bubble:SetHeight((bText:GetStringHeight() or 14) + 14)
        dot:SetVertexColor(1, 0.97, 0.9)
        bubble:Show()
    end
    -- Pawboy's reminders and alarms use the same bubble: a chirp (from Pawnder_Wallet.lua)
    -- and a note over the widget. Click it to take Pawboy out.
    local NOTICE_EDGE = { need = { 0.95, 0.62, 0.3 }, alarm = { 0.62, 0.45, 0.95 }, daily = { 0.95, 0.78, 0.25 },
                          milestone = { 0.95, 0.78, 0.25 } }
    bubble:EnableMouse(true)
    bubble:SetScript("OnMouseUp", function()
        bubble:Hide()
        if hooks.togglePawboy and not (PawnderPawboy and PawnderPawboy:IsShown()) then hooks.togglePawboy() end
    end)
    f.Pop = CoinPop(f, 40, 10)
    f.Notice = function(text, kind)
        if not f:IsShown() then return false end
        local tc = NOTICE_EDGE[kind] or NOTICE_EDGE.need
        SetBubble(text, { tc[1], tc[2], tc[3], 1 })
        hideAt = GetTime() + NS.msg.Hold(kind) -- (as on Pawboy)
        return true
    end
    local playedUntil, cheeredUntil = 0, 0
    local prevAnim = hooks.widgetAnim
    hooks.widgetAnim = function(key)
        if key == "play" then playedUntil = GetTime() + 60 elseif key == "cheered" then cheeredUntil = GetTime() + 60 end
        if prevAnim then pcall(prevAnim, key) end
    end

    ---------------------------------------------------------------------------
    Refresh = function()
        local db = DB()
        local n = C.Current()
        local c = n and C.Get(n)
        local show = db and db.widgetShow and not db.careOff and (c or editing)
        if editing then f.editBox:Show() else f.editBox:Hide() end
        if not show then
            if f:IsShown() then f:Hide() end
            return
        end
        -- in combat it stays where it is, a little dimmer, but can't be clicked until it's over
        local fighting = InCombatLockdown and InCombatLockdown() and not editing
        if f.fighting ~= fighting then
            f.fighting = fighting
            f:EnableMouse(not fighting); bubble:EnableMouse(not fighting)
            f:SetAlpha(fighting and 0.8 or 1)
            if fighting then
                local menu = _G.PawnderCompanionWidgetMenu
                if menu and menu:IsShown() then menu:Hide() end
                if GameTooltip and GameTooltip:IsOwned(f) then GameTooltip:Hide() end
            end
        end
        f:SetScale(tonumber(db.widgetScale) or 1)
        local want = ThemeWanted()
        if want ~= f.theme then ApplyTheme(want) end
        if not f:IsShown() then f:Show() end
        local function Portrait(tex) flat:SetTexture(tex); flat:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
        if not c then
            -- Edit Mode with no companion out: a stand-in, so you can place it
            SetName("Your companion"); SetMood("happy")
            Portrait(MEDIA .. "paw")
            for _, set in pairs(ring) do set(100) end
            face:Show(); moodLine:Show()
            return
        end
        local k = CARE and CARE.Care(c)
        local paceOff = not CARE or CARE.Pace() == "off"
        local m = (not paceOff) and k and (k.mood or CARE.Mood(c)) or "content"
        -- which face: Pawnder's mood, made finer by how its needs stand (the core decides)
        local recent = (GetTime() < cheeredUntil and "cheered") or (GetTime() < playedUntil and "played") or nil
        SetName(C.Display(n)); SetMood(NS.moods.Face(m, k, recent))
        face:SetShown(not paceOff); moodLine:SetShown(not paceOff); linePill:SetShown(not paceOff)
        for need, set in pairs(ring) do set(paceOff and 0 or (k and k[need] or 0)) end

        local ok = c.displayID and SetPortraitTextureFromCreatureDisplayID and pcall(SetPortraitTextureFromCreatureDisplayID, flat, c.displayID)
        if ok then FitSquare() else Portrait(c.icon or (MEDIA .. "paw")) end

        -- a new thought? float it for a while
        local th = k and k.thought
        local pawboyOpen = PawnderPawboy and PawnderPawboy:IsShown()
        if db.widgetThoughts ~= false and not pawboyOpen and th and th.t ~= shownThought and time() - th.t < 30 then
            shownThought = th.t
            SetBubble(th.text)
            hideAt = GetTime() + NS.msg.Hold("thought") -- (as long as on Pawboy)
        elseif pawboyOpen and th then
            shownThought = th.t -- Pawboy showed it
        end
        if bubble:IsShown() and (GetTime() >= hideAt or pawboyOpen) then bubble:Hide() end
    end

    ---------------------------------------------------------------------------
    -- Edit Mode look: a blue box with its name, like the game's own frames
    local eb = CreateFrame("Frame", nil, f)
    eb:SetPoint("TOPLEFT", -4, 4); eb:SetPoint("BOTTOMRIGHT", 4, -4)
    eb:SetFrameLevel(L + 12)
    Box(eb, { 0.25, 0.55, 0.95, 0.18 }, { 0.35, 0.65, 1, 1 }, 2)
    function eb.SetSelected(on) -- (blue in Edit Mode; yellow while its settings are open, like Blizzard's)
        if on then Box(eb, { 1, 0.82, 0, 0.16 }, { 1, 0.85, 0.1, 1 }, 2) else Box(eb, { 0.25, 0.55, 0.95, 0.18 }, { 0.35, 0.65, 1, 1 }, 2) end
    end
    local ebText = eb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    ebText:SetPoint("BOTTOM", eb, "TOP", 0, 2)
    ebText:SetText("Companion Frame")
    eb:Hide()
    f.editBox = eb

    -- moving it: in Edit Mode; or hold Shift and drag, any time you're out of combat (locked or not)
    local function CanMove()
        if InCombatLockdown and InCombatLockdown() and not editing then return false end
        return editing or (IsShiftKeyDown and IsShiftKeyDown()) or (not HAS_EDIT and not DB().widgetLocked)
    end
    f:SetScript("OnDragStart", function(self) if CanMove() then self:StartMoving() end end)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local p, _, rp, x, y = self:GetPoint()
        DB().widgetPos = { p, rp, x, y }
    end)

    -- its right-click menu: the UI kit's, with the Pawnder header (tinted like your Pawboy)
    local menu = NS.kit.Menu("PawnderCompanionWidgetMenu")
    local function OpenMenu()
        local db = DB()
        local n = C.Current()
        if not n then return end
        local function Then(fn) return function() fn(); if Refresh then pcall(Refresh) end end end
        local list = {
            { "snack", "Share a snack", Then(function() CARE.Do("feed", true) end) },
            { "play", "Play", Then(function() CARE.Do("play", true) end) },
            { "cuddle", "Cuddle", Then(function() CARE.Do("cuddle", true) end) },
            { "nap", "Tuck in", Then(function() CARE.Do("nap", true) end) },
            false,
            { "paw_focus", "Open its page", function() if hooks.openWindow then hooks.openWindow("comp:" .. n) end end },
            { "tag", "Rename...", function() C.AskRename(n) end },
            { "lock", "Hide Companion Frame", Then(function() db.widgetShow = false; A.Print("Companion Frame hidden. /pawnder widget to show it again.") end) },
        }
        if not HAS_EDIT then
            table.insert(list, #list, { "lock", db.widgetLocked and "Unlock Companion Frame" or "Lock Companion Frame", function() db.widgetLocked = not db.widgetLocked end })
        end
        if not CARE or CARE.Pace() == "off" then for _ = 1, 5 do table.remove(list, 1) end end
        menu:Open(C.Display(n), list)
    end

    f:SetScript("OnClick", function(_, button)
        if editing then if hooks.widgetEditSelect then hooks.widgetEditSelect(true) end return end
        if button == "RightButton" then OpenMenu()
        elseif hooks.togglePawboy then hooks.togglePawboy() end
    end)
    f:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        local cur = C.Current()
        GameTooltip:SetText(cur and C.Display(cur) or "Companion", 1, 0.82, 0)
        if cur and C.Nick(cur) then GameTooltip:AddLine(cur, 0.7, 0.7, 0.7) end -- (its own name, under the nickname)
        if f.moodWord then GameTooltip:AddLine(f.moodWord, 0.85, 0.8, 1) end
        GameTooltip:AddLine("Click: Pawboy. Right-click: look after it.", 1, 1, 1, true)
        if editing or (not HAS_EDIT and not DB().widgetLocked) then GameTooltip:AddLine("Drag to move.", 0.7, 0.7, 0.7)
        else GameTooltip:AddLine("Shift-drag to move.", 0.7, 0.7, 0.7) end
        GameTooltip:Show()
    end)
    f:SetScript("OnLeave", function() GameTooltip:Hide() end)

    -- where it lives
    local pos = DB().widgetPos
    f:ClearAllPoints()
    if type(pos) == "table" and pos[1] then f:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
    else DefaultPoint(f) end

    return f
end


---------------------------------------------------------------------------
local function Update() if Build() and Refresh then pcall(Refresh) end end
hooks.widgetChanged = Update

local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_LOGIN", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED" }) do pcall(ev.RegisterEvent, ev, e) end
ev:SetScript("OnEvent", function(_, e)
    if e == "PLAYER_LOGIN" then
        C_Timer.After(5, Update)
        C_Timer.NewTicker(1, function() if widget and (widget:IsShown() or DB().widgetShow) then pcall(Refresh) end end)
        return
    end
    Update()
end)

-- Edit Mode: show it (even with no companion out) so it can be moved. Like Blizzard's frames,
-- click it there to open its settings: which theme it wears and how big it is.
local panel, Select
local function BuildPanel()
    if panel then return end
    local K = NS.kit
    panel = K.Panel("PawnderCompanionEditPanel", 240, 186, "Companion Frame")
    local body = panel.body
    -- theme: Match Pawboy, or any design you own
    K.Label(body, 14, -10, "Theme", 10)
    local themeName = NS.uiFont(body:CreateFontString(nil, "OVERLAY"), 12, { 1, 1, 1 })
    themeName:SetPoint("TOP", 0, -28); themeName:SetWidth(150); themeName:SetWordWrap(false)
    local themeSub = NS.uiFont(body:CreateFontString(nil, "OVERLAY"), 9.5, NS.ui.dim)
    themeSub:SetPoint("TOP", themeName, "BOTTOM", 0, -3); themeSub:SetWidth(180); themeSub:SetWordWrap(false)
    local function Choices()
        local list = { "auto" }
        for _, id in ipairs(THEME_ORDER) do if Owned(id) then list[#list + 1] = id end end
        return list
    end
    local function NameOf(id)
        if id == "auto" then return "Match Pawboy" end
        for _, d in ipairs(NS.wallet and NS.wallet.DESIGNS or {}) do if d[1] == id then return d[2] end end
        return id
    end
    local sizeLabel = K.Label(body, 14, -70, "", 10)
    local slider
    local function RefreshPanel()
        local db = DB()
        local pick = db.widgetTheme or "auto"
        if pick ~= "auto" and not Owned(pick) then pick = "auto" end
        themeName:SetText(NameOf(pick))
        themeSub:SetText(pick == "auto" and ("Now: " .. NameOf(ThemeWanted())) or "")
        slider:SetValue(tonumber(db.widgetScale) or 1)
    end
    local function Step(dir)
        local list, db = Choices(), DB()
        local cur = db.widgetTheme or "auto"
        local at = 1
        for i, id in ipairs(list) do if id == cur then at = i end end
        db.widgetTheme = list[(at - 1 + dir) % #list + 1]
        if hooks.widgetChanged then hooks.widgetChanged() end
        RefreshPanel()
    end
    K.Button(body, "<", 28, false, function() Step(-1) end):SetPoint("TOPLEFT", 14, -30)
    K.Button(body, ">", 28, false, function() Step(1) end):SetPoint("TOPRIGHT", -14, -30)
    -- size
    slider = K.Slider(body, 212, 0.5, 2, 0.05, function(_, v)
        sizeLabel:SetText(("Size: %d%%"):format(math.floor(v * 100 + 0.5)))
        local db = DB()
        if db and math.abs((tonumber(db.widgetScale) or 1) - v) > 0.001 then
            db.widgetScale = v
            if widget then widget:SetScale(v) end
        end
    end)
    slider:SetPoint("TOPLEFT", 14, -88)
    K.Button(body, "Done", 84, true, function() Select(false) end):SetPoint("BOTTOM", panel, "BOTTOM", 0, 14)
    panel.Refresh = RefreshPanel
end
Select = function(on)
    if on and not editing then return end
    BuildPanel()
    local eb = widget and widget.editBox
    if on then
        panel.Refresh()
        if not panel:IsShown() and widget then
            panel:ClearAllPoints()
            local r, t = widget:GetRight(), widget:GetTop()
            local k = widget:GetEffectiveScale() / UIParent:GetEffectiveScale()
            if r and t and r * k + 250 < UIParent:GetWidth() then panel:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", r * k + 16, t * k)
            else panel:SetPoint("CENTER", UIParent, "CENTER", 0, 100) end
        end
        panel:Show()
        if hooks.editSelect then pcall(hooks.editSelect, "companion") end
    else
        panel:Hide()
    end
    if eb and eb.SetSelected then eb.SetSelected(on) end
end
hooks.widgetEditSelect = function(on) Select(on) end
-- only one frame's settings at a time: the pet frame's, Blizzard's or ours
do
    local prev = hooks.editSelect
    hooks.editSelect = function(who)
        if prev then pcall(prev, who) end
        if who ~= "companion" and panel and panel:IsShown() then Select(false) end
    end
    if EditModeManagerFrame and hooksecurefunc then
        pcall(hooksecurefunc, EditModeManagerFrame, "SelectSystem", function() if panel and panel:IsShown() then Select(false) end end)
    end
end
do
    local function Enter() editing = true; Update() end
    local function Exit()
        editing = false
        if panel then Select(false) end
        if widget then
            widget:StopMovingOrSizing()
        end
        Update()
    end
    if EventRegistry and EventRegistry.RegisterCallback then
        pcall(EventRegistry.RegisterCallback, EventRegistry, "EditMode.Enter", Enter, "PawnderWidget")
        pcall(EventRegistry.RegisterCallback, EventRegistry, "EditMode.Exit", Exit, "PawnderWidget")
    elseif EditModeManagerFrame and hooksecurefunc then
        pcall(hooksecurefunc, EditModeManagerFrame, "EnterEditMode", Enter)
        pcall(hooksecurefunc, EditModeManagerFrame, "ExitEditMode", Exit)
    end
end

-- care and companion changes show right away
do
    local prev = hooks.companionOut
    hooks.companionOut = function(...) if prev then prev(...) end; C_Timer.After(0.5, Update) end
    local prevGone = hooks.companionGone
    hooks.companionGone = function(...) if prevGone then prevGone(...) end; C_Timer.After(0.5, Update) end
end

-- /pawnder widget [on|off|lock|unlock|reset|2d|3d|thoughts on|off|scale <0.5-2>]
do
    local prev = hooks.slash
    hooks.slash = function(cmd, arg)
        if cmd == "care" and (arg == "on" or arg == "off" or arg == "" or arg == nil) then
            local on = (arg == "on") or (arg ~= "off" and DB().careOff)
            if NS.setCare then NS.setCare(on and true or false) end
            A.Print("companion care " .. (on and "on." or "off. Your companions still keep you company, without needs, the Companion Frame or Pawboy."))
            return true
        end
        -- /pawnder rename [nickname]: name the companion that's out (empty: ask in a box; "reset": its own name)
        if cmd == "rename" then
            local n = C.Current()
            if not n then A.Print("take a companion out first.") return true end
            arg = (arg or ""):gsub("^%s+", ""):gsub("%s+$", "")
            if arg == "" then C.AskRename(n)
            elseif arg:lower() == "reset" then C.SetNick(n, nil)
            else C.SetNick(n, arg) end
            return true
        end
        if cmd ~= "widget" then return prev and prev(cmd, arg) end
        local db = DB()
        if arg == "" then db.widgetShow = not db.widgetShow
        elseif arg == "on" or arg == "show" then db.widgetShow = true
        elseif arg == "off" or arg == "hide" then db.widgetShow = false
        elseif arg == "lock" then db.widgetLocked = true
        elseif arg == "unlock" then db.widgetLocked = false
        elseif arg == "thoughts on" then db.widgetThoughts = true
        elseif arg == "thoughts off" then db.widgetThoughts = false
        elseif arg == "reset" then
            db.widgetPos, db.widgetScale = nil, 1
            if widget then DefaultPoint(widget) end
        elseif arg:match("^scale") then
            local v = tonumber(arg:match("^scale%s+([%d%.]+)"))
            if v then db.widgetScale = math.max(0.5, math.min(2, v)) end
        else
            A.Print("usage: /pawnder widget [on | off | reset | thoughts on | thoughts off | scale <0.5-2>]"
                .. (HAS_EDIT and "  (move it in Edit Mode)" or "  [lock | unlock]"))
            return true
        end
        A.Print(("Companion Frame: %s%s."):format(db.widgetShow and "shown" or "hidden",
            (not HAS_EDIT and db.widgetLocked) and ", locked" or ""))
        Update()
        return true
    end
end

---------------------------------------------------------------------------
-- Pawboy: a tiny handheld with your companion on its screen.
-- Open it with the Pawboy macro, its key binding, /pawboy, or by
-- clicking the status widget. Status along the top of its screen, care along
-- the bottom: the d-pad (on screen, or your controller's) picks, A does it,
-- B puts Pawboy away. Little chiptune chirps (/pawboy sound off).
-- Drag it anywhere; it goes away in combat.
---------------------------------------------------------------------------
local pawboy, PRefresh, Pixel
local LCD = { 0.79, 0.86, 0.6 }      -- the screen: soft green, like the mockup
local LCD_SAD = { 0.68, 0.72, 0.64 }

-- Pawboy's art (Media/pb_*): size drawn, and the size of its texture file
local ART = {
    pb_body = { 314, 376, 512, 512 },
    pb_pad = { 102, 99, 128, 128 }, pb_pad_up = { 102, 99, 128, 128 }, pb_pad_down = { 102, 99, 128, 128 },
    pb_pad_left = { 102, 99, 128, 128 }, pb_pad_right = { 102, 99, 128, 128 },
    pb_a = { 82, 84, 128, 128 }, pb_a_down = { 82, 84, 128, 128 }, pb_b = { 82, 84, 128, 128 }, pb_b_down = { 82, 84, 128, 128 },
    pb_l_snack = { 56, 21, 64, 32 }, pb_l_play = { 55, 21, 64, 32 }, pb_l_cuddle = { 56, 21, 64, 32 }, pb_l_nap = { 58, 21, 64, 32 },
    pb_l_shop = { 56, 21, 64, 32 }, pb_l_gear = { 56, 21, 64, 32 },
}
-- the meters: an empty one, and a full one drawn over it up to the right segment
for n, wh in pairs({ energy = { 222, 38 }, food = { 224, 41 }, play = { 224, 40 }, love = { 224, 41 } }) do
    ART["pb_m_" .. n .. "_empty"] = { wh[1], wh[2], 256, 64 }
    ART["pb_m_" .. n .. "_full"] = { wh[1], wh[2], 256, 64 }
end
for _, n in ipairs({ "snack", "play", "cuddle", "nap", "gear", "shop" }) do
    ART["pb_t_" .. n] = { 57, 57, 64, 64 }
    ART["pb_t_" .. n .. "_on"] = { 58, 57, 64, 64 }
end
local function Art(tex, name)
    local a = ART[name]
    tex:SetTexture(MEDIA .. name)
    if a then tex:SetTexCoord(0, a[1] / a[3], 0, a[2] / a[4]) end
    return tex
end

-- little chiptune chirps (Media/pb_snd_*.ogg), on the effects channel
local function Chirp(name) NS.kit.Sound(name, "pawboy") end -- (the kit's sound player)

-- some models sit higher in their box than others: nudge them down (or up) on
-- Pawboy's screen. By species or name; /pawboy nudge <px> sets one per companion.
local PAWBOY_NUDGE = { crocolisk = -14 }
local function Nudge(c, name)
    if c.pawboyNudge then return c.pawboyNudge end
    for _, s in ipairs({ c.species, name }) do
        if type(s) == "string" then
            local low = s:lower()
            for key, v in pairs(PAWBOY_NUDGE) do if low:find(key, 1, true) then return v end end
        end
    end
    return 0
end

local function BuildPawboy()
    if pawboy then return pawboy end
    local CARE = NS.care
    local f = CreateFrame("Frame", "PawnderPawboy", UIParent)
    pawboy = f
    f:SetSize(314, 376)
    f:SetFrameStrata("MEDIUM")
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function(self) self:StartMoving() end)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local p, _, rp, x, y = self:GetPoint()
        DB().pawboyPos = { p, rp, x, y }
    end)
    f:Hide()
    if UISpecialFrames then table.insert(UISpecialFrames, "PawnderPawboy") end
    local L = f:GetFrameLevel() or 1

    -- the screen sits behind the case; the case's window shows it (and rounds its corners)
    local lcd = CreateFrame("Frame", nil, f)
    lcd:SetPoint("TOPLEFT", 61, -70)
    lcd:SetSize(196, 143)
    lcd:SetFrameLevel(L + 1)
    local lcdBg = lcd:CreateTexture(nil, "BACKGROUND")
    lcdBg:SetAllPoints()
    -- the glass behind the screen: what you see while it's off (the screen fades in and out
    -- over it; the case stays on top). And the bright line it collapses to when switched off.
    local glass = CreateFrame("Frame", nil, f)
    glass:SetAllPoints(lcd)
    glass:SetFrameLevel(L)
    local glassBg = glass:CreateTexture(nil, "BACKGROUND")
    glassBg:SetAllPoints(); glassBg:SetColorTexture(0.08, 0.05, 0.12, 1)
    local glassLine = glass:CreateTexture(nil, "ARTWORK")
    glassLine:SetColorTexture(0.92, 0.95, 1, 1); glassLine:SetPoint("CENTER"); glassLine:Hide()
    f.lcd = lcd
    f.powerOn, f.poweredOff, f.screenDark = false, false, false

    -- behind the pet: a painting of where you are, in full colour, like Pawnder's pages
    local artClip = CreateFrame("Frame", nil, lcd)
    artClip:SetAllPoints()
    artClip:SetFrameLevel(L + 2)
    if artClip.SetClipsChildren then artClip:SetClipsChildren(true) end
    local art = CreateFrame("Frame", nil, artClip)
    local artTex = {}
    for i = 1, 4 do
        artTex[i] = art:CreateTexture(nil, "BACKGROUND")
        -- (no snapping each piece to whole pixels: at some sizes that left a hairline gap)
        if artTex[i].SetSnapToPixelGrid then artTex[i]:SetSnapToPixelGrid(false); artTex[i]:SetTexelSnappingBias(0) end
    end
    local SW, SH = 196, 143 -- (each design's screen size, from ApplyDesign)
    function f.ArtBox() return SW, SH end -- (for tests)
    local shownArt
    local function SetArt(key, sad)
        local src = CARE and CARE.ArtSource and CARE.ArtSource(key)
        if not src then for _, t in ipairs(artTex) do t:Hide() end return end
        if shownArt ~= key then
            shownArt = key
            for _, t in ipairs(artTex) do t:Hide(); t:SetTexCoord(0, 1, 0, 1) end
            -- only the painting's well-filled middle ever shows (some have blank or faded
            -- edges, the bottom most of all), and a little past every edge of the screen
            -- (the screen trims what hangs over), so no edge can fall short of it
            local PAD = 2
            local CL, CR, CT, CB = src.file and 0 or 0.04, src.file and 0 or 0.04, src.file and 0 or 0.03, src.file and 0 or 0.12
            local useW, useH = src.w * (1 - CL - CR), src.h * (1 - CT - CB)
            local sc = math.max((SW + PAD * 2) / useW, (SH + PAD * 2) / useH)
            local w, h = src.w * sc, src.h * sc
            local top, bottom = CT * h, h * (1 - CB) -- (the usable band, from the painting's top)
            local focus = src.file and 0.5 or 0.58 -- paintings: around the horizon
            local y = math.max(top + PAD, math.min(bottom - SH - PAD, focus * h - SH / 2)) -- (the screen's top, down the painting)
            local left = CL * w + ((1 - CL - CR) * w - SW) / 2
            art:ClearAllPoints()
            art:SetSize(w, h)
            art:SetPoint("TOPLEFT", artClip, "TOPLEFT", -left, y)
            if src.tiles then
                local sx, sy = w / 320, h / 384
                for i, pp in ipairs({ { 0, 0, 256, 256 }, { 256, 0, 64, 256 }, { 0, 256, 256, 128 }, { 256, 256, 64, 128 } }) do
                    local t = artTex[i]
                    t:ClearAllPoints()
                    t:SetTexture(src.tiles[i])
                    t:SetPoint("TOPLEFT", art, "TOPLEFT", pp[1] * sx, -pp[2] * sy)
                    t:SetSize(pp[3] * sx, pp[4] * sy)
                    t:Show()
                end
            else
                local t = artTex[1]
                t:ClearAllPoints(); t:SetAllPoints(art)
                if src.atlas then t:SetAtlas(src.atlas) else t:SetTexture(src.file) end
                t:Show()
            end
        end
        -- tinted for the time of day; washed out and dimmer while it's sad
        local r, g, b = 1, 1, 1
        if key ~= "home" and CARE.Tint then r, g, b = CARE.Tint() end
        local dimBy = sad and 0.75 or 1
        for _, t in ipairs(artTex) do
            if t.SetDesaturated then t:SetDesaturated(sad and true or false) end
            t:SetVertexColor(r * dimBy, g * dimBy, b * dimBy)
        end
    end
    local prevScene = hooks.sceneChanged
    hooks.sceneChanged = function()
        if prevScene then pcall(prevScene) end
        shownArt = nil
        if f:IsShown() and PRefresh then pcall(PRefresh) end
    end

    -- the letters: Fredoka, round and friendly like the case's logo (SIL Open Font License, Media/Fredoka-OFL.txt)
    local FONT = MEDIA .. "Fredoka.ttf"
    function Pixel(fs, size)
        pcall(fs.SetFont, fs, FONT, size or 10, "")
        local got = fs:GetFont()
        if not (type(got) == "string" and got:lower():find("fredoka")) then fs:SetFontObject("GameFontHighlightSmall") end
        fs:SetTextColor(0.27, 0.15, 0.3); fs:SetShadowOffset(0, 0)
        return fs
    end

    -- translucent bands across the top (status) and bottom (care) of the screen
    local bands = CreateFrame("Frame", nil, lcd)
    bands:SetAllPoints()
    bands:SetFrameLevel(L + 5) -- (over the storm, L + 4: the UI stays clear)
    local TOP_H, BOT_H = 38, 40
    for _, b in ipairs({ { "TOP", TOP_H, -1 }, { "BOTTOM", BOT_H, 1 } }) do
        local t = bands:CreateTexture(nil, "BACKGROUND")
        t:SetPoint(b[1] .. "LEFT"); t:SetPoint(b[1] .. "RIGHT"); t:SetHeight(b[2])
        t:SetColorTexture(0.33, 0.17, 0.36, 0.22)
        local edge = bands:CreateTexture(nil, "BORDER")
        edge:SetPoint(b[1] .. "LEFT", 0, b[3] * b[2]); edge:SetPoint(b[1] .. "RIGHT", 0, b[3] * b[2]); edge:SetHeight(1)
        edge:SetColorTexture(0.33, 0.17, 0.36, 0.45)
    end

    -- status: the four meters, two by two in the top band
    -- (laid out to match Pawboy's screen; each meter's art comes from the core's needs)
    local METERS = {}
    for _, id in ipairs({ "energy", "hunger", "fun", "love" }) do METERS[#METERS + 1] = { id, NS.needs.Get(id).art } end
    local status = {}
    for i, d in ipairs(METERS) do
        local col, row = (i - 1) % 2, math.floor((i - 1) / 2)
        local a = ART["pb_m_" .. d[2] .. "_empty"]
        local w = 90
        local h = math.floor(w * a[2] / a[1] + 0.5)
        local empty = Art(bands:CreateTexture(nil, "ARTWORK"), "pb_m_" .. d[2] .. "_empty")
        empty:SetSize(w, h)
        empty:SetPoint("TOPLEFT", 6 + col * 94, -3 - row * 17)
        local full = Art(bands:CreateTexture(nil, "ARTWORK", nil, 1), "pb_m_" .. d[2] .. "_full")
        full:SetPoint("TOPLEFT", empty)
        full:SetHeight(h)
        status[d[1]] = { full = full, w = w, art = "pb_m_" .. d[2] .. "_full" }
    end
    -- n of 6 segments: the full meter shown up to the end of the nth one
    local function SetMeter(s, n)
        if n <= 0 then s.full:Hide() return end
        local a = ART[s.art]
        local frac = n >= 6 and 1 or (109 + 50 * n - 2) / 445
        s.full:SetWidth(s.w * frac)
        s.full:SetTexCoord(0, frac * a[1] / a[3], 0, a[2] / a[4])
        s.full:Show()
    end

    -- its thoughts in a little bubble over the meters (just for a moment, then the meters are back)
    local bubble = CreateFrame("Frame", nil, bands)
    bubble:SetFrameLevel(L + 6)
    bubble:SetPoint("CENTER", bands, "TOP", 0, -TOP_H / 2)
    bubble:SetSize(170, 20)
    Box(bubble, { 1, 0.97, 0.9, 0.95 }, { 0.45, 0.25, 0.5, 1 }, 1, 6)
    local line = Pixel(bubble:CreateFontString(nil, "OVERLAY"), 9)
    line:SetPoint("CENTER", 0, 0); line:SetWidth(176); line:SetJustifyH("CENTER")
    line:SetWordWrap(true); line:SetMaxLines(2)
    local tail = {}
    for i, sz in ipairs({ 6, 4 }) do
        local d = bubble:CreateTexture(nil, "OVERLAY")
        d:SetTexture(MEDIA .. "dot"); d:SetSize(sz, sz); d:SetVertexColor(1, 0.97, 0.9)
        d:SetPoint("TOP", bubble, "BOTTOM", -14 - (i - 1) * 6, -2 - (i - 1) * 5)
        tail[i] = d
    end
    local Colorize = ColorLine
    f.Colorize = Colorize
    local function SetLine(text)
        line:SetText(Colorize(text) or "")
        local shown = text and text ~= ""
        bubble:SetShown(shown)
        if shown then
            local tw = math.min(176, (line:GetStringWidth() or 100) + 2)
            line:SetWidth(tw)
            bubble:SetSize(tw + 14, math.max(TOP_H - 6, (line:GetStringHeight() or 10) + 8))
        end
    end
    local middle = Pixel(bands:CreateFontString(nil, "OVERLAY"), 11)
    middle:SetPoint("CENTER", 0, 0); middle:SetWidth(180)

    -- the pet, in the middle of the screen
    local model
    if pcall(function() model = CreateFrame("PlayerModel", nil, lcd) end) and model then
        -- like Pawnder's own scenes: a roomy box (same shape as the pages' 220x160) standing
        -- on the care band, so the pet is framed whole, feet just above the band. Its top
        -- reaches up under the see-through meter band, which only big pets ever touch.
        model:SetSize(132, 96)
        model:SetPoint("BOTTOM", lcd, "BOTTOM", 0, 40)
        model:SetFrameLevel(L + 3)
        model:Hide()
    end
    local flat = lcd:CreateTexture(nil, "ARTWORK")
    flat:SetSize(50, 50); flat:SetPoint("CENTER", 0, 4)

    -- Sad: a storm. The screen dims and cools, a window's light falls across the painting
    -- and the pet (its bars throwing shadows, rain trickling down the glass), and now and
    -- then lightning flashes: the screen lights up, the window shadow snaps sharp, and
    -- thunder rolls in a moment later. It sits over the pet and under the meters and
    -- buttons. With motion off: the dim and a still window shadow only.
    local storm = CreateFrame("Frame", nil, lcd)
    storm:SetAllPoints(); storm:SetFrameLevel(L + 4)
    if storm.SetClipsChildren then storm:SetClipsChildren(true) end
    local dim = storm:CreateTexture(nil, "BACKGROUND")
    dim:SetAllPoints(); dim:SetColorTexture(0.05, 0.06, 0.16, 0.5)
    local winSoft = storm:CreateTexture(nil, "ARTWORK")
    winSoft:SetAllPoints(); winSoft:SetTexture(MEDIA .. "pb_sad_window_soft"); winSoft:SetBlendMode("ADD")
    winSoft:SetVertexColor(0.7, 0.74, 0.95)
    local winSharp = storm:CreateTexture(nil, "ARTWORK", nil, 1)
    winSharp:SetAllPoints(); winSharp:SetTexture(MEDIA .. "pb_sad_window_sharp"); winSharp:SetBlendMode("ADD")
    winSharp:SetVertexColor(0.85, 0.88, 1)
    local flash = storm:CreateTexture(nil, "OVERLAY")
    flash:SetAllPoints(); flash:SetColorTexture(0.85, 0.88, 1, 1); flash:SetBlendMode("ADD")
    -- raindrops on the glass: little shadow streaks sliding down through the window's light
    local drops = {}
    for i = 1, 14 do
        local d = storm:CreateTexture(nil, "ARTWORK", nil, 2)
        d:SetColorTexture(0.03, 0.04, 0.1, 0.55); d:SetSize(1.5, 5 + (i % 4) * 2)
        drops[i] = { tex = d, x = 40 + (i * 37) % 130, y = (i * 23) % 150, v = 9 + (i % 5) * 4 }
    end
    storm:Hide()
    local stormOn, nextFlash, flashT, thunderAt = false, 0, nil, nil
    local function StormMotion() return not (NS.wallet and NS.wallet.Set and NS.wallet.Set("motion") == false) end
    local function SetStorm(on)
        if on == stormOn then return end
        stormOn = on
        storm:SetShown(on)
        flashT, thunderAt = nil, nil
        nextFlash = GetTime() + 3 + math.random() * 5
        winSoft:SetAlpha(0.3); winSharp:SetAlpha(0); flash:SetAlpha(0)
    end
    f.SetStorm = SetStorm -- (for tests)
    storm:SetScript("OnUpdate", function(_, elapsed)
        local now = GetTime()
        local moving = StormMotion()
        for _, d in ipairs(drops) do
            d.tex:SetShown(moving)
            if moving then
                d.y = d.y + d.v * (elapsed or 0)
                if d.y > 150 then d.y = -8; d.x = 40 + math.random() * 130 end
                d.tex:ClearAllPoints(); d.tex:SetPoint("TOPLEFT", storm, "TOPLEFT", d.x + d.y * 0.42, -d.y)
            end
        end
        -- (still, with motion off; and no storm over the shop or a menu, or while the screen's off)
        if not moving or f.screen or f.screenDark then
            winSoft:SetAlpha(0.3); winSharp:SetAlpha(0); flash:SetAlpha(0); thunderAt = nil
            if flashT then flashT = nil; nextFlash = now + 4 end
            return
        end
        -- lightning: a flicker pair now and then, and thunder a moment after
        if not flashT and now >= nextFlash then flashT = now; thunderAt = now + 0.6 + math.random() * 1.2 end
        local b = 0
        if flashT then
            local t = now - flashT
            -- (a bright flash, a dip, a second flicker, fading)
            if t < 0.08 then b = 1 elseif t < 0.16 then b = 0.35 elseif t < 0.24 then b = 0.75
            elseif t < 0.9 then b = 0.75 * (1 - (t - 0.24) / 0.66) else flashT = nil; nextFlash = now + 6 + math.random() * 10 end
        end
        if thunderAt and now >= thunderAt then thunderAt = nil; Chirp("thunder") end
        flash:SetAlpha(b * 0.45)
        winSharp:SetAlpha(b * 0.85)
        winSoft:SetAlpha(0.3 * (1 - b) + 0.1)
    end)

    -- the menu strip along the bottom
    local MENU = { { "feed", "snack" }, { "play", "play" }, { "cuddle", "cuddle" }, { "nap", "nap" }, { "shop", "shop" }, { "page", "gear" } }
    local NOT_CARE = { page = true, shop = true }
    local tiles, sel = {}, 1
    local rowArt = {} -- (each button's picture right now: the row's animation turns it)
    local onPet = false -- (d-pad up from the menu: the pet itself is picked, and A pets it)
    local label = Art(bands:CreateTexture(nil, "OVERLAY"), "pb_l_snack")
    label:SetSize(42, 16); label:SetPoint("BOTTOM", 0, BOT_H - 7)
    local function CanCare() return C.Current() and CARE and CARE.Pace() ~= "off" end
    local function Mark()
        for i, t in ipairs(tiles) do
            rowArt[i] = "pb_t_" .. MENU[i][2] .. ((i == sel and not onPet) and "_on" or "")
            Art(t.tex, rowArt[i])
            t:SetAlpha((NOT_CARE[MENU[i][1]] or CanCare()) and 1 or 0.4)
        end
        -- (every button has its name, Shop and Settings too)
        Art(label, "pb_l_" .. MENU[sel][2])
        local untilT = rawget(label, "untilT") -- (a number once set)
        label:SetShown(GetTime() < (type(untilT) == "number" and untilT or 0) and not onPet)
        if f.PetMark then f.PetMark(onPet) end
    end
    -- the chosen item's name pops up for a moment, then gets out of the pet's way
    local function Flash()
        label.untilT = GetTime() + 1.5
        Mark()
        C_Timer.After(1.6, Mark)
    end
    local function Do(i)
        local what = MENU[i][1]
        -- Settings sweeps in (left to right, like going deeper into a menu); the shop opens
        -- through the Magical Menagerie's rabbit
        local function Open(name)
            if NS.pawboyTransition then NS.pawboyTransition(name == "shop" and "rabbit" or "sweep", function() f.OpenScreen(name) end)
            else f.OpenScreen(name) end
        end
        if what == "page" then Chirp("select"); Open("settings") return end
        if what == "shop" then Open("shop") return end -- (the shop plays its own sounds)
        if not CanCare() then Chirp("nope") return end
        -- treats in your bag: Snack asks which one to share
        if what == "feed" and NS.wallet and #NS.wallet.BagList() > 1 then Chirp("select"); f.OpenScreen("bag") return end
        -- more than one toy: Play asks which one
        if what == "play" and NS.wallet and NS.wallet.ToyCount() > 1 then Chirp("select"); f.OpenScreen("toybox") return end
        CARE.Do(what, true) -- (its sound and burst: Care's Feedback, the same as everywhere)
        if PRefresh then pcall(PRefresh) end
    end
    -- Petting: click the pet, or d-pad up to pick it and A. It counts as a cuddle the way
    -- /pet at it does (once every 20 seconds); in between it still loves the attention.
    local petF = CreateFrame("Button", nil, lcd)
    petF:SetSize(132, 96); petF:SetPoint("BOTTOM", lcd, "BOTTOM", 0, 40)
    petF:SetFrameLevel(L + 5) -- (its hand and sparkles over the storm too)
    -- the petting hand: hovers over the pet while it's picked; A (or a click) gives it a stroke
    local petMark = petF:CreateTexture(nil, "OVERLAY", nil, 2)
    petMark:SetTexture(MEDIA .. "pb_pethand"); petMark:SetSize(30, 30); petMark:Hide()
    local petSpark = petF:CreateTexture(nil, "OVERLAY", nil, 3)
    petSpark:SetTexture(MEDIA .. "pb_petspark"); petSpark:SetTexCoord(0, 1, 0, 80 / 128)
    petSpark:SetSize(20.2, 12.6); petSpark:Hide()
    local strokeT
    local petWanted = false
    local function MotionOn() return not (NS.wallet and NS.wallet.Set and NS.wallet.Set("motion") == false) end
    -- Care bursts: a pop of little sprites (pb_fx) round the pet for each kind of care
    local FX = {
    bubble = { 0.0078, 0.2422, 0.0078, 0.2305, 1.053 },
    heart = { 0.2578, 0.4922, 0.0078, 0.2070, 1.176 },
    heart_s = { 0.5078, 0.7422, 0.0078, 0.2148, 1.132 },
    note1 = { 0.7578, 0.9570, 0.0078, 0.2422, 0.850 },
    note2 = { 0.0078, 0.2188, 0.2578, 0.4922, 0.900 },
    swoosh = { 0.2578, 0.4922, 0.2578, 0.4805, 1.053 },
    spark = { 0.5078, 0.7188, 0.2578, 0.4922, 0.900 },
    spark_s = { 0.7578, 0.9688, 0.2578, 0.4922, 0.900 },
    paw = { 0.0078, 0.2422, 0.5078, 0.7109, 1.154 },
    paw_s = { 0.2578, 0.4922, 0.5078, 0.7227, 1.091 },
    flower1 = { 0.5078, 0.7031, 0.5078, 0.7422, 0.833 },
    flower2 = { 0.7578, 0.9922, 0.5078, 0.7031, 1.200 },
    }
    local BURSTS = { -- { sprite, size }, and how they move
        feed = { { "paw", 13 }, { "spark", 12 }, { "paw_s", 9 }, { "spark_s", 8 }, { "spark_s", 9 } },
        play = { { "note1", 13 }, { "swoosh", 14 }, { "note2", 12 }, { "spark", 11 }, { "spark_s", 8 } },
        cuddle = { { "heart", 20 }, { "bubble", 17 }, { "heart_s", 9 }, { "heart_s", 8 }, { "heart_s", 9 } },
        nap = { { "flower1", 13 }, { "flower2", 14 }, { "flower1", 10 }, float = true },
        pet = { { "bubble", 15 }, { "heart_s", 9 }, { "heart_s", 8 }, { "heart_s", 7 } },
        cheered = { { "spark", 14 }, { "heart", 16 }, { "note1", 11 }, { "spark_s", 9 }, { "note2", 11 }, { "spark", 12 } },
    }
    local parts = {}
    for i = 1, 10 do
        local t = petF:CreateTexture(nil, "OVERLAY", nil, 4)
        t:SetTexture(MEDIA .. "pb_fx"); t:Hide()
        parts[i] = { tex = t }
    end
    local function Burst(kind)
        local set = BURSTS[kind]
        if not set then return end
        local now = GetTime()
        for i, p in ipairs(parts) do
            local sp = set[i]
            if not sp then p.t0 = nil; p.tex:Hide()
            else
                local def = FX[sp[1]]
                p.tex:SetTexCoord(def[1], def[2], def[3], def[4])
                p.w, p.h = sp[2] * math.min(def[5], 1.3), sp[2] / math.max(def[5], 0.77) * math.min(def[5], 1)
                p.t0 = now + (i - 1) * 0.05
                p.float = set.float
                p.life = set.float and 2.0 or 1.15
                if sp[1] == "bubble" then -- (a speech bubble rises straight up over the pet)
                    p.x, p.y, p.vx, p.vy = 0, 8, 0, 14
                else
                    local a = math.rad(90 + (math.random() * 2 - 1) * 70)
                    local v = set.float and 14 or (40 + math.random() * 30)
                    p.x, p.y = (math.random() * 2 - 1) * 18, 4 + math.random() * 12
                    p.vx, p.vy = math.cos(a) * v, math.sin(a) * v
                end
                p.seed = math.random() * 6
            end
        end
    end
    f.Burst = Burst
    local function Parts(now)
        local moving = MotionOn()
        for _, p in ipairs(parts) do
            if p.t0 then
                local t = now - p.t0
                if t < 0 then p.tex:Hide()
                elseif t > p.life then p.t0 = nil; p.tex:Hide()
                else
                    local x, y = p.x, p.y
                    if moving then
                        if p.float then -- drifting up, swaying
                            x = x + p.vx * t * 0.4 + math.sin(t * 3 + p.seed) * 5; y = y + 10 * t + 6
                        else
                            x = x + p.vx * t; y = y + p.vy * t - 45 * t * t -- (thrown out, then falling back a little)
                        end
                    end
                    local pop = math.min(1, t / 0.12) -- (pops in)
                    local k = 0.4 + 0.6 * pop
                    p.tex:SetSize(p.w * k, p.h * k)
                    p.tex:SetAlpha(t < p.life * 0.7 and 1 or (p.life - t) / (p.life * 0.3))
                    p.tex:ClearAllPoints(); p.tex:SetPoint("CENTER", petF, "CENTER", x, y)
                    p.tex:Show()
                end
            end
        end
    end
    petF:SetScript("OnUpdate", function()
        local now = GetTime()
        local stroking = strokeT and now - strokeT < 1.0
        if petMark:IsShown() and not stroking and not petWanted then petMark:Hide() end -- (finished, and you've moved on)
        if petMark:IsShown() then
            local x, y, rot = 8, -22, 0 -- (just above the middle of the screen, clear of the status bars)
            if stroking and MotionOn() then
                -- two strokes along its back: across, pressing down a little, the hand tipping as it goes
                local p = (now - strokeT) / 1.0
                local w = math.sin(p * math.pi * 4)
                x = 8 - 12 * w
                y = -28 - 5 * math.abs(w) + 6 * (1 - math.min(1, p * 4)) -- (comes down onto it first)
                rot = 0.18 * w
            elseif MotionOn() then
                y = -22 + math.sin(now * 5) * 2 -- (hovering, bobbing)
            end
            petMark:ClearAllPoints(); petMark:SetPoint("CENTER", petF, "CENTER", x, y)
            petMark:SetRotation(rot)
            -- the little "!" marks pop up over the hand while it pets
            if stroking then
                local q = (now - strokeT) / 1.0
                petSpark:ClearAllPoints()
                petSpark:SetPoint("BOTTOMLEFT", petMark, "TOPLEFT", -5, -4 + (MotionOn() and q * 4 or 0))
                petSpark:SetAlpha(q < 0.75 and 1 or (1 - q) / 0.25)
                petSpark:SetShown(math.floor(q * 8) % 2 == 0 or q > 0.3) -- (a quick flicker, then steady)
            else petSpark:Hide() end
        else petSpark:Hide() end
        Parts(now)
    end)
    function f.PetMark(on)
        petWanted = on
        local busy = strokeT and GetTime() - strokeT < 1.0
        petMark:SetShown((on or busy) and not f.screen)
    end
    local function PetIt()
        if f.screen then return end
        if not CanCare() then Chirp("nope") return end
        local did = hooks.companionCare and hooks.companionCare(C.Current(), "nice", "pet")
        if not did then CARE.Feedback("cuddle", "pet") end -- (between counted cuddles it still loves the attention)
        strokeT = GetTime()
        petMark:Show() -- (the hand comes to pet it, also for a click)
        if PRefresh then pcall(PRefresh) end
    end
    f.PetIt = PetIt
    petF:SetScript("OnClick", function() onPet = true; Mark(); PetIt() end)
    petF:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText("Pet", 1, 1, 1); GameTooltip:Show()
    end)
    petF:SetScript("OnLeave", function() GameTooltip:Hide() end)

    for i, m in ipairs(MENU) do
        local b = CreateFrame("Button", nil, lcd)
        b:SetSize(29, 29)
        b:SetPoint("BOTTOM", lcd, "BOTTOMLEFT", 98 + (i - 3.5) * 31.5, 5)
        b:SetFrameLevel(L + 6)
        b.tex = b:CreateTexture(nil, "ARTWORK")
        b.tex:SetAllPoints()
        b:SetScript("OnClick", function() sel = i; onPet = false; Flash(); Do(i) end)
        b:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText(({ feed = "Share a snack", play = "Play", cuddle = "Cuddle", nap = "Tuck in", shop = "Shop", page = "Settings" })[m[1]], 1, 1, 1)
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        tiles[i] = b
    end
    -- the row comes alive: the chosen button rises and grows a touch, the rest sink a little,
    -- and a gentle wave runs along them. Only the pictures move (the buttons, and where you
    -- click, stay put); each glides to where it's going.
    local rowAnim = CreateFrame("Frame", nil, lcd)
    local lastRowT
    local rowY, rowS = {}, {}
    -- when the screen comes on (after the boot screen, or the quick power-on), the buttons
    -- wave up onto it from below, one after another; until then they wait out of sight
    local rowIntro, rowWaiting = nil, false
    local INTRO_DROP, INTRO_STEP, INTRO_TIME = 42, 0.07, 0.42
    function f.RowWait() rowWaiting = true; rowIntro = nil end
    function f.RowIntro() rowWaiting = false; rowIntro = GetTime() end
    function f.RowY(i) return rowY[i] end -- (for tests)
    rowAnim:SetScript("OnUpdate", function()
        local now = GetTime()
        local dt = lastRowT and math.min(now - lastRowT, 0.1) or 0
        lastRowT = now
        local moving = not (NS.wallet and NS.wallet.Set and NS.wallet.Set("motion") == false)
        local glide = moving and math.min(1, dt * 12) or 1
        if not moving then rowWaiting, rowIntro = false, nil end
        if rowIntro and now - rowIntro > INTRO_STEP * (#tiles - 1) + INTRO_TIME then rowIntro = nil end
        for i, b in ipairs(tiles) do
            local on = i == sel and not onPet
            local ty, ts = on and 3 or -1.5, on and 1.12 or 0.95
            if moving then ty = ty + 0.8 * math.sin(now * 2.2 - i * 0.8) end
            rowY[i] = (rowY[i] or ty) + (ty - (rowY[i] or ty)) * glide
            rowS[i] = (rowS[i] or ts) + (ts - (rowS[i] or ts)) * glide
            local alpha = 1
            if rowWaiting then rowY[i], alpha = -INTRO_DROP, 0
            elseif rowIntro then
                local t = now - rowIntro - (i - 1) * INTRO_STEP
                if t < 0 then rowY[i], alpha = -INTRO_DROP, 0
                elseif t < INTRO_TIME then
                    local p = t / INTRO_TIME
                    local e = 1 + 2.7 * (p - 1) ^ 3 + 1.7 * (p - 1) ^ 2 -- (up, a touch past, and settles)
                    rowY[i] = -INTRO_DROP + (ty + INTRO_DROP) * e
                    alpha = math.min(1, p * 3)
                end
            end
            b.tex:SetAlpha(alpha)
            -- a gentle rock with the wave (tipping with its slope, like bobbing on water)
            local a = moving and math.rad(3.5) * math.cos(now * 2.2 - i * 0.8) or 0
            local art = rowArt[i] and ART[rowArt[i]]
            local u1, v1 = art and art[1] / art[3] or 1, art and art[2] / art[4] or 1
            local c, sn = math.cos(a), math.sin(a)
            local function UV(dx, dy) return (0.5 + c * dx - sn * dy) * u1, (0.5 + sn * dx + c * dy) * v1 end
            local ulx, uly = UV(-0.5, -0.5)
            local llx, lly = UV(-0.5, 0.5)
            local urx, ury = UV(0.5, -0.5)
            local lrx, lry = UV(0.5, 0.5)
            b.tex:SetTexCoord(ulx, uly, llx, lly, urx, ury, lrx, lry)
            b.tex:ClearAllPoints()
            b.tex:SetPoint("CENTER", b, "CENTER", 0, rowY[i])
            b.tex:SetSize(29 * rowS[i], 29 * rowS[i])
        end
    end)

    -- the case itself, over the screen
    local case = CreateFrame("Frame", nil, f)
    case:SetAllPoints()
    case:SetFrameLevel(L + 8)
    local caseTex = case:CreateTexture(nil, "ARTWORK")
    caseTex:SetAllPoints()

    -- d-pad, A and B: drawn over the case's own, so they can be pressed in.
    -- Each design (Pawnder_Designs.lua) has its own case and buttons, and its own
    -- numbers for where the screen and the controls are.
    local ctl = CreateFrame("Frame", nil, f)
    ctl:SetAllPoints()
    ctl:SetFrameLevel(L + 9)
    local pad = ctl:CreateTexture(nil, "ARTWORK")
    local aTex = ctl:CreateTexture(nil, "ARTWORK")
    local bTex = ctl:CreateTexture(nil, "ARTWORK")
    -- where the controls are, for the click areas (they don't move when a button is pressed)
    local padAt, aAt, bAt = CreateFrame("Frame", nil, ctl), CreateFrame("Frame", nil, ctl), CreateFrame("Frame", nil, ctl)
    for _, a in ipairs({ padAt, aAt, bAt }) do a:SetSize(1, 1) end
    -- the Default Pawboy: the original art (Media/pb_*)
    local DEFAULT = { w = 314, h = 376, screen = { 61, 70, 196, 143 },
                      pad = { 82, 283, 101, 98 }, a = { 251, 263, 52, 53 }, b = { 196, 286, 52, 53 } }
    local design, D = nil, nil
    local function Piece(tex, name)
        local kind = name:match("^(%a+)")
        if not D then
            local at = DEFAULT[kind]
            Art(tex, "pb_" .. name); tex:Show()
            tex:ClearAllPoints(); tex:SetSize(at[3], at[4]); tex:SetPoint("CENTER", f, "TOPLEFT", at[1], -at[2])
            return
        end
        local p = D[name]
        -- a design whose resting controls are part of its case only draws the pressed ones
        if not p then tex:Hide() return end
        tex:Show()
        tex:SetTexture(MEDIA .. "pbd_" .. design .. "_buttons")
        tex:SetTexCoord(p[5], p[6], p[7], p[8])
        tex:ClearAllPoints(); tex:SetSize(p[3], p[4]); tex:SetPoint("TOPLEFT", f, "TOPLEFT", p[1], -p[2])
    end
    -- The strap (bought in the shop, Pawnder_Wallet.lua): its loop tucks behind the right
    -- ear and it hangs down the side in four pieces, each swinging from the end of the one
    -- above. It sways slowly; presses and Pawboy coming out or going away give it a nudge.
    -- Each piece is a narrow strip (64 x 256) with its pivot at the centre, drawn in a square
    -- and turned with SetTexCoord (the strip's sides are clear, so the corners stay empty).
    -- The design says where a strap's knot meets its right ear (D.strap = { x, y, lean, size,
    -- rest, wall }); each strap knows how far down its own knot is, so every knot sits there.
    local STRAP_SEG = { 59.3, 74.1, 71.1, 91.9 } -- loop + knot, upper, middle, lower (Default's units)
    local STRAP_CELL = 197.6
    local STRIP = 64 / 256 -- (a piece's width over its height)
    -- turn a strip piece: positive leans its bottom out to the right
    local function Turn(t, a, strip)
        strip = strip or STRIP
        local c, s = math.cos(a), math.sin(a)
        local function UV(dx, dy) return 0.5 + (c * dx - s * dy) / strip, 0.5 + (s * dx + c * dy) end
        local ulx, uly = UV(-0.5, -0.5)
        local llx, lly = UV(-0.5, 0.5)
        local urx, ury = UV(0.5, -0.5)
        local lrx, lry = UV(0.5, 0.5)
        t:SetTexCoord(ulx, uly, llx, lly, urx, ury, lrx, lry)
    end
    local strapBack = CreateFrame("Frame", nil, f) -- (the loop's leg, behind the case: it runs into the ear)
    strapBack:SetAllPoints(); strapBack:SetFrameLevel(L + 7)
    local strapFront = CreateFrame("Frame", nil, f)
    strapFront:SetAllPoints(); strapFront:SetFrameLevel(L + 10)
    local sp = { [0] = strapBack:CreateTexture(nil, "ARTWORK") }
    for k = 1, 4 do sp[k] = strapFront:CreateTexture(nil, "ARTWORK", nil, 5 - k) end -- (upper pieces over lower)
    for k = 0, 4 do sp[k]:SetSize(STRAP_CELL, STRAP_CELL); sp[k]:Hide() end
    local strap = { id = nil, th = { 0, 0, 0, 0 }, om = { 0, 0, 0, 0 }, t = 0, acc = 0, jx = {}, jy = {} }
    -- charm mounts (five per strap, Pawnder_Wallet.lua): where each is right now, in Pawboy's units
    local function SlotAt(i)
        local def = strap.id and NS.wallet and NS.wallet.BY_ID.strap[strap.id]
        local sl = def and def.slots and def.slots[i]
        if not sl or not strap.jx[sl[1]] then return nil end
        local k = (D and D.strap and D.strap[4]) or 1
        local a = math.rad(strap.th[sl[1]])
        local along, across = sl[2] * k, sl[3] * k
        return strap.jx[sl[1]] + math.sin(a) * along + math.cos(a) * across,
               strap.jy[sl[1]] + math.cos(a) * along - math.sin(a) * across, a
    end
    f.StrapSlot = SlotAt
    -- Charms (Pawnder_Wallet.lua): one on each mount you've filled, each a little pendulum
    -- hanging straight down from its mount: when the strap swings it lags, swings and settles.
    -- Each is a 128 x 256 strip, its pivot (just above the ring) at the centre.
    local CHARM_CELL = 120 -- (the strip's height on screen, times the strap's size)
    local charms = {}
    for i = 1, 5 do
        local t = strapFront:CreateTexture(nil, "OVERLAY", nil, i) -- (they overlap: each in front of the ones below it)
        t:Hide()
        charms[i] = { tex = t, phi = 0, om = 0 }
    end
    local charmPreview -- { slot, id }: trying one on in the shop
    local function CharmId(i)
        if charmPreview and charmPreview[1] == i then return charmPreview[2] end
        return NS.wallet and NS.wallet.Charm and NS.wallet.Charm(i) or "none"
    end
    local function ApplyCharms()
        local size = CHARM_CELL * ((D and D.strap and D.strap[4]) or 1)
        for i, c in ipairs(charms) do
            local id = strap.id and CharmId(i) or "none"
            if id ~= "none" and id ~= c.id then c.phi, c.om, c.px = 0, 0, nil end
            c.id = id
            if id == "none" then c.tex:Hide()
            else
                c.tex:SetTexture(MEDIA .. "charms\\ch_" .. id, "CLAMP", "CLAMP")
                c.tex:SetSize(size, size); c.tex:Show()
            end
        end
    end
    local lastCharmT
    local function PlaceCharms()
        local now = GetTime()
        local dt = lastCharmT and math.min(math.max(now - lastCharmT, 0), 0.05) or 0
        lastCharmT = now
        local moving = not (NS.wallet and NS.wallet.Set and NS.wallet.Set("motion") == false)
        for i, c in ipairs(charms) do
            if c.id and c.id ~= "none" then
                local x, y = SlotAt(i)
                if not x then c.tex:Hide()
                else
                    if moving and dt > 0 and c.px then
                        -- the mount's sideways speed and push: the charm swings against it
                        local vx = (x - c.px) / dt
                        local ax = math.max(-1200, math.min(1200, (vx - (c.vx or vx)) / dt))
                        c.vx = vx
                        local steps = math.max(1, math.ceil(dt / (1 / 120)))
                        local h = dt / steps
                        for _ = 1, steps do
                            local breeze = 5 * math.sin(now * 1.3 + i * 1.9) + 3 * math.sin(now * 2.7 + i * 0.7)
                            local acc = -70 * c.phi - ax / 9 * math.cos(c.phi) - 1.6 * c.om + breeze
                            c.om = c.om + acc * h; c.phi = c.phi + c.om * h
                        end
                        if c.phi > 0.9 then c.phi, c.om = 0.9, -c.om * 0.5 elseif c.phi < -0.9 then c.phi, c.om = -0.9, -c.om * 0.5 end
                    elseif not moving then c.phi, c.om = 0, 0 end
                    c.px = x
                    c.tex:ClearAllPoints(); c.tex:SetPoint("CENTER", f, "TOPLEFT", x, -y)
                    Turn(c.tex, c.phi, 0.5)
                    c.tex:Show()
                end
            end
        end
    end
    f.ApplyCharms = function() ApplyCharms(); PlaceCharms() end
    f.CharmAngle = function(i) return charms[i] and charms[i].phi end -- (for tests)
    function f.PreviewCharm(slot, id)
        charmPreview = slot and { slot, id } or nil
        ApplyCharms(); PlaceCharms()
        if slot then local c = charms[slot]; if c then c.om = c.om + 3 end end
    end
    -- /pawnder charmtest: little gold beads on the five mounts, to see where charms will hang
    local testBeads
    local function TestBeads()
        if not testBeads then return end
        for i, b in ipairs(testBeads) do
            local x, y = SlotAt(i)
            if x and strap.id then b:ClearAllPoints(); b:SetPoint("CENTER", f, "TOPLEFT", x, -y); b:Show(); b.n:Show()
            else b:Hide(); b.n:Hide() end
        end
    end
    function f.CharmTest(on)
        if on and not testBeads then
            testBeads = {}
            for i = 1, 5 do
                local b = strapFront:CreateTexture(nil, "OVERLAY")
                b:SetTexture(MEDIA .. "straps\\charm_test"); b:SetSize(9, 9)
                b.n = strapFront:CreateFontString(nil, "OVERLAY")
                b.n:SetFont(MEDIA .. "PressStart2P.ttf", 6, "OUTLINE"); b.n:SetText(i); b.n:SetPoint("LEFT", b, "RIGHT", 1, 0)
                testBeads[i] = b
            end
        elseif not on and testBeads then
            for _, b in ipairs(testBeads) do b:Hide(); b.n:Hide() end
            testBeads = nil
        end
        TestBeads()
    end
    local strapSim = CreateFrame("Frame", nil, f)
    local function StrapMotion() return not (NS.wallet and NS.wallet.Set and NS.wallet.Set("motion") == false) end
    local function StrapPlace()
        local m = D and D.strap
        if not m or not strap.id then return end
        local k = m[4] or 1
        local def = NS.wallet and NS.wallet.BY_ID.strap[strap.id]
        local knot = (def and def.knot or 0.1) * 296.4 * k -- (the strap's top is that far above its knot)
        local a1 = math.rad(strap.th[1])
        local x, y = m[1] - math.sin(a1) * knot, m[2] - math.cos(a1) * knot
        for i = 1, 4 do
            local a = math.rad(strap.th[i])
            strap.jx[i], strap.jy[i] = x, y
            for _, t in ipairs(i == 1 and { sp[0], sp[1] } or { sp[i] }) do
                t:ClearAllPoints(); t:SetPoint("CENTER", f, "TOPLEFT", x, -y); Turn(t, a)
            end
            x = x + math.sin(a) * STRAP_SEG[i] * k; y = y + math.cos(a) * STRAP_SEG[i] * k
        end
        TestBeads()
        PlaceCharms()
    end
    -- draped: each piece has its own resting lie (round the case, then hanging); the lower
    -- joints are looser so the weight hangs and swings, and the case stops it swinging in
    local STRAP_K, STRAP_G, STRAP_C, STRAP_SWAY = { 0, 60, 35, 25 }, { 0, 10, 12, 12 }, { 0, 3.2, 2.2, 1.8 }, { 0.4, 0.8, 1.6, 2.8 }
    local function Rest(i) local r = D.strap.rest; return r and r[i] or D.strap[3] end
    -- your character moving swings it more: walking bobs it in step (more the faster you go),
    -- starting and stopping swing it, turning pushes it sideways, and landing a jump bounces it
    local walk, lastSpeed, lastFacing, wasFalling, turn = 0, 0, nil, false, 0
    local function Num(v) return type(v) == "number" and not (IsSecret and IsSecret(v)) and v or nil end
    local function StrapWorld(dt)
        if dt <= 0 then return end
        local speed = Num(GetUnitSpeed and GetUnitSpeed("player")) or 0
        local before = walk
        walk = walk + (math.min(speed / 7, 1.3) - walk) * math.min(1, dt * 3)
        -- starting or stopping: a push that builds and fades as your speed changes (not a jolt)
        local dw = walk - before
        for i = 2, 4 do strap.om[i] = strap.om[i] + dw * 30 * (0.5 + 0.3 * (i - 1)) end
        lastSpeed = speed
        local facing = Num(GetPlayerFacing and GetPlayerFacing())
        if facing and lastFacing then
            local d = facing - lastFacing
            if d > math.pi then d = d - 2 * math.pi elseif d < -math.pi then d = d + 2 * math.pi end
            local rate = math.max(-4, math.min(4, d / dt)) -- (radians a second)
            turn = turn + (rate - turn) * math.min(1, dt * 5) -- (smoothed: a sudden flick of the camera doesn't jolt it)
            for i = 2, 4 do strap.om[i] = strap.om[i] + turn * 9 * dt * (0.6 + 0.3 * (i - 1)) end
        end
        lastFacing = facing
        local falling = IsFalling and IsFalling() and true or false
        if wasFalling and not falling then f.StrapNudge(25) end -- (landed)
        wasFalling = falling
    end
    local function StrapStep(dt)
        strap.t = strap.t + dt
        local sway = math.sin(2 * math.pi * strap.t / 3.0)
        local stepBob = walk * math.sin(2 * math.pi * strap.t * 1.8) -- (in step with your feet)
        local th, om, wall = strap.th, strap.om, D.strap.wall
        th[1] = Rest(1) + STRAP_SWAY[1] * sway -- (the ear holds the loop: it barely moves)
        for i = 2, 4 do
            local bend = th[i - 1] + (Rest(i) - Rest(i - 1))
            local target = Rest(i) + STRAP_SWAY[i] * sway + (i - 1) * 1.6 * stepBob
            local acc = STRAP_K[i] * (bend - th[i]) + STRAP_G[i] * (target - th[i]) - STRAP_C[i] * om[i]
            om[i] = om[i] + acc * dt; th[i] = th[i] + om[i] * dt
            if wall and wall[i] and th[i] < wall[i] then -- it meets the case and bounces off
                th[i] = wall[i]
                if om[i] < 0 then om[i] = -om[i] * 0.6 end
            end
        end
    end
    strapSim:SetScript("OnUpdate", function(_, elapsed)
        if not strap.id or not (D and D.strap) then strapSim:Hide() return end
        if not StrapMotion() then return end
        StrapWorld(math.min(elapsed or 0, 0.1))
        strap.acc = math.min(strap.acc + (elapsed or 0), 0.1)
        while strap.acc >= 1 / 120 do StrapStep(1 / 120); strap.acc = strap.acc - 1 / 120 end
        StrapPlace()
    end)
    -- a press: a small jostle in a random direction, on top of whatever it's doing
    -- (mostly outward: the case is right there on the inside), and each charm its own
    function f.StrapJostle()
        if not strap.id or not StrapMotion() then return end
        local amount = (math.random() < 0.7 and 1 or -1) * (5 + math.random() * 7)
        for i = 2, 4 do strap.om[i] = strap.om[i] + amount * (0.5 + 0.3 * (i - 1)) end
        for _, c in ipairs(charms) do c.om = c.om + (math.random() * 2 - 1) * 0.5 end
    end
    -- a bump: negative swings it in toward the case first, positive out
    function f.StrapNudge(amount)
        if not strap.id or not StrapMotion() then return end
        for i = 2, 4 do strap.om[i] = strap.om[i] + amount * (0.5 + 0.3 * (i - 1)) end
        for _, c in ipairs(charms) do c.om = c.om + math.rad(amount) * (1.2 + math.random() * 0.8) end
    end
    local strapPreview -- (trying one on in the shop)
    local function ApplyStrap()
        local id = strapPreview or (NS.wallet and NS.wallet.Strap and NS.wallet.Strap()) or "none"
        if id == "none" or not (D and D.strap) then
            strap.id = nil
            for k = 0, 4 do sp[k]:Hide() end
            TestBeads()
            ApplyCharms()
            strapSim:Hide()
            return
        end
        strap.id = id
        local size = STRAP_CELL * (D.strap[4] or 1)
        for k = 0, 4 do sp[k]:SetTexture(MEDIA .. "straps\\st_" .. id .. "_" .. k, "CLAMP", "CLAMP"); sp[k]:SetSize(size, size); sp[k]:Show() end
        for i = 1, 4 do strap.th[i] = Rest(i); strap.om[i] = 0 end
        ApplyCharms()
        StrapPlace()
        strapSim:Show()
    end
    f.ApplyStrap = ApplyStrap
    -- try a strap on (the shop's preview); nil goes back to the one you wear
    -- (every design has a strap mount now, Pawnder_Designs.lua)
    function f.PreviewStrap(id)
        strapPreview = id
        ApplyStrap()
        if id and f.StrapNudge then f.StrapNudge(40) end
    end
    function f.CanStrap() return D and D.strap and true or false end

    local function Center(p) return p[1] + p[3] / 2, p[2] + p[4] / 2 end
    local layoutHooks = {}
    function f.ApplyDesign(id)
        local designs = NS.PAWBOY_DESIGNS or {}
        if not designs[id] then id = "default" end
        design, D = id, designs[id] -- (no entry for "default": the original pb_* art)
        local dims = D or DEFAULT
        f:SetSize(dims.w, dims.h)
        if D then
            caseTex:SetTexture(MEDIA .. "pbd_" .. id)
            caseTex:SetTexCoord(unpack(D.tex))
        else
            Art(caseTex, "pb_body")
        end
        local sc = dims.screen
        -- the screen reaches a little further down than the design's measure, under the
        -- case's lower bezel (its window's soft bottom edge showed a sliver past it)
        local scH = sc[4] + 2
        lcd:ClearAllPoints()
        lcd:SetPoint("TOPLEFT", f, "TOPLEFT", sc[1], -sc[2])
        lcd:SetSize(sc[3], scH)
        Piece(pad, "pad"); Piece(aTex, "a"); Piece(bTex, "b")
        for at, kind in pairs({ [padAt] = "pad", [aAt] = "a", [bAt] = "b" }) do
            local x, y
            if D and D.at then x, y = D.at[kind][1], D.at[kind][2]
            elseif D then x, y = Center(D[kind])
            else x, y = DEFAULT[kind][1], DEFAULT[kind][2] end
            at:ClearAllPoints(); at:SetPoint("CENTER", f, "TOPLEFT", x, -y)
        end
        for _, fn in ipairs(layoutHooks) do pcall(fn, sc[3], scH, sc[4]) end -- (and the design's own height)
        ApplyStrap()
    end
    f.OnLayout = function(fn) layoutHooks[#layoutHooks + 1] = fn end
    do
        local prevOn = hooks.pawboyScreenOn
        hooks.pawboyScreenOn = function(...)
            if prevOn then pcall(prevOn, ...) end
            if f.RowIntro then f.RowIntro() end
            -- the first time it comes on with a companion out: Breanni's tour
            local T = NS.pawboyTour
            if T and not f.screen and not T.Active() and T.Want() then
                C_Timer.After(0.6, function()
                    if f:IsShown() and not f.screen and not T.Active() and T.Want() then T.Start(f) end
                end)
            end
        end
    end
    f.OnLayout(function(w, h)
        for i, b in ipairs(tiles) do
            b:ClearAllPoints(); b:SetPoint("BOTTOM", lcd, "BOTTOMLEFT", w / 2 + (i - 3.5) * 31.5, 5)
        end
        SW, SH = w, h
        shownArt = nil
    end)

    local function Press(tex, down, up)
        if f.StrapJostle then f.StrapJostle() end -- (a press jostles the strap)
        Piece(tex, down)
        C_Timer.After(0.15, function() Piece(tex, up) end)
    end
    -- the screens on Pawboy (shop, settings, your treats: Pawnder_Shop.lua) take the buttons while they're up
    local function Move(dir)
        Press(pad, "pad_" .. dir:lower(), "pad")
        if NS.pawboyTour and NS.pawboyTour.Active() then NS.pawboyTour.Input(dir) return end -- (Breanni's tour has the buttons)
        if f.screen then f.screen.Input(dir) return end
        -- up from the menu picks the pet, down goes back to it; past either end it says no
        -- (the same sound as a faded button)
        if dir == "UP" then
            if onPet then Chirp("nope") return end
            onPet = true; Mark(); Chirp("move")
            return
        end
        if onPet then
            onPet = false
            if dir == "DOWN" then Flash(); Chirp("move") return end
        elseif dir == "DOWN" then
            Chirp("nope") return -- (already on the bottom row: nowhere further down)
        end
        local step = dir == "LEFT" and -1 or 1
        sel = (sel - 1 + step) % #MENU + 1
        Flash()
        Chirp("move")
    end
    for dir, off in pairs({ UP = { 0, 30 }, DOWN = { 0, -30 }, LEFT = { -30, 0 }, RIGHT = { 30, 0 } }) do
        local b = CreateFrame("Button", nil, ctl)
        b:SetSize(30, 30)
        b:SetPoint("CENTER", padAt, "CENTER", off[1], off[2])
        b:SetScript("OnClick", function() Move(dir) end)
    end
    local function PressA()
        Press(aTex, "a_down", "a")
        if NS.pawboyTour and NS.pawboyTour.Active() then NS.pawboyTour.Input("A") return end -- (Breanni's tour has the buttons)
        if f.screen then f.screen.Input("A") return end
        if onPet then PetIt() return end
        Do(sel)
    end
    local function PressB()
        Press(bTex, "b_down", "b")
        if NS.pawboyTour and NS.pawboyTour.Active() then NS.pawboyTour.Input("B") return end -- (Breanni's tour has the buttons)
        if f.screen then f.screen.Input("B") return end
        f:Close()
    end
    local function Round(at, fn, tip)
        local b = CreateFrame("Button", nil, ctl)
        b:SetSize(44, 44); b:SetPoint("CENTER", at, "CENTER")
        b:SetScript("OnClick", fn)
        b:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText(tip, 1, 1, 1); GameTooltip:Show() end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end
    Round(aAt, PressA, "A: do it")
    Round(bAt, PressB, "B: back, or put Pawboy away")

    -- a controller drives it while it's open: d-pad, A and B.
    -- (it goes back in your bag in combat, so your buttons are yours again)
    if f.EnableGamePadButton then
        pcall(f.EnableGamePadButton, f, true)
        local PADS = { PADDLEFT = "LEFT", PADDRIGHT = "RIGHT", PADDUP = "UP", PADDDOWN = "DOWN" }
        f:SetScript("OnGamePadButtonDown", function(_, button)
            if PADS[button] then Move(PADS[button])
            elseif button == "PAD1" then PressA()
            elseif button == "PAD2" then PressB() end
            if hooks.flushPublic then pcall(hooks.flushPublic) end
        end)
    end

    local shownThought, lineUntil, lastMood = nil, 0, nil
    ---------------------------------------------------------------------------
    -- Screens: the shop, Pawboy's settings and your treat bag (Pawnder_Shop.lua)
    -- take over the whole screen. They're drawn on a 192 x 144 grid, scaled to
    -- fit whichever Pawboy you're wearing.
    local host = CreateFrame("Frame", nil, lcd)
    host:SetAllPoints()
    host:SetFrameLevel(L + 7)
    host:EnableMouse(true)
    host:Hide()
    local hostBg = host:CreateTexture(nil, "BACKGROUND", nil, -8)
    hostBg:SetAllPoints(); hostBg:SetColorTexture(0.96, 0.91, 0.78, 1)
    local grid = CreateFrame("Frame", nil, host)
    grid:SetSize(192, 144)
    grid:SetPoint("CENTER")
    -- the grid fits inside the screen with a small margin all round, so nothing sits under
    -- the case's bezel; each screen's background fills the margin (Pawnder_Shop.lua)
    if host.SetClipsChildren then host:SetClipsChildren(true) end
    -- (measured against the design's own screen height, not the 2 extra rows tucked under
    -- the lower bezel for the home screen)
    local MARGIN = 4
    f.OnLayout(function(w, h, vis)
        vis = vis or h
        local s = math.min((w - MARGIN * 2) / 192, (vis - MARGIN * 2) / 144)
        grid:SetScale(s)
        -- how far full-width bars reach past the grid's sides to end at the same margin
        NS.pawboyBleed = math.max(0, ((w - MARGIN * 2) / s - 192) / 2)
        if NS.pawboyReBleed then NS.pawboyReBleed() end
        grid:ClearAllPoints(); grid:SetPoint("CENTER", host, "TOP", 0, -(vis / 2) / s)
    end)
    f.grid, f.host = grid, host
    -- Breanni's tour (Pawnder_Shop.lua) lies over the home screen, on a grid of its own the
    -- same size as the screens', with the pet, the meters and the buttons still showing under it
    local tourHost = CreateFrame("Frame", nil, lcd)
    tourHost:SetAllPoints()
    tourHost:SetFrameLevel(L + 9)
    tourHost:EnableMouse(true)
    tourHost:Hide()
    if tourHost.SetClipsChildren then tourHost:SetClipsChildren(true) end
    local tourGrid = CreateFrame("Frame", nil, tourHost)
    tourGrid:SetSize(192, 144)
    tourGrid:SetPoint("CENTER")
    f.OnLayout(function(w, h, vis)
        vis = vis or h
        local s = math.min((w - MARGIN * 2) / 192, (vis - MARGIN * 2) / 144)
        tourGrid:SetScale(s)
        tourGrid:ClearAllPoints(); tourGrid:SetPoint("CENTER", tourHost, "TOP", 0, -(vis / 2) / s)
    end)
    tourHost:SetScript("OnMouseDown", function(_, button)
        local T = NS.pawboyTour
        if T and T.Active() then T.Input(button == "RightButton" and "B" or "A") end
    end)
    function f.TourHost(on)
        tourHost:SetShown(on and true or false)
        return tourGrid
    end
    -- where something on the home screen is, on the tour's grid ({ x, y, w, h } from its top left)
    local metersArea = CreateFrame("Frame", nil, bands)
    metersArea:SetPoint("TOPLEFT", 2, -1); metersArea:SetPoint("TOPRIGHT", -2, -1); metersArea:SetHeight(36)
    local function OnGrid(fr, padX, padTop, padBot)
        if not (fr and fr.GetLeft and tourGrid.GetLeft) then return nil end
        local l, t, r, b = fr:GetLeft(), fr:GetTop(), fr:GetRight(), fr:GetBottom()
        local gl, gt = tourGrid:GetLeft(), tourGrid:GetTop()
        if not (l and t and r and b and gl and gt) then return nil end
        local es, gs = fr:GetEffectiveScale(), tourGrid:GetEffectiveScale()
        if not (es and gs) or gs == 0 then return nil end
        local x = (l * es - gl * gs) / gs - padX
        local y = (gt * gs - t * es) / gs - padTop
        return { x, y, (r - l) * es / gs + padX * 2, (t - b) * es / gs + padTop + padBot }
    end
    function f.TourRect(what)
        if what == "meters" then return OnGrid(metersArea, 0, 0, 0)
        elseif what == "pet" then return OnGrid(petF, -24, -14, -4)
        elseif type(what) == "number" then return OnGrid(tiles[what], 3, 6, 2) end
    end
    -- what she's talking about: that button picked (its name up), or the pet; false: back to normal
    function f.TourPick(what)
        if what == false then onPet = false; label.untilT = 0; Mark() return end
        if type(what) == "number" then sel = what; onPet = false; label.untilT = GetTime() + 3600
        elseif what == "pet" then onPet = true; label.untilT = 0
        else onPet = false; label.untilT = 0 end
        Mark()
    end
    f.screen, f.pending = false, false -- the screen that's up (false: Pawboy's own)
    local built = {}
    function f.OpenScreen(name, ...)
        local def = NS.pawboyScreens and NS.pawboyScreens[name]
        if not def then return end
        if f.screen and f.screen ~= def and f.screen.Close then pcall(f.screen.Close) end
        if not built[name] then
            def.frame = CreateFrame("Frame", nil, grid)
            def.frame:SetAllPoints(grid)
            pcall(def.Build, def.frame, f)
            built[name] = true
        end
        for n, d in pairs(NS.pawboyScreens) do if d.frame and n ~= name then d.frame:Hide() end end
        f.screen = def
        bands:Hide(); if model then model:Hide() end; flat:Hide()
        for _, t in ipairs(tiles) do t:Hide() end
        host:Show(); def.frame:Show()
        local ok, err = pcall(def.Open, ...)
        if not ok then geterrorhandler()(err) end
    end
    function f.CloseScreen()
        local def = f.screen
        f.screen = false
        if def and def.Close then pcall(def.Close) end
        host:Hide()
        bands:Show()
        for _, t in ipairs(tiles) do t:Show() end
        if model then model.loadedFor = nil end
        if PRefresh then pcall(PRefresh) end
        if f.pending then local p = f.pending; f.pending = false; f.Say(p[1], p[2]) end
    end


    -- notes from Pawboy (reminders, the daily bonus, alarms) in the thought bubble
    function f.Say(text, kind)
        if f.screen then f.pending = { text, kind } return end
        SetLine(text)
        lineUntil = GetTime() + NS.msg.Hold(kind) -- (short: the bubble covers the meters; alarms stay longer)
    end

    -- CareCoins earned while Pawboy is out: a little coin floats up over the screen
    f.Pop = CoinPop(lcd, 24, 10, L + 6)

    -- moving: the same little acts as everywhere else, if the model has them
    local ANIM = { feed = { 61 }, play = { 69, 16 }, cuddle = { 83, 68 }, nap = { 100, 97 }, cheered = { 68, 69 } }
    local token = 0
    local prevAct = hooks.widgetAnim
    hooks.widgetAnim = function(key, kind)
        if prevAct then pcall(prevAct, key) end
        -- a burst round the pet, its kind of care's (the sound comes from Care's Feedback, once, wherever you cared)
        if f:IsShown() then Burst(kind or key) end
        if not (f:IsShown() and model and model:IsVisible() and model.HasAnimation) then return end
        for _, id in ipairs(ANIM[key] or {}) do
            local ok, has = pcall(model.HasAnimation, model, id)
            if ok and has == true then
                token = token + 1
                local my = token
                pcall(model.SetAnimation, model, id)
                C_Timer.After(key == "nap" and 10 or 3, function() if token == my then pcall(model.SetAnimation, model, 0) end end)
                return
            end
        end
    end

    PRefresh = function()
        if not f:IsShown() then return end
        if f.screen then
            if f.screen.Refresh then pcall(f.screen.Refresh) end
            return
        end
        Mark()
        local n = C.Current()
        local c = n and C.Get(n)
        if not c then
            if model then model.loadedFor = nil; pcall(model.ClearModel, model); model:Hide() end
            flat:Hide()
            lcdBg:SetColorTexture(LCD_SAD[1], LCD_SAD[2], LCD_SAD[3], 1)
            for _, t in ipairs(artTex) do t:Hide() end
            shownArt = nil
            lcdBg:Show()
            SetLine(nil)
            middle:SetText("No companion out")
            SetStorm(false)
            for _, s in pairs(status) do SetMeter(s, 0) end
            return
        end
        middle:SetText("")
        local k = CARE and CARE.Care(c)
        local paceOff = not CARE or CARE.Pace() == "off"
        local m = (not paceOff) and k and (k.mood or CARE.Mood(c)) or "content"
        local sad = m == "sad" or m == "verysad"
        SetStorm(sad)
        if lastMood and sad and not (lastMood == "sad" or lastMood == "verysad") then Chirp("sad") end
        lastMood = m
        local col = sad and LCD_SAD or LCD
        lcdBg:SetColorTexture(col[1], col[2], col[3], 1)
        if CARE and CARE.AreaArt then SetArt((CARE.AreaArt()), sad) end
        -- (the plain screen colour stays underneath, in case a painting can't load)
        -- each meter: six segments
        for need, s in pairs(status) do
            local v = paceOff and 0 or (k and k[need] or 0)
            SetMeter(s, math.floor(v / 100 * 6 + 0.5))
        end

        -- its 3D self on the screen (or a flat portrait), standing on the care band
        if model then
            model:ClearAllPoints()
            model:SetPoint("BOTTOM", lcd, "BOTTOM", 0, 40 + Nudge(c, n))
        end
        local three = false
        if model and c.displayID then
            if model.loadedFor == c.displayID and model:IsShown() then three = true
            else
                three = pcall(function()
                    model:SetDisplayInfo(c.displayID)
                    if model.SetPortraitZoom then model:SetPortraitZoom(0) end
                    if model.SetCamDistanceScale then model:SetCamDistanceScale(0.8) end
                    if model.SetFacing then model:SetFacing(-0.35) end
                end)
                model.loadedFor = three and c.displayID or nil
            end
        end
        -- (3D models don't fade with the screen, so the pet waits while it's off or changing)
        if model then model:SetShown(three and not f.screenDark) end
        if not three then
            local ok = c.displayID and SetPortraitTextureFromCreatureDisplayID and pcall(SetPortraitTextureFromCreatureDisplayID, flat, c.displayID)
            if not ok then flat:SetTexture(c.icon or (MEDIA .. "paw")) end
        end
        flat:SetShown(not three)

        -- under the status: a fresh thought, in a bubble, for a while
        local th = k and k.thought
        if th and th.t ~= shownThought and time() - th.t < 30 then
            shownThought = th.t
            lineUntil = GetTime() + NS.msg.Hold("thought") -- (long enough to read, then the meters are back)
            SetLine(th.text)
        elseif GetTime() >= lineUntil then
            SetLine(nil) -- only its thoughts get a bubble; the status widget shows name and mood
        end
    end

    f:SetScript("OnShow", function(self)
        self:SetScale(tonumber(DB().pawboyScale) or 1)
        sel = 1; onPet = false; lastMood = nil
        if f.RowWait then f.RowWait() end -- (the buttons wave in once the screen's on)
        -- the first time each session it boots up (with its own chime), otherwise a chirp
        local boot = hooks.pawboyBootWanted and hooks.pawboyBootWanted()
        if not boot then Chirp("open") end
        -- (the screen starts off and comes on once it's up; the boot has its own warm-up)
        if not boot and f.PowerOnLater then f.PowerOnLater() end
        if f.screen then f.CloseScreen() end
        if NS.wallet then pcall(NS.wallet.CheckDaily) end
        pcall(PRefresh)
        if hooks.pawboyShown then pcall(hooks.pawboyShown, true) end -- the game's music steps aside
        if boot and hooks.pawboyBoot then pcall(hooks.pawboyBoot, f) end
    end)
    f:SetScript("OnHide", function()
        if f.screen then f.CloseScreen() end
        if not f.poweredOff then Chirp("close") end -- (switching off has its own sound)
        f.poweredOff = false
        if hooks.pawboyShown then pcall(hooks.pawboyShown, false) end
        if model then model.loadedFor = nil; pcall(model.ClearModel, model); model:Hide() end
    end)
    -- it goes back in your bag in combat, or when you click anywhere else
    f:RegisterEvent("PLAYER_REGEN_DISABLED")
    pcall(f.RegisterEvent, f, "GLOBAL_MOUSE_DOWN")
    f:SetScript("OnEvent", function(self, e)
        if e == "GLOBAL_MOUSE_DOWN" then
            if not self:IsShown() or self:IsMouseOver() then return end
            -- (the status widget opens and closes it itself)
            local w = _G.PawnderCompanionWidget
            if w and w:IsShown() and w:IsMouseOver() then return end
            if GameTooltip and GameTooltip:IsShown() and GameTooltip:IsMouseOver() then return end
            return self:Close()
        end
        self:Hide() -- combat: straight back in the bag
    end)
    C_Timer.NewTicker(1, function() if f:IsShown() then pcall(PRefresh) end end)

    ---------------------------------------------------------------------------
    -- coming out and going away: fades in, slides up into place and bounces;
    -- going away is the same backwards. Starts in the middle of the screen
    -- (it's a toy you take out on purpose) until you drag it somewhere.
    local DROP = 46
    local function Place(dy)
        f:ClearAllPoints()
        local pos = DB().pawboyPos
        if type(pos) == "table" and pos[1] then f:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4] + dy)
        else f:SetPoint("CENTER", UIParent, "CENTER", 0, 20 + dy) end
    end
    f.Place = Place
    -- easing with a little overshoot: the bounce
    local function OutBack(t) local c = 1.9; t = t - 1; return 1 + (c + 1) * t * t * t + c * t * t end
    local function InBack(t) local c = 1.9; return (c + 1) * t * t * t - c * t * t end
    local anim = CreateFrame("Frame")
    local mode, t0, DUR = nil, 0, { open = 0.38, close = 0.26, on = 0.32, off = 0.30 }
    -- switching off, like an old screen: the picture squeezes into a bright line, the line
    -- shrinks to a dot, and the dot goes out (s: seconds in)
    local function PowerOff(s)
        local w, h = lcd:GetWidth() or 196, lcd:GetHeight() or 143
        if s < 0.12 then
            local k = s / 0.12
            lcd:SetAlpha(1 - k)
            glassLine:SetSize(w, math.max(2, h * (1 - k) ^ 1.6)); glassLine:SetAlpha(0.35 + 0.65 * k)
        elseif s < 0.22 then
            local k = (s - 0.12) / 0.10
            lcd:SetAlpha(0)
            glassLine:SetSize(math.max(4, w * (1 - k) ^ 2), 2); glassLine:SetAlpha(1)
        else
            glassLine:SetSize(4, 2); glassLine:SetAlpha(math.max(0, 1 - (s - 0.22) / 0.08))
        end
        glassLine:Show()
    end
    anim:SetScript("OnUpdate", function()
        if not mode then return end
        local t = math.min(1, (GetTime() - t0) / DUR[mode])
        if mode == "open" then
            f:SetAlpha(math.min(1, t * 2.5))
            Place(-DROP * (1 - OutBack(t)))
        elseif mode == "on" then
            lcd:SetAlpha(t ^ 0.7) -- the backlight warms up
        elseif mode == "off" then
            PowerOff(t * DUR.off)
        else
            f:SetAlpha(1 - t)
            Place(-DROP * InBack(t))
        end
        if t >= 1 then
            local was = mode
            mode = nil
            if was == "on" then -- the pet appears, and Pawboy's song starts
                lcd:SetAlpha(1); f.screenDark = false; pcall(PRefresh)
                if hooks.pawboyScreenOn then pcall(hooks.pawboyScreenOn) end
                return
            end
            if was == "off" then glassLine:Hide(); mode, t0 = "close", GetTime() return end -- now it slides away
            Place(0); f:SetAlpha(1)
            if was == "close" then f:Hide() end
            if was == "open" then
                if hooks.pawboyUp then pcall(hooks.pawboyUp) end -- all the way up
                if f.StrapNudge then f.StrapNudge(55) end -- (and the strap swings from the ride up)
                if f.powerOn then f.powerOn = false; mode, t0 = "on", GetTime() end
            end
        end
    end)
    -- the screen stays off until Pawboy is up (or, if it didn't slide in, a moment later)
    f.PowerOnLater = function()
        lcd:SetAlpha(0); f.powerOn = true
        f.screenDark = true; if model then model:Hide() end
        C_Timer.After(0.8, function()
            if f.powerOn and mode ~= "open" and f:IsShown() then f.powerOn = false; mode, t0 = "on", GetTime() end
        end)
    end
    f.Open = function(self)
        if mode == "close" then mode = nil end
        if self:IsShown() and not mode then return end
        if NS.wallet and NS.wallet.Set("motion") == false then Place(0); self:SetAlpha(1); self:Show() return end
        self:SetAlpha(0); Place(-DROP)
        self:Show()
        mode, t0 = "open", GetTime()
    end
    f.Close = function(self)
        if not self:IsShown() or mode == "close" then return end
        if (InCombatLockdown and InCombatLockdown()) or (C_CVar and C_CVar.GetCVarBool and C_CVar.GetCVarBool("reduceMotion"))
            or (NS.wallet and NS.wallet.Set("motion") == false) then
            mode = nil; self:Hide(); return
        end
        if f.StrapNudge then f.StrapNudge(-45) end -- (the strap swings as it's tucked away)
        -- switch the screen off first (unless it's already off), then slide away
        if (lcd:GetAlpha() or 1) > 0.05 then
            mode, t0 = "off", GetTime(); f.poweredOff = true; Chirp("off")
            f.screenDark = true; if model then model:Hide() end
        else
            mode, t0 = "close", GetTime()
        end
    end
    f:HookScript("OnHide", function() mode = nil; f:SetAlpha(1); Place(0); lcd:SetAlpha(1); glassLine:Hide(); f.powerOn = false; f.screenDark = false end)
    f.ApplyDesign(NS.wallet and NS.wallet.Wearing() or "default")
    local charmTestOn = false
    local prevSlash = hooks.slash
    hooks.slash = function(cmd, arg)
        if cmd == "charmtest" then
            charmTestOn = not charmTestOn
            local on = charmTestOn
            f.CharmTest(on)
            if A and A.Print then A.Print(on and "charm mounts shown on your strap (/pawnder charmtest again to hide)." or "charm mounts hidden.") end
            return true
        end
        return prevSlash and prevSlash(cmd, arg)
    end
    local prevCharms = hooks.charmsChanged
    hooks.charmsChanged = function()
        if prevCharms then pcall(prevCharms) end
        f.ApplyCharms()
    end
    local prevStrap = hooks.strapChanged
    hooks.strapChanged = function(id)
        if prevStrap then pcall(prevStrap, id) end
        ApplyStrap()
        if f.StrapNudge then f.StrapNudge(40) end
    end
    local prevDesign = hooks.designChanged
    hooks.designChanged = function(id)
        if prevDesign then pcall(prevDesign, id) end
        f.ApplyDesign(id)
    end
    f:SetScript("OnDragStart", function(self) if not mode then self:StartMoving() end end)
    Place(0)
    return f
end

-- a note from Pawboy (reminders, alarms, the daily bonus): on Pawboy's screen if it's out,
-- otherwise in a bubble over the status widget. Returns false if neither is showing.
hooks.pawboyNotice = function(text, kind)
    if pawboy and pawboy:IsShown() and pawboy.Say then pawboy.Say(text, kind) return true end
    if widget and widget.Notice then return widget.Notice(text, kind) end
    return false
end

-- every CareCoin earned floats up: over Pawboy's screen if it's out, otherwise over the widget
do
    local prev = hooks.coinsEarned
    hooks.coinsEarned = function(n, reason)
        if prev then pcall(prev, n, reason) end
        if pawboy and pawboy:IsShown() and not pawboy.screen and pawboy.Pop then pawboy.Pop(n)
        elseif widget and widget:IsShown() and widget.Pop then widget.Pop(n) end
    end
end

-- the Pawboy macro, key binding, /pawboy and the status widget: take it out, or put it away
hooks.togglePawboy = function()
    if DB().careOff then
        if pawboy and pawboy:IsShown() then pawboy:Hide() end
        A.Print("companion care is off. Turn it on in Settings (Companions) to use Pawboy.")
        return
    end
    if InCombatLockdown and InCombatLockdown() then A.Print("Pawboy stays in your bag during combat.") return end
    local f = BuildPawboy()
    if f:IsShown() then f:Close() else f:Open() end
end
function Pawnder_TogglePawboy() hooks.togglePawboy() end

-- /pawboy: the short way to say /pawnder pawboy (with all its options: /pawboy scale 1.2, /pawboy sound off...)
SLASH_PAWBOY1 = "/pawboy"
SlashCmdList.PAWBOY = function(msg)
    if SlashCmdList.PAWNDER then SlashCmdList.PAWNDER("pawboy " .. (msg or "")) end
end
BINDING_NAME_PAWNDER_PAWBOY = "Open or close Pawboy"

do
    local prev = hooks.slash
    hooks.slash = function(cmd, arg)
        if cmd == "pawboy" then
            local v = tonumber(arg:match("^scale%s+([%d%.]+)") or "")
            local nudge = tonumber(arg:match("^nudge%s+(%-?%d+)") or "")
            if nudge or arg == "nudge reset" then
                local name = C.Current()
                local c = name and C.Get(name)
                if not c then A.Print("take a companion out first.") return true end
                c.pawboyNudge = nudge and math.max(-60, math.min(60, nudge)) or nil
                A.Print(("%s on Pawboy: %s."):format(name, c.pawboyNudge and ((c.pawboyNudge > 0 and "up " or "down ") .. math.abs(c.pawboyNudge)) or "back to normal"))
                if PRefresh then pcall(PRefresh) end
                return true
            end
            if arg == "sound off" or arg == "sound on" then
                DB().pawboySound = arg == "sound on"
                A.Print("Pawboy sounds " .. (DB().pawboySound and "on." or "off."))
            elseif arg == "tour" then hooks.pawboyTour()
            elseif arg == "reset" then DB().pawboyPos = nil; if pawboy then pawboy.Place(0) end
            elseif v then
                DB().pawboyScale = math.max(0.5, math.min(2, v))
                if pawboy then pawboy:SetScale(DB().pawboyScale) end
                A.Print("Pawboy size: " .. DB().pawboyScale .. ".")
            else hooks.togglePawboy() end
            return true
        end
        if cmd == "tour" then hooks.pawboyTour() return true end
        return prev and prev(cmd, arg)
    end
end
-- Breanni's tour again: Pawboy comes out (or back to its home screen) and she starts over
hooks.pawboyTour = function()
    if not C.Current() then A.Print("take a companion out first: Breanni shows you round with it.") return end
    if InCombatLockdown and InCombatLockdown() then A.Print("Pawboy stays in your bag during combat.") return end
    DB().tourSeen = nil
    local f = BuildPawboy()
    if f:IsShown() and not f.screenDark then
        if f.screen then f.CloseScreen() end
        if NS.pawboyTour then NS.pawboyTour.Start(f) end
    elseif not f:IsShown() then f:Open() end -- (it starts once the screen comes on)
end
