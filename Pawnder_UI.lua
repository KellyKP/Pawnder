-- Pawnder: the UI kit. One look for everything Pawnder draws outside Pawboy's screen:
-- the palette, Fredoka text, the soft sounds, rounded boxes, text that shrinks to fit,
-- and one builder for menus and dialogs (the Companion Frame's menu, the rename box,
-- yes/no questions, the Edit Mode panels). Each panel wears the Pawnder header: a
-- see-through band in the colour of the Pawboy design you carry, with the paw,
-- "PAWNDER" and its title.
--   NS.ui        the palette          NS.uiFont(fs, size, col)    NS.uiSound(name)
--   NS.kit.Box(f, bg, edge, size, radius)   NS.kit.FitText(fs, maxW, from, to, step, font)
--   NS.kit.Panel(name, w, h, title)  -> a dialog: f.body is where its content goes (below the header)
--   NS.kit.Button / Check / Slider / Label    the pieces to fill one with
--   NS.kit.Menu(name):Open(title, items)      a right-click menu
--   NS.kit.Ask(title, text, note, onYes)      a yes/no question
--   NS.kit.Prompt(opts)                       a question with a text box
local _, NS = ...
local MEDIA = "Interface\\AddOns\\Pawnder\\Media\\"
local WHITE = "Interface\\Buttons\\WHITE8X8"
local A -- (Pawnder.lua's api: there by the time anything is drawn)
local function DB() A = A or NS.api; return A and A.db and A.db() end
local kit = {}
NS.kit = kit

-- The window's look, matched to Pawboy: a night-purple backdrop, Pawboy's purple for
-- what's picked, cream headings in Fredoka (its round letters), soft rounded panels.
local UI = {
    panel = { 0.16, 0.12, 0.16, 0.86 },    -- cards
    panelHi = { 0.20, 0.15, 0.20, 0.92 },  -- buttons, tabs at rest
    edge = { 0.27, 0.20, 0.34, 1 },        -- a card's edge
    edgeHi = { 0.41, 0.28, 0.52, 1 },      -- the main card, hover
    sel = { 0.36, 0.23, 0.52, 0.97 },      -- picked: tab, list row
    selEdge = { 0.77, 0.65, 0.96, 1 },
    head = { 0.96, 0.92, 0.80 },           -- headings, names
    label = { 0.81, 0.73, 0.98 },          -- section titles, list headings
    text = { 0.93, 0.89, 0.84 },
    dim = { 0.62, 0.55, 0.64 },
    track = { 0.12, 0.09, 0.13, 1 },       -- a meter's empty track
    bubble = { 1, 0.98, 0.93, 0.97 }, ink = { 0.24, 0.14, 0.29 },
}
NS.ui = UI
-- Fredoka (Pawboy's letters, SIL Open Font License, Media/Fredoka-OFL.txt), or the game's own
local FREDOKA = MEDIA .. "Fredoka.ttf"
local function UIFont(fs, size, col)
    if not pcall(fs.SetFont, fs, FREDOKA, size or 13, "") or not fs:GetFont() then fs:SetFontObject("GameFontNormal") end
    fs:SetShadowColor(0, 0, 0, 0.6); fs:SetShadowOffset(1, -1)
    col = col or UI.head
    fs:SetTextColor(col[1], col[2], col[3])
    return fs
end
NS.uiFont = UIFont
-- the window's own soft sounds (Media/pb_snd_ui_*.ogg); Settings can turn them off
local lastUISound = {}
local function UISound(name)
    local db = DB()
    if db and db.windowSound == false then return end
    local now = GetTime()
    local last = lastUISound[name]
    if last and now >= last and now - last < 0.05 then return end -- (one at a time)
    lastUISound[name] = now
    if PlaySoundFile then pcall(PlaySoundFile, MEDIA .. "pb_snd_ui_" .. name .. ".ogg", "SFX") end
end
NS.uiSound = UISound

---------------------------------------------------------------------------
-- Rounded boxes: a thin rounded border and a fill just inside it, drawn
-- with textures on the frame itself (so its own text stays on top).
-- Works like a backdrop: Backdrop(f, bg, edge, size), and the frame's
-- SetBackdropColor / SetBackdropBorderColor tint it afterwards.
---------------------------------------------------------------------------
local ROUND_FILL = MEDIA .. "round_fill"
local function Corners(f, sub, file, inset, r)
    local p = {}
    for _, c in ipairs({ { "TOPLEFT", 4, 1, -1 }, { "TOPRIGHT", 5, -1, -1 }, { "BOTTOMLEFT", 6, 1, 1 }, { "BOTTOMRIGHT", 7, -1, 1 } }) do
        local t = f:CreateTexture(nil, "BACKGROUND", nil, sub)
        t:SetTexture(file)
        t:SetTexCoord(c[2] / 8, (c[2] + 1) / 8, 0, 1)
        t:SetSize(r, r)
        t:SetPoint(c[1], f, c[1], c[3] * inset, c[4] * inset)
        p[c[1]] = t
        p[#p + 1] = t
    end
    return p
end
local function Band(f, sub, p)
    local t = f:CreateTexture(nil, "BACKGROUND", nil, sub)
    t:SetTexture(WHITE)
    p[#p + 1] = t
    return t
end
-- a filled rounded rectangle, inset from the frame's edges
local function RoundFill(f, sub, inset, r)
    local p = Corners(f, sub, ROUND_FILL, inset, r)
    local top = Band(f, sub, p)
    top:SetPoint("TOPLEFT", p.TOPLEFT, "TOPRIGHT"); top:SetPoint("BOTTOMRIGHT", p.TOPRIGHT, "BOTTOMLEFT")
    local bottom = Band(f, sub, p)
    bottom:SetPoint("TOPLEFT", p.BOTTOMLEFT, "TOPRIGHT"); bottom:SetPoint("BOTTOMRIGHT", p.BOTTOMRIGHT, "BOTTOMLEFT")
    local mid = Band(f, sub, p)
    mid:SetPoint("TOPLEFT", p.TOPLEFT, "BOTTOMLEFT"); mid:SetPoint("BOTTOMRIGHT", p.BOTTOMRIGHT, "TOPRIGHT")
    return p
end
-- a rounded outline, t pixels thick
local function RoundRing(f, sub, r, t, file)
    local p = Corners(f, sub, file, 0, r)
    local top = Band(f, sub, p)
    top:SetPoint("TOPLEFT", p.TOPLEFT, "TOPRIGHT"); top:SetPoint("TOPRIGHT", p.TOPRIGHT, "TOPLEFT"); top:SetHeight(t)
    local bottom = Band(f, sub, p)
    bottom:SetPoint("BOTTOMLEFT", p.BOTTOMLEFT, "BOTTOMRIGHT"); bottom:SetPoint("BOTTOMRIGHT", p.BOTTOMRIGHT, "BOTTOMLEFT"); bottom:SetHeight(t)
    local left = Band(f, sub, p)
    left:SetPoint("TOPLEFT", p.TOPLEFT, "BOTTOMLEFT"); left:SetPoint("BOTTOMLEFT", p.BOTTOMLEFT, "TOPLEFT"); left:SetWidth(t)
    local right = Band(f, sub, p)
    right:SetPoint("TOPRIGHT", p.TOPRIGHT, "BOTTOMRIGHT"); right:SetPoint("BOTTOMRIGHT", p.BOTTOMRIGHT, "TOPRIGHT"); right:SetWidth(t)
    return p
end
local function Tint(parts, r, g, b, a) for _, t in ipairs(parts) do t:SetVertexColor(r, g, b, a or 1) end end

local function Backdrop(f, bg, edge, size, radius)
    local t = (size or 1) >= 1.5 and 2 or 1
    local rb = rawget(f, "__round")
    if not rb then
        rb = {}
        f.__round = rb
        f.SetBackdropColor = function(self, r, g, b, a) local s = rawget(self, "__round"); if s and s.cur then Tint(s.cur.fill, r, g, b, a) end end
        f.SetBackdropBorderColor = function(self, r, g, b, a) local s = rawget(self, "__round"); if s and s.cur then Tint(s.cur.ring, r, g, b, a) end end
    end
    -- radius: corners rounder than usual (the ring is drawn thicker to match: the
    -- ring textures are made for 1-in-4 and 2-in-5)
    local key = radius and (t * 1000 + radius) or t
    if not rb[key] then
        local r = radius or (t == 2 and 5 or 4)
        local tt, ringFile
        if radius and radius >= 8 then
            -- big round corners (cards, pills): a thin edge, a little bolder for what's picked. Never
            -- thinner than MIN, though: on a small pill a tenth of the radius is under a pixel, and the
            -- game rounds an edge that thin away (a pill with no top). The corners come from the ring
            -- texture drawn for that thickness, so they still meet the edges.
            local MIN = t == 2 and 2.2 or 1.6
            local want = math.max(t == 2 and 0.16 or 0.10, MIN / r)
            local pct, name = 0.40, "round_ring40"
            for _, ring in ipairs({ { 0.10, "round_ring10" }, { 0.16, "round_ring16" }, { 0.25, "round_ring25" } }) do
                if ring[1] >= want - 0.001 then pct, name = ring[1], ring[2] break end
            end
            tt = r * pct
            ringFile = MEDIA .. name
        else
            tt = radius and math.max(t, math.floor(r * (t == 2 and 0.4 or 0.25) + 0.5)) or t
            ringFile = MEDIA .. ((tt / r >= 0.33) and "round_ring40" or "round_ring25")
            if radius then tt = (tt / r >= 0.33) and r * 0.4 or r * 0.25 end
        end
        rb[key] = { ring = RoundRing(f, -7, r, tt, ringFile), fill = RoundFill(f, -8, tt, r - tt) }
    end
    t = key
    for k, set in pairs(rb) do
        if type(k) == "number" then
            local on = k == t
            for _, x in ipairs(set.ring) do x:SetShown(on) end
            for _, x in ipairs(set.fill) do x:SetShown(on) end
        end
    end
    rb.cur = rb[t]
    Tint(rb.cur.fill, unpack(bg))
    Tint(rb.cur.ring, unpack(edge))
end
kit.Box = Backdrop

---------------------------------------------------------------------------
-- Small helpers
---------------------------------------------------------------------------
-- set the text, then step the font down until it fits maxW (returns its width)
function kit.FitText(fs, maxW, from, to, step, font)
    font = font or FREDOKA
    from, to, step = from or 12, to or 8, step or 0.5
    local w = 0
    for size = from, to, -step do
        pcall(fs.SetFont, fs, font, size, "")
        w = fs:GetStringWidth() or 0
        if w <= 0 then w = #(fs:GetText() or "") * size * 0.6 end -- (no width yet: a guess)
        if w <= maxW then break end
    end
    return w
end
-- one sound player: group "ui" follows the window's sound setting, "pawboy" Pawboy's
function kit.Sound(name, group)
    local db = DB()
    if group == "ui" then return UISound(name) end
    if group == "pawboy" and db and db.pawboySound == false then return end
    if PlaySoundFile then pcall(PlaySoundFile, MEDIA .. "pb_snd_" .. name .. ".ogg", "SFX") end
end
-- the tint of the Pawboy design you carry (Pawnder's purple without one)
function kit.Tint()
    local Wl = NS.wallet
    local id = Wl and Wl.Wearing and Wl.Wearing() or "default"
    return NS.designTint and NS.designTint(id) or { 0.66, 0.29, 0.78 }
end

---------------------------------------------------------------------------
-- Panels: a night-backdrop dialog with the Pawnder header
---------------------------------------------------------------------------
local HEADER_H = 44
local HEADER_SLIM = 22 -- (no title: just the paw and PAWNDER)
local panels = {} -- (all of them: they re-tint when the Pawboy design changes)
local function Retint(f)
    local c = kit.Tint()
    -- a deeper shade of the design's colour, so white and gold read clearly on it
    f.headFill:SetBackdropColor(c[1] * 0.62, c[2] * 0.62, c[3] * 0.62, 1)
end
function kit.Retint() for _, f in ipairs(panels) do if f:IsShown() then Retint(f) end end end

function kit.Panel(name, w, h, title)
    local f = CreateFrame("Frame", name, UIParent)
    f:SetSize(w, h)
    f:SetFrameStrata("DIALOG"); f:SetToplevel(true)
    f:SetClampedToScreen(true); f:EnableMouse(true); f:SetMovable(true)
    f:Hide()
    Backdrop(f, { 0.11, 0.07, 0.15, 0.97 }, { 0.77, 0.65, 0.96, 0.85 }, 1, 10)
    -- the window's night painting and grain, inside the rounded edge
    local art = CreateFrame("Frame", nil, f)
    art:SetPoint("TOPLEFT", 2, -2); art:SetPoint("BOTTOMRIGHT", -2, 2)
    art:SetFrameLevel(f:GetFrameLevel())
    local bg = art:CreateTexture(nil, "BACKGROUND", nil, 1)
    bg:SetAllPoints(); bg:SetTexture(MEDIA .. "pb_window_bg"); bg:SetAlpha(0.55)
    local noise = art:CreateTexture(nil, "BACKGROUND", nil, 2)
    noise:SetAllPoints(); noise:SetTexture(MEDIA .. "pb_noise", "REPEAT", "REPEAT"); noise:SetAlpha(0.2)
    local mask = art:CreateMaskTexture()
    mask:SetTexture(MEDIA .. "pb_window_mask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE"); mask:SetAllPoints()
    bg:AddMaskTexture(mask); noise:AddMaskTexture(mask)
    -- the header: a rounded band, clipped so only its top corners are round
    local clip = CreateFrame("Frame", nil, f)
    clip:SetPoint("TOPLEFT", 2, -2); clip:SetPoint("TOPRIGHT", -2, -2); clip:SetHeight(HEADER_H)
    clip:SetClipsChildren(true)
    clip:SetFrameLevel(f:GetFrameLevel() + 1)
    local fill = CreateFrame("Frame", nil, clip)
    fill:SetPoint("TOPLEFT"); fill:SetPoint("TOPRIGHT"); fill:SetHeight(HEADER_H + 16)
    Backdrop(fill, { 0.41, 0.18, 0.48, 1 }, { 0, 0, 0, 0 }, 1, 9)
    -- the sheen, the line, the paw and the words on a layer over the fill (the fill is a
    -- frame of its own, and would otherwise be drawn over them)
    local top = CreateFrame("Frame", nil, clip)
    top:SetAllPoints(clip); top:SetFrameLevel(fill:GetFrameLevel() + 2)
    local sheen = top:CreateTexture(nil, "ARTWORK")
    sheen:SetAllPoints(); sheen:SetTexture(WHITE)
    if sheen.SetGradient and CreateColor then
        pcall(sheen.SetGradient, sheen, "VERTICAL", CreateColor(1, 1, 1, 0), CreateColor(1, 1, 1, 0.1))
    else sheen:SetVertexColor(1, 1, 1, 0.05) end
    local line = top:CreateTexture(nil, "OVERLAY")
    line:SetTexture(WHITE); line:SetVertexColor(0.77, 0.65, 0.96, 0.7); line:SetHeight(1)
    line:SetPoint("BOTTOMLEFT"); line:SetPoint("BOTTOMRIGHT")
    local paw = top:CreateTexture(nil, "OVERLAY")
    paw:SetTexture(MEDIA .. "icon"); paw:SetSize(12, 12); paw:SetPoint("TOPLEFT", 8, -5)
    local brand = UIFont(top:CreateFontString(nil, "OVERLAY"), 7.5, { 1, 0.86, 0.45 })
    brand:SetShadowOffset(1, -1); brand:SetShadowColor(0.08, 0.03, 0.1, 0.9)
    brand:SetPoint("LEFT", paw, "RIGHT", 4, 0); brand:SetText("PAWNDER")
    local head = UIFont(top:CreateFontString(nil, "OVERLAY"), 12, { 1, 1, 1 })
    head:SetShadowOffset(1, -1); head:SetShadowColor(0.08, 0.03, 0.1, 0.9)
    head:SetPoint("TOPLEFT", 9, -20); head:SetPoint("TOPRIGHT", -9, -20) -- (both from the top: a centre anchor squashed it to nothing)
    head:SetJustifyH("LEFT"); head:SetWordWrap(false)
    -- drag it by the header
    clip:EnableMouse(true); clip:RegisterForDrag("LeftButton")
    clip:SetScript("OnDragStart", function() f:StartMoving() end)
    clip:SetScript("OnDragStop", function() f:StopMovingOrSizing() end)
    -- the content goes below the header
    local body = CreateFrame("Frame", nil, f)
    body:SetPoint("TOPLEFT", 0, -HEADER_H - 2); body:SetPoint("BOTTOMRIGHT")
    body:SetFrameLevel(f:GetFrameLevel() + 2)
    f.headFill, f.body, f.title = fill, body, head
    -- the title; without one the header slims down to the paw and PAWNDER
    function f:SetTitle(t)
        head:SetText(t or "")
        local hh = (t and t ~= "") and HEADER_H or HEADER_SLIM
        f.headH = hh
        clip:SetHeight(hh); fill:SetHeight(hh + 16)
        brand:ClearAllPoints(); paw:ClearAllPoints()
        if hh == HEADER_SLIM then paw:SetPoint("LEFT", clip, "LEFT", 8, 0) else paw:SetPoint("TOPLEFT", 8, -5) end
        brand:SetPoint("LEFT", paw, "RIGHT", 4, 0)
        body:ClearAllPoints(); body:SetPoint("TOPLEFT", 0, -hh - 2); body:SetPoint("BOTTOMRIGHT")
    end
    f:SetTitle(title)
    f:HookScript("OnShow", function(self) Retint(self) end)
    panels[#panels + 1] = f
    return f
end
kit.HEADER_H = HEADER_H

-- text in a panel
function kit.Label(parent, x, y, text, size, col, w)
    local fs = UIFont(parent:CreateFontString(nil, "OVERLAY"), size or 10, col or UI.label)
    fs:SetPoint("TOPLEFT", x, y)
    if w then fs:SetWidth(w); fs:SetJustifyH("LEFT") end
    fs:SetText(text or "")
    return fs
end

-- a pill button; primary ones are filled
function kit.Button(parent, label, w, primary, onClick)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(w or 80, 22)
    b.label = UIFont(b:CreateFontString(nil, "OVERLAY"), 11, { 1, 1, 1 })
    b.label:SetPoint("CENTER")
    local function Look(hover)
        local fill = b.picked and UI.sel or (primary and { 0.55, 0.38, 0.78, 1 }) or { 0.2, 0.14, 0.28, 1 }
        if hover and not b.picked then fill = { fill[1] + 0.08, fill[2] + 0.06, fill[3] + 0.08, fill[4] or 1 } end
        Backdrop(b, fill, b.picked and UI.selEdge or { 0.77, 0.65, 0.96, 0.8 }, b.picked and 2 or 1, 11)
    end
    function b:SetText(t) self.label:SetText(t) end
    function b:SetPicked(on) self.picked = on and true or false; Look(false) end
    b:SetText(label or "")
    Look(false)
    b:SetScript("OnEnter", function() Look(true) end)
    b:SetScript("OnLeave", function() Look(false) end)
    b:SetScript("OnMouseDown", function() b.label:SetPoint("CENTER", 1, -1) end)
    b:SetScript("OnMouseUp", function() b.label:SetPoint("CENTER") end)
    if onClick then b:SetScript("OnClick", function(...) UISound("click"); onClick(...) end) end
    return b
end

-- a round checkbox with its label
function kit.Check(parent, label, onClick)
    local cb = CreateFrame("CheckButton", nil, parent)
    cb:SetSize(18, 18)
    Backdrop(cb, { 0.08, 0.05, 0.11, 1 }, { 0.77, 0.65, 0.96, 0.8 }, 1, 9)
    local tick = cb:CreateTexture(nil, "OVERLAY")
    tick:SetPoint("TOPLEFT", 4, -4); tick:SetPoint("BOTTOMRIGHT", -4, 4)
    tick:SetTexture(MEDIA .. "dot"); tick:SetVertexColor(0.77, 0.65, 0.96)
    cb:SetCheckedTexture(tick)
    cb.text = UIFont(cb:CreateFontString(nil, "OVERLAY"), 10, UI.text)
    cb.text:SetPoint("LEFT", cb, "RIGHT", 5, 0)
    cb.text:SetText(label or "")
    cb:SetHitRectInsets(0, -((cb.text:GetStringWidth() or 60) + 6), 0, 0)
    if onClick then cb:SetScript("OnClick", function(self) UISound(self:GetChecked() and "on" or "off"); onClick(self) end) end
    return cb
end

-- a slider on a rounded track
function kit.Slider(parent, w, min, max, step, onChange)
    local s = CreateFrame("Slider", nil, parent)
    s:SetSize(w, 16)
    s:SetOrientation("HORIZONTAL"); s:SetMinMaxValues(min, max); s:SetValueStep(step)
    if s.SetObeyStepOnDrag then s:SetObeyStepOnDrag(true) end
    -- the track sits under the slider (a child frame would draw over its handle)
    local track = CreateFrame("Frame", nil, parent)
    track:SetPoint("LEFT", s, "LEFT"); track:SetPoint("RIGHT", s, "RIGHT"); track:SetHeight(6)
    track:SetFrameLevel(math.max(0, s:GetFrameLevel() - 1))
    s:HookScript("OnShow", function() track:Show() end); s:HookScript("OnHide", function() track:Hide() end)
    Backdrop(track, { 0.2, 0.14, 0.28, 1 }, { 0, 0, 0, 0 }, 1, 8)
    local thumb = s:CreateTexture(nil, "OVERLAY")
    thumb:SetTexture(MEDIA .. "dot"); thumb:SetSize(14, 14)
    s:SetThumbTexture(thumb)
    if onChange then s:SetScript("OnValueChanged", function(self, v) onChange(self, math.floor(v / step + 0.5) * step) end) end
    return s
end

---------------------------------------------------------------------------
-- A right-click menu: { icon, label, fn } rows, false for a gap
---------------------------------------------------------------------------
function kit.Menu(name)
    local m = kit.Panel(name, 176, 60, "")
    local rows = {}
    local function Row(i)
        if rows[i] then return rows[i] end
        local b = CreateFrame("Button", nil, m.body)
        b:SetSize(164, 20)
        b.hl = CreateFrame("Frame", nil, b); b.hl:SetAllPoints(); b.hl:SetFrameLevel(b:GetFrameLevel())
        Backdrop(b.hl, { 0.55, 0.38, 0.78, 0.45 }, { 0, 0, 0, 0 }, 1, 8); b.hl:Hide()
        b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetSize(14, 14); b.icon:SetPoint("LEFT", 5, 0)
        b.text = UIFont(b:CreateFontString(nil, "OVERLAY"), 10.5, { 0.96, 0.94, 0.99 })
        b.text:SetPoint("LEFT", 25, 0)
        b:SetScript("OnEnter", function(self) self.hl:Show() end)
        b:SetScript("OnLeave", function(self) self.hl:Hide() end)
        rows[i] = b
        return b
    end
    local gaps = {}
    function m:Open(title, items, x, y)
        self:SetTitle(title)
        for _, b in pairs(rows) do b:Hide() end
        for _, g in pairs(gaps) do g:Hide() end
        local top, n, gi = -6, 0, 0
        for _, e in ipairs(items) do
            if e then
                n = n + 1
                local b = Row(n)
                b:ClearAllPoints(); b:SetPoint("TOPLEFT", 6, top)
                if not (e[1] and NS.PbIcon and NS.PbIcon(b.icon, e[1])) then b.icon:SetTexture(nil) end
                b.text:SetText(e[2])
                b:SetScript("OnClick", function() UISound("click"); self:Hide(); pcall(e[3]) end)
                b:Show()
                top = top - 20
            else
                gi = gi + 1
                local g = gaps[gi] or self.body:CreateTexture(nil, "ARTWORK")
                gaps[gi] = g
                g:SetTexture(WHITE); g:SetVertexColor(0.77, 0.65, 0.96, 0.3); g:SetHeight(1)
                g:ClearAllPoints(); g:SetPoint("TOPLEFT", 12, top - 4); g:SetPoint("TOPRIGHT", -12, top - 4)
                g:Show()
                top = top - 9
            end
        end
        self:SetHeight((self.headH or HEADER_H) + 2 - top + 8)
        if not x then
            local cx, cy = GetCursorPosition()
            local s = UIParent:GetEffectiveScale()
            x, y = cx / s, cy / s
        end
        self:ClearAllPoints()
        self:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x, y)
        self:Show()
    end
    -- clicking anywhere else closes it
    pcall(m.RegisterEvent, m, "GLOBAL_MOUSE_DOWN")
    m:SetScript("OnEvent", function(self)
        if self:IsShown() and not self:IsMouseOver() then C_Timer.After(0, function() self:Hide() end) end
    end)
    if UISpecialFrames then table.insert(UISpecialFrames, name) end
    return m
end

---------------------------------------------------------------------------
-- Questions: yes/no, and one with a text box
---------------------------------------------------------------------------
local ask
function kit.Ask(title, text, note, onYes)
    if not ask then
        ask = kit.Panel("PawnderConfirmBox", 280, 140, "")
        ask.text = kit.Label(ask.body, 14, -10, "", 11, UI.text, 252)
        ask.note = kit.Label(ask.body, 14, -28, "", 9.5, UI.dim, 252)
        ask.yes = kit.Button(ask.body, YES or "Yes", 90, true, function() ask:Hide(); if ask.onYes then ask.onYes() end end)
        ask.yes:SetPoint("BOTTOM", ask, "BOTTOM", -50, 14)
        ask.no = kit.Button(ask.body, NO or "No", 90, false, function() ask:Hide() end)
        ask.no:SetPoint("BOTTOM", ask, "BOTTOM", 50, 14)
    end
    ask:SetTitle(title); ask.text:SetText(text or ""); ask.note:SetText(note or "")
    ask.note:ClearAllPoints(); ask.note:SetPoint("TOPLEFT", ask.text, "BOTTOMLEFT", 0, -6)
    ask:SetHeight(HEADER_H + 2 + 14 + (ask.text:GetStringHeight() or 14) + 6 + (note and (ask.note:GetStringHeight() or 12) or 0) + 50)
    ask.onYes = onYes
    ask:ClearAllPoints(); ask:SetPoint("CENTER", 0, 120)
    ask:Show()
end

-- opts: title, note, value, maxLetters, onSave(text), onReset()
local prompt
function kit.Prompt(opts)
    if not prompt then
        prompt = kit.Panel("PawnderRenameBox", 300, 150, "")
        prompt.note = kit.Label(prompt.body, 14, -8, "", 9.5, UI.dim, 272)
        local box = CreateFrame("Frame", nil, prompt.body)
        box:SetPoint("TOPLEFT", 14, -26); box:SetSize(272, 24)
        Backdrop(box, { 0.04, 0.02, 0.07, 0.95 }, { 0.77, 0.65, 0.96, 0.6 }, 1, 8)
        local eb = CreateFrame("EditBox", nil, box)
        eb:SetPoint("TOPLEFT", 8, -2); eb:SetPoint("BOTTOMRIGHT", -8, 2)
        eb:SetAutoFocus(false)
        UIFont(eb, 11, { 1, 1, 1 }); eb:SetShadowOffset(0, 0)
        prompt.eb = eb
        local function Close() eb:ClearFocus(); prompt:Hide() end
        local function Save() local o = prompt.opts; Close(); if o and o.onSave then o.onSave(eb:GetText()) end end
        eb:SetScript("OnEnterPressed", Save)
        eb:SetScript("OnEscapePressed", Close)
        prompt.save = kit.Button(prompt.body, "Save", 84, true, Save)
        prompt.reset = kit.Button(prompt.body, "Reset", 84, false, function() local o = prompt.opts; Close(); if o and o.onReset then o.onReset() end end)
        prompt.cancel = kit.Button(prompt.body, "Cancel", 84, false, Close)
        prompt.save:SetPoint("BOTTOMLEFT", prompt, "BOTTOMLEFT", 14, 14)
        prompt.reset:SetPoint("LEFT", prompt.save, "RIGHT", 8, 0)
        prompt.cancel:SetPoint("LEFT", prompt.reset, "RIGHT", 8, 0)
        prompt:HookScript("OnShow", function() eb:SetFocus(); eb:HighlightText() end)
    end
    prompt.opts = opts
    prompt:SetTitle(opts.title)
    prompt.note:SetText(opts.note or "")
    prompt.eb:SetMaxLetters(opts.maxLetters or 64)
    prompt.eb:SetText(opts.value or "")
    prompt.reset:SetShown(opts.onReset and true or false)
    prompt:ClearAllPoints(); prompt:SetPoint("CENTER", 0, 120)
    prompt:Hide(); prompt:Show()
    return prompt
end
