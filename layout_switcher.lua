-- layout_switcher.lua
-- Перепечатывает текст, набранный в неверной раскладке.
-- EN->RU: "ghbdtn" -> "привет"
-- RU->EN: "привет" -> "ghbdtn"
-- Использование: выделить текст, нажать хоткей.

local M = {}

-- Карты соответствия клавиш (macOS Russian + US QWERTY)
local en_lower = "qwertyuiop[]asdfghjkl;'zxcvbnm,./`"
local ru_lower = "йцукенгшщзхъфывапролджэячсмитьбю.ё"

local en_upper = "QWERTYUIOP{}ASDFGHJKL:\"ZXCVBNM<>?~"
local ru_upper = "ЙЦУКЕНГШЩЗХЪФЫВАПРОЛДЖЭЯЧСМИТЬБЮ,Ё"

-- Символы, которые на US-клавиатуре дают те же клавиши, что и русские знаки
-- (shift-цифры и т.п.) — для EN->RU
local en_shift_sym = "!@#$%^&*()_+"
local ru_shift_sym = "!\"№;%:?*()_+"

-- Разбить строку на UTF-8 символы
local function chars(s)
  local t = {}
  for _, cp in utf8.codes(s) do t[#t+1] = utf8.char(cp) end
  return t
end

local function build_map(from, to)
  local m = {}
  local f, t = chars(from), chars(to)
  for i = 1, #f do m[f[i]] = t[i] end
  return m
end

local en2ru = build_map(en_lower, ru_lower)
local en2ru_up = build_map(en_upper, ru_upper)
local ru2en = build_map(ru_lower, en_lower)
local ru2en_up = build_map(ru_upper, en_upper)

for k, v in pairs(build_map(en_shift_sym, ru_shift_sym)) do en2ru[k] = v; en2ru_up[k] = v end
for k, v in pairs(build_map(ru_shift_sym, en_shift_sym)) do ru2en[k] = v; ru2en_up[k] = v end

-- Знаки препинания: на RU-раскладке , = б, . = ю (уже в основных картах)
-- Здесь добавляем те, что на US дают < > и ` ~
en2ru["<"] = "Б"
en2ru[">"] = "Ю"
ru2en["б"] = ","
ru2en["ю"] = "."
ru2en["Б"] = "<"
ru2en["Ю"] = ">"
en2ru["`"] = "ё"
en2ru["~"] = "Ё"
ru2en["ё"] = "`"
ru2en["Ё"] = "~"

local function transliterate(text, map)
  local out = {}
  for _, cp in utf8.codes(text) do
    local ch = utf8.char(cp)
    out[#out + 1] = map[ch] or ch
  end
  return table.concat(out)
end

-- Объединённые карты (строчные + заглавные + спецсимволы)
local function merge(a, b)
  local m = {}
  for k, v in pairs(a) do m[k] = v end
  for k, v in pairs(b) do m[k] = v end
  return m
end

local EN2RU = merge(en2ru, en2ru_up)
local RU2EN = merge(ru2en, ru2en_up)

function M.en_to_ru(text) return transliterate(text, EN2RU) end
function M.ru_to_en(text) return transliterate(text, RU2EN) end

-- Определяем, в какую сторону конвертировать, по доле кириллицы
-- Считаем байты: кириллица в UTF-8 = 2 байта, первый 0xD0/0xD1.
local function cyrillic_ratio(text)
  local cyr, latin = 0, 0
  local i, n = 1, #text
  while i <= n do
    local b = text:byte(i)
    if b == 0xD0 or b == 0xD1 then
      cyr = cyr + 1
      i = i + 2
    elseif (b >= 65 and b <= 90) or (b >= 97 and b <= 122) then
      latin = latin + 1
      i = i + 1
    else
      i = i + 1
    end
  end
  local total = cyr + latin
  if total == 0 then return 0 end
  return cyr / total
end

-- Читаем выделенный текст через буфер обмена (безопасно для не-ASCII)
local function with_clipboard(fn)
  local hs = _G.hs
  local saved = hs.pasteboard.getContents()
  hs.eventtap.keyStroke({ "cmd" }, "c", 0)
  hs.timer.usleep(80000)
  local sel = hs.pasteboard.getContents()
  local result = fn(sel)
  if result and result ~= sel then
    hs.pasteboard.setContents(result)
    hs.timer.usleep(40000)
    hs.eventtap.keyStroke({ "cmd" }, "v", 0)
    hs.timer.usleep(40000)
    if saved ~= nil then hs.pasteboard.setContents(saved) end
  else
    if saved ~= nil then hs.pasteboard.setContents(saved) end
  end
end

function M.convert()
  with_clipboard(function(sel)
    if not sel or sel == "" then
      hs.alert.show("Ничего не выделено")
      return nil
    end
    local ratio = cyrillic_ratio(sel)
    -- если преимущественно латиница -> в русский, иначе -> в латиницу
    local converted
    if ratio < 0.5 then
      converted = M.en_to_ru(sel)
    else
      converted = M.ru_to_en(sel)
    end
    return converted
  end)
end

return M
