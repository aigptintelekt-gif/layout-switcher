-- autofix.lua
-- Автоперепечатывание раскладки "на лету".
-- Копит набранное слово; при разделителе (пробел, Enter, пунктуация)
-- проверяет: если слово бессмысленно в текущей раскладке, но осмысленно
-- в перевёрнутой — заменяет его.

local M = {}

local dict = require("autofix_dict")
local RU, EN = {}, {}
for w in dict.ru:gmatch("%S+") do RU[w] = true end
for w in dict.en:gmatch("%S+") do EN[w] = true end

-- карты раскладки (macOS Russian + US QWERTY)
local en_lower = "qwertyuiop[]asdfghjkl;'zxcvbnm,./`"
local ru_lower = "йцукенгшщзхъфывапролджэячсмитьбю.ё"
local en_upper = "QWERTYUIOP{}ASDFGHJKL:\"ZXCVBNM<>?~"
local ru_upper = "ЙЦУКЕНГШЩЗХЪФЫВАПРОЛДЖЭЯЧСМИТЬБЮ,Ё"

local function chars(s)
  local t = {}
  for _, cp in utf8.codes(s) do t[#t+1] = utf8.char(cp) end
  return t
end
local function build_map(from, to)
  local m, f, t = {}, chars(from), chars(to)
  for i = 1, #f do m[f[i]] = t[i] end
  return m
end
local EN2RU = build_map(en_lower, ru_lower)
local RU2EN = build_map(ru_lower, en_lower)
for k, v in pairs(build_map(en_upper, ru_upper)) do EN2RU[k] = v end
for k, v in pairs(build_map(ru_upper, en_upper)) do RU2EN[k] = v end
EN2RU["<"]="Б"; EN2RU[">"]="Ю"; EN2RU["`"]="ё"; EN2RU["~"]="Ё"
RU2EN["б"]=","; RU2EN["ю"]="."; RU2EN["Б"]="<"; RU2EN["Ю"]=">"
RU2EN["ё"]="`"; RU2EN["Ё"]="~"

local function translit(s, map)
  local o = {}
  for _, cp in utf8.codes(s) do
    local ch = utf8.char(cp)
    o[#o+1] = map[ch] or ch
  end
  return table.concat(o)
end

local function is_cyr(w)
  for _, cp in utf8.codes(w) do
    if cp >= 0x0400 and cp <= 0x04FF then return true end
  end
  return false
end

local function is_letter_char(ch)
  local cp = utf8.codepoint(ch)
  return (cp >= 65 and cp <= 90) or (cp >= 97 and cp <= 122)
      or (cp >= 0x0410 and cp <= 0x044F) or cp == 0x0401 or cp == 0x0451
end

-- Знак в текущей раскладке может быть буквой в другой:
-- ; -> ж, ' -> э, , -> б, . -> ю, [ -> х, ] -> ъ, ` -> ё, : -> Ж, " -> Э и т.п.
local function other_letter(ch)
  local a = EN2RU[ch]
  if a and is_letter_char(a) then return true end
  local b = RU2EN[ch]
  if b and is_letter_char(b) then return true end
  return false
end

-- символ является частью слова, если это буква в любой из двух раскладок
local function is_word_char(ch)
  return is_letter_char(ch) or other_letter(ch)
end

-- вернуть исправленное слово или nil
local function decide(word)
  if (utf8.len(word) or #word) < 2 then return nil end
  local lw = word:lower()
  if is_cyr(lw) then
    local cand = translit(lw, RU2EN)
    if EN[cand] and not RU[lw] then
      return translit(word, RU2EN)
    end
  else
    local cand = translit(lw, EN2RU)
    if RU[cand] and not EN[lw] then
      return translit(word, EN2RU)
    end
  end
  return nil
end

local buffer = ""
local enabled = true
local busy = false      -- во время собственной вставки
local tap

local function reset() buffer = "" end

-- заменить набранное слово (вместе с его видимым текстом) на fixed и вставить delim
local function do_replace(word, fixed, delim)
  busy = true
  local n = utf8.len(word) or #word
  for _ = 1, n do
    hs.eventtap.keyStroke({}, "delete", 0)
  end
  if fixed ~= "" or delim ~= "" then
    hs.eventtap.keyStrokes(fixed .. delim)
  end
  busy = false
end

-- Вызывается, когда пришёл разделитель delim.
-- Возвращает true, если событие разделителя было перехвачено.
local function flush(delim)
  if buffer == "" then return false end
  local word = buffer
  reset()
  local fixed = decide(word)
  if fixed then
    hs.timer.doAfter(0.01, function() do_replace(word, fixed, delim) end)
    return true
  end
  return false
end

local function handler(ev)
  if not enabled or busy then return false end
  local typ = ev:getType()
  if typ ~= hs.eventtap.event.types.keyDown then return false end
  local flags = ev:getFlags()
  if flags.cmd or flags.ctrl or flags.alt or flags.fn then
    reset()
    return false
  end

  local kc = ev:getKeyCode()
  local cs = ev:getCharacters() or ""

  -- Backspace
  if kc == 51 then
    local n = utf8.len(buffer) or #buffer
    if n > 0 then
      local t = chars(buffer)
      t[#t] = nil
      buffer = table.concat(t)
    end
    return false
  end

  -- Esc: только сброс
  if kc == 53 then
    reset()
    return false
  end

  -- Enter / Tab: сброс без замены (как раньше)
  if kc == 36 or kc == 48 then
    reset()
    return false
  end

  -- Разделители: пробел или символ, не являющийся буквой ни в одной раскладке
  local is_delim = (kc == 49) or ((utf8.len(cs) or #cs) == 1 and not is_word_char(cs))
  if is_delim then
    return flush(cs)
  end

  -- символ-буква (в любой раскладке) — копим в буфер
  if (utf8.len(cs) or #cs) == 1 then
    buffer = buffer .. cs
    -- ограничим буфер
    local n = utf8.len(buffer) or #buffer
    if n > 40 then
      local t = chars(buffer)
      buffer = table.concat(t, "", #t - 40 + 1)
    end
  end
  return false
end

-- API для офлайн-тестов (не используется в рантайме)
M._decide = decide
M._is_word_char = is_word_char

function M.start()
  if tap then return end
  tap = hs.eventtap.new({ hs.eventtap.event.types.keyDown }, handler):start()
end

function M.stop()
  if tap then tap:stop(); tap = nil end
end

function M.toggle()
  enabled = not enabled
  reset()
  hs.alert.show(enabled and "Авто-раскладка ВКЛ" or "Авто-раскладка ВЫКЛ")
end

function M.isEnabled() return enabled end

return M
