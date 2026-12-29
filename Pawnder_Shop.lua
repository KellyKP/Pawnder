-- Pawnder: the screens inside Pawboy. A Game Boy Color style shop (Pawboys,
-- Treats and Toys, with a cat behind the counter), Pawboy's own settings,
-- your treat bag for Snack, and alarms.
-- Everything is drawn on a 192 x 144 grid (Pawboy scales it to its screen).
-- D-pad moves, A picks, B goes back. The mouse works too.
-- Prices, treats and toys are in Pawnder_Wallet.lua; the art's places in
-- Pawnder_ShopArt.lua.
local _, NS = ...
local A = NS.api
if not A or not NS.wallet then return end
local W, C, CARE = NS.wallet, NS.companions, NS.care
local hooks = A.hooks
local function DB() return A.db() end
local MEDIA = "Interface\\AddOns\\Pawnder\\Media\\"
local FONT = MEDIA .. "PressStart2P.ttf"
local SW, SH, MX = 192, 144, 96
local TAU = math.pi * 2

local function RGB(h) return { tonumber(h:sub(2, 3), 16) / 255, tonumber(h:sub(4, 5), 16) / 255, tonumber(h:sub(6, 7), 16) / 255 } end
local DK, WHITE = RGB("#22182e"), { 1, 1, 1 }
local INK = RGB("#4a2818") -- brown, for writing on parchment
local TH = {
    front = { bg = RGB("#f6e7c8"), acc = RGB("#7b4fb0"), lt = RGB("#e4d4f6") },
    pawboys = { bg = RGB("#e6dafc"), acc = RGB("#5a3a96"), lt = RGB("#f6f0ff") },
    treats = { bg = RGB("#ffe2ea"), acc = RGB("#c2456b"), lt = RGB("#fff6ee") },
    toys = { bg = RGB("#d8f2cf"), acc = RGB("#2f7a3a"), lt = RGB("#eefaf0") },
    settings = { bg = RGB("#ece4f8"), acc = RGB("#5b4a8a"), lt = RGB("#f8f4ff") },
}

