-- Pawnder: the Pawnder window. One place for your pet's page, your
-- companions, the pets it met, personality & chat, and the settings.
-- Open it with /pawnder, a key binding, the AddOns menu at the minimap, or
-- "Open Pawnder" in the options. Works with a controller: LB/RB tabs,
-- Y switches between the list and the page, A selects, B goes back or
-- closes, X opens settings, RS scrolls.
local _, NS = ...
local A, EV = NS.api, NS.events
if not A or not EV then return end
local hooks = A.hooks
local MEDIA = "Interface\\AddOns\\Pawnder\\Media\\"
local WIDTH, HEIGHT, RAIL = 900, 690, 180
local GOLD = { 0.96, 0.78, 0.28 } -- (small labels, the level badge)

-- the look, the font and the sounds are the UI kit's (Pawnder_UI.lua), shared with Pawboy's menus and dialogs
local UI, UIFont, UISound = NS.ui, NS.uiFont, NS.uiSound

local function DB() return A.db() end
local function Str(v) return type(v) == "string" and not A.IsSecret(v) and v or nil end
local function Hunter() return NS.isHunter and NS.isHunter() end

local win, content, title, subtitle
local tabs, pages = {}, {}
local currentTab = "pet"   -- "pet" | "personality" | "settings"
local lastTab = "pet"      -- where B goes back to from settings
local ShowTab -- defined with the window below
local selected -- { kind = "pet" | "comp" | "met", name = ... }; nil = the pet you have out

-- rounded boxes come from the UI kit (Pawnder_UI.lua)
local Backdrop = NS.kit.Box
hooks.roundBox = Backdrop

