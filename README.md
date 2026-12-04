# LayoutSwitcher ⌨️

Автоматическое исправление раскладки на macOS: если набрал в латинской раскладке, а хотел по-русски — выдели текст и нажми **Ctrl+Alt+R**.

- `ghbdtn` → `привет`
- `Ctqxfc` → `Сейчас`
- `Ghbdtn!` → `Привет!`
- Обратно: `привет` → `ghbdtn`

## Как работает

1. Выделяешь текст в любом приложении (TextEdit, Telegram, Chrome, Figma, Cursor…).
2. Нажимаешь горячую клавишу `Ctrl+Alt+R`.
3. Скрипт читает выделение через буфер обмена, определяет направление (латиница → кириллица или наоборот), конвертирует по таблице ЙЦУКЕН ↔ QWERTY и вставляет результат обратно.

Направление определяется автоматически по доле кириллицы: если больше латиницы — конвертирует в русский, если больше кириллицы — в латиницу.

## Установка

1. Установи [Hammerspoon](https://www.hammerspoon.org/):
   ```
   brew install --cask hammerspoon
   ```
   или скачай с сайта.
2. Скопируй `layout_switcher.lua` в `~/.hammerspoon/`.
3. Добавь в `~/.hammerspoon/init.lua`:
   ```lua
   local ls = require("layout_switcher")

   hs.hotkey.bind({ "ctrl", "alt" }, "R", function()
     ls.convert()
   end)
   ```
4. Запусти Hammerspoon и выдай ему разрешение **Универсальный доступ**
   (System Settings → Privacy & Security → Accessibility → Hammerspoon ✓).
5. Перезапусти Hammerspoon.

## Использование

Выдели текст → `Ctrl+Alt+R`.

## Меню в трее

`init.lua` добавляет иконку ⌨️ в строку меню с пунктом «Перепечатать выделенное».

## Файлы

- `layout_switcher.lua` — модуль конвертации (таблицы + логика).
- `init.lua.example` — пример подключения в конфиг Hammerspoon.