local pawboy -- the Pawboy frame, once a screen is built
local function Sound(name) NS.kit.Sound(name, "pawboy") end -- (the kit's sound player)
local function Motion()
    if C_CVar and C_CVar.GetCVarBool and C_CVar.GetCVarBool("reduceMotion") then return false end
    return W.Set("motion") ~= false
end

---------------------------------------------------------------------------
-- Drawing on the grid (x, y from the top left, in grid pixels)
---------------------------------------------------------------------------
-- things that span the whole screen's width (header bars, button strips) reach past the
-- grid's sides to the same margin from the bezel as the top and bottom: how far depends on
-- how much wider than 4:3 the Pawboy's screen is, so Pawboy says (NS.pawboyBleed) and
-- they're moved again whenever it changes
local wides = setmetatable({}, { __mode = "k" })
local function Bleed() return NS.pawboyBleed or 8 end
local function Pos(r, parent, x, y, w, h)
    if w and math.abs(x) < 0.01 and math.abs(w - SW) < 0.01 then
        wides[r] = { parent, y, h }
        local b = Bleed()
        x, w = -b, SW + b * 2
    else
        wides[r] = nil
    end
    r:ClearAllPoints()
    r:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
    if w then r:SetSize(w, h) end
    return r
end
-- the whole screen, margin and all, right up to the bezel (the screen window clips it);
-- of the top `part` (0 to 1) of it, for something dropping down over it
local FILL = 40
local function Fill(r, parent, part)
    wides[r] = nil
    r:ClearAllPoints()
    r:SetPoint("TOPLEFT", parent, "TOPLEFT", -FILL, FILL)
    r:SetSize(SW + FILL * 2, math.max(0.01, (SH + FILL * 2) * (part or 1)))
    return r
end
-- a bar across the whole screen that also runs off its top (up) or bottom (down) edge,
-- so nothing scrolling under it peeks out through the margin
local function EdgeBar(parent, y, h, col, a, layer, sub, run)
    local t = parent:CreateTexture(nil, layer or "ARTWORK", nil, sub or 0)
    t:SetColorTexture(col[1], col[2], col[3], a or 1)
    local top, height = y, h
    if run == "up" then top, height = y - FILL, h + FILL
    elseif run == "down" then height = h + FILL end
    t:SetPoint("TOPLEFT", parent, "TOPLEFT", -FILL, -top)
    t:SetSize(SW + FILL * 2, height)
    return t
end
NS.pawboyReBleed = function()
    local b = Bleed()
    for r, at in pairs(wides) do
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", at[1], "TOPLEFT", -b, -at[2])
        r:SetSize(SW + b * 2, at[3])
    end
end
local function Rect(parent, x, y, w, h, col, a, layer, sub)
    local t = parent:CreateTexture(nil, layer or "BACKGROUND", nil, sub or 0)
    t:SetColorTexture(col[1], col[2], col[3], a or 1)
    -- a screen's own background fills the margin around it too, right up to the bezel
    -- (everything else stays inside the margin)
    if w and math.abs(x) < 0.01 and math.abs(y) < 0.01 and math.abs(w - SW) < 0.01 and math.abs(h - SH) < 0.01 then
        return Fill(t, parent)
    end
    return Pos(t, parent, x, y, w, h)
end
-- a box with a border (2 px by default)
local function Box(parent, x, y, w, h, bg, border, bw, layer)
    bw = bw or 2
    local b = { outer = Rect(parent, x, y, w, h, border or DK, 1, layer, 0) }
    if bg then b.inner = Rect(parent, x + bw, y + bw, w - bw * 2, h - bw * 2, bg, bg[4] or 1, layer, 1) end
    function b:Show() self.outer:Show(); if self.inner then self.inner:Show() end end
    function b:Hide() self.outer:Hide(); if self.inner then self.inner:Hide() end end
    function b:Place(nx, ny, nw, nh)
        Pos(self.outer, parent, nx, ny, nw, nh)
        if self.inner then Pos(self.inner, parent, nx + bw, ny + bw, nw - bw * 2, nh - bw * 2) end
    end
    function b:Color(nbg, nborder)
        if nborder then self.outer:SetColorTexture(nborder[1], nborder[2], nborder[3], 1) end
        if nbg and self.inner then self.inner:SetColorTexture(nbg[1], nbg[2], nbg[3], 1) end
    end
    return b
end
-- a pixel-font line no wider than maxW: measured (the font runs a bit wider than 8 a letter in game),
-- and a size smaller when it won't fit (Tangerine Pop, Rainbow Cloud...). Returns its width.
local function FitText(fs, maxW) return NS.kit.FitText(fs, maxW, 8, 6, 1, FONT) end -- (the kit's, in the pixel font)
-- a name in its tag, centred on mx: the tag fits the name
local function TagName(tag, tagText, parent, name, mx, y)
    tagText:SetText(name)
    local w = FitText(tagText, SW - 24)
    local tw = math.floor(w + 12 + 0.5)
    tag:Place(mx - tw / 2, y, tw, 14)
    Pos(tagText, parent, mx - w / 2, y + 4)
end
local function Text(parent, x, y, text, col, layer)
    local fs = parent:CreateFontString(nil, layer or "OVERLAY")
    if not pcall(fs.SetFont, fs, FONT, 8, "") or not fs:GetFont() then fs:SetFontObject("GameFontHighlightSmall") end
    fs:SetShadowOffset(0, 0)
    fs:SetJustifyH("LEFT"); fs:SetWordWrap(false)
    col = col or DK
    fs:SetTextColor(col[1], col[2], col[3])
    Pos(fs, parent, x, y)
    fs:SetText(text or "")
    return fs
end
-- a picture from the shop's sheets (Pawnder_ShopArt.lua); h from its shape when not given
local function SetArt(tex, key)
    local a = NS.SHOP_ART and NS.SHOP_ART[key]
    if not a then tex:Hide() return nil end
    tex:SetTexture(MEDIA .. a[1])
    tex:SetTexCoord(a[2], a[3], a[4], a[5])
    return a
end
local function Img(parent, key, x, y, w, h, layer, sub)
    local t = parent:CreateTexture(nil, layer or "ARTWORK", nil, sub or 0)
    local a = SetArt(t, key)
    if a and not h then h = w * a[7] / a[6] end
    return Pos(t, parent, x, y, w, h or w)
end
-- fit a picture inside a box, keeping its shape
local function Fit(tex, key, parent, x, y, w, h)
    local a = SetArt(tex, key)
    if not a then return end
    local s = math.min(w / a[6], h / a[7])
    local dw, dh = a[6] * s, a[7] * s
    Pos(tex, parent, x + (w - dw) / 2, y + (h - dh) / 2, dw, dh)
    tex:Show()
end
-- the ▶ cursor
local function Cursor(parent, col)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(6, 7)
    for _, r in ipairs({ { 0, 0, 2, 7 }, { 2, 1, 2, 5 }, { 4, 2, 2, 3 } }) do Rect(f, r[1], r[2], r[3], r[4], col, 1, "OVERLAY") end
    function f:At(x, y) Pos(self, parent, x, y) end
    return f
end
local function Click(parent, x, y, w, h, fn, level)
    local b = CreateFrame("Button", nil, parent)
    Pos(b, parent, x, y, w, h)
    if level then b:SetFrameLevel(level) end
    b:SetScript("OnClick", fn)
    return b
end

-- the bar along the top: the shop's colour, its icon and name, your CareCoins
local function Header(parent, th, icon)
    local h = CreateFrame("Frame", nil, parent)
    h:SetAllPoints(parent)
    h:SetFrameLevel(parent:GetFrameLevel() + 5)
    EdgeBar(h, 0, 14, th.acc, 1, "ARTWORK", 0, "up")
    -- (what's on it keeps clear of the screen's rounded corners)
    h.icon = Img(h, icon or "tile_gear", 8, 2, 10, 10, "OVERLAY")
    h.title = Text(h, 20, 4, "", WHITE)
    h.coin = Img(h, "coin_s", 0, 3, 8, 8, "OVERLAY")
    h.coins = Text(h, 0, 4, "", WHITE)
    h.coins:SetJustifyH("RIGHT")
    function h:Set(title, iconKey)
        self.title:SetText(title)
        if iconKey then SetArt(self.icon, iconKey) end
        local n = W.Fmt(W.Coins())
        self.coins:SetText(n)
        Pos(self.coins, h, SW - 9 - #n * 8, 4)
        Pos(self.coin, h, SW - 9 - #n * 8 - 10, 3)
    end
    return h
end

-- the control strip along the bottom: button pictures and what they do
local BTN = { a = "a_light", b = "b_light", pad = "pad", up = "pad_up" }
local function Strip(parent, col)
    local s = CreateFrame("Frame", nil, parent)
    s:SetAllPoints(parent)
    s:SetFrameLevel(parent:GetFrameLevel() + 5)
    EdgeBar(s, 130, 14, WHITE, 1, "ARTWORK", 0, "down")
    EdgeBar(s, 130, 1, DK, 1, "ARTWORK", 1)
    s.imgs, s.texts = {}, {}
    for i = 1, 4 do
        s.imgs[i] = Img(s, "a_light", 0, 131, 10, 10, "OVERLAY")
        s.texts[i] = Text(s, 0, 132, "", col)
    end
    function s:Set(parts)
        local x = 10 -- (clear of the rounded bottom corner)
        local gap = #parts > 3 and 4 or 8 -- (four hints sit a little closer)
        for i = 1, 4 do
            local p = parts[i]
            local im, tx = self.imgs[i], self.texts[i]
            if p then
                if p[1] then SetArt(im, BTN[p[1]]); Pos(im, s, x, 131, 10, 10); im:Show(); x = x + 12 else im:Hide() end
                tx:SetText(p[2]); Pos(tx, s, x, 132); tx:Show()
                x = x + #p[2] * 8 + gap
            else im:Hide(); tx:Hide() end
        end
    end
    return s
end

---------------------------------------------------------------------------
-- The dialog box: text typed out a letter at a time, in Breanni's voice (Pawnder_Voice.lua)
---------------------------------------------------------------------------
local SPEED = { slow = 0.07, normal = 0.04, fast = 0.015 }
-- Breanni's talk box: a gold and purple pixel-art frame (Media/shop_dialog: one art pixel
-- to one screen pixel, only its plain runs stretched) along the bottom of the screen, edge
-- to edge, white inside, her name lettered on the plate. Three lines a page.
local DLG_H = 73
local DLG_TOP = SH - DLG_H
local function Dialog(parent)
    local d = CreateFrame("Frame", nil, parent)
    d:SetAllPoints(parent)
    d:SetFrameLevel(parent:GetFrameLevel() + 8)
    Img(d, "dialog_frame", 0, DLG_TOP, SW, DLG_H, "ARTWORK", 2)           -- (white inside and her name, baked in)
    d.lines = { Text(d, 11, DLG_TOP + 29, ""), Text(d, 11, DLG_TOP + 40, ""), Text(d, 11, DLG_TOP + 51, "") }
    d.more = Img(d, "arrow_down", SW - 16, DLG_TOP + DLG_H - 16, 8, 6, "OVERLAY")
    d.more:Hide()
    local full, shown, total, t0, done = {}, 0, 0, 0, nil
    local pages, page, lastDone, lastMore, waitUntil = {}, 1, nil, nil, nil
    -- the box fits 3 lines of 21 letters: longer lines wrap at a space, and anything past
    -- 3 lines goes on another page (after a pause long enough to read the one before)
    local WIDTH = 21
    local function Wrap(lines)
        local out = {}
        for _, l in ipairs(lines) do
            while #l > WIDTH do
                local cut = l:sub(1, WIDTH + 1):match("^.*() ") -- the last space that fits
                if not cut or cut < 2 then cut = WIDTH + 1 end
                out[#out + 1] = l:sub(1, cut - 1)
                l = l:sub(cut):gsub("^ +", "")
            end
            out[#out + 1] = l
        end
        return out
    end
    local function ReadTime(lines)
        local n = 0
        for _, l in ipairs(lines) do n = n + #l end
        return math.min(3.5, math.max(1.2, 0.8 + n * 0.045))
    end
    local function ShowPage(self)
        full = pages[page]
        total = 0
        for _, l in ipairs(full) do total = total + #l end
        local last = page == #pages
        shown, t0, done = 0, GetTime(), last and lastDone or nil
        self.moreShown = (not last) or lastMore
        waitUntil = nil
        self.plan, self.vi = NS.voice and NS.voice.Plan(full) or nil, 1
        self.more:Hide()
        for i, fs in ipairs(self.lines) do fs:SetText("") end
        if not Motion() or W.Set("text") == "instant" then self:Finish() end
    end
    -- a page is done: the last one calls back, the others wait a moment, then turn
    local function PageDone(self)
        if self.talker then self.talker(false) end
        if self.moreShown then self.more:Show() end
        if page < #pages then
            waitUntil = GetTime() + ReadTime(full)
        else
            self.doneAt = GetTime() -- (so nothing talks over it before it can be read)
            local cb = done; done = nil
            if cb then cb() end
        end
    end
    function d:Say(lines, onDone, more)
        local all = Wrap(type(lines) == "table" and lines or { lines })
        pages = {}
        for i = 1, #all, 3 do pages[#pages + 1] = { all[i], all[i + 1], all[i + 2] } end
        if #pages == 0 then pages[1] = {} end
        page, lastDone, lastMore = 1, onDone, more
        self:Show()
        ShowPage(self)
    end
    -- still busy: typing, or more pages to come
    function d:Typing() return shown < total or page < #pages end
    -- A: finish typing this page; between pages, turn to the next one now
    function d:Finish()
        if shown < total then
            shown = total
            for i, fs in ipairs(self.lines) do fs:SetText(full[i] or "") end
            PageDone(self)
        elseif page < #pages then
            page = page + 1; ShowPage(self)
        end
    end
    d:SetScript("OnUpdate", function(self)
        if shown >= total then
            if self.moreShown then self.more:SetShown(math.floor(GetTime() * 2.5) % 2 == 0) end
            if waitUntil and GetTime() >= waitUntil and page < #pages then page = page + 1; ShowPage(self) end
            return
        end
        local per = SPEED[W.Set("text")] or SPEED.normal
        local want = math.min(total, math.floor((GetTime() - t0) / per))
        if want == shown then return end
        shown = want
        local left = shown
        for i, fs in ipairs(self.lines) do
            local l = full[i] or ""
            fs:SetText(l:sub(1, math.max(0, math.min(#l, left))))
            left = left - #l
        end
        -- her voice: a syllable as each one's first letter appears (if several came at once,
        -- only the newest plays)
        local plan, beat = self.plan, nil
        while plan and self.vi <= #plan and shown > plan[self.vi].at do beat = plan[self.vi]; self.vi = self.vi + 1 end
        if beat and W.Set("talk") then
            local db = DB()
            if not (db and db.pawboySound == false) then NS.voice.Play(beat.file) end
        end
        if self.talker then self.talker(true) end
        if shown >= total then PageDone(self) end
    end)
    return d
end

-- the YES / NO box over a dialog
local function YesNo(parent, th)
    local y = CreateFrame("Frame", nil, parent)
    y:SetAllPoints(parent)
    y:SetFrameLevel(parent:GetFrameLevel() + 12)
    Rect(y, 0, 0, SW, SH, DK, 0.35, "BACKGROUND")
    y.dialog = Dialog(y)
    y.dialog:SetFrameLevel(y:GetFrameLevel() + 1)
    local box = CreateFrame("Frame", nil, y)
    box:SetAllPoints(y); box:SetFrameLevel(y:GetFrameLevel() + 3)
    Img(box, "shop_yesno", SW - 62, 44, 54, 34, "ARTWORK")
    Text(box, SW - 48, 52, "YES", INK); Text(box, SW - 48, 63, "NO", INK)
    local cur = Cursor(box, th.acc)
    local choice, onPick = 1, nil
    local function Mark() cur:At(SW - 56, choice == 1 and 52 or 63) end
    function y:Ask(lines, pick)
        choice, onPick = 1, pick
        Mark()
        self:Show(); box:Hide()
        self.dialog:Say(lines, function() box:Show() end)
    end
    function y:Tell(lines, after)
        onPick = nil
        self:Show(); box:Hide()
        self.after = after
        self.dialog:Say(lines, nil, true)
    end
    local function Pick(yes)
        local fn = onPick
        y:Hide()
        if fn then fn(yes) end
    end
    function y:Input(btn)
        if self.dialog:Typing() then self.dialog:Finish() return true end
        if not onPick then -- just telling you something
            Sound("shop_select"); self:Hide()
            local after = self.after; self.after = nil
            if after then after() end
            return true
        end
        if btn == "UP" or btn == "DOWN" then choice = 3 - choice; Mark(); Sound("shop_move")
        elseif btn == "A" then Sound("shop_select"); Pick(choice == 1)
        elseif btn == "B" then Sound("shop_back"); Pick(false) end
        return true
    end
    Click(box, SW - 60, 50, 50, 11, function() choice = 1; Mark(); y:Input("A") end, box:GetFrameLevel() + 1)
    Click(box, SW - 60, 61, 50, 11, function() choice = 2; Mark(); y:Input("A") end, box:GetFrameLevel() + 1)
    y:EnableMouse(true)
    y:SetScript("OnMouseUp", function() if not onPick then y:Input("A") end end)
    y:Hide()
    return y
end

-- a quick wipe between screens, like a Game Boy changing scenes
-- Screen changes, by what's happening:
--   "sweep" / "back": opening the shop or Settings and moving between menus (a bar
--                     sweeps across: left to right going in, right to left coming back)
--   "rabbit":         going into the shop and coming out: the Magical Menagerie's sign. Its
--                     rings fly in one after another like a tunnel and nest together, the
--                     rabbit fills the middle for a moment (the whole sign), then the rings
--                     fly back out the same way
--   "diag" / "diagback": crossing between Settings and the shop (My Style's CUSTOMIZE into
--                     STYLE and back): a stair-stepped diagonal edge wipes from top left
--                     to bottom right, and back the other way
-- With motion off, any of them is a quick fade. The new screen arrives at the darkest point.
local trF
local function TrFrame()
    if trF then return trF end
    local lcd = pawboy.lcd
    trF = CreateFrame("Frame", nil, lcd)
    trF:SetAllPoints(lcd)
    trF:SetFrameLevel(pawboy.grid:GetFrameLevel() + 40)
    if trF.SetClipsChildren then trF:SetClipsChildren(true) end
    local function Solid(layer) local t = trF:CreateTexture(nil, layer or "OVERLAY"); t:SetColorTexture(DK[1], DK[2], DK[3], 1); t:Hide(); return t end
    trF.bar = Solid()
    trF.fade = Solid()
    -- the sign's rings, outermost first (its dark outside, the light band, the dark ring,
    -- the light gap round the rabbit); each is drawn over the ones outside it
    trF.rings = {}
    for i = 1, 4 do
        local t = trF:CreateTexture(nil, "OVERLAY", nil, i - 4); t:SetTexture(MEDIA .. "pb_iris_ring" .. i); t:Hide()
        trF.rings[i] = t
    end
    trF.disc = trF:CreateTexture(nil, "OVERLAY", nil, 1); trF.disc:SetTexture(MEDIA .. "pb_iris_rabbit_disc"); trF.disc:Hide()
    trF.sides = { Solid(), Solid(), Solid(), Solid() }
    for _, t in ipairs(trF.sides) do t:SetDrawLayer("OVERLAY", -5) end -- (under the rings flying in)
    trF.blocks = {}
    trF:Hide()
    return trF
end
local function HideAll(f)
    f.bar:Hide(); f.fade:Hide(); f.disc:Hide()
    for _, t in ipairs(f.rings) do t:Hide() end
    for _, t in ipairs(f.sides) do t:Hide() end
    for _, b in ipairs(f.blocks) do b:Hide() end
end
local function TrBox(t, f, x, y, w, h)
    t:ClearAllPoints(); t:SetPoint("TOPLEFT", f, "TOPLEFT", x, -y); t:SetSize(math.max(w, 0.01), math.max(h, 0.01)); t:Show()
end
local function Wipe(fn, kind)
    if not pawboy or not pawboy.lcd then fn() return end
    local f = TrFrame()
    local W, H = pawboy.lcd:GetWidth() or SW, pawboy.lcd:GetHeight() or SH
    kind = Motion() and (kind or "sweep") or "fade"
    local IN, HOLD, OUT = 0.16, 0, 0.16
    if kind == "rabbit" then IN, HOLD, OUT = 0.52, 0.36, 0.64
    elseif kind == "diag" or kind == "diagback" then IN, HOLD, OUT = 0.22, 0.03, 0.22
    elseif kind == "fade" then IN, HOLD, OUT = 0.1, 0.02, 0.12 end
    local t0, swapped = GetTime(), false
    HideAll(f); f:Show()
    f:SetScript("OnUpdate", function(self)
        local t = GetTime() - t0
        local closing = t < IN
        if not swapped and t >= IN then swapped = true; fn() end
        local p -- how covered the screen is, 0 to 1
        if closing then p = t / IN
        elseif t < IN + HOLD then p = 1
        else p = 1 - (t - IN - HOLD) / OUT end
        if t >= IN + HOLD + OUT then HideAll(self); self:Hide(); self:SetScript("OnUpdate", nil) return end
        p = math.max(0, math.min(1, p))
        if kind == "fade" then
            self.fade:SetAlpha(p); TrBox(self.fade, self, 0, 0, W, H)
        elseif kind == "sweep" or kind == "back" then
            -- the bar comes in from one side and leaves by the other
            local fwd = kind == "sweep"
            local w = W * p
            local x
            if closing then x = fwd and 0 or (W - w) else x = fwd and (W - w) or 0 end
            if w <= 0.01 then self.bar:Hide() else TrBox(self.bar, self, x, 0, w, H) end
        elseif kind == "rabbit" then
            -- a tunnel: each ring starts just past the screen's corners and flies in to its
            -- place in the sign, each a beat after the one outside it; the rabbit fades in to
            -- fill the middle, stays a moment, fades, and the rings fly back out, outermost
            -- first (so the screen opens up behind them)
            local function Smooth(v) v = math.max(0, math.min(1, v)); return v * v * (3 - 2 * v) end
            local INNER = { 0.904, 0.801, 0.734, 0.666 } -- (each ring's inside, across the sign: R_BAND, R_RING, R_GAP, R_DISC)
            local FLY, BEAT = 0.3, 0.07
            local diag = math.sqrt(W * W + H * H)
            local small = math.min(W, H) * 0.92
            local function RingAt(i)
                local big = diag / INNER[i] * 1.05
                local f
                if t < IN + HOLD then f = Smooth((t - (i - 1) * BEAT) / FLY)
                else f = 1 - Smooth((t - IN - HOLD - 0.1 - (i - 1) * BEAT) / FLY) end
                return big + (small - big) * f
            end
            for i, tex in ipairs(self.rings) do
                local size = RingAt(i)
                TrBox(tex, self, W / 2 - size / 2, H / 2 - size / 2, size, size)
                if i == 1 then -- (past the outer ring's square: dark too)
                    local x0, y0 = W / 2 - size / 2, H / 2 - size / 2
                    TrBox(self.sides[1], self, 0, 0, W, math.max(0, y0))
                    TrBox(self.sides[2], self, 0, y0 + size, W, math.max(0, H - y0 - size))
                    TrBox(self.sides[3], self, 0, y0, math.max(0, x0), size)
                    TrBox(self.sides[4], self, x0 + size, y0, math.max(0, W - x0 - size), size)
                end
            end
            local rabbit
            if t < IN then rabbit = Smooth((t - (IN - 0.14)) / 0.14)
            elseif t < IN + HOLD then rabbit = 1
            else rabbit = 1 - Smooth((t - IN - HOLD) / 0.12) end
            if rabbit > 0 then
                local d = small * 0.666 + 1
                TrBox(self.disc, self, W / 2 - d / 2, H / 2 - d / 2, d, d)
                self.disc:SetAlpha(rabbit)
            else self.disc:Hide() end
        elseif kind == "diag" or kind == "diagback" then
            -- strips 6 high; each one covered up to where the diagonal crosses it, so the edge
            -- steps down like pixels
            local R = 6
            local n = math.ceil(H / R)
            local span = W + H
            for r = 1, n do
                local st = self.blocks[r]
                if not st then st = self:CreateTexture(nil, "OVERLAY"); st:SetColorTexture(DK[1], DK[2], DK[3], 1); self.blocks[r] = st end
                local y = (r - 1) * R
                local yc = y + R / 2
                if kind == "diagback" then yc = H - yc end -- (from the bottom right)
                local x0, x1
                if closing then x0, x1 = 0, p * span - yc           -- (covered up to the edge)
                else x0, x1 = (1 - p) * span - yc, W end            -- (uncovered up to the edge)
                if t >= IN and t < IN + HOLD then x0, x1 = 0, W end
                x0, x1 = math.max(0, math.min(W, x0)), math.max(0, math.min(W, x1))
                if kind == "diagback" then x0, x1 = W - x1, W - x0 end
                if x1 - x0 < 0.5 then st:Hide() else TrBox(st, self, x0, y, x1 - x0, math.min(R, H - y)) end
            end
            for k = n + 1, #self.blocks do self.blocks[k]:Hide() end
        end
    end)
end
NS.pawboyTransition = function(kind, fn) Wipe(fn, kind) end

---------------------------------------------------------------------------
-- Music. While Pawboy is out, the game's own music steps aside (you're focused on the
-- little screen) and Pawboy plays its own song, quietly in the background; the shop has
-- its own music (a short intro, then a loop), and leaving it brings Pawboy's song back.
-- Putting Pawboy away hands the music back to the game. While Pawboy is sliding up and
-- booting, it's quiet; the song starts once the screen is on. With MUSIC off: quiet while
-- Pawboy is out, or, with GAME MUSIC on, the game's own music carries on. When your
-- companion is sad (its needs not met), its song turns sad too, and back again once
-- you've cheered it up.
--
-- Pawboy's songs are its own, not the game's music: they play as sound effects, so they
-- still play with the game's music switched off, and Pawboy's VOLUME (1-5) picks how loud.
-- (Addons can't set one sound's volume, so each song comes at five levels: _v1, _v2, _v3,
-- the original as 4, _v5.) The game's music is kept quiet with a silent track on the music
-- channel, the way the game's own music fades out for any addon track.
---------------------------------------------------------------------------
local music = { shop = false, token = 0, out = false, playing = nil, on = false, handle = nil, vol = nil }
local HUSH = MEDIA .. "pb_music_hush.ogg"
local SONG_LEN = { home = 23.496, sad = 14.585, shop = 17.310, shop_intro = 4.073 }
local function Vol()
    local v = tonumber(W.Set("musicVol")) or 4
    return math.max(1, math.min(5, math.floor(v + 0.5)))
end
local function SongFile(song, vol)
    return MEDIA .. "pb_music_" .. song .. (vol == 4 and "" or ("_v" .. vol)) .. ".ogg"
end
-- is the companion that's out sad? (only with companion care on)
local function Sad()
    local C, CARE = NS.companions, NS.care
    local n = C and C.Current()
    local c = n and C.Get(n)
    if not c or not CARE or not CARE.Mood or (NS.careOn and not NS.careOn()) then return false end
    if CARE.Pace and CARE.Pace() == "off" then return false end
    local ok, m = pcall(CARE.Mood, c)
    return ok and (m == "sad" or m == "verysad")
end
-- the game's music: hushed (a silent track) or handed back
local hushed = false
local function Hush(on)
    if on == hushed then return end
    hushed = on
    if on then if PlayMusic then pcall(PlayMusic, HUSH) end
    elseif StopMusic then pcall(StopMusic) end
end
local function StopSong(fade)
    music.token = music.token + 1
    if music.handle and StopSound then pcall(StopSound, music.handle, fade or 400) end
    music.handle, music.playing = nil, nil
end
-- a song on Pawboy's own channel, looping; then (for the shop) the next part
local inLoop = false -- (a timer that answers at once, as in tests, mustn't loop forever)
local function Loop(song, then_song)
    if inLoop then return end
    inLoop = true
    local my = music.token
    local vol = Vol()
    music.vol = vol
    local ok, will, handle = pcall(PlaySoundFile, SongFile(song, vol), "SFX")
    music.handle = (ok and will) and handle or nil
    C_Timer.After(SONG_LEN[song] or 20, function()
        if music.token ~= my then return end
        Loop(then_song or song)
    end)
    inLoop = false
end
local function Play(what, song, then_song)
    if music.playing == what and music.vol == Vol() then return end
    StopSong(150)
    if not PlaySoundFile then return end
    music.playing = what
    Loop(song, then_song)
end
-- what should be playing, outside the shop
local function Apply()
    if not music.out then StopSong(); Hush(false) return end
    if W.Set("music") then
        Hush(true)
        if not music.on then return end -- (quiet while it boots)
        if music.shop then Play("shop", "shop_intro", "shop")
        elseif Sad() then Play("sad", "sad") else Play("home", "home") end
    else
        StopSong()
        Hush(W.Set("hush") and true or false)
    end
end
local function MusicStart()
    if music.shop then return end
    music.shop = true
    Apply()
end
local function MusicStop()
    if not music.shop then return end
    music.shop = false
    Apply() -- Pawboy's song again (or quiet, or the game's music)
end
hooks.pawboyShown = (function(prev)
    return function(on)
        if prev then pcall(prev, on) end
        music.out = on and true or false
        if not on then music.on = false; music.shop = false end
        Apply()
    end
end)(hooks.pawboyShown)
-- the screen is on (after the boot, or after switching on): Pawboy's song
hooks.pawboyScreenOn = (function(prev)
    return function()
        if prev then pcall(prev) end
        music.on = true
        Apply()
    end
end)(hooks.pawboyScreenOn)
-- its mood can change while you're looking: the song follows (checked every few seconds)
C_Timer.NewTicker(4, function()
    if music.out and music.on and not music.shop then pcall(Apply) end
end)
NS.pawboyMusic = { Apply = Apply, Vol = Vol } -- (the tests switch the music through this)

---------------------------------------------------------------------------
NS.pawboyScreens = {}
local S = NS.pawboyScreens
local styleFrom -- (STYLE opened from My Style: where its back goes)
local SHOP_FAMILY = { shop = true, style = true, pawboys = true, straps = true, charms = true, charmpick = true, treats = true, toys = true }
local function Go(name, ...)
    local args = { ... }
    -- (going back, args[1] is true: the sweep runs the other way)
    Wipe(function() pawboy.OpenScreen(name, unpack(args)) end, args[1] == true and "back" or "sweep")
end
-- (crossing between Settings and the shop: the diagonal wipe)
local function GoAcross(name, back, ...)
    local args = { ... }
    Wipe(function() pawboy.OpenScreen(name, unpack(args)) end, back and "diagback" or "diag")
end
local function Leave()
    MusicStop()
    Wipe(function() pawboy.CloseScreen() end, "rabbit")
end
local function Upper(s) return (s or ""):upper() end

-- what Breanni says when you buy things (a few ways each; the box wraps them, in capitals).
-- {item} the thing, {price} its cost, {n} how many, {pet} your companion
local SHOPTALK = {
    short = { "So close! Just {price} more CareCoins.", "Almost! {price} more CareCoins to go.",
              "{price} coins short! Care for your pet and come back!" },
    ask = { "The {item}? That's {price} CareCoins!", "Ooh, the {item}! It's {price} coins.",
            "Good eye! That's {price} CareCoins." },
    design = { "It's all yours! Want to wear it now?", "What a beauty! Put it on now?" },
    strap = { "Lovely! Want to clip it on now?", "So pretty! Put it on now?" },
    charm = { "So cute! Want to hang it on now?", "Adorable! Hang it on now?" },
    toy = { "{pet} will love it! It's in your toy box.", "Playtime! I popped it in your toy box.",
            "Fun, fun! It's waiting in your toy box." },
    treats = { "Here you go: {item} x{n}! All in your bag.", "{item} x{n}! Someone's getting spoiled!",
               "All bagged up: {item} x{n}. Enjoy!" },
    treat = { "One {item}, coming right up!", "Here you go! {pet} will love it.", "A little something for a good pet!" },
    toyOwned = { "You've got that one! It's in your toy box.", "That one's already in your toy box!" },
    free = { "Those are free, friend! Your bag always has some.", "No charge! There's always some in your bag." },
    full = { "Your bag's full of those! Share a few first.", "All stocked up! Share some with {pet} first." },
}
local function ShopTalk(key, vars)
    local t = SHOPTALK[key]
    local line = t[math.random(#t)]
    local pet = NS.companions and NS.companions.Current and NS.companions.Current()
    vars = vars or {}
    line = line:gsub("{(%a+)}", function(k)
        if k == "pet" then return pet or "your little one" end
        return tostring(vars[k] or "")
    end)
    return { Upper(line) }
end

---------------------------------------------------------------------------
-- The shop front: the cat behind the counter and a menu
---------------------------------------------------------------------------
S.shop = {}
-- her faces (Pawnder_ShopArt: keeper_<name>)
local KEEPER_FACES = { "idle", "talk2", "talk3", "talk4", "blink2", "blink3",
    "yawn1", "yawn2", "yawn3", "yawn4", "yawn5", "yawn6" }
do
    local sc = S.shop
    local MENU = { { "STYLE", "style" }, { "TREATS", "treats" }, { "TOYS", "toys" }, { "BYE", nil } }
    local sel, frame, dialog, cur, keeper, blinkT, talkOn = 1, nil, nil, nil, {}, 0, false
    local face, faceUntil = "idle", 0 -- her look when she isn't talking: idle or one of her faces
    local back
    function sc.Build(f, pb)
        pawboy, frame = pb, f
        Rect(f, 0, 0, SW, SH, TH.front.bg, 1, "BACKGROUND", -1)
        -- the stable fills the screen's width; the counter is cut out of it as its own
        -- layer, and the shopkeeper is drawn over it with her hands on its top edge
        -- (all in the picture's own pixels: 1254 square, the counter's top edge at 872)
        -- zoomed in so she fills the left of the screen: the picture is 1.45 screens wide,
        -- the counter's top edge sits at y 86, and she stands at x 54
        local k = 1.45 * SW / 1254
        local EDGE = 872
        local oy = 86 - EDGE * k -- (the counter's edge at y 86, clear of the talk box)
        local ox = math.min(0, math.max(SW - 1254 * k, 54 - 500 * k))
        Img(f, "stable", ox, oy, 1254 * k, 1254 * k, "BACKGROUND", 1)
        -- the two torches flicker
        sc.glows = {}
        for i, at in ipairs({ { 510, 317 }, { 1222, 303 } }) do
            local glow = f:CreateTexture(nil, "ARTWORK", nil, 2)
            glow:SetTexture(MEDIA .. "shop_glow"); pcall(glow.SetBlendMode, glow, "ADD")
            local r = 150 * k
            Pos(glow, f, ox + at[1] * k - r, oy + at[2] * k - r, r * 2, r * 2)
            sc.glows[i] = glow
        end
        -- the shopkeeper, leaning on the counter with her arms folded on its top edge.
        -- Every frame is the whole of her (277 x 248) on the same body: talking changes only
        -- her mouth, blinking only her eyes; "blink" frames are laid over the others.
        Img(f, "counter", ox, oy + EDGE * k, 1254 * k, (1254 - EDGE) * k, "ARTWORK", 1)
        local ks = 0.35 -- her size on the screen
        local cw, ch = 277 * ks, 248 * ks
        local cx, cy = 3, oy + EDGE * k + 1.7 - 246 * ks -- arms just over the edge
        -- she's a gnome: when she walks up she's behind the counter, so she's drawn in a
        -- frame that ends just below its top edge (her folded arms still lie over it)
        local edgeY = oy + EDGE * k
        local kclip = CreateFrame("Frame", nil, f)
        kclip:SetPoint("TOPLEFT", f, "TOPLEFT", -8, 0); kclip:SetSize(SW + 16, edgeY + 2.6)
        if kclip.SetClipsChildren then kclip:SetClipsChildren(true) end
        for _, key in ipairs(KEEPER_FACES) do
            keeper[key] = Img(kclip, "keeper_" .. key, cx, cy, cw, ch, "ARTWORK", (key == "blink2" or key == "blink3") and 4 or 3)
            Pos(keeper[key], f, cx, cy, cw, ch)
        end
        -- side on, walking up: only the top of her head and her eyes over the counter
        local sideH = 92.4
        local sideW = sideH * 178 / 256
        local side = Img(kclip, "keeper_side", 0, 0, sideW, sideH, "ARTWORK", 3)
        side:Hide()
        -- her front head's top, in a frame: 5 of 228 rows down
        local headTop = cy + ch * 5 / 228
        local sideY = edgeY - 30 -- (the side picture's top: hair and eyes above the counter)
        sc.enterGeo = { side = side, sideW = sideW, sideH = sideH, sideY = sideY,
                        fromX = -sideW - 6, toX = cx + cw * 0.5 - sideW * 0.5,
                        low = sideY - headTop } -- (how far down she starts when she turns to face you)
        -- Chicken, her cat, asleep on the counter at the right, curled up in front of the
        -- menu (he's small and hides nothing that matters): he breathes slowly, his
        -- back rising and falling, and now and then lifts his head for a big yawn
        local catW = 66 * 277 / 257          -- his picture has a little room above for the yawn
        local catH = catW * 154 / 277
        -- resting on the counter's top edge, like her hands (the edge is at y 86)
        local catX, catBottom = 150 - 66 / 2, oy + (EDGE + 20) * k
        local catF = CreateFrame("Frame", nil, f)
        catF:SetAllPoints(f); catF:SetFrameLevel(f:GetFrameLevel() + 5) -- (over the menu, under her words)
        local chicken = { rest = Img(catF, "chicken_rest", catX, catBottom - catH, catW, catH, "ARTWORK", 2),
                          yawn = Img(catF, "chicken_yawn", catX, catBottom - catH, catW, catH, "ARTWORK", 2) }
        chicken.yawn:Hide()
        local catYawnAt = GetTime() + 20 + math.random() * 25
        local function Chicken(now)
            local yawning = Motion() and now >= catYawnAt and now < catYawnAt + 1.5
            if Motion() and now >= catYawnAt + 1.5 then catYawnAt = now + 25 + math.random() * 35 end
            chicken.rest:SetShown(not yawning); chicken.yawn:SetShown(yawning)
            -- a slow breath: in a little quicker than out, with a short rest at the bottom
            local b = 0
            if Motion() and not yawning then
                local p = (now % 4.2) / 4.2
                b = p < 0.4 and (1 - math.cos(p / 0.4 * math.pi)) / 2
                    or p < 0.85 and (1 + math.cos((p - 0.4) / 0.45 * math.pi)) / 2 or 0
            end
            local h = catH * (1 + 0.06 * b)  -- his back rises about two pixels
            local w = catW * (1 + 0.015 * b) -- and swells a touch
            Pos(chicken.rest, f, catX - (w - catW) / 2, catBottom - h, w, h)
        end
        -- little effects around her head (music notes, "?", a thought bubble...): they pop,
        -- drift and fade. From the effects sheet (Media/shop_fx).
        local fxPool, fxLive = {}, {}
        local function Fx(key, x, y, size, dx, dy, dur, delay)
            local t = table.remove(fxPool) or f:CreateTexture(nil, "ARTWORK", nil, 5)
            local a = SetArt(t, key)
            if not a then return end
            t:Hide()
            fxLive[#fxLive + 1] = { tex = t, t0 = GetTime() + (delay or 0), dur = dur or 1.4, x = x, y = y, dx = dx or 0, dy = dy or -10,
                                    w = size, h = size * a[7] / a[6] }
        end
        local function ClearFx()
            for _, e in ipairs(fxLive) do e.tex:Hide(); fxPool[#fxPool + 1] = e.tex end
            wipe(fxLive)
        end
        sc.ClearFx = ClearFx
        local function UpdateFx(now)
            for i = #fxLive, 1, -1 do
                local e = fxLive[i]
                local p = (now - e.t0) / e.dur
                if p >= 1 then e.tex:Hide(); fxPool[#fxPool + 1] = e.tex; table.remove(fxLive, i)
                elseif p >= 0 then
                    local pop = 0.6 + 0.4 * math.min(1, p * 6)
                    local w, h = e.w * pop, e.h * pop
                    Pos(e.tex, f, e.x + e.dx * p - w / 2, e.y + e.dy * p - h / 2, w, h)
                    e.tex:SetAlpha(p < 0.12 and p / 0.12 or (p > 0.7 and (1 - p) / 0.3 or 1))
                    e.tex:Show()
                end
            end
        end
        -- where her head is (for the effects): beside it, up and to the right
        local hx, hy = cx + cw * 0.72, cy + ch * 0.22
        -- every once in a while, while nobody's talking, she yawns
        local IDLES = {
            -- a yawn
            yawn = { seq = { { "yawn1", 0.5 }, { "yawn2", 0.6 }, { "yawn3", 0.7 }, { "yawn4", 0.9 }, { "yawn5", 1.1 }, { "yawn6", 1.4 } }, fx = function()
                for i = 0, 1 do Fx("fx_z", hx + i * 5, hy + 2 - i * 3, 11 + i * 3, 8, -16, 1.4, 3.8 + i * 0.6) end
            end },
        }
        for _, def in pairs(IDLES) do
            if def.seq then def.dur = 0; for _, st in ipairs(def.seq) do def.dur = def.dur + st[2] end end
        end
        local nextIdle, lastIdle = GetTime() + 20 + math.random() * 25, nil
        sc.lastInput = GetTime()
        function sc.StopIdle()
            if face == "closed" or IDLES[sc.idle or ""] then face = "idle" end
            sc.idle, sc.seq = nil, nil
            ClearFx()
            nextIdle = GetTime() + 35 + math.random() * 45
        end
        -- and when you've been quiet a while, she chats (a symbol from the effects sheet
        -- pops up by her head)
        local function Notes() for i = 0, 2 do Fx(i == 1 and "fx_note2" or "fx_note1", hx + i * 3, hy + 4, 14, 6 + i * 3, -20, 1.6, 0.2 + i * 0.8) end end
        local CHAT = {
            { { "HMM HMM HMMM...", "LA LA LAAA..." }, Notes },
            { { "DID YOU KNOW SOME", "DALARAN CATS CAN", "SMELL MANA?" }, "fx_bulb" },
            { { "THE KIRIN TOR SAY", "NO PETS IN THE", "LIBRARY. HA!" }, "fx_exclaim" },
            { { "EVERY CRITTER", "DESERVES A TREAT!" }, "fx_sparkle" },
            { { "CHICKEN! YOU'RE", "SNORING AGAIN!" }, "fx_exclaim" },
            { { "I HEAR THE BEST", "TOYS COME FROM", "GADGETZAN..." }, "fx_question" },
            { { "TAKE YOUR TIME!", "I'M NOT GOING", "ANYWHERE!" }, "fx_sparkle" },
            { { "DALARAN'S LOVELY", "THIS TIME OF YEAR,", "ISN'T IT?" }, "fx_bubble" },
            { { "NOW WHERE DID I PUT", "THAT BAG OF", "KIBBLE BONES?" }, "fx_question" },
            { { "A HAPPY PET IS A", "HAPPY ADVENTURER!" }, "fx_burst" },
        }
        local lastChat
        local function Chat(now)
            local i
            repeat i = math.random(#CHAT) until i ~= lastChat or #CHAT < 2
            lastChat = i
            local c = CHAT[i]
            sc.idle = "chat"
            dialog:Say(c[1])
            if type(c[2]) == "function" then c[2]()
            elseif c[2] then Fx(c[2], hx + 2, hy - 2, 16, 1, -8, 2.2, 0.3) end
        end
        local function Idle(now, talking)
            if not Motion() or talking or face ~= "idle" or now < nextIdle or dialog:IsShown() and dialog:Typing() then return end
            if dialog.doneAt and now - dialog.doneAt < 6 then return end -- (give her last line time to be read)
            -- a chat needs you to have been quiet for a bit; otherwise (or now and then) a yawn
            local quiet = now - (sc.lastInput or now) > 15
            if quiet and math.random() < 0.6 then
                Chat(now)
                nextIdle = now + 30 + math.random() * 30
                return
            end
            local def = IDLES.yawn
            lastIdle, sc.idle = "yawn", "yawn"
            sc.seq, sc.seqStart = def.seq, now
            face, faceUntil = def.face or "idle", now + def.dur
            if def.fx then def.fx() end
            nextIdle = now + def.dur + 35 + math.random() * 45 -- next one: 35 to 80 seconds later
        end
        local top = CreateFrame("Frame", nil, f)
        top:SetAllPoints(f); top:SetFrameLevel(f:GetFrameLevel() + 3)
        -- the menu, written on a sheet of parchment (high enough that Chicken shows on the
        -- counter under it), with your CareCoins on a paw badge tucked onto its top edge
        Img(top, "shop_menu", SW - 84, 16, 82, 54, "ARTWORK", 1)
        for i, m in ipairs(MENU) do
            Text(top, SW - 66, 24.5 + (i - 1) * 10, m[1], INK)
            Click(top, SW - 82, 23 + (i - 1) * 10, 76, 10, function() sel = i; sc.Mark(); sc.Input("A") end, top:GetFrameLevel() + 1)
        end
        Img(top, "shop_badge", SW - 80, 1, 79, 21, "ARTWORK", 3)
        sc.coins = Text(top, 0, 8, "", INK)
        cur = Cursor(top, TH.front.acc)
        dialog = Dialog(f)
        sc.dialog = dialog
        dialog.talker = function(on) talkOn = on end
        f:SetScript("OnUpdate", function()
            local now = GetTime()
            local talking = talkOn and Motion()
            local frameN = math.floor(now / 0.18) % 2
            if (face ~= "idle" or sc.seq) and now > faceUntil and not talking then face = "idle"; sc.idle = nil; sc.seq = nil end
            Idle(now, talking)
            -- a run of frames: which one is up now
            if sc.seq and not talking then
                local t = now - sc.seqStart
                for _, st in ipairs(sc.seq) do
                    if t < st[2] then face = st[1] break end
                    t = t - st[2]
                end
            end
            local look = talking and (frameN == 0 and "talk2" or "talk3") or face
            local eyesClosed = look == "closed"
            local halfLid = look == "blink3" -- her knowing look: resting face, eyes half shut
            if halfLid then look = "idle" end
            if eyesClosed then look = "idle" end
            for key, t in pairs(keeper) do if key ~= "blink2" and key ~= "blink3" then t:SetShown(key == look) end end
            -- blink now and then (only the eyes change); "closed" keeps them shut (humming, dozing)
            if now > blinkT + 4 then blinkT = now + math.random() * 2 end
            -- a blink: half shut, shut, half shut (her resting face is the blink's open frame,
            -- so only the eyelids move)
            local bt = (look == "idle" and Motion()) and (now - blinkT) or -1
            local shut = eyesClosed or (bt >= 0.05 and bt < 0.13)
            keeper.blink2:SetShown(shut)
            keeper.blink3:SetShown(not shut and (halfLid or bt >= 0 and bt < 0.18))
            -- breathing: she rises and settles slowly, her hands staying on the counter
            -- (every face stretches a touch taller from the bottom up)
            local b = Motion() and math.sin(now * TAU / 3.8) or 0
            local h2 = ch * (1 + 0.008 * b)
            -- walking up to the counter (a fresh visit): side on behind it, bobbing as she
            -- walks; then she turns to you and comes up to lean on it, and says hello
            local rise, away = 0, false
            local g = sc.enterGeo
            if sc.enter then
                local t = now - sc.enter
                local IN, WALK, TURN, RISE = 0.15, 0.95, 0.12, 0.42
                if t < IN then
                    away = true; g.side:Hide()
                elseif t < IN + WALK then
                    away = true
                    local p = (t - IN) / WALK
                    local e = 1 - (1 - p) * (1 - p) -- (slowing as she arrives)
                    local x = g.fromX + (g.toX - g.fromX) * e
                    local bob = math.abs(math.sin(p * math.pi * 4)) * 2.5 * (1 - p * 0.5)
                    g.side:Show(); Pos(g.side, f, x, g.sideY - bob, g.sideW, g.sideH)
                elseif t < IN + WALK + TURN then
                    g.side:Hide(); rise = g.low
                elseif t < IN + WALK + TURN + RISE then
                    g.side:Hide()
                    local p = (t - IN - WALK - TURN) / RISE
                    local e = 1 + 2.2 * (p - 1) ^ 3 + 1.2 * (p - 1) ^ 2 -- (up, a touch past, and settles)
                    rise = g.low * (1 - e)
                else
                    g.side:Hide(); sc.enter = nil
                    if sc.Greet then sc.Greet() end
                end
            end
            for _, t in pairs(keeper) do Pos(t, f, cx, cy + ch - h2 + rise, cw, h2) end
            if away then for _, t in pairs(keeper) do t:Hide() end end
            UpdateFx(now)
            Chicken(now)
            for i, g in ipairs(sc.glows) do
                g:SetAlpha(Motion() and (0.55 + 0.2 * math.sin(now * (2.6 + i * 0.7)) + 0.1 * math.sin(now * (7.1 + i * 1.3))) or 0.65)
            end
        end)
    end
    function sc.Mark()
        cur:At(SW - 75, 24.5 + (sel - 1) * 10)
        local n = W.Fmt(W.Coins())
        sc.coins:SetText(n)
        Pos(sc.coins, frame, SW - 8 - #n * 8, 8) -- right-aligned on the badge's scroll
    end
    local function Look(name, secs)
        if sc.StopIdle then sc.StopIdle() end
        face, faceUntil = name, GetTime() + (secs or 3)
    end
    -- Breanni runs the Magical Menagerie in Dalaran: friendly, chatty, loves every critter
    local HELLO = {
        { "WELCOME TO THE", "MAGICAL MENAGERIE!", "WHAT'LL IT BE?" },
        { "HELLO, FRIEND!", "FRESH FROM DALARAN:", "TREATS, TOYS & MORE!" },
        { "OH, A VISITOR!", "COME IN, COME IN!", "HAVE A LOOK AROUND!" },
        { "PERFECT TIMING! I", "JUST GOT NEW STOCK", "IN FROM DALARAN!" },
        { "HI THERE! HOW'S", "YOUR LITTLE ONE", "DOING TODAY?" },
    }
    local THANKS = {
        { "GOOD CHOICE!", "ANYTHING ELSE?" },
        { "OH, THEY'LL LOVE", "THAT ONE!", "ANYTHING ELSE?" },
        { "A FINE PICK!", "WHAT ELSE CAN I", "DO FOR YOU?" },
    }
    local LOOKING = {
        { "JUST LOOKING?", "TAKE YOUR TIME!" },
        { "NO RUSH! BROWSING", "IS ALWAYS FREE!" },
        { "SEE ANYTHING YOU", "LIKE? JUST HOLLER!" },
    }
    local BYE = {
        { "COME BACK SOON!" },
        { "SAFE TRAVELS,", "FRIEND!" },
        { "BYE NOW! GIVE YOUR", "PET A HUG FROM ME!" },
        { "DON'T BE A STRANGER", "TO THE MENAGERIE!" },
    }
    local function Pick(t) return t[math.random(#t)] end
    function sc.Open(again)
        -- a fresh visit: her idle moments and chatter wait a while again
        sc.lastInput = GetTime()
        if sc.StopIdle then sc.StopIdle() end
        sel = again and sel or 1
        sc.Mark()
        MusicStart()
        if not again then
            Sound("shop_enter")
            sc.bought, sc.boughtSeen = 0, 0
            face = "idle"
            -- she walks up to the counter, comes up to lean on it, and then says hello
            -- (with motion off she's already there, and says hello after a moment)
            dialog:Hide()
            sc.visit = (sc.visit or 0) + 1
            local visit = sc.visit
            function sc.Greet()
                sc.Greet = nil
                if sc.visit ~= visit or not (pawboy and pawboy.screen and pawboy.screen.name == "shop") then return end
                sc.lastInput = GetTime()
                dialog:Say(Pick(HELLO))
            end
            if Motion() then sc.enter = GetTime()
            else sc.enter = nil; C_Timer.After(0.9, function() if sc.Greet then sc.Greet() end end) end
        elseif (sc.bought or 0) > (sc.boughtSeen or 0) then
            -- back from buying something
            sc.boughtSeen = sc.bought
            dialog:Say(Pick(THANKS), function() Look("talk4", 2.5) end)
        else
            dialog:Say(Pick(LOOKING), function() Look("blink3", 2.5) end)
        end
    end
    function sc.Refresh() sc.Mark() end
    function sc.Input(btn)
        sc.lastInput = GetTime()
        if sc.idle and sc.StopIdle then sc.StopIdle() end
        if btn == "UP" or btn == "DOWN" then
            sel = (sel - 1 + (btn == "UP" and -1 or 1)) % #MENU + 1
            sc.Mark(); Sound("shop_move")
        elseif btn == "A" then
            local to = MENU[sel][2]
            if dialog:Typing() and not to then dialog:Finish() end
            if to then Sound("shop_select"); Go(to)
            else
                Sound("shop_leave")
                -- she finishes her goodbye, then the shop closes
                dialog:Say(Pick(BYE), function()
                    Look("talk4", 2)
                    C_Timer.After(0.9, function() if pawboy.screen == sc then Leave() end end)
                end)
            end
        elseif btn == "B" then
            Sound("shop_leave"); Leave()
        end
    end
    function sc.Close() talkOn = false; sc.visit = (sc.visit or 0) + 1; sc.enter = nil; sc.Greet = nil; if sc.StopIdle then sc.StopIdle() end end
end
-- every purchase counts toward her "good choice!" when you come back to the front
local function Bought() S.shop.bought = (S.shop.bought or 0) + 1 end

---------------------------------------------------------------------------
-- Pawboys: browse the cases, try one on, buy it and wear it
---------------------------------------------------------------------------
do
    local sc = { }
    S.pawboys = sc
    local th = TH.pawboys
    local list, idx, f, hdr, strip, yn = {}, 1, nil, nil, nil, nil
    local big, left, right, tag, tagText, price, priceCoin, check, pos
    local trying = false -- (d-pad up: this design on your Pawboy for a look)
    local function StopTrying()
        if not trying then return end
        trying = false
        if pawboy and pawboy.ApplyDesign then pawboy.ApplyDesign(W.Wearing()) end
    end
    function sc.Build(frame, pb)
        pawboy, f = pb, frame
        Rect(f, 0, 0, SW, SH, th.bg, 1, "BACKGROUND", -1)
        hdr = Header(f, th, "tile_pawboy")
        Rect(f, 0, 14, SW, 1, th.acc, 1, "ARTWORK")
        pos = Text(f, SW - 44, 18, "", th.acc)
        left = f:CreateTexture(nil, "ARTWORK"); right = f:CreateTexture(nil, "ARTWORK")
        big = f:CreateTexture(nil, "ARTWORK", nil, 2)
        Img(f, "arrow_left", MX - 46, 51, 7, 10, "OVERLAY"); Img(f, "arrow_right", MX + 39, 51, 7, 10, "OVERLAY")
        Click(f, MX - 52, 40, 20, 30, function() sc.Input("LEFT") end)
        Click(f, MX + 32, 40, 20, 30, function() sc.Input("RIGHT") end)
        Click(f, MX - 30, 22, 60, 70, function() sc.Input("A") end)
        tag = Box(f, MX - 30, 96, 60, 14, th.acc, DK, 2, "ARTWORK")
        tagText = Text(f, 0, 100, "", WHITE)
        priceCoin = Img(f, "coin_s", 0, 115, 8, 8, "OVERLAY")
        check = Img(f, "btn_check", 0, 114, 10, 10, "OVERLAY")
        price = Text(f, 0, 116, "")
        strip = Strip(f, th.acc)
        yn = YesNo(f, th)
    end
    local function Build()
        wipe(list)
        for _, d in ipairs(W.DESIGNS) do list[#list + 1] = d end
    end
    local function Show()
        local w = W.Wallet()
        local d = list[idx]
        local n = #list
        hdr:Set(trying and "TRYING ON" or "PAWBOYS")
        pos:SetText(("%2d/%d"):format(idx, n)); Pos(pos, f, SW - 8 - #pos:GetText() * 8, 18)
        Fit(big, "pm_" .. d[1], f, MX - 34, 22, 68, 70)
        if n > 1 then
            Fit(left, "pm_" .. list[(idx - 2) % n + 1][1], f, 6, 34, 38, 40); left:SetAlpha(0.55)
            Fit(right, "pm_" .. list[idx % n + 1][1], f, SW - 44, 34, 38, 40); right:SetAlpha(0.55)
        else left:Hide(); right:Hide() end
        local name = Upper(d[2])
        TagName(tag, tagText, f, name, MX, 96)
        local owned, wearing = w.designs[d[1]], w.wearing == d[1]
        check:Hide(); priceCoin:Hide()
        local word = wearing and "WEARING" or (owned and "OWNED") or W.Fmt(d[3])
        local width = #word * 8
        if wearing or owned then
            check:Show(); Pos(check, f, MX - (width + 12) / 2, 114, 10, 10)
            price:SetText(word); price:SetTextColor(th.acc[1], th.acc[2], th.acc[3]); Pos(price, f, MX - (width + 12) / 2 + 12, 116)
            if not wearing then check:Hide(); Pos(price, f, MX - width / 2, 116) end
        else
            priceCoin:Show(); Pos(priceCoin, f, MX - (width + 10) / 2, 115, 8, 8)
            price:SetText(word); price:SetTextColor(DK[1], DK[2], DK[3]); Pos(price, f, MX - (width + 10) / 2 + 10, 116)
        end
        local a = (owned and not wearing) and "WEAR" or (owned and "WORN" or "BUY")
        strip:Set({ { "pad", "" }, { "up", trying and "STOP" or "TRY" }, { "a", a }, { "b", "BACK" } })
    end
    function sc.Open()
        Build()
        idx = 1
        local wearing = W.Wearing()
        for i, d in ipairs(list) do if d[1] == wearing then idx = i end end
        yn:Hide()
        Show()
    end
    function sc.Refresh() if not yn:IsShown() then hdr:Set(trying and "TRYING ON" or "PAWBOYS") end end
    function sc.Close() StopTrying() end
    local function Wear(d)
        trying = false
        W.Wear(d[1]); Sound("equip"); Show()
    end
    function sc.Input(btn)
        if yn:IsShown() then yn:Input(btn) return end
        local d = list[idx]
        if btn == "UP" then
            -- try it on: your Pawboy wears it while you look (up again, or moving on, takes it off)
            if trying then StopTrying(); Sound("shop_back"); Show() return end
            if d[1] == W.Wearing() then Sound("nope") return end
            trying = true
            if pawboy and pawboy.ApplyDesign then pawboy.ApplyDesign(d[1]) end
            Sound("shop_select"); Show()
        elseif btn == "DOWN" then
            Sound("nope") -- (the list goes left and right)
        elseif btn == "LEFT" or btn == "RIGHT" then
            StopTrying()
            idx = (idx - 1 + (btn == "LEFT" and -1 or 1)) % #list + 1
            Sound("shop_page"); Show()
        elseif btn == "A" then
            StopTrying()
            local w = W.Wallet()
            if w.wearing == d[1] then Sound("nope") return end
            if w.designs[d[1]] then Wear(d) return end
            if W.Coins() < d[3] then
                Sound("denied")
                yn:Tell(ShopTalk("short", { price = W.Fmt(d[3] - W.Coins()) }))
                return
            end
            Sound("shop_select")
            yn:Ask(ShopTalk("ask", { item = d[2], price = W.Fmt(d[3]) }), function(yes)
                if not yes then return end
                if W.Buy("design", d[1]) then
                    Bought(); Sound("buy"); Show()
                    yn:Ask(ShopTalk("design"), function(y2) if y2 then Wear(d) end end)
                else Sound("denied") end
            end)
        elseif btn == "B" then
            StopTrying()
            Sound("shop_back")
            Go("style", true)
        end
    end
end

-- Straps: browse, buy and wear one (or none). It hangs off Pawboy's right ear.
do
    local sc = {}
    S.straps = sc
    local th = TH.pawboys
    local list, idx, f, hdr, strip, yn = {}, 1, nil, nil, nil, nil
    local big, left, right, tag, tagText, price, priceCoin, check, pos, noneText
    local NONE = { "none", "No Strap", 0 }
    local trying = false -- (d-pad up: this strap on your Pawboy for a look)
    local function StopTrying()
        if not trying then return end
        trying = false
        if pawboy and pawboy.PreviewStrap then pawboy.PreviewStrap(nil) end
    end
    local function Pic(tex, id, x, y, w, h, alpha)
        if id == "none" then tex:Hide() return end
        tex:SetTexture(MEDIA .. "straps\\st_" .. id .. "_shop"); tex:SetTexCoord(0, 1, 0, 1)
        Pos(tex, f, x, y, w, h); tex:SetAlpha(alpha or 1); tex:Show()
    end
    function sc.Build(frame, pb)
        pawboy, f = pb, frame
        Rect(f, 0, 0, SW, SH, th.bg, 1, "BACKGROUND", -1)
        hdr = Header(f, th, "tile_pawboy")
        Rect(f, 0, 14, SW, 1, th.acc, 1, "ARTWORK")
        pos = Text(f, SW - 44, 18, "", th.acc)
        left = f:CreateTexture(nil, "ARTWORK"); right = f:CreateTexture(nil, "ARTWORK")
        big = f:CreateTexture(nil, "ARTWORK", nil, 2)
        noneText = Text(f, MX - 16, 52, "NONE", th.acc)
        Img(f, "arrow_left", MX - 46, 51, 7, 10, "OVERLAY"); Img(f, "arrow_right", MX + 39, 51, 7, 10, "OVERLAY")
        Click(f, MX - 52, 40, 20, 30, function() sc.Input("LEFT") end)
        Click(f, MX + 32, 40, 20, 30, function() sc.Input("RIGHT") end)
        Click(f, MX - 30, 22, 60, 70, function() sc.Input("A") end)
        tag = Box(f, MX - 30, 96, 60, 14, th.acc, DK, 2, "ARTWORK")
        tagText = Text(f, 0, 100, "", WHITE)
        priceCoin = Img(f, "coin_s", 0, 115, 8, 8, "OVERLAY")
        check = Img(f, "btn_check", 0, 114, 10, 10, "OVERLAY")
        price = Text(f, 0, 116, "")
        strip = Strip(f, th.acc)
        yn = YesNo(f, th)
    end
    local function Show()
        local w = W.Wallet()
        local d, n = list[idx], #list
        hdr:Set(trying and "TRYING ON" or "STRAPS")
        pos:SetText(("%2d/%d"):format(idx, n)); Pos(pos, f, SW - 8 - #pos:GetText() * 8, 18)
        Pic(big, d[1], MX - 35, 22, 70, 70)
        noneText:SetShown(d[1] == "none")
        Pic(left, list[(idx - 2) % n + 1][1], 6, 34, 40, 40, 0.55)
        Pic(right, list[idx % n + 1][1], SW - 46, 34, 40, 40, 0.55)
        local name = Upper(d[2])
        TagName(tag, tagText, f, name, MX, 96)
        local owned = d[1] == "none" or w.straps[d[1]]
        local wearing = (w.strap or "none") == d[1]
        check:Hide(); priceCoin:Hide()
        local word = wearing and "WEARING" or (owned and (d[1] == "none" and "" or "OWNED")) or W.Fmt(d[3])
        local width = #word * 8
        if wearing or owned then
            check:SetShown(wearing); Pos(check, f, MX - (width + 12) / 2, 114, 10, 10)
            price:SetText(word); price:SetTextColor(th.acc[1], th.acc[2], th.acc[3])
            Pos(price, f, wearing and (MX - (width + 12) / 2 + 12) or (MX - width / 2), 116)
        else
            priceCoin:Show(); Pos(priceCoin, f, MX - (width + 10) / 2, 115, 8, 8)
            price:SetText(word); price:SetTextColor(DK[1], DK[2], DK[3]); Pos(price, f, MX - (width + 10) / 2 + 10, 116)
        end
        local a = wearing and "WORN" or (owned and (d[1] == "none" and "TAKE OFF" or "WEAR") or "BUY")
        strip:Set({ { "pad", "" }, { "up", trying and "STOP" or "TRY" }, { "a", a }, { "b", "BACK" } })
    end
    function sc.Open()
        wipe(list); list[1] = NONE
        for _, d in ipairs(W.STRAPS) do list[#list + 1] = d end
        idx = 1
        local wearing = W.Strap()
        for i, d in ipairs(list) do if d[1] == wearing then idx = i end end
        yn:Hide()
        Show()
    end
    function sc.Refresh() if not yn:IsShown() then hdr:Set(trying and "TRYING ON" or "STRAPS") end end
    function sc.Close() StopTrying() end
    local function Wear(d) StopTrying(); W.WearStrap(d[1]); Sound("equip"); Show() end
    function sc.Input(btn)
        if yn:IsShown() then yn:Input(btn) return end
        local d = list[idx]
        if btn == "UP" then
            -- try it on: your Pawboy wears it while you look (up again, or moving on, takes it off)
            if trying then StopTrying(); Sound("shop_back"); Show() return end
            if d[1] == W.Strap() or not (pawboy and pawboy.CanStrap and pawboy.CanStrap()) then Sound("nope") return end
            trying = true
            pawboy.PreviewStrap(d[1])
            Sound("shop_select"); Show()
        elseif btn == "DOWN" then
            Sound("nope") -- (the list goes left and right)
        elseif btn == "LEFT" or btn == "RIGHT" then
            StopTrying()
            idx = (idx - 1 + (btn == "LEFT" and -1 or 1)) % #list + 1
            Sound("shop_page"); Show()
        elseif btn == "A" then
            StopTrying()
            local w = W.Wallet()
            if (w.strap or "none") == d[1] then Sound("nope") return end
            if d[1] == "none" or w.straps[d[1]] then Wear(d) return end
            if W.Coins() < d[3] then
                Sound("denied")
                yn:Tell(ShopTalk("short", { price = W.Fmt(d[3] - W.Coins()) }))
                return
            end
            Sound("shop_select")
            yn:Ask(ShopTalk("ask", { item = d[2], price = W.Fmt(d[3]) }), function(yes)
                if not yes then return end
                if W.Buy("strap", d[1]) then
                    Bought(); Sound("buy"); Show()
                    yn:Ask(ShopTalk("strap"), function(y2) if y2 then Wear(d) end end)
                else Sound("denied") end
            end)
        elseif btn == "B" then
            StopTrying(); Sound("shop_back"); Go("style", true)
        end
    end
end

-- Charms: STYLE > CHARMS lists the five mounts on your strap (1 is the lowest); pick one and
-- browse charms for it: buy one, hang it there, try it on (d-pad up), or take it off.
local charmSlot = 1
local function CharmPic(id) return { MEDIA .. "charms\\ch_" .. id, 0, 1, 0.45, 0.95 } end
do
    local sc = {}
    S.charmpick = sc
    local th = TH.pawboys
    local list, idx, f, hdr, strip, yn = {}, 1, nil, nil, nil, nil
    local big, left, right, tag, tagText, price, priceCoin, check, pos, noneText
    local NONE = { "none", "No Charm", 0 }
    local trying = false
    local function StopTrying()
        if not trying then return end
        trying = false
        if pawboy and pawboy.PreviewCharm then pawboy.PreviewCharm(nil) end
    end
    local function Pic(tex, id, x, y, w, h, alpha)
        if id == "none" then tex:Hide() return end
        local p = CharmPic(id)
        tex:SetTexture(p[1]); tex:SetTexCoord(p[2], p[3], p[4], p[5])
        Pos(tex, f, x, y, w, h); tex:SetAlpha(alpha or 1); tex:Show()
    end
    function sc.Build(frame, pb)
        pawboy, f = pb, frame
        Rect(f, 0, 0, SW, SH, th.bg, 1, "BACKGROUND", -1)
        hdr = Header(f, th, "tile_pawboy")
        Rect(f, 0, 14, SW, 1, th.acc, 1, "ARTWORK")
        pos = Text(f, SW - 44, 18, "", th.acc)
        left = f:CreateTexture(nil, "ARTWORK"); right = f:CreateTexture(nil, "ARTWORK")
        big = f:CreateTexture(nil, "ARTWORK", nil, 2)
        noneText = Text(f, MX - 16, 52, "NONE", th.acc)
        Img(f, "arrow_left", MX - 46, 51, 7, 10, "OVERLAY"); Img(f, "arrow_right", MX + 39, 51, 7, 10, "OVERLAY")
        Click(f, MX - 52, 40, 20, 30, function() sc.Input("LEFT") end)
        Click(f, MX + 32, 40, 20, 30, function() sc.Input("RIGHT") end)
        Click(f, MX - 30, 22, 60, 70, function() sc.Input("A") end)
        tag = Box(f, MX - 30, 96, 60, 14, th.acc, DK, 2, "ARTWORK")
        tagText = Text(f, 0, 100, "", WHITE)
        priceCoin = Img(f, "coin_s", 0, 115, 8, 8, "OVERLAY")
        check = Img(f, "btn_check", 0, 114, 10, 10, "OVERLAY")
        price = Text(f, 0, 116, "")
        strip = Strip(f, th.acc)
        yn = YesNo(f, th)
    end
    local function Title() return trying and "TRYING ON" or ("CHARM " .. charmSlot) end
    local function Show()
        local w = W.Wallet()
        local d, n = list[idx], #list
        hdr:Set(Title())
        pos:SetText(("%2d/%d"):format(idx, n)); Pos(pos, f, SW - 8 - #pos:GetText() * 8, 18)
        Pic(big, d[1], MX - 32, 26, 64, 64)
        noneText:SetShown(d[1] == "none")
        Pic(left, list[(idx - 2) % n + 1][1], 8, 38, 34, 34, 0.55)
        Pic(right, list[idx % n + 1][1], SW - 42, 38, 34, 34, 0.55)
        local name = Upper(d[2])
        TagName(tag, tagText, f, name, MX, 96)
        local owned = d[1] == "none" or w.charms[d[1]]
        local here = W.Charm(charmSlot) == d[1]
        check:Hide(); priceCoin:Hide()
        local word = here and "WEARING" or (owned and (d[1] == "none" and "" or "OWNED")) or W.Fmt(d[3])
        local width = #word * 8
        if here or owned then
            check:SetShown(here); Pos(check, f, MX - (width + 12) / 2, 114, 10, 10)
            price:SetText(word); price:SetTextColor(th.acc[1], th.acc[2], th.acc[3])
            Pos(price, f, here and (MX - (width + 12) / 2 + 12) or (MX - width / 2), 116)
        else
            priceCoin:Show(); Pos(priceCoin, f, MX - (width + 10) / 2, 115, 8, 8)
            price:SetText(word); price:SetTextColor(DK[1], DK[2], DK[3]); Pos(price, f, MX - (width + 10) / 2 + 10, 116)
        end
        local a = here and "WORN" or (owned and (d[1] == "none" and "TAKE OFF" or "WEAR") or "BUY")
        strip:Set({ { "pad", "" }, { "up", trying and "STOP" or "TRY" }, { "a", a }, { "b", "BACK" } })
    end
    function sc.Open()
        wipe(list); list[1] = NONE
        for _, d in ipairs(W.CHARMS) do list[#list + 1] = d end
        idx = 1
        local on = W.Charm(charmSlot)
        for i, d in ipairs(list) do if d[1] == on then idx = i end end
        yn:Hide()
        Show()
    end
    function sc.Refresh() if not yn:IsShown() then hdr:Set(Title()) end end
    function sc.Close() StopTrying() end
    local function Wear(d) StopTrying(); W.WearCharm(charmSlot, d[1]); Sound("equip"); Show() end
    function sc.Input(btn)
        if yn:IsShown() then yn:Input(btn) return end
        local d = list[idx]
        if btn == "UP" then
            if trying then StopTrying(); Sound("shop_back"); Show() return end
            if d[1] == W.Charm(charmSlot) or W.Strap() == "none" then Sound("nope") return end
            trying = true
            pawboy.PreviewCharm(charmSlot, d[1])
            Sound("shop_select"); Show()
        elseif btn == "DOWN" then
            Sound("nope")
        elseif btn == "LEFT" or btn == "RIGHT" then
            StopTrying()
            idx = (idx - 1 + (btn == "LEFT" and -1 or 1)) % #list + 1
            Sound("shop_page"); Show()
        elseif btn == "A" then
            StopTrying()
            local w = W.Wallet()
            if W.Charm(charmSlot) == d[1] then Sound("nope") return end
            if d[1] == "none" or w.charms[d[1]] then Wear(d) return end
            if W.Coins() < d[3] then
                Sound("denied")
                yn:Tell(ShopTalk("short", { price = W.Fmt(d[3] - W.Coins()) }))
                return
            end
            Sound("shop_select")
            yn:Ask(ShopTalk("ask", { item = d[2], price = W.Fmt(d[3]) }), function(yes)
                if not yes then return end
                if W.Buy("charm", d[1]) then
                    Bought(); Sound("buy"); Show()
                    yn:Ask(ShopTalk("charm"), function(y2) if y2 then Wear(d) end end)
                else Sound("denied") end
            end)
        elseif btn == "B" then
            StopTrying(); Sound("shop_back"); Go("charms", true)
        end
    end
end

---------------------------------------------------------------------------
-- Treats and Toys: a list like a Pokémon Mart. Also your treat bag (Snack)
-- and your toy box (Play), when you have more than one to pick from.
---------------------------------------------------------------------------
local NEED_ICON = {} -- (each need's shop icon, from the core)
for id, def in NS.needs.Each() do NEED_ICON[id] = def.shopIcon end
local function Meter(v) return "meter_" .. math.max(1, math.min(4, math.floor(v / 14 + 0.5))) end

local function ListShop(name, kind)
    local sc = {}
    S[name] = sc
    local bag = name == "bag"
    local box = name == "toybox"
    local function Title() return bag and "SNACK" or (box and "PLAY" or (kind == "toy" and "TOYS" or "TREATS")) end
    local th = (kind == "toy") and TH.toys or TH.treats
    local f, hdr, strip, yn, cur, pic, picName, fx, rows, pos, more, up, fav
    local qty -- (buying treats: how many)
    local items, sel, top = {}, 1, 1
    local ROWS = 5
    function sc.Build(frame, pb)
        pawboy, f = pb, frame
        Rect(f, 0, 0, SW, SH, th.bg, 1, "BACKGROUND", -1)
        hdr = Header(f, th, kind == "toy" and "tile_toy" or (bag and "tile_bag" or "tile_treat"))
        Box(f, 8, 18, 40, 36, th.lt, th.acc, 2, "ARTWORK")
        pic = f:CreateTexture(nil, "ARTWORK", nil, 3)
        fav = Img(f, "sparkle_a", 10, 19, 8, 8, "OVERLAY")
        picName = Text(f, 54, 21, "", th.acc)
        fx = {}
        for j = 1, 2 do
            local yy = 32 + (j - 1) * 12
            fx[j] = { icon = Img(f, "icon_food", 54, yy + 1, 9, 9, "OVERLAY"), meter = Img(f, "meter_2", 66, yy, 52, 11, "OVERLAY"),
                      text = Text(f, 66, yy + 2, "") }
        end
        Rect(f, 0, 58, SW, 1, th.acc, 1, "ARTWORK")
        rows = {}
        for i = 1, ROWS do
            local y = 63 + (i - 1) * 11
            rows[i] = { name = Text(f, 14, y, ""), price = Text(f, 0, y, ""), coin = Img(f, "coin_s", 0, y, 8, 8, "OVERLAY"),
                        check = Img(f, "btn_check", SW - 18, y - 1, 10, 10, "OVERLAY"),
                        heart = Img(f, "icon_love", 0, y, 8, 8, "OVERLAY") } -- (after the name: the companion's favourite)
            Click(f, 0, y - 2, SW, 11, function()
                if sel == top + i - 1 then sc.Input("A") else sel = top + i - 1; sc.Show(); Sound("shop_move") end
            end)
        end
        cur = Cursor(f, th.acc)
        pos = Text(f, 8, 120, "", th.acc)
        more = Img(f, "arrow_down", SW - 16, 120, 8, 6, "OVERLAY")
        up = Img(f, "arrow_up", SW - 26, 120, 8, 6, "OVERLAY")
        strip = Strip(f, th.acc)
        yn = YesNo(f, th)
        -- how many to buy: a little box over the list, the d-pad counting up and down
        if kind == "treat" and not bag then
            qty = CreateFrame("Frame", nil, f)
            qty:SetAllPoints(f); qty:SetFrameLevel(f:GetFrameLevel() + 8); qty:EnableMouse(true)
            Box(qty, 28, 60, 136, 58, th.lt, th.acc, 2, "ARTWORK")
            qty.title = Text(qty, 0, 65, "HOW MANY?", th.acc)
            qty.left = Img(qty, "arrow_left", MX - 36, 78, 7, 10, "OVERLAY")
            qty.right = Img(qty, "arrow_right", MX + 29, 78, 7, 10, "OVERLAY")
            qty.n = Text(qty, 0, 80, "1")
            qty.coin = Img(qty, "coin_s", 0, 95, 8, 8, "OVERLAY")
            qty.cost = Text(qty, 0, 95, "")
            qty.bagLine = Text(qty, 0, 106, "", th.acc)
            Click(qty, MX - 44, 74, 22, 18, function() sc.Input("LEFT") end, qty:GetFrameLevel() + 1)
            Click(qty, MX + 22, 74, 22, 18, function() sc.Input("RIGHT") end, qty:GetFrameLevel() + 1)
            Click(qty, MX - 20, 74, 40, 18, function() sc.Input("A") end, qty:GetFrameLevel() + 1)
            qty:Hide()
        end
    end
    -- (text centred on the screen: the shop's letters are 8 wide)
    local function Centre(fs, text, y, dx)
        fs:SetText(text); Pos(fs, qty, MX - #text * 4 + (dx or 0), y)
    end
    local function Companion() local n = C.Current(); return n and C.Get(n) end
    -- what an item does for the companion that's out (favourites count double)
    local function Effects(it)
        local c = Companion()
        local out = {}
        if kind == "toy" then
            local favd = c and W.Fav(c, "toy") == it[1]
            out[1] = { "fun", 30 * it[5] * (favd and 2 or 1) }
            out[2] = { "energy", it[6] }
            return out, favd
        end
        local g = W.GRADES[it[4]]
        local favd = c and W.Fav(c, "treat") == it[1]
        local list = {}
        for n, wgt in pairs(it[5]) do list[#list + 1] = { n, 30 * wgt * g.mult * (favd and 2 or 1) } end
        table.sort(list, function(a, b) return a[2] > b[2] end)
        return list, favd
    end
    local function PriceOf(it)
        local w = W.Wallet()
        if kind == "toy" then
            if box then return "", "word" end
            if w.toys[it[1]] then return "", "check" end
            return tostring(it[4]), "coin"
        end
        if bag then
            if it[4] == "free" then return "FREE", "word" end
            return "x" .. (w.bag[it[1]] or 0), "word"
        end
        if it[4] == "free" then return "FREE", "word" end
        if (w.bag[it[1]] or 0) >= W.BAG_MAX then return "FULL", "word" end
        return tostring(W.TreatPrice(it)), "coin"
    end
    function sc.Show()
        local w = W.Wallet()
        hdr:Set(Title())
        if sel < top then top = sel elseif sel > top + ROWS - 1 then top = sel - ROWS + 1 end
        for i = 1, ROWS do
            local r, it = rows[i], items[top + i - 1]
            r.coin:Hide(); r.check:Hide(); r.price:Hide(); r.heart:Hide()
            if it then
                r.name:SetText(Upper(it[2])); r.name:Show()
                local p, how = PriceOf(it)
                local y = 63 + (i - 1) * 11
                -- the name stops short of its price (or tick), leaving room for a heart on its favourite
                local _, favd = Effects(it)
                local priceW = how == "check" and 14 or (#p * 8 + (how == "coin" and 10 or 0))
                local nameW = FitText(r.name, SW - 8 - priceW - 4 - 14 - (favd and 11 or 0))
                if favd then r.heart:Show(); Pos(r.heart, f, 14 + nameW + 3, y, 8, 8) end
                if how == "check" then r.check:Show()
                else
                    r.price:SetText(p); r.price:Show()
                    Pos(r.price, f, SW - 8 - #p * 8, y)
                    local col = how == "word" and th.acc or DK
                    r.price:SetTextColor(col[1], col[2], col[3])
                    if how == "coin" then r.coin:Show(); Pos(r.coin, f, SW - 8 - #p * 8 - 10, y, 8, 8) end
                end
            else r.name:Hide(); r.heart:Hide() end
        end
        cur:At(6, 63 + (sel - top) * 11)
        local it = items[sel]
        if it then
            Fit(pic, it[3], f, 8, 21, 32, 30)
            picName:SetText(Upper(it[2])); FitText(picName, SW - 54 - 6)
            local eff, favd = Effects(it)
            fav:SetShown(favd and true or false)
            for j = 1, 2 do
                local e, slot = eff[j], fx[j]
                slot.icon:Hide(); slot.meter:Hide(); slot.text:Hide()
                if e and NEED_ICON[e[1]] then
                    SetArt(slot.icon, NEED_ICON[e[1]]); slot.icon:Show()
                    if e[1] == "energy" and kind == "toy" then
                        slot.text:SetText((e[2] > 0 and "+" or "") .. e[2]); slot.text:Show()
                    elseif e[1] == "mystery" then
                        slot.text:SetText("???"); slot.text:Show()
                    else SetArt(slot.meter, Meter(e[2])); slot.meter:Show() end
                elseif e and e[1] == "mystery" then
                    SetArt(slot.icon, "btn_question"); slot.icon:Show(); slot.text:SetText("???"); slot.text:Show()
                end
            end
        end
        pos:SetText(("%2d/%d"):format(sel, #items))
        more:SetShown(top + ROWS - 1 < #items); up:SetShown(top > 1)
        if bag then
            strip:Set({ { "pad", "PICK" }, { "a", "SHARE" }, { "b", "BACK" } })
        elseif box then
            strip:Set({ { "pad", "PICK" }, { "a", "PLAY" }, { "b", "BACK" } })
        elseif kind == "toy" then
            -- (like treats: you buy them here, and pick which to play with from Play)
            local owned = it and w.toys[it[1]]
            strip:Set({ { nil, owned and "IN TOY BOX" or "NEW" }, { "a", "BUY" }, { "b", "BACK" } })
        else
            strip:Set({ { nil, "BAG " .. (it and (it[4] == "free" and "*" or (w.bag[it[1]] or 0)) or 0) }, { "a", "BUY" }, { "b", "BACK" } })
        end
    end
    function sc.Open()
        wipe(items)
        sel, top = 1, 1
        if bag then for _, t in ipairs(W.BagList()) do items[#items + 1] = t end
        elseif box then
            -- the toys you own, the one you last played with picked
            local w = W.Wallet()
            for _, t in ipairs(W.TOYS) do
                if w.toys[t[1]] then
                    items[#items + 1] = t
                    if w.toy == t[1] then sel = #items end
                end
            end
        else for _, t in ipairs(kind == "toy" and W.TOYS or W.TREATS) do items[#items + 1] = t end end
        yn:Hide()
        if qty then qty:Hide() end
        sc.Show()
    end
    function sc.Refresh() if not yn:IsShown() then hdr:Set(Title()) end end
    local function Buy(it, price)
        if W.Coins() < price then
            Sound("denied")
            yn:Tell(ShopTalk("short", { price = W.Fmt(price - W.Coins()) }))
            return
        end
        Sound("shop_select")
        yn:Ask(ShopTalk("ask", { item = it[2], price = W.Fmt(price) }), function(yes)
            if not yes then return end
            if W.Buy(kind, it[1]) then
                Bought(); Sound("buy"); sc.Show()
                if kind == "toy" then yn:Tell(ShopTalk("toy", { item = it[2] }))
                else yn:Tell(ShopTalk("treat", { item = it[2] })) end
            else Sound("denied") end
        end)
    end
    -- buying treats: pick how many (as many as your bag has room for and you can afford)
    local qItem, qN, qMax = nil, 1, 1
    local function QtyShow()
        local w = W.Wallet()
        local price = W.TreatPrice(qItem)
        local have = w.bag[qItem[1]] or 0
        Centre(qty.title, "HOW MANY?", 65)
        Centre(qty.n, tostring(qN), 80)
        local cost = tostring(price * qN)
        Centre(qty.cost, cost, 95, 5); Pos(qty.coin, qty, MX - #cost * 4 - 5, 95, 8, 8)
        Centre(qty.bagLine, ("BAG %d > %d"):format(have, have + qN), 106)
        qty.left:SetAlpha(qN > 1 and 1 or 0.3); qty.right:SetAlpha(qN < qMax and 1 or 0.3)
        strip:Set({ { "pad", "AMOUNT" }, { "a", "BUY" }, { "b", "BACK" } })
    end
    local function QtyOpen(it)
        local w = W.Wallet()
        local price = W.TreatPrice(it)
        local room = W.BAG_MAX - (w.bag[it[1]] or 0)
        if W.Coins() < price then
            Sound("denied")
            yn:Tell(ShopTalk("short", { price = W.Fmt(price - W.Coins()) }))
            return
        end
        qItem, qN, qMax = it, 1, math.max(1, math.min(room, math.floor(W.Coins() / price)))
        Sound("shop_select")
        qty:Show(); QtyShow()
    end
    local function QtyInput(btn)
        if btn == "UP" or btn == "RIGHT" or btn == "DOWN" or btn == "LEFT" then
            local step = (btn == "UP" or btn == "RIGHT") and 1 or -1
            local n = math.max(1, math.min(qMax, qN + step))
            if n == qN then Sound("nope") return end
            qN = n; Sound("shop_move"); QtyShow()
        elseif btn == "A" then
            qty:Hide()
            if W.Buy(kind, qItem[1], qN) then
                Bought(); Sound("buy"); sc.Show()
                yn:Tell(ShopTalk(qN > 1 and "treats" or "treat", { item = qItem[2], n = qN }))
            else Sound("denied"); sc.Show() end
        elseif btn == "B" then
            Sound("shop_back"); qty:Hide(); sc.Show()
        end
    end
    function sc.Input(btn)
        if yn:IsShown() then yn:Input(btn) return end
        if qty and qty:IsShown() then QtyInput(btn) return end
        if btn == "UP" or btn == "DOWN" then
            sel = (sel - 1 + (btn == "UP" and -1 or 1)) % #items + 1
            Sound("shop_move"); sc.Show()
        elseif btn == "LEFT" or btn == "RIGHT" then
            sel = math.max(1, math.min(#items, sel + (btn == "LEFT" and -ROWS or ROWS)))
            Sound("shop_page"); sc.Show()
        elseif btn == "A" then
            local it = items[sel]
            if not it then return end
            local w = W.Wallet()
            if bag then
                pawboy.CloseScreen()
                CARE.Do("feed", true, it[1]) -- (its sound and burst: Care's Feedback, the same as everywhere)
                return
            end
            if box then
                W.UseToy(it[1]) -- (the one it plays with now, and the one picked next time)
                pawboy.CloseScreen()
                CARE.Do("play", true) -- (the same)
                return
            end
            if kind == "toy" then
                if w.toys[it[1]] then Sound("nope"); yn:Tell(ShopTalk("toyOwned")) return end
                Buy(it, it[4])
            else
                if it[4] == "free" then Sound("nope"); yn:Tell(ShopTalk("free")) return end
                if (w.bag[it[1]] or 0) >= W.BAG_MAX then Sound("denied"); yn:Tell(ShopTalk("full")) return end
                QtyOpen(it)
            end
        elseif btn == "B" then
            Sound("shop_back")
            if bag or box then pawboy.CloseScreen() else Go("shop", true) end
        end
    end
end
ListShop("treats", "treat")
ListShop("toys", "toy")
ListShop("bag", "treat")
ListShop("toybox", "toy")

---------------------------------------------------------------------------
-- Menus: Pawboy's settings, alarms, and an alarm's details. Rows are links,
-- sections, on/off switches, choices (◀ value ▶) and buttons.
---------------------------------------------------------------------------
local function Menu(name, opts)
    local sc = {}
    S[name] = sc
    local th = opts.theme or TH.settings
    local f, hdr, strip, list, cur, rowsW, upA, downA
    -- in the shop, the shop's own sounds
    local function Snd(n) if opts.shop then Sound("shop_" .. n) else Sound(n) end end
    local rows, sel, scroll = {}, 1, 0
    local VIEW_TOP, VIEW_BOT, ROW_H = 17, 127, 11
    function sc.Build(frame, pb)
        pawboy, f = pb, frame
        Rect(f, 0, 0, SW, SH, th.bg, 1, "BACKGROUND", -1)
        list = CreateFrame("Frame", nil, f)
        list:SetSize(SW, 400)
        hdr = Header(f, th, opts.icon or "tile_gear")
        strip = Strip(f, th.acc)
        upA = Img(hdr, "arrow_up", SW - 17, 16, 8, 6, "OVERLAY")
        downA = Img(strip, "arrow_down", SW - 17, 122, 8, 6, "OVERLAY")
        cur = Cursor(list, th.acc)
        rowsW = {}
        sc.edit = opts.edit and opts.edit(f)
    end
    local function Widgets(i)
        local r = rowsW[i]
        if r then return r end
        r = { text = Text(list, 14, 0, ""), val = Text(list, 0, 0, "", th.acc), on = Img(list, "btn_check", 0, 0, 10, 10, "OVERLAY"),
              la = Img(list, "arrow_left", 0, 0, 6, 8, "OVERLAY"), ra = Img(list, "arrow_right", 0, 0, 6, 8, "OVERLAY"),
              line = Rect(list, 0, 0, 1, 1, th.acc, 1, "ARTWORK"), box = Box(list, 10, 0, SW - 20, 15, WHITE, th.acc, 1, "ARTWORK"),
              icon = list:CreateTexture(nil, "OVERLAY") }
        r.click = Click(list, 0, 0, SW, ROW_H, function() sc.ClickRow(i) end)
        -- a volume row: five little blocks, and its arrows to click
        r.bars = {}
        for b = 1, 5 do r.bars[b] = Rect(list, 0, 0, 1, 1, th.acc, 1, "OVERLAY") end
        r.lClick = Click(list, 0, 0, 12, ROW_H, function() sc.StepRow(i, -1) end)
        r.rClick = Click(list, 0, 0, 12, ROW_H, function() sc.StepRow(i, 1) end)
        r.lClick:SetFrameLevel(r.click:GetFrameLevel() + 2); r.rClick:SetFrameLevel(r.click:GetFrameLevel() + 2)
        rowsW[i] = r
        return r
    end
    local function Hide(r)
        r.text:Hide(); r.val:Hide(); r.on:Hide(); r.la:Hide(); r.ra:Hide(); r.line:Hide(); r.box:Hide(); r.icon:Hide(); r.click:Hide()
        for _, b in ipairs(r.bars) do b:Hide() end
        r.lClick:Hide(); r.rClick:Hide()
    end
    local layoutY = {}
    function sc.Draw()
        hdr:Set(opts.title())
        local y = VIEW_TOP + 2
        for i, row in ipairs(rows) do
            local r = Widgets(i)
            Hide(r)
            local h = (row.kind == "link" or row.kind == "button") and 16 or (row.kind == "section" and 12 or (row.kind == "gap" and 6 or ROW_H))
            layoutY[i] = y
            if row.kind == "section" then
                local w = #row.label * 8
                r.text:SetText(row.label); r.text:SetTextColor(th.acc[1], th.acc[2], th.acc[3]); Pos(r.text, list, 10, y + 2); r.text:Show()
                Pos(r.line, list, 14 + w, y + 6, SW - 24 - w, 1); r.line:Show()
            elseif row.kind == "gap" then
                Pos(r.line, list, 10, y + 2, SW - 20, 1); r.line:Show()
            else
                local box = row.kind == "link" or row.kind == "button"
                local tx = box and (row.icon and 29 or 15) or 18
                if box then
                    r.box:Place(10, y, SW - 20, 15); r.box:Show()
                    if type(row.icon) == "table" then -- (a picture of its own: { path, left, right, top, bottom })
                        r.icon:SetTexture(row.icon[1]); r.icon:SetTexCoord(row.icon[2], row.icon[3], row.icon[4], row.icon[5])
                        Pos(r.icon, list, 14, y + 1, 13, 13); r.icon:Show()
                    elseif row.icon then Fit(r.icon, row.icon, list, 14, y + 1, 12, 13) end
                    if row.kind == "link" and not row.soon then Pos(r.ra, list, SW - 18, y + 4, 6, 8); r.ra:Show() end
                end
                local col = row.soon and th.acc or DK
                r.text:SetText(row.label); r.text:SetTextColor(col[1], col[2], col[3]); Pos(r.text, list, tx, y + (box and 4 or 1)); r.text:Show()
                -- not in the shop yet
                if row.soon then r.val:SetText("SOON"); Pos(r.val, list, SW - 14 - 4 * 8, y + 4); r.val:Show() end
                if row.kind == "toggle" then
                    SetArt(r.on, row.get() and "btn_check" or "btn_x"); Pos(r.on, list, SW - 20, y, 10, 10); r.on:Show()
                elseif row.kind == "choice" then
                    local v = tostring(row.show and row.show(row.get()) or row.get()):upper()
                    local vw = #v * 8
                    r.val:SetText(v); Pos(r.val, list, SW - 10 - vw - 7, y + 1); r.val:Show()
                    Pos(r.la, list, SW - 10 - vw - 14, y + 1, 6, 8); r.la:Show()
                    Pos(r.ra, list, SW - 16, y + 1, 6, 8); r.ra:Show()
                elseif row.kind == "volume" then
                    -- < ▮▮▮▮▯ >: blocks growing taller, filled up to the level (faded while MUSIC is off)
                    local v, dim = row.get(), row.dim and row.dim()
                    local bx = SW - 16 - 5 * 7 - 4
                    Pos(r.la, list, bx - 10, y + 1, 6, 8); r.la:Show()
                    for b = 1, 5 do
                        local bh = 3 + b
                        Pos(r.bars[b], list, bx + (b - 1) * 7, y + 9 - bh, 5, bh)
                        r.bars[b]:SetAlpha((b <= v and 1 or 0.25) * (dim and 0.45 or 1)); r.bars[b]:Show()
                    end
                    Pos(r.ra, list, SW - 16, y + 1, 6, 8); r.ra:Show()
                    Pos(r.lClick, list, bx - 13, y - 1, 12, h); Pos(r.rClick, list, SW - 19, y - 1, 12, h)
                    r.lClick:Show(); r.rClick:Show()
                elseif row.kind == "info" and row.value then
                    local v = tostring(row.value()):upper()
                    r.val:SetText(v); Pos(r.val, list, SW - 10 - #v * 8, y + 1); r.val:Show()
                end
                Pos(r.click, list, 0, y - 1, SW, h); r.click:Show()
            end
            y = y + h + (row.kind == "link" and 3 or 0)
        end
        for i = #rows + 1, #rowsW do Hide(rowsW[i]) end
        -- keep the picked row in view
        local sy = layoutY[sel] or VIEW_TOP
        local bottomOf = sy + 15
        if sy - scroll < VIEW_TOP + 2 then scroll = sy - VIEW_TOP - 2 end
        if bottomOf - scroll > VIEW_BOT then scroll = bottomOf - VIEW_BOT end
        if scroll < 0 then scroll = 0 end
        list:ClearAllPoints(); list:SetPoint("TOPLEFT", f, "TOPLEFT", 0, scroll)
        upA:SetShown(scroll > 0)
        downA:SetShown(y - scroll > VIEW_BOT + 2)
        local row = rows[sel]
        if row then cur:At((row.kind == "link" or row.kind == "button") and 3 or 10, layoutY[sel] + ((row.kind == "link" or row.kind == "button") and 4 or 1)) end
        strip:Set(opts.strip and opts.strip(row) or { { "pad", "PICK" }, { "a", "SET" }, { "b", "BACK" } })
    end
    local function Selectable(row) return row and row.kind ~= "section" and row.kind ~= "gap" and row.kind ~= "info" end
    function sc.Open(...)
        rows = opts.rows(...)
        if not (...) or not Selectable(rows[sel]) then sel = 1; scroll = 0 end
        if sel > #rows then sel = 1 end
        while rows[sel] and not Selectable(rows[sel]) do sel = sel + 1 end
        sc.Draw()
    end
    function sc.Rebuild() rows = opts.rows(true); if sel > #rows then sel = #rows end; sc.Draw() end
    function sc.Refresh() if not (sc.edit and sc.edit:IsShown()) then hdr:Set(opts.title()) end end
    local function Step(row, dir, pressed)
        if row.kind == "toggle" then row.set(not row.get()); Sound(row.get() and "select" or "back")
        elseif row.kind == "choice" then
            local vals = row.values()
            local i = 1
            for k, v in ipairs(vals) do if v == row.get() then i = k end end
            local nv = vals[(i - 1 + dir) % #vals + 1]
            row.set(nv)
            Sound("shop_move")
        elseif row.kind == "volume" then
            local v = row.get()
            local nv = math.max(1, math.min(5, v + dir))
            if nv == v and pressed then nv = 1 end -- (A on a full bar starts again from 1)
            if nv == v then Sound("nope") else row.set(nv); Sound("shop_move") end
        end
        sc.Draw()
    end
    function sc.StepRow(i, dir)
        if not rows[i] then return end
        if sel ~= i then sel = i end
        local row = rows[i]
        Step(row, dir)
    end
    function sc.ClickRow(i)
        if not Selectable(rows[i]) then return end
        if sel ~= i then sel = i; sc.Draw(); Snd("move") return end
        sc.Input("A")
    end
    function sc.Input(btn)
        if sc.edit and sc.edit:IsShown() then return end
        if #rows == 0 then if btn == "B" then opts.back() end return end
        local row = rows[sel]
        if btn == "UP" or btn == "DOWN" then
            local d = btn == "UP" and -1 or 1
            local i = sel
            repeat i = (i - 1 + d) % #rows + 1 until Selectable(rows[i]) or i == sel
            sel = i; Snd("move"); sc.Draw()
        elseif btn == "LEFT" or btn == "RIGHT" then
            if row and (row.kind == "choice" or row.kind == "volume") then Step(row, btn == "LEFT" and -1 or 1)
            elseif row and row.edit and opts.onEdit then Sound("select"); opts.onEdit(row) end
        elseif btn == "A" then
            if not row then return end
            if row.soon then Sound("nope")
            elseif row.kind == "link" or row.kind == "button" then Snd("select"); row.go()
            elseif row.kind == "toggle" or row.kind == "choice" or row.kind == "volume" then Step(row, 1, true) end
        elseif btn == "B" then
            Snd("back"); opts.back()
        end
    end
end

local function Percent(v) return math.floor((tonumber(v) or 1) * 100 + 0.5) .. "%" end
local function Companion() local n = C.Current(); return n and C.Get(n), n end
local function Range(a, b, step) local t = {} for v = a, b, step do t[#t + 1] = v end return t end

-- Style: everything for how your Pawboy looks. Designs now; straps (on the right side)
-- and charms (little things hanging off it) are on the way.
Menu("style", {
    theme = TH.pawboys, icon = "tile_pawboy", shop = true,
    title = function() return "STYLE" end,
    back = function()
        -- (came from a My Style slot's CUSTOMIZE: back there, to save it)
        if styleFrom then local to = styleFrom; styleFrom = nil; GoAcross(to, true, true) else Go("shop", true) end
    end,
    rows = function()
        return {
            { kind = "link", label = "PAWBOYS", icon = "pm_" .. W.Wearing(), go = function() Go("pawboys") end },
            { kind = "link", label = "STRAPS", go = function() Go("straps") end },
            { kind = "link", label = "CHARMS", go = function() Go("charms") end },
        }
    end,
    strip = function(row) return { { "pad", "PICK" }, { "a", row and row.soon and "SOON" or "OPEN" }, { "b", "BACK" } } end,
})

-- the five charm mounts on your strap, lowest first (they alternate right, left, right...)
Menu("charms", {
    theme = TH.pawboys, icon = "tile_pawboy", shop = true,
    title = function() return "CHARMS" end,
    back = function() Go("style", true) end,
    rows = function()
        local rows = {}
        if W.Strap() == "none" then rows[#rows + 1] = { kind = "section", label = "WEAR A STRAP TO SEE THEM" } end
        for i = 1, 5 do
            local id = W.Charm(i)
            local def = W.BY_ID.charm[id]
            local name = def and Upper(def[2]) or "EMPTY"
            if #name > 13 then name = name:sub(1, 12) .. "." end
            rows[#rows + 1] = { kind = "link", label = i .. " " .. name, icon = def and CharmPic(id) or nil,
                                go = function() charmSlot = i; Go("charmpick") end }
        end
        return rows
    end,
    strip = function() return { { "pad", "PICK" }, { "a", "CHOOSE" }, { "b", "BACK" } } end,
})

Menu("settings", {
    title = function() return "SETTINGS" end,
    back = function() Wipe(function() pawboy.CloseScreen() end, "back") end,
    rows = function()
        local db = DB()
        return {
            { kind = "link", label = "MY STYLE", icon = "pm_" .. W.Wearing(), go = function() Go("mystyle") end },
            { kind = "section", label = "SOUND" },
            { kind = "toggle", label = "CHIRPS", get = function() return db.pawboySound ~= false end, set = function(v) db.pawboySound = v end },
            { kind = "toggle", label = "TALKING", get = function() return W.Set("talk") end, set = function(v) W.Set("talk", v) end },
            { kind = "toggle", label = "MUSIC", get = function() return W.Set("music") end, set = function(v) W.Set("music", v); Apply() end },
            -- how loud Pawboy's songs are (its own sound, not the game's music: plays with game music off)
            { kind = "volume", label = "VOLUME", get = function() return Vol() end,
              set = function(v) W.Set("musicVol", v); Apply() end, dim = function() return not W.Set("music") end },
            -- the game's own music while Pawboy is out (off: it fades away)
            { kind = "toggle", label = "GAME MUSIC", get = function() return not W.Set("hush") end,
              set = function(v) W.Set("hush", not v); Apply() end },
            { kind = "section", label = "REMINDERS" },
            { kind = "toggle", label = "NEEDS", get = function() return W.Set("needs") end, set = function(v) W.Set("needs", v) end },
            { kind = "toggle", label = "IN CHAT TOO", get = function() return W.Set("chatToo") end, set = function(v) W.Set("chatToo", v) end },
            { kind = "choice", label = "CHIRP", get = function() return W.Set("chirp") end, values = function() return W.CHIRPS end,
              set = function(v) W.Set("chirp", v); Sound(v) end, show = function(v) return W.CHIRP_LABEL[v] or v end },
            { kind = "choice", label = "QUIET", get = function() return W.Set("quiet") end, values = function() return W.QUIET_ORDER end,
              set = function(v) W.Set("quiet", v) end },
            { kind = "link", label = "ALARMS", go = function() Go("alarms") end },
            -- needs hold still in these (the same switch as in Pawnder's settings)
            { kind = "section", label = "CONTEXTUAL PAUSE" },
            { kind = "toggle", label = "PAUSE NEEDS", get = function() return db.pauseNeeds or false end, set = function(v) NS.care.Tick(); db.pauseNeeds = v end },
            { kind = "info", label = "WHEN AFK OR IN A" },
            { kind = "info", label = "DUNGEON OR RAID" },
            { kind = "section", label = "FUN" },
            { kind = "choice", label = "TEXT", get = function() return W.Set("text") end, values = function() return { "slow", "normal", "fast" } end,
              set = function(v) W.Set("text", v) end },
            { kind = "toggle", label = "START-UP", get = function() return W.Set("boot") end, set = function(v) W.Set("boot", v) end },
            { kind = "choice", label = "PET", get = function() local c = Companion(); return c and c.pawboyNudge or 0 end,
              values = function() return Range(-20, 20, 2) end,
              set = function(v) local c = Companion(); if c then c.pawboyNudge = v end end,
              show = function(v) return (v > 0 and "+" or "") .. v end },
            { kind = "choice", label = "SIZE", get = function() return tonumber(db.pawboyScale) or 1 end,
              values = function() return { 0.7, 0.8, 0.9, 1, 1.1, 1.2, 1.3, 1.5 } end,
              set = function(v) db.pawboyScale = v; pawboy:SetScale(v) end, show = Percent },
            { kind = "toggle", label = "MOTION", get = function() return W.Set("motion") end, set = function(v) W.Set("motion", v) end },
            { kind = "gap" },
            { kind = "button", label = "BREANNI'S TOUR", go = function() if hooks.pawboyTour then hooks.pawboyTour() end end },
            { kind = "button", label = "PAWNDER SETTINGS", go = function()
                pawboy:Close()
                if hooks.openWindow then hooks.openWindow("settings") end
            end },
        }
    end,
})

-- My Style: five slots, each a saved look (your Pawboy, strap and charms)
local styleSlot = 1
local function Short(id, list)
    local d = id and W.BY_ID[list][id]
    return d and Upper(d[2]) or "NONE"
end
Menu("mystyle", {
    title = function() return "MY STYLE" end,
    back = function() Go("settings", true) end,
    rows = function()
        local rows = {}
        for i = 1, 5 do
            local st = W.Style(i)
            local saved = st and st.design
            local name = Upper(W.StyleName(i))
            rows[#rows + 1] = { kind = "link", label = i .. " " .. name .. (saved and "" or " -"),
                                icon = saved and ("pm_" .. st.design) or nil,
                                go = function() styleSlot = i; Go("styleslot") end }
        end
        return rows
    end,
    strip = function() return { { "pad", "PICK" }, { "a", "OPEN" }, { "b", "BACK" } } end,
})
Menu("styleslot", {
    title = function() return Upper(W.StyleName(styleSlot)) end,
    back = function() Go("mystyle", true) end,
    edit = function(f)
        -- renaming: a real text box, for your keyboard
        local e = CreateFrame("EditBox", nil, f)
        e:SetFrameLevel(f:GetFrameLevel() + 20)
        Pos(e, f, 10, 104, SW - 20, 20)
        e:SetAutoFocus(false); e:SetMaxLetters(14)
        if not pcall(e.SetFont, e, FONT, 8, "") then e:SetFontObject("GameFontHighlightSmall") end
        e:SetTextColor(DK[1], DK[2], DK[3]); e:SetTextInsets(4, 4, 0, 0)
        local bg = e:CreateTexture(nil, "BACKGROUND"); bg:SetAllPoints(); bg:SetColorTexture(1, 1, 1, 1)
        local edge = e:CreateTexture(nil, "BACKGROUND", nil, -1); edge:SetPoint("TOPLEFT", -2, 2); edge:SetPoint("BOTTOMRIGHT", 2, -2)
        edge:SetColorTexture(DK[1], DK[2], DK[3], 1)
        local tip = e:CreateFontString(nil, "OVERLAY"); pcall(tip.SetFont, tip, FONT, 8, ""); tip:SetPoint("BOTTOMLEFT", e, "TOPLEFT", 0, 4)
        tip:SetText("TYPE A NAME, ENTER"); tip:SetTextColor(TH.settings.acc[1], TH.settings.acc[2], TH.settings.acc[3]); tip:SetShadowOffset(0, 0)
        local function Done(save)
            if save then W.RenameStyle(styleSlot, e:GetText() or ""); Sound("select") end
            e:ClearFocus(); e:Hide()
            S.styleslot.Rebuild()
        end
        e:SetScript("OnEnterPressed", function() Done(true) end)
        e:SetScript("OnEscapePressed", function() Done(false) end)
        e:Hide()
        return e
    end,
    rows = function()
        local st = W.Style(styleSlot)
        local rows = {}
        if st and st.design then
            local n = 0
            for m = 1, 5 do if st.charms and st.charms[m] then n = n + 1 end end
            rows[#rows + 1] = { kind = "section", label = "PAWBOY " .. Short(st.design, "design"):sub(1, 13) }
            rows[#rows + 1] = { kind = "section", label = "STRAP " .. Short(st.strap, "strap"):sub(1, 14) }
            rows[#rows + 1] = { kind = "section", label = "CHARMS " .. n .. " OF 5" }
        else
            rows[#rows + 1] = { kind = "section", label = "NOTHING SAVED YET" }
        end
        local saved = st and st.design
        rows[#rows + 1] = { kind = "button", label = "WEAR THIS!", go = function()
            if not saved then Sound("nope") return end
            W.LoadStyle(styleSlot); Sound("equip"); S.styleslot.Rebuild()
        end }
        -- put it on (if there's one saved) and go change things in STYLE; back comes here to save
        rows[#rows + 1] = { kind = "button", label = "CUSTOMIZE", go = function()
            if saved then W.LoadStyle(styleSlot) end
            styleFrom = "styleslot"
            GoAcross("style")
        end }
        rows[#rows + 1] = { kind = "button", label = "RENAME", go = function()
            local e = S.styleslot.edit
            local cur = W.Style(styleSlot)
            e:SetText(cur and cur.name or ""); e:Show(); e:SetFocus()
        end }
        rows[#rows + 1] = { kind = "button", label = "SAVE", go = function()
            W.SaveStyle(styleSlot); Sound("buy"); S.styleslot.Rebuild()
        end }
        return rows
    end,
    strip = function() return { { "pad", "PICK" }, { "a", "CHOOSE" }, { "b", "BACK" } } end,
})

-- alarms: your list, and a new one
local editing -- the alarm being edited (a copy), and which one it was
Menu("alarms", {
    title = function() return "ALARMS" end,
    back = function() Go("settings", true) end,
    rows = function()
        local w = W.Wallet()
        local t = { { kind = "link", label = "NEW ALARM", go = function()
            if #w.alarms >= 8 then Sound("denied") return end
            local now = date("*t")
            editing = { a = { h = (now.hour + 1) % 24, m = 0, note = "", rep = false, on = true }, i = nil }
            Go("alarm")
        end } }
        if #w.alarms > 0 then t[#t + 1] = { kind = "section", label = "YOURS" } end
        for i, a in ipairs(w.alarms) do
            local label = W.AlarmText(a) .. " " .. Upper(a.note or ""):sub(1, 9)
            t[#t + 1] = { kind = "toggle", label = label, get = function() return a.on end,
                          set = function(v) a.on = v; a.last = nil end, edit = i }
        end
        return t
    end,
    onEdit = function(row)
        local a = W.Wallet().alarms[row.edit]
        if not a then return end
        editing = { a = { h = a.h, m = a.m, note = a.note or "", rep = a.rep, on = a.on }, i = row.edit }
        Go("alarm")
    end,
    strip = function(row)
        if row and row.edit then return { { "a", "ON/OFF" }, { "pad", "EDIT" }, { "b", "BACK" } } end
        return { { "pad", "PICK" }, { "a", "SET" }, { "b", "BACK" } }
    end,
})
-- one alarm: its time, whether it repeats, and a note (typed on your keyboard)
Menu("alarm", {
    title = function() return editing and editing.i and "EDIT ALARM" or "NEW ALARM" end,
    back = function() Go("alarms", true) end,
    edit = function(f)
        -- the note: a real text box over the dialog area, for your keyboard
        local e = CreateFrame("EditBox", nil, f)
        e:SetFrameLevel(f:GetFrameLevel() + 20)
        Pos(e, f, 10, 104, SW - 20, 20)
        e:SetAutoFocus(false); e:SetMaxLetters(24)
        if not pcall(e.SetFont, e, FONT, 8, "") then e:SetFontObject("GameFontHighlightSmall") end
        e:SetTextColor(DK[1], DK[2], DK[3]); e:SetTextInsets(4, 4, 0, 0)
        local bg = e:CreateTexture(nil, "BACKGROUND"); bg:SetAllPoints(); bg:SetColorTexture(1, 1, 1, 1)
        local edge = e:CreateTexture(nil, "BACKGROUND", nil, -1); edge:SetPoint("TOPLEFT", -2, 2); edge:SetPoint("BOTTOMRIGHT", 2, -2)
        edge:SetColorTexture(DK[1], DK[2], DK[3], 1)
        local tip = e:CreateFontString(nil, "OVERLAY"); pcall(tip.SetFont, tip, FONT, 8, ""); tip:SetPoint("BOTTOMLEFT", e, "TOPLEFT", 0, 4)
        tip:SetText("TYPE A NOTE, ENTER"); tip:SetTextColor(TH.settings.acc[1], TH.settings.acc[2], TH.settings.acc[3]); tip:SetShadowOffset(0, 0)
        local function Done(save)
            if save and editing then editing.a.note = (e:GetText() or ""):sub(1, 24) end
            e:ClearFocus(); e:Hide()
            S.alarm.Rebuild()
        end
        e:SetScript("OnEnterPressed", function() Done(true) end)
        e:SetScript("OnEscapePressed", function() Done(false) end)
        e:Hide()
        return e
    end,
    rows = function()
        local a = editing and editing.a or { h = 8, m = 0, note = "", rep = false }
        local t = {
            { kind = "choice", label = "HOUR", get = function() return a.h end, values = function() return Range(0, 23, 1) end,
              set = function(v) a.h = v end, show = function(v) return ("%02d"):format(v) end },
            { kind = "choice", label = "MINUTE", get = function() return a.m end, values = function() return Range(0, 55, 5) end,
              set = function(v) a.m = v end, show = function(v) return ("%02d"):format(v) end },
            { kind = "toggle", label = "EVERY DAY", get = function() return a.rep end, set = function(v) a.rep = v end },
            { kind = "button", label = "NOTE: " .. (a.note ~= "" and Upper(a.note):sub(1, 14) or "-"), go = function()
                local e = S.alarm.edit
                e:SetText(a.note or ""); e:Show(); e:SetFocus()
            end },
            { kind = "gap" },
            { kind = "button", label = "SAVE", go = function()
                local w = W.Wallet()
                if editing.i then
                    local old = w.alarms[editing.i]
                    old.h, old.m, old.note, old.rep, old.on, old.last = a.h, a.m, a.note, a.rep, true, nil
                    table.sort(w.alarms, function(x, y) return x.h * 60 + x.m < y.h * 60 + y.m end)
                else W.AddAlarm(a.h, a.m, a.note, a.rep) end
                Sound("equip"); Go("alarms", true)
            end },
        }
        if editing and editing.i then
            t[#t + 1] = { kind = "button", label = "DELETE", go = function()
                table.remove(W.Wallet().alarms, editing.i); Sound("back"); Go("alarms", true)
            end }
        end
        return t
    end,
})

---------------------------------------------------------------------------
---------------------------------------------------------------------------
-- Start-up: every time Pawboy comes out, it boots (START-UP in its settings turns that off). The screen warms
-- up, PAWBOY drops in and bounces, a wave runs through its letters, a paw stamps in with
-- sparkles and a chime, PAWNDER fades in, little paw prints trot across, then it wipes to
-- the home screen. Any button (or a click) skips it.
-- Art: Media/pb_boot (tools/boot), sound: pb_snd_boot.
---------------------------------------------------------------------------
do
    local sc = {}
    S.boot = sc
    local f, t0, handle, done, waitSince
    local bg, dark, wipe, paw, name
    local letters, shines, sparks, tiny = {}, {}, {}, {}
    local SPARK = { { -28, -8, "pink" }, { 26, -12, "blue" }, { -22, 14, "gold" }, { 30, 10, "violet" }, { 0, -22, "pink" } }
    local SIZE = { 0, 1, 2, 1 }
    local function Clamp(v) return math.max(0, math.min(1, v)) end
    local function EaseBack(t) t = t - 1; return t * t * (2.9 * t + 1.9) + 1 end
    local function Put(tex, key, x, y, w, h)
        if key then SetArt(tex, key) end
        Pos(tex, f, x, y, w, h); tex:Show()
    end
    function sc.Build(frame, pb)
        pawboy, f = pb, frame
        bg = f:CreateTexture(nil, "BACKGROUND")
        for i = 1, 6 do
            letters[i] = f:CreateTexture(nil, "ARTWORK", nil, 1)
            shines[i] = f:CreateTexture(nil, "ARTWORK", nil, 2); pcall(shines[i].SetBlendMode, shines[i], "ADD")
        end
        paw = f:CreateTexture(nil, "ARTWORK", nil, 1)
        name = f:CreateTexture(nil, "ARTWORK", nil, 1)
        for i = 1, #SPARK do sparks[i] = f:CreateTexture(nil, "ARTWORK", nil, 3) end
        for i = 1, 14 do tiny[i] = f:CreateTexture(nil, "ARTWORK", nil, 1) end
        wipe = f:CreateTexture(nil, "OVERLAY", nil, 6); wipe:SetColorTexture(0.79, 0.86, 0.6, 1)
        dark = f:CreateTexture(nil, "OVERLAY", nil, 7); dark:SetColorTexture(0.08, 0.05, 0.12, 1)
        f:EnableMouse(true)
        f:SetScript("OnMouseUp", function() sc.Input("A") end)
        f:SetScript("OnUpdate", function()
            if t0 then sc.Tick(GetTime() - t0)
            -- (if Pawboy came out without sliding in, start anyway)
            elseif waitSince and not done and GetTime() - waitSince > 0.8 then sc.Start() end
        end)
    end
    local function HideAll()
        for i = 1, 6 do letters[i]:Hide(); shines[i]:Hide() end
        for i = 1, #sparks do sparks[i]:Hide() end
        for i = 1, 14 do tiny[i]:Hide() end
        paw:Hide(); name:Hide(); wipe:Hide()
    end
    local function Finish()
        if done then return end
        done, t0 = true, nil
        pawboy.CloseScreen()
        if hooks.pawboyScreenOn then hooks.pawboyScreenOn() end
    end
    function sc.Tick(t)
        -- 0-0.5: the backlight warms up
        dark:SetAlpha(1 - Clamp(t / 0.5) ^ 0.7)
        if t < 0.35 then return end
        -- 0.4-1.5: PAWBOY drops in and bounces; then a wave: a hop runs through the letters,
        -- and after it they keep bobbing gently
        local y = -20 + 64 * EaseBack(Clamp((t - 0.4) / 1.1))
        for i = 1, 6 do
            local x, dy = 48 + (i - 1) * 16, 0
            if t >= 1.45 then
                local h = t - 1.45 - (i - 1) * 0.07
                if h > 0 and h < 0.3 then dy = dy - 4 * math.sin(h * math.pi / 0.3) end
                dy = dy - 1.6 * Clamp((t - 1.9) / 0.4) * math.sin((t - 1.9) * 2 * math.pi / 1.1 - (i - 1) * 0.75)
            end
            do
                Pos(letters[i], f, x - 1, y + dy - 1, 18, 18)
                -- a shine sweeps across the logo just after it lands
                local sx = 38 + 116 * (t - 1.5) / 0.4
                local a = (t > 1.5 and t < 1.9) and math.max(0, 1 - math.abs(sx - (x + 8)) / 10) * 0.8 or 0
                if a > 0 then Pos(shines[i], f, x - 1, y + dy - 1, 18, 18); shines[i]:SetAlpha(a); shines[i]:Show() else shines[i]:Hide() end
            end
            letters[i]:Show()
        end
        -- 1.7: the paw stamps in (pops a little big, then settles), with sparkles
        if t >= 1.7 then
            local px = 2 * (1.35 - 0.35 * Clamp((t - 1.7) / 0.14))
            Pos(paw, f, 96 - 8.5 * px, 82 - 8 * px, 17 * px, 16 * px)
            paw:Show()
            for i, sp in ipairs(SPARK) do
                local s = t < 2.7 and SIZE[math.floor((t - 1.7) * 8 + (i - 1) * 1.3) % 4 + 1] or 0
                if s > 0 then Put(sparks[i], "boot_sp_" .. sp[3] .. s, 96 + sp[1] - s, 82 + sp[2] - s, 2 * s + 1, 2 * s + 1)
                else sparks[i]:Hide() end
            end
        end
        -- 2.2: PAWNDER fades in under it
        if t >= 2.2 then name:SetAlpha(Clamp((t - 2.2) / 0.3)); name:Show() end
        -- 2.5-3.5: little paw prints trot across the bottom
        if t >= 2.5 then
            local n = math.min(14, math.floor((t - 2.5) / 0.07) + 1)
            local fade = t < 3.6 and 1 or Clamp(1 - (t - 3.6) / 0.25)
            for i = 1, n do
                local odd = (i - 1) % 2 == 1
                Put(tiny[i], odd and "boot_tiny_pink" or "boot_tiny_purple", 18 + (i - 1) * 11, 124 + (odd and -3 or 2), 5, 5)
                tiny[i]:SetAlpha(fade)
            end
        end
        -- 3.75-4: a quick wipe down to the home screen
        if t >= 3.75 then
            Fill(wipe, f, Clamp((t - 3.75) / 0.25)); wipe:Show()
        end
        if t >= 4.0 then Finish() end
    end
    function sc.Open()
        done = false
        f:SetAlpha(1)
        HideAll()
        SetArt(bg, "boot_bg")
        Fill(bg, f); bg:Show()
        Fill(dark, f); dark:SetAlpha(1); dark:Show()
        for i = 1, 6 do
            SetArt(letters[i], "boot_c" .. i)
            SetArt(shines[i], "boot_s" .. i)
        end
        SetArt(paw, "boot_paw_c")
        Put(name, "boot_name_c", 68, 104, 56, 8); name:Hide()
        -- the screen stays off while Pawboy comes up; it boots once it's all the way up
        handle, t0, waitSince = nil, nil, GetTime()
    end
    function sc.Start()
        if done or t0 then return end
        waitSince = nil
        local db = DB()
        if PlaySoundFile and not (db and db.pawboySound == false) then
            local ok, will, h = pcall(PlaySoundFile, MEDIA .. "pb_snd_boot.ogg", "SFX")
            if ok and will then handle = h end
        end
        t0 = GetTime()
    end
    -- any button skips it
    function sc.Input()
        if done then return end
        if handle and StopSound then pcall(StopSound, handle, 150) end
        Finish()
    end
    function sc.Close() t0, waitSince = nil, nil; done = true end
    -- every time Pawboy comes out (unless it's turned off, or with reduced motion)
    hooks.pawboyBootWanted = function()
        return W.Set("boot") and Motion()
    end
    hooks.pawboyBoot = function(pb)
        pb.OpenScreen("boot")
    end
    -- Pawboy has finished sliding up: a beat later, the screen comes on
    hooks.pawboyUp = (function(prev)
        return function()
            if prev then pcall(prev) end
            if waitSince and not done and not t0 then C_Timer.After(0.15, sc.Start) end
        end
    end)(hooks.pawboyUp)
end

-- leaving the shop (Pawboy put away, combat...) stops its music
hooks.walletChanged = (function(prev)
    return function()
        if prev then pcall(prev) end
        if pawboy and pawboy.screen and pawboy.screen.Refresh then pcall(pawboy.screen.Refresh) end
    end
end)(hooks.walletChanged)
for n, d in pairs(S) do d.name = n end
for n in pairs(SHOP_FAMILY) do
    local d = S[n]
    local close = d.Close
    d.Close = function()
        if close then pcall(close) end
        C_Timer.After(0, function()
            if not (pawboy and pawboy.screen and SHOP_FAMILY[pawboy.screen.name]) then MusicStop() end
        end)
    end
end

---------------------------------------------------------------------------
-- PAWSED!: while needs are paused (Contextual pause), the home screen goes dark and the word
-- floats in the middle, its letters bobbing in a wave, until the pause ends. Meanwhile Pawboy's
-- buttons do nothing, except B, which still puts it back in your bag.
-- It waits for the boot screen, the shop and Breanni's tour. Art: Media/pb_pawsed.
---------------------------------------------------------------------------
do
    local P = { up = false }
    NS.pawboyPawsed = P
    local LETTERS, UNIT, GAP = 7, 1 / 2.4, 2.25 -- (the art has 2.4 pixels to a grid pixel; letters overlap by GAP)
    local FADE_IN, FADE_OUT, LOOP, BOB = 0.3, 0.2, 2.16, 4.5
    local TWINKLE = { { 22, 36, "gold", 0 }, { 172, 30, "pink", 0.3 }, { 38, 104, "blue", 0.55 },
                      { 160, 108, "violet", 0.8 }, { 98, 26, "gold", 0.65 }, { 120, 116, "pink", 0.15 } }
    local pb, host, grid
    local letters, stars = {}, {}
    local function Paused() return NS.care and NS.care.Paused and NS.care.Paused() ~= nil end
    local function Wanted()
        return pb:IsShown() and not pb.screen and not pb.screenDark
            and not (NS.pawboyTour.Active() or NS.pawboyTour.Want())
            and C and C.Current() ~= nil and NS.care.Pace() ~= "off" and Paused()
    end
    local function Draw()
        local t = Motion() and GetTime() / LOOP or nil -- (reduced motion: it just sits there)
        for i, l in ipairs(letters) do
            local dy = t and math.sin((t - (i - 1) * 0.1) * 2 * math.pi) * BOB or 0
            Pos(l.tex, grid, l.x, (SH - l.h) / 2 + dy, l.w, l.h)
        end
        for i, s in ipairs(TWINKLE) do
            local v = t and math.sin((t + s[4]) * 2 * math.pi) or 1
            local size = v < 0 and 0 or (v < 0.5 and 1 or 2)
            if size > 0 then
                SetArt(stars[i], "boot_sp_" .. s[3] .. size)
                Pos(stars[i], grid, s[1] - size * 1.5, s[2] - size * 1.5, size * 3 + 1.5, size * 3 + 1.5)
            end
            stars[i]:SetShown(size > 0)
        end
    end
    local function Build()
        host = CreateFrame("Frame", nil, pb.lcd)
        host:SetAllPoints()
        host:SetFrameLevel(pb.host:GetFrameLevel()) -- (over the home screen and the pet, under the case and the tour)
        host:EnableMouse(true) -- (clicks stop here)
        if host.SetClipsChildren then host:SetClipsChildren(true) end
        host:Hide()
        local dark = host:CreateTexture(nil, "BACKGROUND")
        dark:SetAllPoints(); dark:SetColorTexture(0.08, 0.04, 0.13, 0.76)
        grid = CreateFrame("Frame", nil, host)
        grid:SetSize(SW, SH)
        local total = 0
        for i = 1, LETTERS do
            local tex = grid:CreateTexture(nil, "ARTWORK", nil, i % 2 == 0 and 2 or 1)
            local a = SetArt(tex, "pawsed_" .. i)
            local w, h = a and a[6] * UNIT or 20, a and a[7] * UNIT or 26
            letters[i] = { tex = tex, x = total, w = w, h = h }
            total = total + w - GAP
        end
        local left = (SW - (total + GAP)) / 2
        for _, l in ipairs(letters) do l.x = l.x + left end
        for i = 1, #TWINKLE do stars[i] = grid:CreateTexture(nil, "ARTWORK", nil, 0) end
        host:SetScript("OnUpdate", function(_, dt)
            if pb.screen or NS.pawboyTour.Active() then P.up = false; host:Hide() return end -- (something else has the screen)
            local a = host:GetAlpha() + (P.up and dt / FADE_IN or -dt / FADE_OUT)
            if a <= 0 then host:Hide() return end
            host:SetAlpha(math.min(1, a))
            Draw()
        end)
    end
    local function Show(on)
        if P.up == on then return end
        P.up = on
        if on then
            if not host then Build() end
            -- (the grid is the size of the other screens' on this Pawboy)
            grid:SetScale(pb.grid:GetScale())
            grid:ClearAllPoints(); grid:SetPoint(pb.grid:GetPoint(1))
            if not host:IsShown() then host:SetAlpha(0.01); host:Show() end
            Draw()
        elseif pb.pending and not pb.screen then -- (a reminder that came in meanwhile)
            local p = pb.pending
            pb.pending = false
            pb.Say(p[1], p[2])
        end
    end
    function P.Active() return P.up end
    -- once a second while Pawboy's out, and whenever its screen changes
    function P.Sync(pawb)
        pb = pawb
        Show(Wanted() and true or false)
    end
end

---------------------------------------------------------------------------
-- Breanni's tour: the first time Pawboy comes on with a companion out (once for your
-- account), Breanni leans on her talk box and walks you through it: the needs, each
-- button in turn, and petting. Whatever she's talking about is lit; the rest of the
-- screen dims. A (or a click on the screen): next, or finish her typing. B: skip.
-- /pawnder tour, or BREANNI'S TOUR in Pawboy's settings, shows it again.
---------------------------------------------------------------------------
local TOUR = {
    { at = "low", look = "talk4", text = "Well, hello! I'm Breanni. Let me show you your Pawboy!" },
    { at = "low", look = "talk2", hole = "meters", text = "{pet} has four needs: food, fun, energy and love." },
    { at = "mid", look = "talk2", hole = 1, text = "SNACK shares a treat when it's hungry." },
    { at = "mid", look = "talk3", hole = 2, text = "PLAY with a toy for fun. It's tiring, though!" },
    { at = "mid", look = "talk4", hole = 3, text = "CUDDLE fills up its love. Everyone needs a hug!" },
    { at = "mid", look = "idle", hole = 4, text = "NAP tucks it in to get its energy back." },
    { at = "mid", look = "talk4", hole = 5, text = "Caring earns coins. Spend them in my SHOP on treats and toys!" },
    { at = "mid", look = "talk2", hole = 6, text = "SETTINGS: reminders, your style and more." },
    { at = "low", look = "talk4", hole = "pet", text = "And press UP, then A, to pet {pet}. Have fun!" },
}
-- where her talk box sits: along the bottom, just under the meters, or at the very top
local TOUR_TOP = { low = DLG_TOP, mid = 30, top = 0 }
local tour = { on = false, step = 0 }
NS.pawboyTour = tour
local GOLD = RGB("#f0b43c")
local function TourBuild(host)
    local f = CreateFrame("Frame", nil, host)
    f:SetAllPoints(host)
    -- the dim, in four pieces round whatever's lit, and a gold edge round it
    local dim, edge = {}, {}
    for i = 1, 4 do
        dim[i] = f:CreateTexture(nil, "BACKGROUND")
        dim[i]:SetColorTexture(0.09, 0.05, 0.13, 0.62)
        edge[i] = f:CreateTexture(nil, "BORDER")
        edge[i]:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 1)
    end
    local function Piece(t, x, y, w, h)
        if w <= 0 or h <= 0 then t:Hide() return end
        t:ClearAllPoints(); t:SetPoint("TOPLEFT", f, "TOPLEFT", x, -y); t:SetSize(w, h); t:Show()
    end
    function f.Light(r)
        local L, T, R, B = -FILL, -FILL, SW + FILL, SH + FILL
        if not r then
            Piece(dim[1], L, T, R - L, B - T)
            for i = 2, 4 do dim[i]:Hide() end
            for i = 1, 4 do edge[i]:Hide() end
            return
        end
        local x, y, w, h = r[1], r[2], r[3], r[4]
        Piece(dim[1], L, T, R - L, y - T)                 -- above
        Piece(dim[2], L, y + h, R - L, B - y - h)         -- below
        Piece(dim[3], L, y, x - L, h)                     -- left
        Piece(dim[4], x + w, y, R - x - w, h)             -- right
        Piece(edge[1], x, y, w, 1); Piece(edge[2], x, y + h - 1, w, 1)
        Piece(edge[3], x, y, 1, h); Piece(edge[4], x + w - 1, y, 1, h)
    end
    -- her talk box, in a holder moved up or down the screen
    local holder = CreateFrame("Frame", nil, f)
    holder:SetSize(SW, SH)
    holder:SetFrameLevel(f:GetFrameLevel() + 3)
    -- Breanni, leaning on its top edge (behind the box), and her folded arms again over it
    local bust = CreateFrame("Frame", nil, f)
    bust:SetSize(SW, SH); bust:SetFrameLevel(f:GetFrameLevel() + 2)
    local arms = CreateFrame("Frame", nil, f)
    arms:SetSize(SW, SH); arms:SetFrameLevel(f:GetFrameLevel() + 14)
    local BW = 46
    local BH = BW * 228 / 255
    local ARM = 0.66 -- (her arms: the bottom third of each picture)
    local faces = {}
    for _, key in ipairs({ "idle", "talk2", "talk3", "talk4", "blink2", "blink3" }) do
        faces[key] = Img(bust, "keeper_" .. key, 0, 0, BW, BH, "ARTWORK", (key == "blink2" or key == "blink3") and 4 or 3)
    end
    local armTex = Img(arms, "keeper_idle", 0, 0, BW, BH * (1 - ARM), "ARTWORK", 5)
    local a = NS.SHOP_ART and NS.SHOP_ART.keeper_idle
    if a then armTex:SetTexCoord(a[2], a[3], a[4] + (a[5] - a[4]) * ARM, a[5]) end
    f.dialog = Dialog(holder)
    -- B SKIP and how far along you are, in a little pill by the box
    local pill = CreateFrame("Frame", nil, f)
    pill:SetAllPoints(f); pill:SetFrameLevel(f:GetFrameLevel() + 15)
    local pillBox = Box(pill, 0, 0, 1, 1, { 1, 0.98, 0.94, 0.95 }, DK, 1, "ARTWORK")
    local pillB = Img(pill, "b_light", 0, 0, 10, 10, "OVERLAY")
    local pillText = Text(pill, 0, 0, "", DK)
    local slideT, dlgTop, look = 0, DLG_TOP, "idle"
    local blinkT = 0
    function f.Place(at, step, n)
        dlgTop = TOUR_TOP[at] or DLG_TOP
        holder:ClearAllPoints(); holder:SetPoint("TOPLEFT", f, "TOPLEFT", 0, DLG_TOP - dlgTop) -- (up is +y)
        local showHer = at ~= "top" -- (at the very top there's no room above the box for her)
        bust:SetShown(showHer); arms:SetShown(showHer)
        local bx, by = SW - 60, dlgTop + 22 - BH
        for _, t in pairs(faces) do Pos(t, bust, bx, by, BW, BH) end
        Pos(armTex, arms, bx, by + BH * ARM, BW, BH * (1 - ARM))
        -- (just over her name plate; below the box when it's at the very top)
        local label = ("SKIP %d/%d"):format(step, n)
        local py = (at == "top") and (dlgTop + DLG_H + 2) or (dlgTop - 1)
        local pw = 2 + 10 + 2 + #label * 8 + 3
        pillBox:Place(6, py, pw, 13)
        Pos(pillB, pill, 8, py + 1.5, 10, 10)
        pillText:SetText(label); Pos(pillText, pill, 21, py + 3)
    end
    function f.Look(key) look = key or "idle" end
    function f.SlideIn() slideT = GetTime() end
    local talkOn = false
    f.dialog.talker = function(on) talkOn = on end
    f:SetScript("OnUpdate", function()
        local now = GetTime()
        local talking = talkOn and Motion()
        local show = talking and ((math.floor(now / 0.18) % 2 == 0) and "talk2" or "talk3") or look
        for key, t in pairs(faces) do if key ~= "blink2" and key ~= "blink3" then t:SetShown(key == show) end end
        if now > blinkT + 4 then blinkT = now + math.random() * 2 end
        local bt = (show == "idle" and Motion()) and (now - blinkT) or -1
        local shut = bt >= 0.05 and bt < 0.13
        faces.blink2:SetShown(shut)
        faces.blink3:SetShown(not shut and bt >= 0 and bt < 0.18)
        -- she comes in from the right at the start
        local p = Motion() and math.min(1, (now - slideT) / 0.35) or 1
        local dx = (1 - p) ^ 2 * 70
        bust:ClearAllPoints(); bust:SetPoint("TOPLEFT", f, "TOPLEFT", dx, 0)
        arms:ClearAllPoints(); arms:SetPoint("TOPLEFT", f, "TOPLEFT", dx, 0)
    end)
    return f
end

function tour.Want()
    local db = DB()
    if not db or db.tourSeen then return false end
    return C and C.Current and C.Current() ~= nil
end
function tour.Active() return tour.on end
local function TourShow()
    local st = TOUR[tour.step]
    local f = tour.f
    if not st or not f then return end
    local cur = C.Current and C.Current()
    local name = cur and C.Display(cur) or "your companion"
    f.Place(st.at, tour.step, #TOUR)
    f.Look(st.look)
    if pawboy and pawboy.TourPick then pawboy.TourPick(st.hole) end
    local r = st.hole and pawboy and pawboy.TourRect and pawboy.TourRect(st.hole) or nil
    -- (what's lit stops at her box's top edge: the pet stands behind it)
    local top = TOUR_TOP[st.at] or DLG_TOP
    if r and r[2] < top and r[2] + r[4] > top + 16 then r[4] = top + 16 - r[2] end
    f.Light(r)
    f.dialog:Say((st.text:gsub("{pet}", name)))
end
function tour.Stop(seen)
    if seen then local db = DB(); if db then db.tourSeen = true end end
    tour.on = false
    if tour.f then tour.f.dialog:Hide() end
    if pawboy and pawboy.TourHost then pawboy.TourHost(false) end
    if pawboy and pawboy.TourPick then pawboy.TourPick(false) end
end
function tour.Start(pb)
    pawboy = pb or pawboy
    if not (pawboy and pawboy.TourHost) then return false end
    local host = pawboy.TourHost(true)
    if not tour.f then tour.f = TourBuild(host) end
    tour.on, tour.step = true, 1
    tour.f.SlideIn()
    TourShow()
    return true
end
-- Pawboy's buttons, while she's talking. True: she took it.
function tour.Input(btn)
    if not tour.on then return false end
    local d = tour.f and tour.f.dialog
    if btn == "B" then Sound("back"); tour.Stop(true) return true end
    if btn ~= "A" then return true end -- (the d-pad waits while she talks)
    if d and d:Typing() then d:Finish() return true end
    if tour.step >= #TOUR then Sound("select"); tour.Stop(true) return true end
    Sound("shop_move")
    tour.step = tour.step + 1
    TourShow()
    return true
end
hooks.pawboyShown = (function(prev)
    return function(on)
        if prev then pcall(prev, on) end
        if not on and tour.on then tour.Stop(false) end -- (put away halfway: she'll start over next time)
    end
end)(hooks.pawboyShown)
