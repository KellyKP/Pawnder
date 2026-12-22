-- Pawnder: Breanni's voice.
-- She "speaks" in little Game Boy syllables, Animal Crossing style: every word is split
-- into beats (KELLY -> KE RI, APPLE -> A PU RU), and each sentence gets a small tune on
-- a five-note scale (stress on each word's first beat, a gentle settle, and an ending
-- that rises for "!" and "?" and falls for "."). The same line always gets the same tune.
-- The sounds are Media\voice\v_<consonant>_<vowel><note>.ogg (consonant "0" for a bare
-- vowel; notes 0-4 are E4 G4 A4 B4 D5). They were synthesized, not recorded.
local _, NS = ...
local V = {}
NS.voice = V

local PATH = "Interface\\AddOns\\Pawnder\\Media\\voice\\v_"
local VOW = { A = "a", E = "e", I = "i", O = "o", U = "u" }
local VOWEL_OF = { A = "a", E = "e", I = "i", O = "o", U = "u", Y = "i" }
-- sounds that share a recording
local SAME = { C = "K", Q = "K", X = "K", L = "R", Z = "S", V = "F" }
-- two letters, one sound
local PAIR = { WH = "W", TH = "T", SH = "S", CH = "J", PH = "F", CK = "K" }

local function isVowel(c) return c ~= "" and VOW[c] ~= nil end