---------------------------------------------------------------------------
-- A scene: a painting of where you are (or home), with the pet standing
-- in front, a name plate, a thought bubble and room for a button.
-- Shared by the hunter pet's page and the companions' pages.
---------------------------------------------------------------------------
local INFO_W = 212 -- the left third: who it is; the rest is the pet's stage
local function BuildScene(page, x, y, W0, H)
    local sc = {}
    local outer = CreateFrame("Frame", nil, page)
    outer:SetPoint("TOPLEFT", x, y)
    outer:SetSize(W0, H)
    local W = W0 - INFO_W - 2 -- the stage's width
    local scene = CreateFrame("Frame", nil, outer)
    scene:SetPoint("TOPLEFT", INFO_W + 2, 0)
    scene:SetSize(W, H)
    if scene.SetClipsChildren then scene:SetClipsChildren(true) end
    sc.frame, sc.W = outer, W
    -- layers, back to front: painting, dimming, shadow, model, plate and bubble, buttons, frame
    local base = scene:GetFrameLevel() or 1
    local function Layer(level)
        local f = CreateFrame("Frame", nil, scene)
        f:SetAllPoints(scene)
        f:SetFrameLevel(base + level)
        return f
    end
    -- the painting runs under the whole frame; the info panel sits over its left edge
    -- (a frame that clips draws its whole family at its own level, so the painting's
    -- family sits one level below the stage's, or it would cover the pet and bubble)
    local paint = CreateFrame("Frame", nil, outer)
    paint:SetAllPoints(outer)
    paint:SetFrameLevel(math.max(0, base - 1))
    if paint.SetClipsChildren then paint:SetClipsChildren(true) end
    local mask
    if paint.CreateMaskTexture then
        mask = paint:CreateMaskTexture()
        mask:SetTexture(MEDIA .. "scene_mask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        mask:SetAllPoints(paint)
    end
    local function Masked(t) if mask and t.AddMaskTexture then pcall(t.AddMaskTexture, t, mask) end return t end
    local bg = Masked(paint:CreateTexture(nil, "BACKGROUND", nil, -8))
    bg:SetAllPoints()
    bg:SetColorTexture(0.1, 0.08, 0.06, 1)
    local art = CreateFrame("Frame", nil, paint)
    art:SetFrameLevel(base + 1)
    local artTex = {}
    for i = 1, 4 do artTex[i] = Masked(art:CreateTexture(nil, "BACKGROUND")) end
    local dimLayer = CreateFrame("Frame", nil, paint)
    dimLayer:SetAllPoints(paint)
    dimLayer:SetFrameLevel(base + 2)
    local stage, front = Layer(3), Layer(6)
    sc.stage, sc.front = stage, front
    local dim = Masked(dimLayer:CreateTexture(nil, "ARTWORK"))
    dim:SetAllPoints()
    dim:SetColorTexture(0.03, 0.04, 0.07, 1)
    dim:SetAlpha(0)
    sc.SetDim = function(a) dim:SetAlpha(a or 0) end
    -- the gold frame, rounded, around both parts, and a gold line between them
    local edgeFrame = CreateFrame("Frame", nil, outer)
    edgeFrame:SetAllPoints(outer)
    edgeFrame:SetFrameLevel(base + 9)
    Backdrop(edgeFrame, { 0, 0, 0, 0 }, UI.selEdge, 2)
    local divider = edgeFrame:CreateTexture(nil, "ARTWORK")
    divider:SetColorTexture(UI.edgeHi[1], UI.edgeHi[2], UI.edgeHi[3], 1)
    divider:SetPoint("TOPLEFT", INFO_W, 0)
    divider:SetSize(2, H)
    local CX = W * 0.4 -- where the pet stands, left of the bubble

    local shadow = stage:CreateTexture(nil, "ARTWORK")
    shadow:SetTexture(MEDIA .. "scene_shadow")
    shadow:SetSize(150, 30)
    shadow:SetPoint("BOTTOM", scene, "BOTTOMLEFT", CX, 6)
    local icon = stage:CreateTexture(nil, "ARTWORK", nil, 2)
    icon:SetSize(64, 64)
    icon:SetPoint("BOTTOM", scene, "BOTTOMLEFT", CX, 22)
    -- not out: a round 2D portrait in a gold ring (no 3D model loaded at all)
    local ring = stage:CreateTexture(nil, "ARTWORK", nil, 3)
    ring:SetTexture(MEDIA .. "dot")
    ring:SetVertexColor(GOLD[1], GOLD[2], GOLD[3])
    ring:SetSize(92, 92)
    ring:SetPoint("BOTTOM", scene, "BOTTOMLEFT", CX, 18)
    local portrait = stage:CreateTexture(nil, "ARTWORK", nil, 4)
    portrait:SetSize(86, 86)
    portrait:SetPoint("CENTER", ring)
    if stage.CreateMaskTexture then
        local pm = stage:CreateMaskTexture()
        pm:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        pm:SetAllPoints(portrait)
        pcall(portrait.AddMaskTexture, portrait, pm)
    end
    local model
    if pcall(function() model = CreateFrame("PlayerModel", nil, scene) end) and model then
        -- no background of its own: it stands right on the painting
        model:SetSize(220, 160)
        model:SetPoint("BOTTOM", scene, "BOTTOMLEFT", CX, 8)
        model:SetFrameLevel(base + 4)
        model:Hide()
    end
    sc.model = model

    -- the painting
    local shownArt
    sc.SetArt = function(key, force)
        local CARE = NS.care
        local src = CARE and CARE.ArtSource(key)
        if not src then return end
        if shownArt ~= key or force then
            shownArt = key
            for _, t in ipairs(artTex) do t:Hide(); t:SetTexCoord(0, 1, 0, 1) end
            local s = math.max(W0 / src.w, H / src.h)
            local w, h = src.w * s, src.h * s
            -- paintings: the band around the horizon; home: the middle
            local focus = src.file and 0.5 or 0.58
            local up = math.max(0, math.min(h - H, focus * h - H / 2))
            art:ClearAllPoints()
            art:SetSize(w, h)
            art:SetPoint("TOPLEFT", paint, "TOPLEFT", -(w - W0) / 2, up)
            if src.tiles then
                -- the dressing room's four pieces: 256+64 wide, 256+128 tall
                local sx, sy = w / 320, h / 384
                local parts = { { 0, 0, 256, 256 }, { 256, 0, 64, 256 }, { 0, 256, 256, 128 }, { 256, 256, 64, 128 } }
                for i, p in ipairs(parts) do
                    local t = artTex[i]
                    t:ClearAllPoints()
                    t:SetTexture(src.tiles[i])
                    t:SetPoint("TOPLEFT", art, "TOPLEFT", p[1] * sx, -p[2] * sy)
                    t:SetSize(p[3] * sx, p[4] * sy)
                    t:Show()
                end
            else
                local t = artTex[1]
                t:ClearAllPoints()
                t:SetAllPoints(art)
                if src.atlas then t:SetAtlas(src.atlas) else t:SetTexture(src.file) end
                t:Show()
            end
        end
        local r, g, b = 1, 1, 1
        if key ~= "home" then r, g, b = CARE.Tint() end
        for _, t in ipairs(artTex) do t:SetVertexColor(r, g, b) end
    end

    sc.Invalidate = function() shownArt = nil end

    -- how far the camera stands back: whole pet in view, a little room around it.
    -- Hunter pets (big beasts) get more room than companions; /pawnder scene zoom tunes both.
    local lastKind
    sc.Fit = function(kind)
        kind = kind or lastKind
        lastKind = kind
        if not (model and model.SetCamDistanceScale) then return end
        local db = DB()
        local zoom = db and tonumber(db.sceneZoom) or 1
        model:ClearAllPoints()
        if kind == "unit" then
            -- hunter pets: big beasts, long bodies. A wide box the full height of
            -- the stage, and the camera further back, so nothing gets cut off
            model:SetSize(CX * 2, H)
            model:SetPoint("BOTTOM", scene, "BOTTOMLEFT", CX, 0)
            pcall(model.SetCamDistanceScale, model, 1.5 / zoom)
        else
            -- companions: little ones, standing on the ground
            model:SetSize(220, 160)
            model:SetPoint("BOTTOM", scene, "BOTTOMLEFT", CX, 8)
            pcall(model.SetCamDistanceScale, model, 0.8 / zoom)
        end
    end
    hooks.sceneFit = hooks.sceneFit or {}
    table.insert(hooks.sceneFit, sc)

    -- who's standing there: "unit" (your hunter pet), "display" (a companion),
    -- "portrait" (2D, for pets that aren't out) or nothing
    local idleAnim, busyUntil, token = 0, 0, 0
    sc.Show = function(kind, arg, tex, cacheKey)
        local animated = false
        if model and (kind == "unit" or kind == "display") and arg then
            local key = kind .. ":" .. tostring(cacheKey or arg)
            if model.loadedFor == key and model:IsShown() then
                animated = true
            else
                animated = pcall(function()
                    if kind == "unit" then model:SetUnit(arg) else model:SetDisplayInfo(arg) end
                    if model.SetPortraitZoom then model:SetPortraitZoom(0) end
                    sc.Fit(kind)
                    if model.SetFacing then model:SetFacing(-0.45) end
                end)
                model.loadedFor = animated and key or nil
                idleAnim, busyUntil, token = 0, 0, token + 1
            end
        end
        if model then
            if not animated then model.loadedFor = nil; if model.ClearModel and model:IsShown() then pcall(model.ClearModel, model) end end
            model:SetShown(animated)
        end
        local flat = kind == "portrait"
        if flat then
            local ok = false
            if type(arg) == "function" then ok = pcall(arg, portrait) end
            if not ok then portrait:SetTexture(tex or (MEDIA .. "paw")) end
        end
        ring:SetShown(flat); portrait:SetShown(flat)
        icon:SetTexture(tex or (MEDIA .. "paw"))
        icon:SetShown(not animated and not flat)
        return animated
    end

    -- moving: acting out what happens. Each action has a few tries in
    -- order; one is only played if the model really has every animation in
    -- it. Nothing fits (or the game can't tell us): it just stands there.
    -- (no 38 "jump": that's the mid-air loop, which just looks like falling)
    local ANIM = {   -- animation ids: 0 stand, 16 swipe/pounce, 61 eat, 66 bow, 68 cheer, 69 dance, 74 roar,
                     -- 79 beg, 83 shy, 96-98 sit down/sit/stand up, 99-101 lie down/sleep/wake
        feed = { { { 61, 5 } }, { { 79, 4 } } },
        drink = { { { 61, 3 } } },
        play = { { { 69, 5 } }, { { 16, 1 }, { 0, 0.4 }, { 16, 1 } }, { { 68, 3 } }, { { 74, 2 } } },
        cuddle = { { { 83, 3 } }, { { 68, 2.5 } }, { { 66, 2 } } },
        nap = { { { 99, 1.2 }, { 100, 14 }, { 101, 1.2 } }, { { 96, 1 }, { 97, 10 }, { 98, 1 } } },
        cheered = { { { 68, 3 } }, { { 69, 3 } }, { { 74, 2 } } },
        tired = { { { 96, 1 }, { 97, 4 }, { 98, 1 } } },
        happy = { { { 68, 3 } }, { { 74, 2 } } },
        roar = { { { 74, 2 } } },
    }
    local function Has(id)
        if id == 0 then return true end
        if not (model and model.HasAnimation and model:IsShown()) then return false end
        local ok, yes = pcall(model.HasAnimation, model, id)
        return ok and yes == true
    end
    local function SetAnim(id) if model and model.SetAnimation then pcall(model.SetAnimation, model, id) end end
    sc.Play = function(key)
        local tries = ANIM[key]
        if not tries or not (model and model:IsVisible()) then return end
        for _, steps in ipairs(tries) do
            local all = true
            for _, st in ipairs(steps) do if not Has(st[1]) then all = false break end end
            if all then
                token = token + 1
                local my, delay = token, 0
                for _, st in ipairs(steps) do
                    C_Timer.After(delay, function() if token == my then SetAnim(st[1]) end end)
                    delay = delay + st[2]
                end
                busyUntil = GetTime() + delay
                C_Timer.After(delay, function() if token == my then SetAnim(idleAnim) end end)
                return
            end
        end
    end
    -- sad or unhappy pets sit down while they wait for you
    sc.SetIdle = function(sitting)
        local want = (sitting and Has(97)) and 97 or 0
        if want ~= idleAnim then
            idleAnim = want
            if GetTime() >= busyUntil then SetAnim(want) end
        end
    end

    -- the info panel on the left (callers fill it)
    local plate = CreateFrame("Frame", nil, outer)
    plate:SetPoint("TOPLEFT", 0, 0)
    plate:SetSize(INFO_W, H)
    plate:SetFrameLevel(base + 3)
    -- see-through like the stance tag, so the painting shows faintly behind it
    Backdrop(plate, { 0.13, 0.09, 0.15, 0.88 }, { 0.13, 0.09, 0.15, 0.88 }, 1)
    sc.plate = plate

    -- thought bubble: rounded, in the mood's colour, with two dots down to the pet
    local bubble = CreateFrame("Frame", nil, front)
    bubble:SetPoint("TOPRIGHT", -12, -12)
    bubble:SetWidth(176)
    local bIcon = bubble:CreateTexture(nil, "ARTWORK")
    bIcon:SetSize(20, 20)
    bIcon:SetPoint("LEFT", 8, 0)
    local bText = bubble:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    bText:SetShadowOffset(0, 0)
    bText:SetShadowColor(0, 0, 0, 0)
    bText:SetPoint("LEFT", bIcon, "RIGHT", 6, 0)
    bText:SetWidth(132)
    bText:SetJustifyH("LEFT")
    bText:SetTextColor(UI.ink[1], UI.ink[2], UI.ink[3])
    local dots = {}
    for i, sz in ipairs({ 11, 7 }) do
        local edge = front:CreateTexture(nil, "OVERLAY", nil, 1)
        edge:SetTexture(MEDIA .. "dot"); edge:SetSize(sz + 3, sz + 3)
        local fill = front:CreateTexture(nil, "OVERLAY", nil, 2)
        fill:SetTexture(MEDIA .. "dot"); fill:SetSize(sz, sz); fill:SetVertexColor(0.98, 0.96, 0.92)
        fill:SetPoint("CENTER", edge)
        edge:SetPoint("TOPLEFT", bubble, "BOTTOMLEFT", i == 1 and 10 or -2, i == 1 and -3 or -16)
        dots[i] = { edge = edge, fill = fill }
    end
    sc.SetBubble = function(text, iconFile, color)
        if not text then bubble:Hide(); for _, d in ipairs(dots) do d.edge:Hide(); d.fill:Hide() end return end
        Backdrop(bubble, { 0.98, 0.96, 0.92, 0.97 }, { color[1], color[2], color[3], 1 }, 2)
        bIcon:SetTexture(MEDIA .. (iconFile or "m_dots"))
        bText:SetText(NS.msg.Color(text)) -- (names and treats coloured, as on Pawboy)
        bubble:SetHeight(math.max(32, (bText:GetStringHeight() or 14) + 16))
        bubble:Show()
        for _, d in ipairs(dots) do d.edge:SetVertexColor(color[1], color[2], color[3]); d.edge:Show(); d.fill:Show() end
    end

    -- a gold button for the bottom-right corner
    sc.GoldButton = function(label, w)
        local b = CreateFrame("Button", nil, front)
        b:SetFrameLevel(base + 7)
        b:SetSize(w or 124, 32)
        b:SetPoint("BOTTOMRIGHT", -12, 12)
        b.label = UIFont(b:CreateFontString(nil, "ARTWORK"), 13, UI.head)
        b.label:SetPoint("CENTER")
        b.SetText = function(self, t) self.label:SetText(t) end
        b.SetEnabledLook = function(self, on)
            self:SetEnabled(on)
            Backdrop(self, on and UI.sel or { 0.16, 0.12, 0.17, 0.9 }, on and UI.selEdge or UI.edge, 2, 12)
            self.label:SetTextColor(on and 1 or 0.6, on and 1 or 0.56, on and 1 or 0.62)
        end
        b:SetEnabledLook(true)
        b:SetText(label)
        return b
    end
    return sc
end
hooks.buildScene = BuildScene

-- small dark button with gold text (Pace, Bring back...)
local function SmallButton(parent, w, onClick, tipTitle, tip, tip2)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(w, 20)
    Backdrop(b, UI.panelHi, UI.edgeHi, 1, 8)
    b.label = UIFont(b:CreateFontString(nil, "ARTWORK"), 11, UI.head)
    b.label:SetPoint("CENTER")
    b.SetText = function(self, t) self.label:SetText(t) end
    b:SetScript("OnClick", function(...) UISound("click"); onClick(...) end)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(tipTitle, 1, 1, 1)
        GameTooltip:AddLine(tip, nil, nil, nil, true)
        if tip2 then GameTooltip:AddLine(tip2, 0.7, 0.7, 0.7, true) end
        GameTooltip:Show()
        self:SetBackdropBorderColor(UI.selEdge[1], UI.selEdge[2], UI.selEdge[3], 1)
    end)
    b:SetScript("OnLeave", function(self) GameTooltip:Hide(); self:SetBackdropBorderColor(unpack(UI.edgeHi)) end)
    return b
end

-- soft rounded cards, drawn on the page itself so its text stays on top
local function Card(page, x, y, w, h)
    local f = CreateFrame("Frame", nil, page)
    f:SetPoint("TOPLEFT", x, y)
    f:SetSize(w, h)
    Backdrop(f, UI.panel, UI.edge, 1, 10)
    return f
end
hooks.card = Card
-- a card's title: an icon from Pawboy's set and the words in Fredoka
local function SectionTitle(card, text, icon, x, y)
    local fs = UIFont(card:CreateFontString(nil, "ARTWORK"), 14, UI.label)
    x, y = x or 10, y or -7
    if icon and NS.PbIcon then
        local t = card:CreateTexture(nil, "ARTWORK")
        t:SetSize(20, 20); t:SetPoint("TOPLEFT", x - 2, y + 1)
        if NS.PbIcon(t, icon) then x = x + 22 else t:Hide() end
    end
    fs:SetPoint("TOPLEFT", x, y - 1)
    fs:SetText(text)
    return fs
end
hooks.sectionTitle = SectionTitle
-- a meter like Pawboy's: a rounded track in six segments, filled to the last whole one
local function Meter(parent, x, y, w, col)
    local m = CreateFrame("Frame", nil, parent)
    m:SetPoint("TOPLEFT", x, y); m:SetSize(w, 10)
    Backdrop(m, UI.track, UI.edge, 1, 5)
    local SEG = 6
    local sw = (w - 4) / SEG
    m.segs = {}
    for i = 1, SEG do
        local seg = CreateFrame("Frame", nil, m)
        seg:SetPoint("TOPLEFT", 2 + (i - 1) * sw + (i > 1 and 0.5 or 0), -2)
        seg:SetSize(sw - 1, 6)
        Backdrop(seg, { col[1], col[2], col[3], 1 }, { col[1] * 0.8, col[2] * 0.8, col[3] * 0.8, 1 }, 1, 3)
        m.segs[i] = seg
    end
    -- 0 to 100 (or min/max as a StatusBar takes them); a sliver counts as one segment
    m.lo, m.hi = 0, 100
    function m:SetMinMaxValues(lo, hi) self.lo, self.hi = lo or 0, (hi and hi > (lo or 0)) and hi or 100 end
    function m:SetValue(v)
        local f = math.max(0, math.min(1, ((v or 0) - self.lo) / (self.hi - self.lo)))
        local n = f <= 0 and 0 or math.max(1, math.floor(f * SEG + 0.5))
        for i, seg in ipairs(self.segs) do seg:SetShown(i <= n) end
    end
    function m:SetStatusBarColor(r, g, b)
        for _, seg in ipairs(self.segs) do seg:SetBackdropColor(r, g, b, 1); seg:SetBackdropBorderColor(r * 0.8, g * 0.8, b * 0.8, 1) end
    end
    m:SetValue(0)
    return m
end
hooks.meter = Meter
-- a moment's icon, in Pawboy's set where there's a match (the old one otherwise)
local MOMENT_ICON = { m_pawprints = "signpost", m_sparkleheart = "think_love", m_twohearts = "friends", m_anger = "think_grumpy",
    m_huff = "think_grumpy", m_star = "star", m_magnify = "search", m_crown = "banner", m_zzz = "think_sleepy",
    m_ham = "meat", m_sparklepaw = "ball", m_rainbow = "sparkles" }
local function MomentIcon(tex, icon)
    local pb = icon and MOMENT_ICON[icon]
    if pb and NS.PbIcon and NS.PbIcon(tex, pb) then return end
    tex:SetTexCoord(0, 1, 0, 1)
    tex:SetTexture(MEDIA .. (icon or "paw"))
end
hooks.momentIcon = MomentIcon

---------------------------------------------------------------------------
-- Companion page: its scene, its needs, looking after it, its story
---------------------------------------------------------------------------
local function BuildCompanionPage(container)
    local page = CreateFrame("Frame", nil, container)
    page:SetAllPoints(container)
    page:Hide()
    local name
    local CARE = NS.care
    local W, SCENE_H = 648, 172

    local function Text(parent, template, x, y, w, justify)
        local fs = parent:CreateFontString(nil, "ARTWORK", template)
        fs:SetPoint("TOPLEFT", x, y)
        if w then fs:SetWidth(w) end
        fs:SetJustifyH(justify or "LEFT")
        return fs
    end

    local sc = BuildScene(page, 16, -12, W, SCENE_H)
    local plate = sc.plate
    local nameText = UIFont(Text(plate, "GameFontNormalLarge", 12, -12, 166), 19, UI.head)
    nameText:SetWordWrap(false)
    -- give it a nickname (a little tag button by its name)
    local renameBtn = CreateFrame("Button", nil, plate)
    renameBtn:SetSize(20, 20); renameBtn:SetPoint("TOPRIGHT", -8, -10)
    local renameIcon = renameBtn:CreateTexture(nil, "ARTWORK"); renameIcon:SetAllPoints()
    if not (NS.PbIcon and NS.PbIcon(renameIcon, "tag")) then renameIcon:SetTexture(MEDIA .. "paw") end
    renameBtn:SetHighlightTexture(MEDIA .. "pb_window_mask", "ADD")
    local rhl = renameBtn.GetHighlightTexture and renameBtn:GetHighlightTexture()
    if rhl then rhl:SetAlpha(0.15) end
    renameBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetText("Give it a nickname", 1, 1, 1)
        GameTooltip:AddLine("Other Pawnder users will see it too.", 0.8, 0.8, 0.8, true); GameTooltip:Show()
    end)
    renameBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    local kindLine = Text(plate, "GameFontHighlightSmall", 12, -38, 188)
    kindLine:SetWordWrap(false)
    local where = Text(plate, "GameFontHighlightSmall", 12, -55, 188)
    where:SetWordWrap(false)
    where:SetTextColor(UI.dim[1], UI.dim[2], UI.dim[3])
    local moodTag = Text(plate, "GameFontHighlightSmall", 12, -76, 188)
    -- its personality (once you know it) and its quirks, in little tags (hover for more)
    local function Tag(r, g, b)
        local t = CreateFrame("Frame", nil, plate)
        t:SetSize(80, 18)
        Backdrop(t, { r * 0.35, g * 0.3, b * 0.35, 0.95 }, { r, g, b, 1 }, 1, 9)
        t.text = UIFont(t:CreateFontString(nil, "ARTWORK"), 11, { math.min(1, r + 0.15), math.min(1, g + 0.15), math.min(1, b + 0.15) })
        t.text:SetPoint("CENTER")
        t.Set = function(self, text)
            self.text:SetText(text or "")
            self:SetWidth(math.min(188, (self.text:GetStringWidth() or 40) + 16))
            self:SetShown(text ~= nil and text ~= "")
        end
        t:Hide()
        return t
    end
    local persTag = Tag(0.96, 0.78, 0.28)
    persTag:SetPoint("TOPLEFT", 10, -96)
    local quirkTags = { Tag(0.72, 0.6, 0.95), Tag(0.72, 0.6, 0.95) }
    local plateTip = {}
    plate:EnableMouse(true)
    plate:SetScript("OnEnter", function(self)
        if #plateTip == 0 then return end
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOMRIGHT")
        GameTooltip:SetText(plateTip[1], 1, 0.82, 0)
        for i = 2, #plateTip do GameTooltip:AddLine(plateTip[i], 1, 1, 1, true) end
        GameTooltip:Show()
    end)
    plate:SetScript("OnLeave", function() GameTooltip:Hide() end)
    -- Active / Inactive, in a little tag at the bottom
    local status = CreateFrame("Frame", nil, plate)
    status:SetPoint("BOTTOMLEFT", 10, 10)
    status:SetSize(70, 18)
    local statusText = status:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    statusText:SetPoint("CENTER")

    -- take it out (pet journal companions)
    local takeOut = sc.GoldButton("Take out")
    takeOut:SetScript("OnClick", function() if name and CARE then CARE.TakeOut(name) end end)
    takeOut:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText("Take out " .. (name or "it"), 1, 1, 1)
        GameTooltip:AddLine("Only one companion can be out at a time: whoever is out now goes home for a nap.", nil, nil, nil, true)
        GameTooltip:Show()
    end)
    takeOut:SetScript("OnLeave", function() GameTooltip:Hide() end)
    local takeNote = sc.front:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    takeNote:SetPoint("BOTTOMRIGHT", -12, 12)

    -- needs
    local needsBox = CreateFrame("Frame", nil, page)
    needsBox:SetPoint("TOPLEFT", 16, -SCENE_H - 24)
    needsBox:SetSize(W, 86)
    Backdrop(needsBox, UI.panel, UI.edge, 1, 10)
    SectionTitle(needsBox, "Needs", "heart_add")
    local pace = SmallButton(needsBox, 120, function() if CARE then CARE.CyclePace() end end, "How fast needs run down",
        "Relaxed: half as fast as Normal. Needy: a bit faster. Off: no needs at all, it just keeps you company.",
        "Needs only change while a companion is out.")
    pace:SetPoint("TOPRIGHT", -8, -6)
    local autoBtn = SmallButton(needsBox, 130, function() if CARE then CARE.ToggleAuto() end end, "Bring it back",
        "When no companion is out (after a loading screen, a flight or dying), your next button press takes out the last one you had.",
        "Put it away yourself and it stays home until you take one out again.")
    autoBtn:SetPoint("RIGHT", pace, "LEFT", -6, 0)
    local needsNote = needsBox:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    needsNote:SetPoint("RIGHT", autoBtn, "LEFT", -10, 0)
    -- the needs, in Pawboy's colours (from the core: his meters, the Companion Frame's ring, here)
    local bars = {}
    for i, need in ipairs(NS.needs.order) do
        local def = NS.needs.Get(need)
        local col, row = (i - 1) % 2, math.floor((i - 1) / 2)
        local x, y = 10 + col * 320, -28 - row * 28
        local label = Text(needsBox, "GameFontHighlightSmall", x, y)
        label:SetText(def.label)
        local word = Text(needsBox, "GameFontHighlightSmall", x, y, 298, "RIGHT")
        -- in segments, like Pawboy's own meters (the meter is its own track)
        local bar = Meter(needsBox, x, y - 14, 298, def.color)
        bar:SetMinMaxValues(0, 100)
        bars[need] = { bar = bar, word = word, label = label, bg = bar }
    end
    local offNote = Text(needsBox, "GameFontDisable", 10, -40, 628, "CENTER")

    -- looking after it
    local careButtons = {}
    local CARE_DEFS = {
        { "feed", "Share a snack", "or eat with it out" },
        { "play", "Play", "/dance /cheer at it" },
        { "cuddle", "Cuddle", "/pet /hug it" },
        { "nap", "Tuck in", "/sit or rest in an inn" },
    }
    for i, def in ipairs(CARE_DEFS) do
        local b = CreateFrame("Button", nil, page)
        b:SetPoint("TOPLEFT", 16 + (i - 1) * 164, -SCENE_H - 120)
        b:SetSize(156, 40)
        -- Pawboy's own button for it, on the left
        b.icon = b:CreateTexture(nil, "ARTWORK")
        b.icon:SetSize(30, 30); b.icon:SetPoint("LEFT", 6, 0)
        local hasIcon = NS.PbIcon and NS.PbIcon(b.icon, ({ feed = "snack", play = "play", cuddle = "cuddle", nap = "nap" })[def[1]])
        if not hasIcon then b.icon:Hide() end
        local cx = hasIcon and 18 or 0
        b.label = UIFont(b:CreateFontString(nil, "ARTWORK"), 13, UI.head)
        b.label:SetPoint("TOP", cx, -6)
        b.label:SetText(def[2])
        b.hint = b:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
        b.hint:SetPoint("BOTTOM", cx, 6)
        b.hint:SetWidth(hasIcon and 114 or 150)
        b.hint:SetWordWrap(false)
        b.def = def
        b.SetUsable = function(self, usable, hint)
            self.usable = usable
            Backdrop(self, usable and UI.panelHi or { 0.12, 0.09, 0.12, 0.6 }, usable and UI.edgeHi or UI.edge, 1, 10)
            self.label:SetTextColor(usable and UI.head[1] or 0.5, usable and UI.head[2] or 0.46, usable and UI.head[3] or 0.52)
            self.icon:SetDesaturated(not usable); self.icon:SetAlpha(usable and 1 or 0.5)
            self.hint:SetText(hint or def[3])
        end
        b:SetScript("OnClick", function(self)
            if self.usable and CARE then CARE.Do(def[1], true) else UISound("nope") end -- (Care plays its sound)
        end)
        b:SetScript("OnEnter", function(self) if self.usable then self:SetBackdropBorderColor(UI.selEdge[1], UI.selEdge[2], UI.selEdge[3], 1) end end)
        b:SetScript("OnLeave", function(self) if self.usable then self:SetBackdropBorderColor(unpack(UI.edgeHi)) end end)
        b:SetUsable(true)
        careButtons[i] = b
    end

    -- its record and its story: both cards run to the bottom, the same height
    local L, R, Wd, TOPY = 16, 354, 310, -SCENE_H - 172
    local CARD_H = 534 + TOPY - 12
    local leftCard, rightCard = Card(page, L, TOPY, Wd, CARD_H), Card(page, R, TOPY, Wd, CARD_H)
    local recordTitle = SectionTitle(leftCard, "Care record", "checklist")
    local rows = {}
    for i = 1, 8 do
        local y = -28 - (i - 1) * 17
        rows[i] = { k = Text(leftCard, "GameFontNormalSmall", 10, y, 170), v = Text(leftCard, "GameFontHighlightSmall", 130, y, Wd - 140, "RIGHT") }
        rows[i].v:SetWordWrap(false)
    end
    SectionTitle(rightCard, "Recent moments", "book")
    local moments = {}
    for i = 1, 7 do
        local y = -28 - (i - 1) * 20
        moments[i] = { icon = rightCard:CreateTexture(nil, "ARTWORK"), text = Text(rightCard, "GameFontHighlightSmall", 34, y - 2, Wd - 96),
                       date = Text(rightCard, "GameFontDisableSmall", Wd - 60, y - 2, 50, "RIGHT") }
        moments[i].icon:SetPoint("TOPLEFT", 10, y + 1)
        moments[i].icon:SetSize(18, 18)
        moments[i].text:SetWordWrap(false)
    end

    local function Duration(secs)
        local m = math.floor((secs or 0) / 60)
        if m < 1 then return "—" end
        if m < 60 then return m .. "m" end
        return ("%dh %dm"):format(math.floor(m / 60), m % 60)
    end

    local function Refresh()
        local c = name and NS.companions and NS.companions.Get(name)
        if not c or not CARE then return end
        local current = NS.companions.Current()
        local active = current == name
        local paceKey = CARE.Pace()
        local game = not (NS.careOn and not NS.careOn())
        local k = CARE.Care(c)
        if active then pcall(CARE.Tick) end

        -- scene: out with you, its 3D self in your zone's painting; at home, a portrait on the rug
        local artKey, zone = "home", nil
        if active then artKey, zone = CARE.AreaArt() end
        sc.SetArt(artKey)
        local tex = c.icon or (c.spellID and ((C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(c.spellID))
            or (GetSpellTexture and GetSpellTexture(c.spellID))))
        local animated
        if active then
            animated = sc.Show(c.displayID and "display" or "none", c.displayID, tex)
        else
            sc.Show("portrait", c.displayID and SetPortraitTextureFromCreatureDisplayID and function(t)
                SetPortraitTextureFromCreatureDisplayID(t, c.displayID)
            end, tex)
        end

        nameText:SetText(NS.companions.Display(name))
        renameBtn:SetScript("OnClick", function() UISound("click"); NS.companions.AskRename(name) end)
        -- its personality and quirks (Pawnder_CompanionLife.lua)
        local LIFE = NS.companionLife
        wipe(plateTip)
        if LIFE then
            local trait = LIFE.Personality(c)
            local dayMood = LIFE.Mood(c)
            local quirks = LIFE.Quirks(c)
            persTag:Set(c.revealed and trait and trait.name or "Still getting to know it")
            local x = 10
            for i, t in ipairs(quirkTags) do
                local q = quirks[i]
                t:Set(q and q.shown and q.q.name or nil)
                t:ClearAllPoints(); t:SetPoint("TOPLEFT", x, -118)
                if t:IsShown() then x = x + t:GetWidth() + 5 end
            end
            if c.revealed and trait then
                plateTip[1] = trait.name
                plateTip[2] = trait.blurb
            else
                plateTip[1] = "Its personality"
                plateTip[2] = "Spend some time together (about an hour and a half with it out) and you'll get to know it."
            end
            if dayMood then plateTip[#plateTip + 1] = "|cffb9ab95Today:|r " .. dayMood.name end
            for _, q in ipairs(quirks) do
                if q.shown then plateTip[#plateTip + 1] = "|cffc8b4f0" .. q.q.name .. ":|r " .. q.q.blurb end
            end
        end
        local kind = NS.companions.KindLabel(c.kind)
        local mood = active and paceKey ~= "off" and (k.mood or CARE.Mood(c)) or nil
        local days = math.floor((time() - (c.since or time())) / 86400)
        kindLine:SetText((NS.companions.Nick(name) and (name .. "  ·  ") or "") .. kind .. "  ·  " .. (days < 1 and "met today" or (days .. (days == 1 and " day" or " days") .. " together")))
        if active then
            local _, _, _, tod = CARE.Tint()
            local place = (artKey == "home") and "Resting indoors" or (zone or CARE.ArtLabel[artKey])
            if NS.companions.Riding and NS.companions.Riding() == name then place = "Flying with you" end
            where:SetText(place .. (artKey ~= "home" and ("  ·  " .. tod) or ""))
        else
            where:SetText("Napping at home")
        end
        statusText:SetText(active and "Active" or "Inactive")
        statusText:SetTextColor(active and 0.55 or UI.dim[1], active and 0.85 or UI.dim[2], active and 0.55 or UI.dim[3])
        Backdrop(status, active and { 0.5, 0.76, 0.48, 0.15 } or { 0.4, 0.33, 0.45, 0.25 },
            active and { 0.5, 0.76, 0.48, 1 } or UI.edgeHi, 1, 9)
        status:SetWidth((statusText:GetStringWidth() or 40) + 18)
        local col
        if not active then
            col = CARE.MoodColor.napping
            moodTag:SetText("|cffb9ab95Feeling:|r Cosy")
        elseif mood then
            col = CARE.MoodColor[mood] or CARE.MoodColor.content
            moodTag:SetText(("|cffb9ab95Feeling:|r |cff%02x%02x%02x%s|r"):format(math.floor(col[1] * 255), math.floor(col[2] * 255),
                math.floor(col[3] * 255), CARE.MoodWord[mood] or mood))
        else
            col = CARE.MoodColor.content
            moodTag:SetText("|cff7fc37aActive|r  ·  out with you")
        end
        sc.SetDim((mood == "verysad" and 0.4) or (mood == "sad" and 0.22) or 0)
        if animated then sc.SetIdle(mood == "sad" or mood == "verysad") end

        if active and not game then
            sc.SetBubble(NS.companions.Display(name) .. " is happy to be out with you.", "m_sun", col)
        elseif active then
            local th = k.thought
            local text = th and th.text or (NS.companions.Display(name) .. " is happy to be out with you.")
            sc.SetBubble(text, th and th.icon or "m_sun", (th and CARE.MoodColor[th.key]) or col)
        else
            sc.SetBubble(CARE.Napping(name, c), "m_zzz", CARE.MoodColor.napping)
        end

        local inCombat = InCombatLockdown and InCombatLockdown()
        if active then
            takeOut:Hide(); takeNote:SetText("")
        elseif CARE.CanTakeOut(name) then
            takeOut:Show(); takeNote:SetText("")
            takeOut:SetEnabledLook(not inCombat)
            takeOut:SetText(inCombat and "Not in combat" or "Take out")
        else
            takeOut:Hide()
            takeNote:SetText("Summon it from your bags or spellbook")
        end

        -- needs and care: only with companion care on; otherwise the cards move up
        needsBox:SetShown(game)
        for _, b in ipairs(careButtons) do b:SetShown(game) end
        local top = game and TOPY or (-SCENE_H - 24)
        local h = 534 + top - 12
        leftCard:ClearAllPoints(); leftCard:SetPoint("TOPLEFT", L, top); leftCard:SetHeight(h)
        rightCard:ClearAllPoints(); rightCard:SetPoint("TOPLEFT", R, top); rightCard:SetHeight(h)
        recordTitle:SetText(game and "Care record" or "Together")
        pace:SetText("Pace: " .. (CARE.PaceLabel[paceKey] or paceKey))
        autoBtn:SetText("Bring back: " .. (CARE.AutoOn() and "On" or "Off"))
        local off = paceKey == "off"
        for need, b in pairs(bars) do
            local v = k[need] or 0
            b.bar:SetValue(v)
            b.word:SetText(CARE.Word(need, v))
            local a = off and 0 or (active and 1 or 0.45)
            b.bar:SetAlpha(a); b.bg:SetAlpha(off and 0 or 1); b.word:SetAlpha(a); b.label:SetAlpha(off and 0 or 1)
        end
        offNote:SetText(off and "Care is off. Your companions just keep you company." or "")
        needsNote:SetText(off and "" or (not active and "Frozen while it's put away" or (CARE.Paused() and ("Paused: " .. CARE.Paused())) or ""))

        for _, b in ipairs(careButtons) do
            if off then b:SetUsable(false, "Care is off")
            elseif not active then b:SetUsable(false, b.def[1] == "nap" and "Already asleep" or "Take it out first")
            else b:SetUsable(true) end
        end

        -- record
        local fan, n = nil, 0
        for who2, count in pairs(c.fans or {}) do if count > n then fan, n = who2, count end end
        local j = c.jealous or 0
        local take = (j == 0 and "Gets along with it") or (j < 4 and "Keeps an eye on it")
            or (j < 10 and "A little jealous") or "Rivals for your attention"
        local pet = Str(UnitName("pet")) or "Your pet"
        -- its friends and grudges (people who fuss over it, or are rude to it, day after day)
        local friends, grudges = {}, {}
        if NS.companionLife then friends, grudges = NS.companionLife.People(c) end
        local function List(t, none)
            if #t == 0 then return none end
            if #t <= 2 then return table.concat(t, ", ") end
            return t[1] .. ", " .. t[2] .. (" +%d"):format(#t - 2)
        end
        local friendText = List(friends, fan and ("Fond of " .. fan) or "Just you")
        local recs = game and {
            { "Times out", c.summons or 0 }, { "Meals shared", k.meals or 0 }, { "Games played", k.games or 0 },
            { "Cuddles", (k.cuddles or 0) }, { "Longest happy streak", Duration(CARE.Streak(c)) },
            { "Friends", friendText }, { "Grudge against", List(grudges, "Nobody. Yet.") },
            Hunter() and { pet .. "'s take", take } or nil,
        } or {
            { "Times out", c.summons or 0 },
            { "Friends", friendText }, { "Grudge against", List(grudges, "Nobody. Yet.") },
            Hunter() and { pet .. "'s take", take } or nil,
        }
        for i, r in ipairs(rows) do
            local rec = recs[i] or { "", "" }
            r.k:SetText(rec[1])
            local v = rec[2]
            r.v:SetText(type(v) == "number" and (BreakUpLargeNumbers and BreakUpLargeNumbers(v) or v) or v)
        end
        for i, m in ipairs(moments) do
            local e = c.moments and c.moments[i]
            if e then
                MomentIcon(m.icon, e.icon); m.icon:Show()
                m.text:SetText(e.text); m.date:SetText(date("%b %d", e.t))
            else
                m.icon:Hide(); m.text:SetText(""); m.date:SetText("")
            end
        end
    end

    -- keep it live while you look at it
    local ticker
    page:SetScript("OnShow", function()
        Refresh()
        if ticker then ticker:Cancel() end
        ticker = C_Timer.NewTicker(5, function() if page:IsVisible() then pcall(Refresh) end end)
    end)
    page:SetScript("OnHide", function() if ticker then ticker:Cancel(); ticker = nil end end)
    local prevScene = hooks.sceneChanged
    hooks.sceneChanged = function()
        if prevScene then pcall(prevScene) end
        if page:IsVisible() then sc.Invalidate(); pcall(Refresh) end
    end
    hooks.companionAnim = function(key)
        if page:IsVisible() and name == NS.companions.Current() then pcall(sc.Play, key) end
    end
    page.ShowCompanion = function(_, n) name = n; Refresh() end
    page.Refresh = Refresh
    return page
end

---------------------------------------------------------------------------
-- A pet your pet met: whose it is, how close they are
---------------------------------------------------------------------------
local PERS_NAME = function(key)
    local P = NS.PERSONALITY
    return key and P and P.traits[key] and P.traits[key].name
end
local function Minutes(m)
    if not m or m < 1 then return "a moment" end
    if m < 60 then return m .. "m" end
    return ("%dh %dm"):format(math.floor(m / 60), m % 60)
end

local function BuildMetPage(container)
    local page = CreateFrame("Frame", nil, container)
    page:SetAllPoints(container)
    page:Hide()
    local key
    local function Text(template, x, y, w)
        local fs = page:CreateFontString(nil, "ARTWORK", template)
        fs:SetPoint("TOPLEFT", x, y)
        if w then fs:SetWidth(w) end
        fs:SetJustifyH("LEFT")
        return fs
    end
    local frame = CreateFrame("Frame", nil, page, "BackdropTemplate")
    frame:SetPoint("TOPLEFT", 16, -16)
    frame:SetSize(76, 76)
    Backdrop(frame, { 0, 0, 0, 0.7 }, UI.selEdge, 2)
    local portrait = frame:CreateTexture(nil, "ARTWORK")
    portrait:SetPoint("TOPLEFT", 2, -2)
    portrait:SetPoint("BOTTOMRIGHT", -2, 2)
    portrait:SetTexture(MEDIA .. "paw")
    local nameText = Text("GameFontNormalHuge", 106, -20)
    local who = Text("GameFontHighlight", 106, -48, 520)
    local hearts = {}
    for i = 1, 3 do
        local h = page:CreateTexture(nil, "ARTWORK")
        h:SetPoint("TOPLEFT", 104 + (i - 1) * 20, -66)
        h:SetSize(20, 20)
        h:SetTexture(MEDIA .. "m_heart")
        hearts[i] = h
    end
    local tierText = Text("GameFontHighlight", 170, -70, 440)

    local TILES = { { "count", "Times met" }, { "together", "Time grouped" }, { "days", "Days since first met" } }
    local tiles, tileLabels = {}, {}
    for i, def in ipairs(TILES) do
        local t = CreateFrame("Frame", nil, page, "BackdropTemplate")
        t:SetPoint("TOPLEFT", 16 + (i - 1) * 204, -108)
        t:SetSize(198, 54)
        Backdrop(t, UI.panel, UI.edge, 1, 10)
        local n = t:CreateFontString(nil, "ARTWORK", "GameFontHighlightHuge")
        if not n:GetFont() then n:SetFontObject("GameFontNormalHuge") end
        UIFont(n, 22, UI.head)
        n:SetPoint("TOP", 0, -8)
        local l = t:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
        l:SetPoint("BOTTOM", 0, 7)
        l:SetText(def[2])
        tiles[def[1]] = n
        tileLabels[def[1]] = l
    end
    local about = Text("GameFontHighlight", 16, -186, 600)
    about:SetSpacing(4)
    local note = Text("GameFontDisableSmall", 16, -300, 600)

    local function Refresh()
        local s = (NS.social and NS.social.Container())
        local m = s and s.met and s.met[key]
        if not m then return end
        nameText:SetText(m.nick or m.name or "?") -- (its nickname, if its owner gave it one)
        who:SetText((m.owner and (m.owner .. "'s ") or "Someone's ") .. (m.companion and (m.nick and m.name or "companion") or (m.family or "pet")))
        portrait:SetTexture(MEDIA .. (m.companion and "m_sparklepaw" or "paw"))
        local tier, label = NS.social.Tier(m)
        local rank = ({ met = 0, known = 1, friend = 2, best = 3 })[tier] or 0
        for i, h in ipairs(hearts) do h:SetDesaturated(i > rank); h:SetAlpha(i > rank and 0.35 or 1) end
        tierText:SetText(label .. " with " .. (Hunter() and (Str(UnitName("pet")) or "your pet") or "you"))
        tiles.count:SetText(tostring(m.count or 1))
        tiles.together:SetText(m.pawnder and Minutes(m.together) or "-")
        if Hunter() then
            tileLabels.days:SetText("Days since first met")
            tiles.days:SetText(tostring(math.floor((time() - (m.first or time())) / 86400)))
        else
            tileLabels.days:SetText("Pets and hugs")
            tiles.days:SetText(tostring(m.pets or 0))
        end
        local lines = {}
        local pers = PERS_NAME(m.personality)
        if pers then lines[#lines + 1] = "|cffffd100Personality:|r " .. pers end
        lines[#lines + 1] = "|cffffd100First met:|r " .. date("%b %d, %Y", m.first or time())
        if m.last then lines[#lines + 1] = "|cffffd100Last seen:|r " .. date("%b %d, %Y", m.last) end
        about:SetText(table.concat(lines, "\n"))
        note:SetText(Hunter() and "Its owner has Pawnder too. Time spent in a group together brings your pets closer."
            or "Its owner has Pawnder too. Giving it a /pet or a /hug, and time in a group together, make you friends.")
    end
    page:SetScript("OnShow", Refresh)
    page.ShowMet = function(_, k) key = k; Refresh() end
    page.Refresh = Refresh
    return page
end

---------------------------------------------------------------------------
-- Forget: a button at the bottom of a page. First press asks, second forgets
-- (no popup, so it works the same with a controller).
---------------------------------------------------------------------------
local function ForgetButton(page, label, whatName, onForget)
    local b = CreateFrame("Button", nil, page, "UIPanelButtonTemplate")
    b:SetSize(190, 24)
    b:SetPoint("BOTTOMRIGHT", -12, 10)
    local armed
    local function Reset() armed = nil; b:SetText(label) end
    Reset()
    b:SetScript("OnClick", function()
        if not armed then
            armed = GetTime()
            b:SetText("Press again to forget")
            C_Timer.After(4, function() if armed and GetTime() - armed >= 3.9 then Reset() end end)
            return
        end
        Reset()
        local name = whatName()
        if name then onForget(name) end
    end)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(label, 1, 1, 1)
        GameTooltip:AddLine("Pawnder forgets everything about " .. (whatName() or "it") .. ". If it's still with you, it starts fresh.", nil, nil, nil, true)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    page:HookScript("OnHide", Reset)
    return b
end

---------------------------------------------------------------------------
-- Welcome: shown the first time, and with /pawnder welcome. Hunters get a tour of
-- everything; everyone else meets Pawboy, with a big live one right there.
---------------------------------------------------------------------------

-- a Pawboy in the window: the case you're wearing, and on its screen your companion in
-- a painting of where you are, its meters and the menu row, just as the real one shows
-- them. Click it to take out the real one. (height: how tall the case is drawn)
local PREVIEW_LCD = { 0.79, 0.86, 0.6 }
local PREVIEW_MENU = { "snack", "play", "cuddle", "nap", "shop", "gear" }
local PREVIEW_METERS = { { "energy", "energy", 222, 38 }, { "hunger", "food", 224, 41 }, { "fun", "play", 224, 40 }, { "love", "love", 224, 41 } }
-- the welcome's showcase: a strap with charms on it, for someone who hasn't any yet
local SHOWCASE_STRAP = "rainbow_cloud"
local SHOWCASE_CHARMS = { "clover", "kitty", "sakura", "hibiscus", "winged_heart" } -- (mounts 1-5, bottom to top)
local STRAP_SEG, STRAP_CELL, CHARM_CELL = { 59.3, 74.1, 71.1, 91.9 }, 197.6, 120 -- (as on Pawboy itself)
local function Turn(t, a, strip) -- (a strip piece turned about its centre; positive leans its bottom out right)
    local c, sn = math.cos(a), math.sin(a)
    local function UV(dx, dy) return 0.5 + (c * dx - sn * dy) / strip, 0.5 + (sn * dx + c * dy) end
    local ulx, uly = UV(-0.5, -0.5)
    local llx, lly = UV(-0.5, 0.5)
    local urx, ury = UV(0.5, -0.5)
    local lrx, lry = UV(0.5, 0.5)
    t:SetTexCoord(ulx, uly, llx, lly, urx, ury, lrx, lry)
end
-- (showcase: true for the big one, with a strap and charms, a thought and the petting hand)
local function PawboyPreview(parent, height, showcase)
    local pb = CreateFrame("Button", nil, parent)
    local base = parent:GetFrameLevel() + 2
    pb:SetFrameLevel(base)
    -- the screen, laid out in the design's own screen units and scaled with the case
    local scr = CreateFrame("Frame", nil, pb)
    scr:SetFrameLevel(base + 1)
    if scr.SetClipsChildren then scr:SetClipsChildren(true) end
    local lcdBg = scr:CreateTexture(nil, "BACKGROUND", nil, -8)
    lcdBg:SetAllPoints(); lcdBg:SetColorTexture(PREVIEW_LCD[1], PREVIEW_LCD[2], PREVIEW_LCD[3], 1)
    local art = CreateFrame("Frame", nil, scr)
    local artTex = {}
    for i = 1, 4 do artTex[i] = art:CreateTexture(nil, "BACKGROUND") end
    local model
    if pcall(function() model = CreateFrame("PlayerModel", nil, scr) end) and model then
        model:SetFrameLevel(base + 2); model:SetSize(132, 96); model:Hide()
    end
    local flat = scr:CreateTexture(nil, "ARTWORK"); flat:SetSize(48, 48); flat:Hide()
    local ui = CreateFrame("Frame", nil, scr)
    ui:SetAllPoints(); ui:SetFrameLevel(base + 3)
    for _, b in ipairs({ { "TOP", 38, -1 }, { "BOTTOM", 40, 1 } }) do
        local t = ui:CreateTexture(nil, "BACKGROUND")
        t:SetPoint(b[1] .. "LEFT"); t:SetPoint(b[1] .. "RIGHT"); t:SetHeight(b[2])
        t:SetColorTexture(0.33, 0.17, 0.36, 0.22)
        local e = ui:CreateTexture(nil, "BORDER")
        e:SetPoint(b[1] .. "LEFT", 0, b[3] * b[2]); e:SetPoint(b[1] .. "RIGHT", 0, b[3] * b[2]); e:SetHeight(1)
        e:SetColorTexture(0.33, 0.17, 0.36, 0.45)
    end
    local meters, meterBack = {}, {}
    for i, m in ipairs(PREVIEW_METERS) do
        local col, row = (i - 1) % 2, math.floor((i - 1) / 2)
        local w = 90
        local h = math.floor(w * m[4] / m[3] + 0.5)
        local empty = ui:CreateTexture(nil, "ARTWORK")
        empty:SetTexture(MEDIA .. "pb_m_" .. m[2] .. "_empty"); empty:SetTexCoord(0, m[3] / 256, 0, m[4] / 64)
        empty:SetSize(w, h); empty:SetPoint("TOPLEFT", 6 + col * 94, -3 - row * 17)
        meterBack[#meterBack + 1] = empty
        local full = ui:CreateTexture(nil, "ARTWORK", nil, 1)
        full:SetTexture(MEDIA .. "pb_m_" .. m[2] .. "_full")
        full:SetPoint("TOPLEFT", empty); full:SetHeight(h)
        meters[m[1]] = { full = full, w = w, aw = m[3], ah = m[4] }
    end
    local function SetMeter(s, n) -- (n of 6 segments, as on Pawboy)
        if n <= 0 then s.full:Hide() return end
        local frac = n >= 6 and 1 or (109 + 50 * n - 2) / 445
        s.full:SetWidth(s.w * frac)
        s.full:SetTexCoord(0, frac * s.aw / 256, 0, s.ah / 64)
        s.full:Show()
    end
    local tiles = {}
    for i, n in ipairs(PREVIEW_MENU) do
        local t = ui:CreateTexture(nil, "ARTWORK")
        t:SetTexture(MEDIA .. "pb_t_" .. n .. (i == 1 and "_on" or ""))
        t:SetTexCoord(0, (i == 1 and 58 or 57) / 64, 0, 57 / 64)
        t:SetSize(29, 29)
        tiles[i] = t
    end
    local note = ui:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    note:SetTextColor(0.27, 0.15, 0.3); note:SetShadowOffset(0, 0)
    -- the case on top, and an older design's own D-pad and A/B
    local top = CreateFrame("Frame", nil, pb)
    top:SetAllPoints(); top:SetFrameLevel(base + 6)
    local case = top:CreateTexture(nil, "ARTWORK")
    case:SetAllPoints()
    local pieces = {}
    for i = 1, 3 do pieces[i] = top:CreateTexture(nil, "ARTWORK", nil, 1) end

    -- the strap: its loop's back leg behind the case, the rest (and the charms) in front
    local strapBack = CreateFrame("Frame", nil, pb); strapBack:SetAllPoints(); strapBack:SetFrameLevel(base + 5)
    local strapFront = CreateFrame("Frame", nil, pb); strapFront:SetAllPoints(); strapFront:SetFrameLevel(base + 8)
    local sp = { [0] = strapBack:CreateTexture(nil, "ARTWORK") }
    for i = 1, 4 do sp[i] = strapFront:CreateTexture(nil, "ARTWORK", nil, 5 - i) end
    local charmTex = {}
    for i = 1, 5 do charmTex[i] = strapFront:CreateTexture(nil, "OVERLAY", nil, i) end
    for i = 0, 4 do sp[i]:Hide() end
    for i = 1, 5 do charmTex[i]:Hide() end
    local strapId, charmIds = nil, {}

    -- a thought in a bubble across the top (in place of the meters), and the petting hand
    local bubble = CreateFrame("Frame", nil, ui)
    bubble:SetFrameLevel(base + 4)
    local bfill = bubble:CreateTexture(nil, "BACKGROUND"); bfill:SetAllPoints(); bfill:SetColorTexture(1, 0.97, 0.9, 0.97)
    for _, e in ipairs({ { "TOPLEFT", "TOPRIGHT", 0 }, { "BOTTOMLEFT", "BOTTOMRIGHT", 0 }, { "TOPLEFT", "BOTTOMLEFT", 1 }, { "TOPRIGHT", "BOTTOMRIGHT", 1 } }) do
        local t = bubble:CreateTexture(nil, "BORDER"); t:SetPoint(e[1]); t:SetPoint(e[2])
        if e[3] == 1 then t:SetWidth(1) else t:SetHeight(1) end
        t:SetColorTexture(0.45, 0.25, 0.5, 1)
    end
    local thought = bubble:CreateFontString(nil, "OVERLAY")
    if not pcall(thought.SetFont, thought, MEDIA .. "Fredoka.ttf", 9, "") then thought:SetFontObject("GameFontHighlightSmall") end
    thought:SetTextColor(0.27, 0.15, 0.3); thought:SetShadowOffset(0, 0)
    thought:SetPoint("CENTER"); thought:SetWidth(170); thought:SetJustifyH("CENTER"); thought:SetWordWrap(true)
    local dots = {}
    for i, sz in ipairs({ 6, 4 }) do
        local d = bubble:CreateTexture(nil, "OVERLAY"); d:SetTexture(MEDIA .. "dot"); d:SetSize(sz, sz); d:SetVertexColor(1, 0.97, 0.9)
        d:SetPoint("TOP", bubble, "BOTTOM", 14 + (i - 1) * 6, -2 - (i - 1) * 5)
        dots[i] = d
    end
    bubble:Hide()
    local hand = ui:CreateTexture(nil, "OVERLAY"); hand:SetTexture(MEDIA .. "pb_pethand"); hand:SetSize(30, 30); hand:Hide()

    local shownDesign, shownArt
    local function Design()
        local id = NS.wallet and NS.wallet.Wearing and NS.wallet.Wearing() or "default"
        local D = NS.PAWBOY_DESIGNS and (NS.PAWBOY_DESIGNS[id] or NS.PAWBOY_DESIGNS.default)
        if not (NS.PAWBOY_DESIGNS and NS.PAWBOY_DESIGNS[id]) then id = "default" end
        return id, D
    end
    local function Layout()
        local id, D = Design()
        if not D or shownDesign == id then return D end
        shownDesign = id
        local k = height / D.h
        pb:SetSize(D.w * k, height)
        case:SetTexture(MEDIA .. "pbd_" .. id); case:SetTexCoord(unpack(D.tex))
        for i, kind in ipairs({ "pad", "a", "b" }) do
            local p = not D.at and D[kind]
            if p then
                pieces[i]:SetTexture(MEDIA .. "pbd_" .. id .. "_buttons")
                pieces[i]:SetTexCoord(p[5], p[6], p[7], p[8])
                pieces[i]:ClearAllPoints(); pieces[i]:SetPoint("TOPLEFT", pb, "TOPLEFT", p[1] * k, -p[2] * k)
                pieces[i]:SetSize(p[3] * k, p[4] * k); pieces[i]:Show()
            else pieces[i]:Hide() end
        end
        local sc = D.screen
        scr:SetScale(k)
        scr:ClearAllPoints(); scr:SetPoint("TOPLEFT", pb, "TOPLEFT", sc[1], -sc[2])
        scr:SetSize(sc[3], sc[4] + 2)
        for i, t in ipairs(tiles) do
            t:ClearAllPoints(); t:SetPoint("BOTTOM", scr, "BOTTOMLEFT", sc[3] / 2 + (i - 3.5) * 31.5, 5)
        end
        note:ClearAllPoints(); note:SetPoint("CENTER", scr, "CENTER", 0, 0)
        bubble:ClearAllPoints(); bubble:SetPoint("CENTER", scr, "TOP", 0, -19)
        shownArt = nil
        pb.D, pb.k = D, k
        strapId = nil -- (sized again for this case)
        return D
    end
    -- the strap and charms you wear, or the showcase set if you've none yet
    local function Wearing()
        local W = NS.wallet
        local id = W and W.Strap and W.Strap() or "none"
        if id ~= "none" then
            local ch, any = {}, false
            for i = 1, 5 do ch[i] = W.Charm and W.Charm(i) or "none"; any = any or ch[i] ~= "none" end
            if any then return id, ch end
        end
        return SHOWCASE_STRAP, SHOWCASE_CHARMS
    end
    local function ApplyStrap()
        local D, k = pb.D, pb.k
        if not (showcase and D and D.strap) then return end
        local id, ch = Wearing()
        local same = id == strapId
        for i = 1, 5 do same = same and charmIds[i] == ch[i] end
        if same then return end
        strapId = id
        local size = STRAP_CELL * (D.strap[4] or 1) * k
        for i = 0, 4 do sp[i]:SetTexture(MEDIA .. "straps\\st_" .. id .. "_" .. i, "CLAMP", "CLAMP"); sp[i]:SetSize(size, size); sp[i]:Show() end
        local csize = CHARM_CELL * (D.strap[4] or 1) * k
        for i = 1, 5 do
            charmIds[i] = ch[i]
            if ch[i] and ch[i] ~= "none" then
                charmTex[i]:SetTexture(MEDIA .. "charms\\ch_" .. ch[i], "CLAMP", "CLAMP"); charmTex[i]:SetSize(csize, csize); charmTex[i]:Show()
            else charmTex[i]:Hide() end
        end
    end
    -- draped as it rests, with a slow sway (and each charm swinging a little on its own)
    local function PlaceStrap(t)
        local D, k = pb.D, pb.k
        if not (strapId and D and D.strap) then return end
        local m = D.strap
        local sk = m[4] or 1
        local rest = m.rest or {}
        local sway = math.sin(2 * math.pi * t / 3.0)
        local th = {}
        for i = 1, 4 do th[i] = (rest[i] or m[3]) + ({ 0.4, 0.8, 1.6, 2.8 })[i] * sway end
        local def = NS.wallet and NS.wallet.BY_ID and NS.wallet.BY_ID.strap and NS.wallet.BY_ID.strap[strapId]
        local knot = (def and def.knot or 0.1) * 296.4 * sk
        local a1 = math.rad(th[1])
        local x, y = m[1] - math.sin(a1) * knot, m[2] - math.cos(a1) * knot
        local jx, jy = {}, {}
        for i = 1, 4 do
            local a = math.rad(th[i])
            jx[i], jy[i] = x, y
            for _, tex in ipairs(i == 1 and { sp[0], sp[1] } or { sp[i] }) do
                tex:ClearAllPoints(); tex:SetPoint("CENTER", pb, "TOPLEFT", x * k, -y * k); Turn(tex, a, 64 / 256)
            end
            x = x + math.sin(a) * STRAP_SEG[i] * sk; y = y + math.cos(a) * STRAP_SEG[i] * sk
        end
        for i = 1, 5 do
            local sl = def and def.slots and def.slots[i]
            local c = charmTex[i]
            if sl and c:IsShown() then
                local a = math.rad(th[sl[1]])
                local along, across = sl[2] * sk, sl[3] * sk
                local cx = jx[sl[1]] + math.sin(a) * along + math.cos(a) * across
                local cy = jy[sl[1]] + math.cos(a) * along - math.sin(a) * across
                c:ClearAllPoints(); c:SetPoint("CENTER", pb, "TOPLEFT", cx * k, -cy * k)
                Turn(c, 0.12 * math.sin(t * 1.7 + i * 1.3) - 0.05 * sway, 0.5)
            end
        end
    end
    -- the painting of where you are, filling the screen like Pawboy's own
    local function Paint(key)
        local CARE = NS.care
        local src = key and CARE and CARE.ArtSource and CARE.ArtSource(key)
        if not src then for _, t in ipairs(artTex) do t:Hide() end shownArt = nil return end
        if shownArt == key then return end
        shownArt = key
        local W, H = scr:GetWidth(), scr:GetHeight()
        local CL, CT, CB = src.file and 0 or 0.04, src.file and 0 or 0.03, src.file and 0 or 0.12
        local useW, useH = src.w * (1 - CL * 2), src.h * (1 - CT - CB)
        local s = math.max((W + 4) / useW, (H + 4) / useH)
        local w, h = src.w * s, src.h * s
        local top, bottom = CT * h, h * (1 - CB)
        local focus = src.file and 0.5 or 0.58
        local y = math.max(top + 2, math.min(bottom - H - 2, focus * h - H / 2))
        local left = CL * w + ((1 - CL * 2) * w - W) / 2
        art:ClearAllPoints(); art:SetSize(w, h); art:SetPoint("TOPLEFT", scr, "TOPLEFT", -left, y)
        for _, t in ipairs(artTex) do t:Hide(); t:SetTexCoord(0, 1, 0, 1) end
        if src.tiles then
            local sx, sy = w / 320, h / 384
            for i, pp in ipairs({ { 0, 0, 256, 256 }, { 256, 0, 64, 256 }, { 0, 256, 256, 128 }, { 256, 256, 64, 128 } }) do
                local t = artTex[i]
                t:SetTexture(src.tiles[i]); t:ClearAllPoints()
                t:SetPoint("TOPLEFT", art, "TOPLEFT", pp[1] * sx, -pp[2] * sy); t:SetSize(pp[3] * sx, pp[4] * sy); t:Show()
            end
        else
            local t = artTex[1]
            t:ClearAllPoints(); t:SetAllPoints(art)
            if src.atlas then t:SetAtlas(src.atlas) else t:SetTexture(src.file) end
            t:Show()
        end
    end
    local function CareOn() return not (NS.careOn and not NS.careOn()) end
    function pb.Refresh()
        if not Layout() then return end
        local on = CareOn()
        case:SetDesaturated(not on)
        for _, p in ipairs(pieces) do p:SetDesaturated(not on) end
        pb:SetAlpha(on and 1 or 0.6)
        local C = NS.companions
        local n = C and C.Current()
        local c = n and C.Get(n)
        local CARE = NS.care
        if not c then
            if model then model:Hide(); model.loadedFor = nil end
            flat:Hide(); Paint(nil)
            for _, s in pairs(meters) do SetMeter(s, 0) end
            note:SetText("No companion out"); note:Show()
            bubble:Hide(); hand:Hide()
            for _, m in ipairs(meterBack) do m:Show() end
            return
        end
        note:Hide()
        Paint(CARE and CARE.AreaArt and (CARE.AreaArt()) or "home")
        local paceOff = not CARE or not CARE.Pace or CARE.Pace() == "off"
        local k = (not paceOff) and CARE.Care and CARE.Care(c)
        for need, s in pairs(meters) do
            local v = (k and k[need]) or (paceOff and 0) or 50
            SetMeter(s, math.floor(v / 100 * 6 + 0.5))
        end
        local three = false
        if model and c.displayID then
            model:ClearAllPoints(); model:SetPoint("BOTTOM", scr, "BOTTOM", 0, 40)
            if model.loadedFor == c.displayID then three = true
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
        if model then model:SetShown(three) end
        if not three then
            flat:ClearAllPoints(); flat:SetPoint("CENTER", scr, "CENTER", 0, -2)
            local ok = c.displayID and SetPortraitTextureFromCreatureDisplayID and pcall(SetPortraitTextureFromCreatureDisplayID, flat, c.displayID)
            if not ok then flat:SetTexture(c.icon or (MEDIA .. "paw")) end
        end
        flat:SetShown(not three)
        -- the showcase: what it's thinking, over the meters, and your hand giving it a pet
        if showcase then
            local th = k and k.thought
            local text = th and th.text
            if not text or text == "" then
                local W = NS.wallet
                local toy = k and k.favToy and W and W.BY_ID and W.BY_ID.toy and W.BY_ID.toy[k.favToy]
                text = toy and (n .. " goes wild for the " .. toy[2] .. ". Its favourite!") or (n .. " is so happy to see you!")
            end
            thought:SetText(text)
            local tw = math.min(170, (thought:GetStringWidth() or 120) + 2)
            thought:SetWidth(tw)
            bubble:SetSize(tw + 14, math.max(30, (thought:GetStringHeight() or 10) + 8))
            bubble:Show()
            for _, s in pairs(meters) do s.full:Hide() end
            for _, m in ipairs(meterBack) do m:Hide() end
            hand:Show()
        end
    end
    -- (the showcase moves: the strap sways, the charms swing and the hand strokes)
    if showcase then
        local t0 = GetTime()
        pb:SetScript("OnUpdate", function()
            local t = GetTime() - t0
            ApplyStrap()
            PlaceStrap(t)
            if hand:IsShown() then
                local stroke = math.sin(t * 5)
                hand:ClearAllPoints(); hand:SetPoint("CENTER", scr, "BOTTOM", 4 + 6 * stroke, 40 + 52 + 2 * math.abs(stroke))
            end
        end)
    end
    pb:SetScript("OnClick", function() if CareOn() and hooks.togglePawboy then hooks.togglePawboy() end end)
    pb:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText("Pawboy", 1, 1, 1)
        GameTooltip:AddLine("A little handheld with your companion on it: see how it's doing and look after it, with the mouse or a controller's d-pad.", nil, nil, nil, true)
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("Open it with the Pawboy macro, a key binding (Key Bindings > AddOns), /pawboy, or by clicking the Companion Frame.", 0.8, 0.8, 0.8, true)
        if not CareOn() then GameTooltip:AddLine("Turn on Companion care to use it.", 1, 0.5, 0.3, true) end
        GameTooltip:Show()
    end)
    pb:SetScript("OnLeave", function() GameTooltip:Hide() end)
    pb.CareOn = CareOn
    Layout()
    return pb
end

local function WelcomeHeading(page, text, x, y, size)
    local head = UIFont(page:CreateFontString(nil, "ARTWORK"), size or 30, UI.head)
    head:SetPoint("TOPLEFT", x, y)
    head:SetText(text)
    return head
end
local function WelcomeButton(page, text, x, y, w, onClick)
    local b = CreateFrame("Button", nil, page, "UIPanelButtonTemplate")
    b:SetSize(w, 26)
    b:SetPoint("TOPLEFT", x, y)
    b:SetText(text)
    b:SetScript("OnClick", function(...) UISound("click"); onClick(...) end)
    return b
end
-- a macro you can pick up and drop on a bar
local function MacroButton(page, macro, label, x, y, w, what)
    local b = WelcomeButton(page, label, x, y, w, function()
        if InCombatLockdown() then return end
        local idx = GetMacroIndexByName and GetMacroIndexByName(macro)
        if idx and idx > 0 and PickupMacro then PickupMacro(idx) end
    end)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(macro .. " macro", 1, 1, 1)
        GameTooltip:AddLine("Click, then click an action bar slot to place it. " .. what, nil, nil, nil, true)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return b
end
-- Companion care, switched on or off right here
local function CareCheck(page, label)
    local cb = CreateFrame("CheckButton", nil, page, "UICheckButtonTemplate")
    cb:SetSize(24, 24)
    local text = page:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    text:SetPoint("LEFT", cb, "RIGHT", 2, 0)
    text:SetText(label)
    local function DBv() return NS.api and NS.api.db and NS.api.db() end
    cb:SetScript("OnShow", function(self) local db = DBv(); self:SetChecked(not (db and db.careOff)) end)
    cb:SetScript("OnClick", function(self)
        UISound(self:GetChecked() and "on" or "off")
        if NS.setCare then NS.setCare(self:GetChecked() and true or false) end
    end)
    cb:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText("Companion care", 1, 1, 1)
        GameTooltip:AddLine("A little game for companion pets: needs, moods, the Companion Frame and Pawboy. Untick it and they simply keep you company.", nil, nil, nil, true)
        GameTooltip:Show()
    end)
    cb:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return cb
end
local function WText(page, font, x, y, w, text, r, g, b)
    local t = page:CreateFontString(nil, "ARTWORK", font)
    t:SetPoint("TOPLEFT", x, y)
    if w then t:SetWidth(w) end
    t:SetJustifyH("LEFT")
    t:SetText(text or "")
    if r then t:SetTextColor(r, g, b) end
    return t
end

-- Hunters: a tour of everything, in six cards
local function BuildHunterWelcome(holder)
    local page = CreateFrame("Frame", nil, holder)
    page:SetAllPoints(holder)
    page:Hide() -- (shown by the welcome page, which runs its OnShow)
    local logo = page:CreateTexture(nil, "ARTWORK")
    logo:SetPoint("TOPLEFT", 14, -4); logo:SetSize(88, 88); logo:SetTexture(MEDIA .. "logo")
    WelcomeHeading(page, "Welcome to Pawnder", 114, -14, 30)
    WText(page, "GameFontHighlightLarge", 116, -54, 540, "Your pet has a lot on its mind.")
    local intro = WText(page, "GameFontHighlight", 116, -76, 540, "", 0.75, 0.72, 0.68)

    local CW, CH, X0, Y0, G = 212, 172, 12, -104, 10
    local CARDS = {
        { "It thinks out loud", "Thought bubbles pop from its frame when it's hungry, hurt, happy, or noticing the world around you.", "frame" },
        { "It's its own pet", "A personality, two quirks and a mood each day, shown in how it acts as you spend time together.", "m_sparkleheart", "cat" },
        { "It remembers", "Where you tamed it, its favourite food, friends, grudges and big moments, all on its own page.", "m_pawheart", "book" },
        { "It makes friends", "Players who pet it, and other Pawnder pets you group with, become friends over time.", "m_twohearts", "friends" },
        { "Handy tools", "Macros that feed it the right food, set its stance and revive it, plus a dungeon stance warning.", "m_bulb", "idea" },
        { "Pawboy for companions", "Look after your companion on a little handheld, earn CareCoins and shop for designs, straps and charms.", "pawboy" },
    }
    local preview
    for i, d in ipairs(CARDS) do
        local cx, cy = X0 + ((i - 1) % 3) * (CW + G), Y0 - math.floor((i - 1) / 3) * (CH + G)
        local card = CreateFrame("Frame", nil, page)
        card:SetPoint("TOPLEFT", cx, cy); card:SetSize(CW, CH)
        Backdrop(card, UI.panel, UI.edge, 1, 12)
        if d[3] == "frame" then
            local fr = card:CreateTexture(nil, "ARTWORK")
            fr:SetTexture(MEDIA .. "thumb_full"); fr:SetSize(120, 60); fr:SetPoint("TOP", -10, -16)
            local bub = card:CreateTexture(nil, "ARTWORK", nil, 1)
            bub:SetTexture(MEDIA .. "m_dots"); bub:SetSize(34, 34); bub:SetPoint("TOPLEFT", fr, "TOPRIGHT", -18, 14)
        elseif d[3] == "pawboy" then
            preview = PawboyPreview(card, 78)
            preview:SetPoint("TOP", 0, -6)
        else
            local ic = card:CreateTexture(nil, "ARTWORK")
            ic:SetSize(56, 56); ic:SetPoint("TOP", 0, -14)
            if not (d[4] and NS.PbIcon and NS.PbIcon(ic, d[4])) then ic:SetTexture(MEDIA .. d[3]); ic:SetSize(60, 60) end
        end
        UIFont(WText(card, "GameFontNormal", 12, -86, CW - 24, d[1]), 14, UI.label)
        WText(card, "GameFontHighlightSmall", 12, -108, CW - 24, d[2])
        if d[3] == "pawboy" then
            local cb = CareCheck(card, "Companion care")
            cb:SetPoint("BOTTOMLEFT", 8, 4)
            cb:HookScript("OnClick", function() preview.Refresh() end)
        end
    end

    local meet = WelcomeButton(page, "Meet your pet", 12, -478, 150, function() selected = nil; ShowTab("pet") end)
    WelcomeButton(page, "Settings", 170, -478, 100, function() ShowTab("settings") end)
    MacroButton(page, "Pawnder", "Pawnder macro", 278, -478, 140, "It opens this window.")
    local pbMacro = MacroButton(page, "Pawboy", "Pawboy macro", 426, -478, 140, "It opens and puts away Pawboy.")
    WText(page, "GameFontDisableSmall", 12, -512, nil, "Open this window any time with /pawnder, the Pawnder macro, or a key binding (Key Bindings > AddOns).")

    page:SetScript("OnShow", function()
        local pet = Str(UnitName("pet"))
        meet:SetText(pet and ("Meet " .. pet) or "Meet your pet")
        intro:SetText(pet and (pet .. " has been waiting for you to notice.") or "Call your pet, and it'll start thinking out loud.")
        pbMacro:SetEnabled(preview.CareOn())
        preview.Refresh()
    end)
    return page
end

-- Everyone else: Pawboy front and centre, with what it does beside it
local function BuildCompanionWelcome(holder)
    local page = CreateFrame("Frame", nil, holder)
    page:SetAllPoints(holder)
    page:Hide() -- (shown by the welcome page, which runs its OnShow)
    local preview = PawboyPreview(page, 400, true)
    preview:SetPoint("TOPLEFT", 6, -14) -- (room on its right for the strap and charms to hang)
    local try = page:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    try:SetPoint("TOP", preview, "BOTTOM", 0, -4)

    local X = 404
    local logo = page:CreateTexture(nil, "ARTWORK")
    logo:SetPoint("TOPLEFT", X - 6, -4); logo:SetSize(58, 58); logo:SetTexture(MEDIA .. "logo_small")
    WelcomeHeading(page, "Meet Pawboy", X + 56, -12, 30)
    WText(page, "GameFontHighlight", X + 58, -50, 214, "A tiny handheld for the companion that's out with you.", 0.75, 0.72, 0.68)

    -- each with the Pawboy button that does it
    local ROWS = {
        { "pb_t_snack", "Look after it", "Share a snack, play, cuddle and tuck it in. Click it to give it a pet." },
        { "pb_t_cuddle", "Earn CareCoins", "Caring when it really needs you earns coins, plus a daily bonus that grows with your streak." },
        { "pb_t_shop", "Visit Breanni's shop", "16 Pawboy designs, 28 straps, 88 charms, treats and toys." },
        { "pb_t_gear", "Make it yours", "Try things on before you buy, and keep five looks in My Style." },
        { "pb_t_play", "Play your way", "Mouse or controller, a key binding, /pawboy, or the Pawboy macro." },
    }
    local y = -88
    for _, r in ipairs(ROWS) do
        local ic = page:CreateTexture(nil, "ARTWORK")
        ic:SetTexture(MEDIA .. r[1]); ic:SetTexCoord(0, 57 / 64, 0, 57 / 64)
        ic:SetSize(28, 28); ic:SetPoint("TOPLEFT", X, y)
        WText(page, "GameFontNormal", X + 38, y - 1, 236, r[2])
        local d = WText(page, "GameFontHighlightSmall", X + 38, y - 18, 236, r[3])
        y = y - 18 - math.max(12, d:GetStringHeight() or 24) - 12
    end
    local line = page:CreateTexture(nil, "ARTWORK")
    line:SetColorTexture(UI.edge[1], UI.edge[2], UI.edge[3], 1); line:SetHeight(1)
    line:SetPoint("TOPLEFT", X, y + 4); line:SetWidth(274)
    WText(page, "GameFontNormal", X, y - 6, 274, "Also in Pawnder")
    local also = WText(page, "GameFontHighlightSmall", X, y - 24, 274, "Every companion gets its own page and reacts to /pet and /hug.", 0.75, 0.72, 0.68)
    local hearts = page:CreateTexture(nil, "ARTWORK")
    hearts:SetTexture(MEDIA .. "m_twohearts"); hearts:SetSize(22, 22)
    hearts:SetPoint("TOPLEFT", also, "BOTTOMLEFT", 0, -6)
    local friends = page:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    friends:SetPoint("TOPLEFT", hearts, "TOPRIGHT", 6, 0); friends:SetWidth(246); friends:SetJustifyH("LEFT")
    friends:SetText("Befriend other players' pets: /pet their hunter pet or companion now and then, and you'll become friends.")

    local cb = CareCheck(page, "Companion care (needs, moods, Pawboy)")
    cb:SetPoint("TOPLEFT", X - 4, -412)
    local meet = WelcomeButton(page, "Your companions", X, -442, 134, function() selected = nil; ShowTab("pet") end)
    WelcomeButton(page, "Settings", X + 140, -442, 134, function() ShowTab("settings") end)
    local open = WelcomeButton(page, "Open Pawboy", X, -474, 134, function()
        if preview.CareOn() and hooks.togglePawboy then hooks.togglePawboy() end
    end)
    local pbMacro = MacroButton(page, "Pawboy", "Pawboy macro", X + 140, -474, 134, "It opens and puts away Pawboy.")
    WText(page, "GameFontDisableSmall", 14, -512, nil, "Open Pawnder any time with /pawnder or the Pawnder macro; Pawboy with /pawboy or its macro.")

    local function Update()
        local on = preview.CareOn()
        try:SetText(on and "Click to try it" or "|cff999999Turn on Companion care to try it|r")
        open:SetEnabled(on); pbMacro:SetEnabled(on)
        local out = NS.companions and NS.companions.Current()
        meet:SetText(out and ("Meet " .. out) or "Your companions")
        preview.Refresh()
    end
    cb:HookScript("OnClick", Update)
    page:SetScript("OnShow", Update)
    -- (kept live while it's up: the companion coming and going, its needs changing)
    local acc = 0
    page:SetScript("OnUpdate", function(_, el)
        acc = acc + (el or 0)
        if acc >= 1 then acc = 0; preview.Refresh() end
    end)
    return page
end

local function BuildWelcomePage(container)
    local page = CreateFrame("Frame", nil, container)
    page:SetAllPoints(container)
    page:Hide()
    local hunter, comp
    page:SetScript("OnShow", function()
        if Hunter() then
            hunter = hunter or BuildHunterWelcome(page)
            if comp then comp:Hide() end
            hunter:Show()
        else
            comp = comp or BuildCompanionWelcome(page)
            if hunter then hunter:Hide() end
            comp:Show()
        end
    end)
    return page
end

---------------------------------------------------------------------------
-- The window
---------------------------------------------------------------------------
local TABS = {
    { key = "pet", label = "Your Pets", icon = "paw", pb = "cat" },
    { key = "others", label = "Others' Pets", icon = "m_twohearts", pb = "friends" },
    { key = "personality", label = "Personality & Chat", icon = "m_dots", pb = "chat" }, -- (for companions too)
}
local LIST_TOP = -112
local LIST_BOTTOM = -(HEIGHT - 52) -- the list scrolls when it runs past here
local railOffset, railHeight = 0, 0
local railScrollHint

local petButtons, compButtons, metButtons = {}, {}, {}
local petHeading, compHeading, metHeading
local gear, hintBar, padBadges, outline
local RefreshRail, ApplyBorder, SetPadMode
local padMode = false
local focusSide, focusIdx = "list", { list = 1, page = 1 }

local function RailButton(parent, h)
    local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
    b:SetSize(RAIL - 14, h)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetPoint("LEFT", 5, 0)
    b.icon:SetSize(h - 6, h - 6)
    b.text = UIFont(b:CreateFontString(nil, "ARTWORK"), 12.5, UI.text)
    b.text:SetPoint("LEFT", b.icon, "RIGHT", 6, 0)
    b.text:SetPoint("RIGHT", -6, 0)
    b.text:SetJustifyH("LEFT")
    b.text:SetWordWrap(false)
    -- pills: the picked one in Pawboy's purple
    b.SetOn = function(self, on)
        self.on = on
        if on then
            Backdrop(self, UI.sel, UI.selEdge, 1.5, math.floor(h / 2))
            self.text:SetTextColor(1, 1, 1)
        else
            Backdrop(self, UI.panelHi, UI.edge, 1, math.floor(h / 2))
            self.text:SetTextColor(UI.text[1], UI.text[2], UI.text[3])
        end
    end
    b:SetScript("OnEnter", function(self) if not self.on then self:SetBackdropBorderColor(UI.selEdge[1], UI.selEdge[2], UI.selEdge[3], 0.7) end end)
    b:SetScript("OnLeave", function(self) if not self.on then self:SetBackdropBorderColor(unpack(UI.edge)) end end)
    b:SetOn(false)
    b:HookScript("OnClick", function() UISound("select") end)
    b:Hide()
    return b
end

---------------------------------------------------------------------------
-- Controller button symbols: the game's own when it has them, otherwise
-- ours in the same old-school style, for Xbox, PlayStation or Nintendo pads
-- (detected from the controller; /pawnder pad xbox|playstation|nintendo|auto)
---------------------------------------------------------------------------
local PAD_FILES = {
    xbox = { PAD1 = "pad_xbox_a", PAD2 = "pad_xbox_b", PAD3 = "pad_xbox_x", PAD4 = "pad_xbox_y",
             PADLSHOULDER = "pad_lb", PADRSHOULDER = "pad_rb", PADRSTICK = "pad_rs" },
    ps = { PAD1 = "pad_ps_cross", PAD2 = "pad_ps_circle", PAD3 = "pad_ps_square", PAD4 = "pad_ps_triangle",
           PADLSHOULDER = "pad_l1", PADRSHOULDER = "pad_r1", PADRSTICK = "pad_r3" },
    -- Nintendo pads swap the letters: B is the bottom button, A the right one
    nin = { PAD1 = "pad_nin_b", PAD2 = "pad_nin_a", PAD3 = "pad_nin_y", PAD4 = "pad_nin_x",
            PADLSHOULDER = "pad_l", PADRSHOULDER = "pad_r", PADRSTICK = "pad_rs" },
}
local PILL = { PADLSHOULDER = true, PADRSHOULDER = true, PADRSTICK = true }

local function PadStyle()
    local db = DB()
    if db and db.padStyle and PAD_FILES[db.padStyle] then return db.padStyle end
    local name, vendor = "", nil
    if C_GamePad and C_GamePad.GetActiveDeviceID and C_GamePad.GetDeviceRawState then
        local ok, id = pcall(C_GamePad.GetActiveDeviceID)
        local ok2, raw = pcall(C_GamePad.GetDeviceRawState, ok and id or 0)
        if ok2 and type(raw) == "table" then
            vendor = raw.vendorID
            name = (type(raw.name) == "string" and raw.name or ""):lower()
        end
    end
    if vendor == 0x054C or name:find("dualsense") or name:find("dualshock") or name:find("playstation")
        or name:find("ps4") or name:find("ps5") or name:find("wireless controller") then return "ps" end
    if vendor == 0x057E or name:find("nintendo") or name:find("pro controller") or name:find("joy%-con") then return "nin" end
    return "xbox"
end

local function GameGlyph(key)
    if not GetBindingText then return nil end
    local ok, t = pcall(GetBindingText, key)
    if ok and type(t) == "string" and (t:find("|A:", 1, true) or t:find("|T", 1, true)) then return t end
end

-- inline symbol for a button, h pixels tall
local function Glyph(key, h)
    local game = GameGlyph(key)
    if game then return game end
    local file = PAD_FILES[PadStyle()][key]
    if not file then return key end
    return ("|T%s%s:%d:%d|t"):format(MEDIA, file, h, PILL[key] and h * 2 or h)
end

local glyphTexts = {} -- { fontstring, key, size }
local function GlyphText(parent, key, h)
    -- on its own layer above the parent, so buttons never cover it
    local holder = CreateFrame("Frame", nil, parent)
    holder:SetAllPoints(parent)
    holder:SetFrameLevel((parent:GetFrameLevel() or 1) + 10)
    local fs = holder:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    glyphTexts[#glyphTexts + 1] = { fs = fs, key = key, h = h }
    return fs
end
local function UpdateGlyphs()
    for _, g in ipairs(glyphTexts) do g.fs:SetText(Glyph(g.key, g.h)) end
end

ApplyBorder = function()
    if not win then return end
    local db = DB()
    local classic = db and db.windowBorder == "classic"
    local inset = classic and 11 or 2
    win.bg:ClearAllPoints()
    win.bg:SetPoint("TOPLEFT", inset, -inset)
    win.bg:SetPoint("BOTTOMRIGHT", -inset, inset)
    if not win.SetBackdrop then return end
    if win.ring then win.ring:SetShown(not classic) end
    if classic then
        win:SetBackdrop({ edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border", edgeSize = 32,
                          insets = { left = 11, right = 12, top = 12, bottom = 11 } })
        win:SetBackdropBorderColor(1, 1, 1, 1)
    else
        win:SetBackdrop(nil) -- (the rounded purple edge, win.ring)
    end
end
hooks.windowBorder = ApplyBorder

---------------------------------------------------------------------------
-- Controller focus: the list on the left, or whatever can be clicked on
-- the page (buttons, boxes, sliders), top to bottom, left to right
---------------------------------------------------------------------------
local function ListItems()
    -- every entry in the list, including ones scrolled out of view
    local out = {}
    for _, group in ipairs({ petButtons, compButtons, metButtons }) do
        for _, b in ipairs(group) do if b.inList then out[#out + 1] = b end end
    end
    return out
end

local function CurrentView()
    if currentTab == "settings" then return pages.settingsPage end
    if currentTab == "welcome" then return pages.welcome end
    if currentTab == "personality" then return pages.personality end
    if selected and selected.kind == "comp" then return pages.comp end
    if currentTab == "pet" and not Hunter() then return pages.compEmpty end
    if currentTab == "others" then return selected and pages.met or pages.othersEmpty end
    return pages.pet
end

local function PageItems()
    local view = CurrentView()
    local out = {}
    local function Walk(f)
        for _, c in ipairs({ f:GetChildren() }) do
            if c:IsShown() then
                local isCtl = c:IsObjectType("CheckButton") or c:IsObjectType("Slider")
                    or (c:IsObjectType("Button") and c:IsMouseEnabled())
                if isCtl and c:IsVisible() and c:GetTop() then
                    out[#out + 1] = c
                else
                    Walk(c)
                end
            end
        end
    end
    if view then Walk(view) end
    table.sort(out, function(a, b)
        local ta, tb = math.floor(a:GetTop() / 8), math.floor(b:GetTop() / 8)
        if ta ~= tb then return ta > tb end
        return (a:GetLeft() or 0) < (b:GetLeft() or 0)
    end)
    return out
end

local function Items(side) return side == "list" and ListItems() or PageItems() end

local function Focused()
    local items = Items(focusSide)
    local i = math.max(1, math.min(focusIdx[focusSide], #items))
    focusIdx[focusSide] = i
    return items[i], items
end

local function ScrollTo(item)
    if currentTab ~= "settings" or not item then return end
    local scroll, child = pages.settings, pages.settingsPage
    local ctop, itop = child:GetTop(), item:GetTop()
    if not ctop or not itop then return end
    local off = ctop - itop
    local vs, h = scroll:GetVerticalScroll() or 0, scroll:GetHeight() or 0
    local max = scroll:GetVerticalScrollRange() or 0
    if h <= 0 then return end
    local ih = item:GetHeight() or 20
    if off - 20 < vs then scroll:SetVerticalScroll(math.max(0, off - 20))
    elseif off + ih + 20 > vs + h then scroll:SetVerticalScroll(math.min(max, off + ih + 20 - h)) end
end

local function UpdateOutline()
    if not outline then return end
    if not padMode then outline:Hide() return end
    local item = Focused()
    if not item then outline:Hide() return end
    ScrollTo(item)
    -- a list entry scrolled out of view: scroll the list to it
    if focusSide == "list" and item.railY then
        local top = item.railY + railOffset
        if top > LIST_TOP then railOffset = math.max(0, railOffset - (top - LIST_TOP) - 4); RefreshRail()
        elseif top - 23 < LIST_BOTTOM then railOffset = railOffset + (LIST_BOTTOM - (top - 23)) + 4; RefreshRail() end
    end
    if not item:IsShown() then outline:Hide() return end
    outline:ClearAllPoints()
    outline:SetPoint("TOPLEFT", item, "TOPLEFT", -3, 3)
    outline:SetPoint("BOTTOMRIGHT", item, "BOTTOMRIGHT", 3, -3)
    outline:Show()
    -- show what's under focus the same way a mouse over would
    if GameTooltip:IsOwned(outline) or GameTooltip:GetOwner() then GameTooltip:Hide() end
    local enter = item:GetScript("OnEnter")
    if enter and focusSide == "page" then pcall(enter, item) end
end

local function Move(dir)
    local item, items = Focused()
    if #items == 0 then return end
    local i = focusIdx[focusSide]
    if focusSide == "page" and item and item:IsObjectType("Slider") and (dir == "left" or dir == "right") then
        local step = (item.GetValueStep and item:GetValueStep()) or 0.05
        if step == 0 then step = 0.05 end
        item:SetValue(item:GetValue() + (dir == "right" and step or -step))
        return
    end
    if dir == "up" then i = i - 1
    elseif dir == "down" then i = i + 1
    elseif focusSide == "page" and item then
        -- left/right: the nearest control on the same row
        local best, bestDx
        local top, left = item:GetTop(), item:GetLeft()
        for k, o in ipairs(items) do
            if o ~= item and math.abs((o:GetTop() or 0) - top) < 14 then
                local dx = (o:GetLeft() or 0) - left
                if (dir == "right" and dx > 0) or (dir == "left" and dx < 0) then
                    if not bestDx or math.abs(dx) < bestDx then best, bestDx = k, math.abs(dx) end
                end
            end
        end
        if best then i = best end
    end
    local before = focusIdx[focusSide]
    focusIdx[focusSide] = math.max(1, math.min(i, #items))
    if focusIdx[focusSide] ~= before then UISound("select") end
    UpdateOutline()
end

local function Activate()
    local item = Focused()
    if not item or item:IsObjectType("Slider") then return end
    if item.Click then pcall(item.Click, item) end
    C_Timer.After(0, UpdateOutline)
end

SetPadMode = function(on)
    padMode = on
    if on then UpdateGlyphs(); if hintBar then hintBar.Update() end end
    if hintBar then hintBar:SetShown(on) end
    for _, b in ipairs(padBadges or {}) do b:SetShown(on) end
    UpdateOutline()
end

local function PadAvailable()
    return C_GamePad and C_GamePad.IsEnabled and C_GamePad.IsEnabled()
end

local function OnPadButton(btn)
    if not padMode then SetPadMode(true) end
    if btn == "PADLSHOULDER" or btn == "PADRSHOULDER" then
        local idx = 1
        local from = currentTab == "settings" and lastTab or currentTab
        local list = {}
        for _, t in ipairs(TABS) do if Hunter() or not t.hunter then list[#list + 1] = t end end
        for k, t in ipairs(list) do if t.key == from then idx = k end end
        idx = (idx - 1 + (btn == "PADRSHOULDER" and 1 or -1)) % #list + 1
        UISound("tab")
        ShowTab(list[idx].key)
    elseif btn == "PAD4" then -- Y
        focusSide = focusSide == "list" and "page" or "list"
        UISound("select")
        UpdateOutline()
    elseif btn == "PAD3" then -- X
        UISound("tab")
        if currentTab == "settings" then ShowTab(lastTab) else ShowTab("settings") end
    elseif btn == "PAD2" then -- B
        if currentTab == "settings" then UISound("tab"); ShowTab(lastTab)
        elseif focusSide == "page" then focusSide = "list"; UISound("select"); UpdateOutline()
        else win:Hide() end
    elseif btn == "PAD1" then -- A
        Activate()
    elseif btn == "PADDUP" or btn == "PADLSTICKUP" then Move("up")
    elseif btn == "PADDDOWN" or btn == "PADLSTICKDOWN" then Move("down")
    elseif btn == "PADDLEFT" or btn == "PADLSTICKLEFT" then Move("left")
    elseif btn == "PADDRIGHT" or btn == "PADLSTICKRIGHT" then Move("right")
    end
end

-- While it's open the controller drives the window. In a fight it's yours, open or not: a frame of
-- its own takes the buttons, and it's hidden for as long as the fight lasts (hidden, it can't take any).
local fight, pad = false, nil
local FIGHT_ALPHA = 0.4 -- (and it fades, so you can see what you're fighting)
-- B still closes the window mid-fight: this one only listens, and every button goes on to the game
-- too. How buttons pass through can't be set in combat, so it's made ready at login (or after the
-- fight you logged into); until then it stays hidden, or it would take the buttons.
local fightEar, earReady = CreateFrame("Frame", nil, UIParent), false
fightEar:Hide()
fightEar:SetAllPoints(UIParent)
local function ReadyEar()
    if earReady or InCombatLockdown() or not (fightEar.SetPropagateKeyboardInput and fightEar.EnableGamePadButton) then return end
    fightEar:SetPropagateKeyboardInput(true)
    fightEar:EnableGamePadButton(true)
    earReady = true
end
fightEar:RegisterEvent("PLAYER_LOGIN"); fightEar:RegisterEvent("PLAYER_REGEN_ENABLED")
fightEar:SetScript("OnEvent", ReadyEar)
fightEar:SetScript("OnGamePadButtonDown", function(_, btn)
    if btn == "PAD2" and win and win:IsShown() then win:Hide() end
end)
hooks.fightEar = fightEar -- (for the tests)

local function CaptureGamePad(on)
    if not pad then return end
    fightEar:SetShown(earReady and fight and not on and win:IsShown() and true or false)
    if on and not InCombatLockdown() then
        if pad.EnableGamePadButton then pcall(pad.EnableGamePadButton, pad, true) end
        if pad.EnableGamePadStick then pcall(pad.EnableGamePadStick, pad, true) end
        pad:Show()
    else
        pad:Hide()
    end
end

---------------------------------------------------------------------------
local function Build()
    if win then return end
    local db = DB()
    win = CreateFrame("Frame", "PawnderWindow", UIParent, "BackdropTemplate")
    win:SetSize(WIDTH, HEIGHT)
    win:SetFrameStrata("DIALOG")
    win:SetToplevel(true)
    win:SetClampedToScreen(true)
    win:EnableMouse(true)
    win:SetMovable(true)
    win:RegisterForDrag("LeftButton")
    win:SetScript("OnDragStart", win.StartMoving)
    win:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local p, _, rp, x, y = self:GetPoint()
        db.windowPos = { p, rp, x, y }
    end)
    local pos = db.windowPos
    if pos then win:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4]) else win:SetPoint("CENTER") end
    win:Hide()
    NS.kit.Esc(win)

    -- a night scene (a tree and a bunny, the moon and a cat, a castle on the hills), a
    -- little see-through like the old leather, with a fine grain of noise over it; its
    -- corners rounded by a mask (WoW can't blur)
    win.bg = win:CreateTexture(nil, "BACKGROUND", nil, -8)
    win.bg:SetTexture(MEDIA .. "pb_window_bg")
    win.bg:SetAlpha(0.93)
    local noise = win:CreateTexture(nil, "BACKGROUND", nil, -7)
    noise:SetAllPoints(win.bg)
    noise:SetTexture(MEDIA .. "pb_noise", "REPEAT", "REPEAT")
    noise:SetAlpha(0.35) -- (just a hint of texture)
    win.noise = noise
    local function Tile()
        local w, h = win.bg:GetWidth() or WIDTH, win.bg:GetHeight() or HEIGHT
        noise:SetTexCoord(0, w / 128, 0, h / 128) -- (a 128 px tile, repeated at its own size)
    end
    win:HookScript("OnSizeChanged", Tile); win:HookScript("OnShow", Tile)
    if win.CreateMaskTexture then
        local mask = win:CreateMaskTexture()
        mask:SetAllPoints(win.bg)
        mask:SetTexture(MEDIA .. "pb_window_mask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        win.bgMask = mask
        pcall(win.bg.AddMaskTexture, win.bg, mask); pcall(noise.AddMaskTexture, noise, mask)
    end
    -- its edge: Pawboy's purple, rounded to match
    win.ring = CreateFrame("Frame", nil, win)
    win.ring:SetAllPoints(win.bg)
    win.ring:SetFrameLevel(win:GetFrameLevel() or 1)
    Backdrop(win.ring, { 0, 0, 0, 0 }, UI.edgeHi, 1.5, 12)
    ApplyBorder()

    -- title
    local logo = win:CreateTexture(nil, "ARTWORK")
    logo:SetPoint("TOPLEFT", 18, -12)
    logo:SetSize(42, 42)
    logo:SetTexture(MEDIA .. "logo_small") -- (a close-up made for small sizes: the full picture is too busy here)
    title = UIFont(win:CreateFontString(nil, "ARTWORK"), 26, UI.head)
    title:SetPoint("TOPLEFT", 68, -12)
    title:SetText("Pawnder")
    subtitle = UIFont(win:CreateFontString(nil, "ARTWORK"), 12, UI.dim)
    subtitle:SetPoint("TOPLEFT", 69, -42)

    -- close and settings: little Pawboy-style tiles
    -- close and settings: two matching tiles from the icon set (the x is Media/pb_close, drawn to match the gear)
    local function TileButton(file, setIcon)
        local b = CreateFrame("Button", nil, win)
        b:SetSize(28, 28)
        local icon = b:CreateTexture(nil, "ARTWORK")
        icon:SetAllPoints()
        if not (setIcon and setIcon(icon)) then icon:SetTexture(MEDIA .. file) end
        b:SetHighlightTexture(MEDIA .. "pb_window_mask", "ADD")
        local hl = b.GetHighlightTexture and b:GetHighlightTexture()
        if hl then hl:SetAlpha(0.15) end -- (the same soft glow as the gear)
        b:SetScript("OnMouseDown", function() icon:ClearAllPoints(); icon:SetPoint("TOPLEFT", 1, -1); icon:SetPoint("BOTTOMRIGHT", 1, -1) end)
        b:SetScript("OnMouseUp", function() icon:ClearAllPoints(); icon:SetAllPoints() end)
        b.icon = icon
        return b
    end
    local close = TileButton("pb_close")
    close:SetPoint("TOPRIGHT", -10, -10)
    close:SetScript("OnClick", function() win:Hide() end) -- (its closing sound plays as it hides)
    close:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOMLEFT"); GameTooltip:SetText("Close", 1, 1, 1); GameTooltip:Show()
    end)
    close:SetScript("OnLeave", function() GameTooltip:Hide() end)
    gear = CreateFrame("Button", nil, win)
    gear:SetSize(28, 28)
    gear:SetPoint("RIGHT", close, "LEFT", -6, 0)
    local gearIcon = gear:CreateTexture(nil, "ARTWORK")
    gearIcon:SetAllPoints()
    if not (NS.PbIcon and NS.PbIcon(gearIcon, "gear")) then gearIcon:SetTexture(MEDIA .. "gear_up") end
    gear:SetHighlightTexture(MEDIA .. "pb_window_mask", "ADD")
    local hl = gear.GetHighlightTexture and gear:GetHighlightTexture()
    if hl then hl:SetAlpha(0.15) end
    gear:SetScript("OnMouseDown", function() gearIcon:ClearAllPoints(); gearIcon:SetPoint("TOPLEFT", 1, -1); gearIcon:SetPoint("BOTTOMRIGHT", 1, -1) end)
    gear:SetScript("OnMouseUp", function() gearIcon:ClearAllPoints(); gearIcon:SetAllPoints() end)
    gear.SetOn = function(self, on)
        gearIcon:SetVertexColor(on and 1 or 1, on and 0.9 or 1, on and 1 or 1)
        if on then self:LockHighlight() else self:UnlockHighlight() end
    end
    gear:SetOn(false)
    gear:SetScript("OnClick", function() UISound("tab"); if currentTab == "settings" then ShowTab(lastTab) else ShowTab("settings") end end)
    gear:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM"); GameTooltip:SetText("Settings", 1, 1, 1); GameTooltip:Show()
    end)
    gear:SetScript("OnLeave", function() GameTooltip:Hide() end)
    padBadges = {}

    -- tabs across the top
    local x = RAIL + 24
    local lb = GlyphText(win, "PADLSHOULDER", 17)
    lb:SetPoint("RIGHT", win, "TOPLEFT", x - 6, -80)
    padBadges[#padBadges + 1] = lb
    for _, t in ipairs(TABS) do
      if Hunter() or not t.hunter then
        local b = CreateFrame("Button", nil, win, "BackdropTemplate")
        b.icon = b:CreateTexture(nil, "ARTWORK")
        b.icon:SetPoint("LEFT", 5, 0)
        b.icon:SetSize(24, 24)
        if not (NS.PbIcon and NS.PbIcon(b.icon, t.pb)) then b.icon:SetTexture(MEDIA .. t.icon) end
        b.text = UIFont(b:CreateFontString(nil, "ARTWORK"), 14, UI.text)
        b.text:SetPoint("LEFT", b.icon, "RIGHT", 6, 0)
        b.text:SetText(t.label)
        local w = math.floor((b.text:GetStringWidth() or 100) + 48)
        b:SetSize(w, 32)
        b:SetPoint("TOPLEFT", x, -64)
        x = x + w + 10
        -- pills: the picked one in Pawboy's purple
        b.SetOn = function(self, on)
            self.on = on
            Backdrop(self, on and UI.sel or UI.panelHi, on and UI.selEdge or UI.edge, on and 1.5 or 1, 16)
            if on then self.text:SetTextColor(1, 1, 1) else self.text:SetTextColor(UI.text[1], UI.text[2], UI.text[3]) end
        end
        b:SetOn(false)
        b:SetScript("OnClick", function()
            UISound("tab")
            if t.key == "pet" and currentTab == "pet" then selected = nil end
            ShowTab(t.key)
        end)
        tabs[t.key] = b
      end
    end
    local rb = GlyphText(win, "PADRSHOULDER", 17)
    rb:SetPoint("LEFT", win, "TOPLEFT", x + 2, -80)
    padBadges[#padBadges + 1] = rb
    local div = win:CreateTexture(nil, "ARTWORK")
    div:SetColorTexture(UI.edge[1], UI.edge[2], UI.edge[3], 1)
    div:SetPoint("TOPLEFT", 16, -102)
    div:SetPoint("TOPRIGHT", -16, -102)
    div:SetHeight(1)

    -- list: your pets, companions, pets you met
    petHeading = UIFont(win:CreateFontString(nil, "ARTWORK"), 10.5, UI.label)
    compHeading = UIFont(win:CreateFontString(nil, "ARTWORK"), 10.5, UI.label)
    metHeading = UIFont(win:CreateFontString(nil, "ARTWORK"), 10.5, UI.label)
    for i = 1, 5 do petButtons[i] = RailButton(win, 23) end
    for i = 1, 6 do compButtons[i] = RailButton(win, 23) end
    for i = 1, 4 do metButtons[i] = RailButton(win, 23) end
    -- the mouse wheel scrolls the list when it's too long to fit
    local wheel = CreateFrame("Frame", nil, win)
    wheel:SetPoint("TOPLEFT", 8, LIST_TOP + 6)
    wheel:SetPoint("BOTTOMLEFT", 8, HEIGHT + LIST_BOTTOM)
    wheel:SetWidth(RAIL + 4)
    wheel:EnableMouseWheel(true)
    wheel:SetScript("OnMouseWheel", function(_, delta)
        railOffset = math.max(0, railOffset - delta * 26)
        RefreshRail()
    end)
    wheel:SetFrameLevel(win:GetFrameLevel() or 1) -- under the buttons: it only takes the wheel

    -- content
    content = CreateFrame("Frame", nil, win)
    content:SetPoint("TOPLEFT", RAIL + 24, -110)
    content:SetPoint("BOTTOMRIGHT", -16, 46)
    -- (the cards carry their own backing now: the night shows between them)

    pages.pet = EV.BuildPetPage(content)
    pages.comp = BuildCompanionPage(content)
    pages.met = BuildMetPage(content)
    local function AfterForget(name)
        A.Print("Pawnder has forgotten " .. NS.companions.Display(name) .. ".")
        selected = nil
        ShowTab(currentTab == "others" and "others" or "pet")
    end
    local petForget = ForgetButton(pages.pet, "Forget this pet", function() return pages.pet:Shown() end, function(name)
        local db = DB()
        local char = db and db.pets and db.pets[EV.CharKey()]
        if char then char[name] = nil end
        AfterForget(name)
    end)
    if pages.pet.PlaceForget then pages.pet.PlaceForget(petForget) end
    -- (companions are on your account for good: nothing to forget)
    ForgetButton(pages.met, "Forget this pet", function()
        local s = (NS.social and NS.social.Container())
        local m = selected and selected.kind == "met" and s and s.met and s.met[selected.name]
        return m and (m.nick or m.name)
    end, function(name)
        local s = (NS.social and NS.social.Container())
        if s and s.met and selected then s.met[selected.name] = nil end
        AfterForget(name)
    end)
    pages.personality = EV.BuildPersonality(content)
    pages.welcome = BuildWelcomePage(content)
    do
        local e = CreateFrame("Frame", nil, content)
        e:SetAllPoints(content)
        e:Hide()
        local icon = e:CreateTexture(nil, "ARTWORK")
        icon:SetPoint("TOP", 0, -120)
        icon:SetSize(64, 64)
        if not (NS.PbIcon and NS.PbIcon(icon, "friends")) then icon:SetTexture(MEDIA .. "m_twohearts") end
        local t = UIFont(e:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge"), 18, UI.head)
        t:SetPoint("TOP", icon, "BOTTOM", 0, -16)
        t:SetText(Hunter() and "No other Pawnder pets yet" or "No other pets yet")
        local d = e:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        d:SetPoint("TOP", t, "BOTTOM", 0, -10)
        d:SetWidth(440)
        d:SetText(Hunter() and "Group up with someone who has Pawnder and your pets will introduce themselves. The more time they spend together, the closer they get."
            or "Group up with someone who has Pawnder and their hunter pet or companion will say hello. Give it a /pet or a /hug now and then, and you'll be friends.")
        pages.othersEmpty = e
    end
    do -- not a hunter, and no companions yet
        local e = CreateFrame("Frame", nil, content)
        e:SetAllPoints(content)
        e:Hide()
        local icon = e:CreateTexture(nil, "ARTWORK")
        icon:SetPoint("TOP", 0, -120)
        icon:SetSize(64, 64)
        if not (NS.PbIcon and NS.PbIcon(icon, "paw_add")) then icon:SetTexture(MEDIA .. "m_sparklepaw") end
        local t = UIFont(e:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge"), 18, UI.head)
        t:SetPoint("TOP", icon, "BOTTOM", 0, -16)
        t:SetText("No companions yet")
        local d = e:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        d:SetPoint("TOP", t, "BOTTOM", 0, -10)
        d:SetWidth(440)
        d:SetText("Take a companion pet out from your collections, bags or spellbook, and it'll show up here.")
        pages.compEmpty = e
    end
    local scroll = CreateFrame("ScrollFrame", nil, content, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 0, -6)
    scroll:SetPoint("BOTTOMRIGHT", -26, 6)
    scroll:Hide()
    pages.settings = scroll

    -- hint bar (with a controller)
    hintBar = CreateFrame("Frame", nil, win)
    hintBar:SetPoint("BOTTOMLEFT", 16, 10)
    hintBar:SetPoint("BOTTOMRIGHT", -16, 10)
    hintBar:SetHeight(26)
    -- one line of text with the symbols inline, rebuilt when the controller changes
    hintBar.text = UIFont(hintBar:CreateFontString(nil, "ARTWORK"), 13, UI.text)
    local hintLine = hintBar:CreateTexture(nil, "ARTWORK")
    hintLine:SetColorTexture(UI.edge[1], UI.edge[2], UI.edge[3], 1)
    hintLine:SetPoint("BOTTOMLEFT", hintBar, "TOPLEFT", 0, 4); hintLine:SetPoint("BOTTOMRIGHT", hintBar, "TOPRIGHT", 0, 4); hintLine:SetHeight(1)
    hintBar.text:SetPoint("LEFT", 4, 0)
    hintBar.Update = function()
        local H = 18
        local parts = {
            Glyph("PADLSHOULDER", H) .. " " .. Glyph("PADRSHOULDER", H) .. " Tabs",
            Glyph("PAD4", H) .. " Switch panel", Glyph("PAD1", H) .. " Select", Glyph("PAD2", H) .. " Back / close",
            Glyph("PAD3", H) .. " Settings", Glyph("PADRSTICK", H) .. " Scroll",
        }
        hintBar.text:SetText(table.concat(parts, "      "))
    end
    hintBar:Hide()

    -- focus outline
    outline = CreateFrame("Frame", nil, win, "BackdropTemplate")
    outline:SetFrameLevel((win:GetFrameLevel() or 1) + 50)
    Backdrop(outline, { 0, 0, 0, 0 }, UI.selEdge, 2)
    outline:Hide()

    -- controller
    pad = CreateFrame("Frame", nil, win)
    pad:SetAllPoints(win)
    pad:Hide()
    win.pad = pad
    pad:SetScript("OnGamePadButtonDown", function(_, btn)
        if hooks.flushPublic then pcall(hooks.flushPublic) end
        pcall(OnPadButton, btn)
    end)
    local stickY = 0
    pad:SetScript("OnGamePadStick", function(_, stick, _, y)
        if stick == "Right" or stick == "Camera" or stick == "Look" then stickY = y or 0 end
    end)
    win:SetScript("OnUpdate", function(_, elapsed)
        if math.abs(stickY) > 0.2 and currentTab == "settings" then
            local sc = pages.settings
            local v = sc:GetVerticalScroll() - stickY * elapsed * 600
            sc:SetVerticalScroll(math.max(0, math.min(sc:GetVerticalScrollRange() or 0, v)))
        end
    end)
    win:SetScript("OnShow", function()
        UISound("open")
        fight = InCombatLockdown() and true or false
        win:SetAlpha(fight and FIGHT_ALPHA or 1)
        CaptureGamePad(not fight)
        SetPadMode(not fight and PadAvailable() and true or false)
    end)
    win:SetScript("OnHide", function()
        UISound("close")
        CaptureGamePad(false)
        if outline then outline:Hide() end
        GameTooltip:Hide()
    end)
    win:SetScript("OnMouseDown", function() if padMode then SetPadMode(false) end end)
    for _, e in ipairs({ "GAME_PAD_ACTIVE_CHANGED", "GAME_PAD_CONNECTED", "GAME_PAD_DISCONNECTED" }) do pcall(win.RegisterEvent, win, e) end
    win:RegisterEvent("PLAYER_REGEN_DISABLED"); win:RegisterEvent("PLAYER_REGEN_ENABLED")
    win:SetScript("OnEvent", function(_, e)
        if e == "PLAYER_REGEN_DISABLED" or e == "PLAYER_REGEN_ENABLED" then
            fight = e == "PLAYER_REGEN_DISABLED"
            stickY = 0
            win:SetAlpha(fight and FIGHT_ALPHA or 1)
            if win:IsShown() then CaptureGamePad(not fight) end
        end
        if win:IsShown() then SetPadMode(not fight and PadAvailable() and true or false) end
    end)
end

-- the game's own hunter pet icons, by family
local FAMILY_ICON = {
    wolf = "Wolf", cat = "Cat", bear = "Bear", boar = "Boar", crocolisk = "Crocolisk", raptor = "Raptor",
    turtle = "Turtle", windserpent = "WindSerpent", spider = "Spider", scorpid = "Scorpid", crab = "Crab",
    owl = "Owl", carrionbird = "Vulture", tallstrider = "TallStrider", bat = "Bat", gorilla = "Gorilla", hyena = "Hyena",
}
local function FamilyIcon(family)
    local key = type(family) == "string" and family:lower():gsub("[%s%-']", "") or nil
    local file = key and FAMILY_ICON[key]
    return file and ("Interface\\Icons\\Ability_Hunter_Pet_" .. file) or "Interface\\Icons\\Ability_Hunter_BeastTaming"
end

hooks.familyIcon = FamilyIcon

RefreshRail = function()
    if not win then return end
    local db = DB()
    local char = db and db.pets and db.pets[EV.CharKey()] or {}
    local names = {}
    for k in pairs(char) do names[#names + 1] = k end
    table.sort(names, function(a, b) return (char[a].since or 0) < (char[b].since or 0) end)
    local current = Str(UnitName("pet"))
    local shownPet = (selected and selected.kind == "pet" and selected.name) or (not selected and pages.pet:Shown()) or nil
    -- y is where things would be with no scrolling; railOffset scrolls the list
    local y = LIST_TOP
    local function Visible(top, h) return top + railOffset <= LIST_TOP + 0.5 and top + railOffset - h >= LIST_BOTTOM end
    local function Group(heading, label, buttons, entries, fill)
        heading:ClearAllPoints()
        if #entries == 0 then
            heading:SetText("")
            for _, b in ipairs(buttons) do b:Hide(); b.inList = nil end
            return
        end
        -- as many buttons as there are entries
        for i = #buttons + 1, #entries do buttons[i] = RailButton(win, 23) end
        heading:SetPoint("TOPLEFT", 20, y + railOffset)
        heading:SetText(label)
        heading:SetShown(Visible(y, 12))
        y = y - 15
        for i, b in ipairs(buttons) do
            local e = entries[i]
            if e then
                b.inList, b.railY = true, y
                b:ClearAllPoints()
                b:SetPoint("TOPLEFT", 16, y + railOffset)
                fill(b, e)
                b:SetShown(Visible(y, 23))
                y = y - 26
            else
                b:Hide(); b.inList = nil
            end
        end
        y = y - 8
    end
    -- Others' Pets tab: only pets you met; every other tab: your own pets and companions
    local others = currentTab == "others"
    if others or not Hunter() then names = {} end
    Group(petHeading, "Pets on " .. (Str(UnitName("player")) or "you"), petButtons, names, function(b, n)
        b.text:SetText(n)
        b.icon:SetTexture(FamilyIcon(char[n] and char[n].family))
        b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        b.icon:SetDesaturated(n ~= current)
        b:SetOn(currentTab == "pet" and (not selected or selected.kind == "pet") and n == shownPet)
        b:SetScript("OnClick", function() selected = { kind = "pet", name = n }; ShowTab("pet") end)
    end)
    local comps = (not others) and NS.companions and NS.companions.List() or {}
    -- only one companion can be out at a time: that one's Active, at the top
    local out = NS.companions and NS.companions.Current()
    if out then
        for i, n in ipairs(comps) do if n == out then table.remove(comps, i); table.insert(comps, 1, n) break end end
    end
    Group(compHeading, "Companions", compButtons, comps, function(b, n)
        b.text:SetText(NS.companions.Display(n))
        local c = NS.companions.Get(n)
        local tex = c and (c.icon or (c.spellID and C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(c.spellID)))
        b.icon:SetTexture(tex or (MEDIA .. "m_pawheart"))
        b.icon:SetTexCoord(tex and 0.08 or 0, tex and 0.92 or 1, tex and 0.08 or 0, tex and 0.92 or 1)
        local active = n == out
        b.icon:SetDesaturated(not active)
        if not rawget(b, "status") then
            b.status = b:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
            b.status:SetPoint("RIGHT", -6, 0)
        end
        b.status:Show()
        b.status:SetText(active and "|cff7fc37aActive|r" or "Inactive")
        b.text:SetPoint("RIGHT", b.status, "LEFT", -4, 0)
        b:SetOn(currentTab == "pet" and selected and selected.kind == "comp" and selected.name == n)
        b:SetScript("OnClick", function() selected = { kind = "comp", name = n }; ShowTab("pet") end)
    end)
    local s = (NS.social and NS.social.Container())
    local met = others and NS.social and NS.social.List(s) or {}
    Group(metHeading, Hunter() and ("Pets " .. (Str(UnitName("pet")) or "your pet") .. " met") or "Pets you know", metButtons, met, function(b, e)
        b.text:SetText(e.m.nick or e.m.name)
        local tier = NS.social.Tier(e.m)
        b.icon:SetTexture((e.m.companion and (MEDIA .. "m_sparklepaw")) or (e.m.family and FamilyIcon(e.m.family)) or (MEDIA .. "paw"))
        b.icon:SetTexCoord(e.m.family and 0.08 or 0, e.m.family and 0.92 or 1, e.m.family and 0.08 or 0, e.m.family and 0.92 or 1)
        b.icon:SetDesaturated(tier == "met")
        b:SetOn(selected and selected.kind == "met" and selected.name == e.key)
        b:SetScript("OnClick", function() selected = { kind = "met", name = e.key }; ShowTab("others") end)
    end)
    -- keep the scrolling in range (the list may have got shorter)
    railHeight = LIST_TOP - y
    local maxOff = math.max(0, railHeight - (LIST_TOP - LIST_BOTTOM))
    if railOffset > maxOff then railOffset = maxOff; return RefreshRail() end
    if railScrollHint then railScrollHint:SetShown(maxOff > 0) end
end

ShowTab = function(key)
    Build()
    if key == "settings" and currentTab ~= "settings" then lastTab = currentTab == "welcome" and "pet" or currentTab end
    currentTab = key
    for k, b in pairs(tabs) do b:SetOn(k == key) end
    gear:SetOn(key == "settings")
    for _, p in pairs(pages) do if p.Hide then p:Hide() end end
    if key == "pet" and selected and selected.kind == "met" then selected = nil end
    if key == "others" then
        local s = (NS.social and NS.social.Container())
        local met = NS.social and NS.social.List(s) or {}
        if not (selected and selected.kind == "met" and s and s.met and s.met[selected.name]) then
            selected = met[1] and { kind = "met", name = met[1].key } or nil
        end
        if selected then
            pages.met:Show(); pages.met:ShowMet(selected.name)
            subtitle:SetText(Hunter() and ("Pets " .. (Str(UnitName("pet")) or "your pet") .. " met") or "Pets you know")
        else
            pages.othersEmpty:Show()
            subtitle:SetText("Others' pets")
        end
    elseif key == "pet" then
        if not Hunter() and not (selected and selected.kind == "comp") then
            local list = NS.companions and NS.companions.List() or {}
            local first = (NS.companions and NS.companions.Current()) or list[1]
            selected = first and { kind = "comp", name = first } or nil
        end
        if not Hunter() and not selected then
            pages.compEmpty:Show()
            subtitle:SetText("Your pets")
        elseif selected and selected.kind == "comp" then
            pages.comp:Show(); pages.comp:ShowCompanion(selected.name)
            subtitle:SetText(NS.companions.Display(selected.name) .. "'s page")
        else
            pages.pet:Show(); pages.pet:ShowPet(selected and selected.name or nil)
            subtitle:SetText((pages.pet:Shown() or "Your pet") .. "'s page")
        end
    elseif key == "personality" then
        pages.personality:Show()
        subtitle:SetText("Personality & chat")
    elseif key == "welcome" then
        pages.welcome:Show()
        subtitle:SetText("Welcome")
    elseif key == "settings" then
        if not pages.settingsPage and hooks.buildSettingsPage then
            local ok, page = pcall(hooks.buildSettingsPage)
            if ok and page then
                page:SetSize(660, 760)
                pages.settings:SetScrollChild(page)
                pages.settingsPage = page
            end
        end
        pages.settings:Show()
        if pages.settingsPage then pages.settingsPage:Hide(); pages.settingsPage:Show() end -- refresh its controls
        subtitle:SetText("Settings")
    end
    focusIdx.page = 1
    RefreshRail()
    UpdateOutline()
end

hooks.openWindow = function(tab)
    Build()
    if type(tab) == "string" and tab:find("^comp:") then
        selected = { kind = "comp", name = tab:sub(6) }
        tab = "pet"
    elseif tab == "pet" then selected = nil end
    win:Show()
    ShowTab(tab or ((currentTab ~= "settings" and currentTab ~= "welcome") and currentTab) or "pet")
end
hooks.toggleWindow = function()
    if win and win:IsShown() then win:Hide() else hooks.openWindow() end
end

hooks.windowChanged = function()
    if not win or not win:IsShown() then return end
    RefreshRail()
    if currentTab == "pet" and selected and selected.kind == "comp" and pages.comp.Refresh then pages.comp.Refresh() end
    if currentTab == "pet" and selected and selected.kind == "met" and pages.met.Refresh then pages.met.Refresh() end
end

-- /pawnder pad ... and /pawnder welcome
do
    local prev = hooks.slash
    hooks.slash = function(cmd, arg)
        if cmd == "welcome" then
            hooks.openWindow("welcome")
            return true
        elseif cmd == "pad" then
            local db = DB()
            local map = { xbox = "xbox", playstation = "ps", ps = "ps", nintendo = "nin", switch = "nin", auto = false }
            if map[arg] == nil then A.Print("usage: /pawnder pad auto | xbox | playstation | nintendo") return true end
            db.padStyle = map[arg] or nil
            A.Print("controller symbols: " .. (arg == "auto" and "match your controller" or arg) .. ".")
            if win and win:IsShown() then SetPadMode(padMode) end
            return true
        end
        return prev and prev(cmd, arg)
    end
end

-- the first time: say hello
do
    local f = CreateFrame("Frame")
    f:RegisterEvent("PLAYER_LOGIN")
    f:SetScript("OnEvent", function()
        C_Timer.After(6, function()
            local db = DB()
            if not db or InCombatLockdown() then return end
            -- hunters and everyone else each get their own welcome, once
            local field = Hunter() and "welcomed" or "welcomedCompanions"
            if db[field] then return end
            db[field] = true
            hooks.openWindow("welcome")
        end)
    end)
end
