# zed-copy-file-macos

Настройка редактора **Zed** на macOS, чтобы при нажатии `Cmd+C` на файле или папке в дереве проекта (`ProjectPanel`) копировался **сам файл** в системный буфер обмена macOS, а не только путь или внутренняя ссылка.

## Зачем это нужно

В Zed стандартное действие `project_panel::Copy` работает только через внутренний буфер редактора: файл можно вставить (`Cmd+V`) в другую папку внутри Zed, но нельзя вставить в **Telegram, Finder, Slack, Mail** и другие приложения macOS.

## Что делает скрипт

Скрипт настраивает `Cmd+C` в контексте `ProjectPanel && not_editing` через `action::Sequence`:
1. `project_panel::Copy` — сохраняет копирование во внутренний буфер Zed (вставка `Cmd+V` внутри дерева проекта продолжает работать).
2. `workspace::CopyPath` — передаёт путь к выбранному файлу/папке.
3. `task::Spawn` — тихо в фоне запускает JXA-скрипт (`osascript -l JavaScript`), который кладёт в `NSPasteboard` файловые объекты (`NSURL`).

Поддерживаются одиночный выбор, несколько файлов и папки.

## Быстрая установка (в одну команду)

```bash
curl -fsSL https://raw.githubusercontent.com/strikeback/zed-copy-file-macos/main/setup-zed-copy-file.sh | bash
```

Или локально:

```bash
chmod +x setup-zed-copy-file.sh
./setup-zed-copy-file.sh
```

## Что именно изменяется

- `~/.config/zed/copy-file-to-clipboard.sh` — скрипт записи файлов в системный буфер обмена macOS (`NSPasteboard`).
- `~/.config/zed/tasks.json` — задача `"Copy file to macOS clipboard"`.
- `~/.config/zed/keymap.json` — привязки `cmd-c`, `cmd-x`, `cmd-v` для `ProjectPanel && not_editing`.

Существующие конфиги и комментарии в JSONC сохраняются, повторный запуск скрипта безопасен (идемпотентен).

## Примечание

Если файла `~/.config/zed/tasks.json` раньше не было и скрипт создал его с нуля, перезапустите Zed (`Cmd+Q` → открыть снова), чтобы редактор подхватил новую задачу.