-- a word's beats: { {at = letter index (0-based), c = consonant or "", v = vowel}, ... }
function V.Beats(word)
    local w = word:upper()
    local n = #w
    local out = {}
    local function at(i) return w:sub(i + 1, i + 1) end -- 0-based, "" past the end
    -- a silent E at the end of a longer word (APPLE, MAKE): the consonant before takes a short "u"
    local silent = n > 3 and at(n - 1) == "E" and not isVowel(at(n - 2))
    local i = 0
    while i < n do
        local ch = at(i)
        if not ch:match("%a") then
            i = i + 1
        elseif isVowel(ch) then
            out[#out + 1] = { at = i, c = "", v = VOWEL_OF[ch] }; i = i + 1
        elseif ch == "H" and i == n - 1 and i > 0 and isVowel(at(i - 1)) then
            i = i + 1 -- OH, AH: the H is just breath
        elseif PAIR[w:sub(i + 1, i + 2)] then
            ch = PAIR[w:sub(i + 1, i + 2)]; i = i + 1
            local j = i
            local nxt = at(j + 1)
            local c = SAME[ch] or ch
            if nxt ~= "" and (isVowel(nxt) or nxt == "Y") and not (silent and j + 1 == n - 1) then
                out[#out + 1] = { at = i - 1, c = c, v = VOWEL_OF[nxt] }; i = j + 2
            else
                out[#out + 1] = { at = i - 1, c = c, v = "u" }; i = j + 1
            end
        else
            -- a consonant: doubles (LL, PP) count once
            local j = i
            while j + 1 < n and at(j + 1) == ch do j = j + 1 end
            local nxt = at(j + 1)
            local c = SAME[ch] or ch
            if ch == "Y" and (nxt == "" or not isVowel(nxt)) then
                out[#out + 1] = { at = i, c = "", v = "i" }; i = j + 1
            elseif nxt ~= "" and (isVowel(nxt) or nxt == "Y") and not (silent and j + 1 == n - 1) then
                out[#out + 1] = { at = i, c = c, v = VOWEL_OF[nxt] }; i = j + 2
            else
                out[#out + 1] = { at = i, c = c, v = "u" }; i = j + 1
                if silent and j + 1 == n - 1 then i = n end
            end
        end
    end
    return out
end

-- CRC-32 of a word: picks each word's own little stress pattern (the same every time)
-- (plain arithmetic, so it gives the same numbers everywhere)
local function bxor(a, b)
        local r, p = 0, 1
        for _ = 1, 32 do
            local x, y = a % 2, b % 2
            if x ~= y then r = r + p end
            a, b, p = (a - x) / 2, (b - y) / 2, p * 2
        end
        return r
end
local CRC = {}
for i = 0, 255 do
    local c = i
    for _ = 1, 8 do
        if c % 2 == 1 then c = bxor((c - 1) / 2, 0xEDB88320) else c = c / 2 end
    end
    CRC[i] = c % 4294967296
end
local function crc32(s)
    local c = 0xFFFFFFFF
    for k = 1, #s do
        local idx = bxor(c % 256, s:byte(k)) % 256
        c = bxor(math.floor(c / 256), CRC[idx]) % 4294967296
    end
    return bxor(c, 0xFFFFFFFF) % 4294967296
end
V.crc32 = crc32

-- a sentence's notes (0-4), one per beat. words: { {st, word, after}, ... }
local function Melody(words)
    local last = words[#words]
    local done = last and last[3] or ""
    local base = done == "!" and 3 or 2 -- excited sentences sit a step higher
    local nb = 0
    for _, wd in ipairs(words) do nb = nb + #V.Beats(wd[2]) end
    local plan, seen = {}, 0
    for _, wd in ipairs(words) do
        local bs = V.Beats(wd[2])
        local h = crc32(wd[2]:upper())
        local drift = (seen > nb * 0.6 and done ~= "?") and -1 or 0 -- the line settles as it goes
        for k = 0, #bs - 1 do
            local n
            if k == 0 then n = base + drift + ((h % 3 ~= 0) and 1 or 0)          -- stress on the first beat
            elseif #bs > 2 and k == 1 and h % 2 == 1 then n = base + drift + 1   -- some words hold it up
            else n = base + drift - (k % 2) end                                  -- then step back down
            plan[#plan + 1] = { n = n, after = wd[3], lastBeat = k == #bs - 1 }
            seen = seen + 1
        end
    end
    -- endings
    if #plan > 0 then
        if done == "!" then
            plan[#plan].n = 4
            if #plan > 1 then plan[#plan - 1].n = 3 end
        elseif done == "?" then
            plan[#plan].n = 4
            if #plan > 1 then plan[#plan - 1].n = 2 end
        elseif done == "." then plan[#plan].n = 0
        else plan[#plan].n = 1 end
    end
    -- commas dip
    for _, p in ipairs(plan) do
        if p.lastBeat and p.after == "," then p.n = math.max(0, p.n - 1) end
    end
    local notes = {}
    for i, p in ipairs(plan) do notes[i] = math.min(4, math.max(0, p.n)) end
    return notes
end
V.Melody = Melody

-- one line of text -> { {at = letter index (0-based), file = path}, ... }
local ENDS = { ["."] = true, ["!"] = true, ["?"] = true, [""] = true }
function V.Line(text)
    local words, i, n = {}, 1, #text
    while i <= n do
        if text:sub(i, i):match("%a") then
            local j = i
            while j <= n and text:sub(j, j):match("[%a']") do j = j + 1 end
            words[#words + 1] = { i - 1, (text:sub(i, j - 1):gsub("'", "")), text:sub(j, j) }
            i = j
        else
            i = i + 1
        end
    end
    -- sentences end at . ! ? (and at the end of the line)
    local sents, cur = {}, {}
    for _, w in ipairs(words) do
        cur[#cur + 1] = w
        if ENDS[w[3]] then sents[#sents + 1] = cur; cur = {} end
    end
    if #cur > 0 then sents[#sents + 1] = cur end
    local out = {}
    for _, sw in ipairs(sents) do
        local notes, k = Melody(sw), 0
        for _, w in ipairs(sw) do
            for _, b in ipairs(V.Beats(w[2])) do
                k = k + 1
                out[#out + 1] = { at = w[1] + b.at, file = PATH .. (b.c ~= "" and b.c or "0") .. "_" .. b.v .. notes[k] .. ".ogg" }
            end
        end
    end
    return out
end

-- a dialog's lines (typed one after another) -> beats keyed to the running letter count
function V.Plan(lines)
    local out, off = {}, 0
    for _, l in ipairs(lines) do
        for _, b in ipairs(V.Line(l)) do out[#out + 1] = { at = off + b.at, file = b.file } end
        off = off + #l
    end
    return out
end

-- play a beat; the one before fades out over 70 ms as this one starts, so they blend
-- (the sounds themselves start softly and end in long round tails, and each one's pitch
-- eases toward the middle of her range at its end, so neighbours meet close together)
local BLEND = 70
local playing
function V.Play(file)
    if playing and StopSound then pcall(StopSound, playing, BLEND) end
    playing = nil
    if not PlaySoundFile then return end
    local ok, will, handle = pcall(PlaySoundFile, file, "SFX")
    if ok and will then playing = handle end
end
function V.Stop()
    if playing and StopSound then pcall(StopSound, playing, 40) end
    playing = nil
end
