#!/usr/bin/env bash
set -euo pipefail

if [ "$(uname -s)" != "Darwin" ]; then
  echo "Этот скрипт предназначен только для macOS." >&2
  exit 1
fi

ZED_DIR="$HOME/.config/zed"
SCRIPT_PATH="$ZED_DIR/copy-file-to-clipboard.sh"
TASKS_PATH="$ZED_DIR/tasks.json"
KEYMAP_PATH="$ZED_DIR/keymap.json"
TASK_NAME="Copy file to macOS clipboard"

mkdir -p "$ZED_DIR"

# 1. Создаём скрипт копирования файлов в NSPasteboard
cat > "$SCRIPT_PATH" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail

raw="$(pbpaste)"
paths=()
while IFS= read -r line; do
  [ -n "$line" ] || continue
  [ -e "$line" ] || continue
  paths+=("$line")
done <<< "$raw"

[ "${#paths[@]}" -gt 0 ] || exit 0

osascript -l JavaScript - "${paths[@]}" <<'JXA'
ObjC.import('AppKit');
ObjC.import('Foundation');

function run(argv) {
  var urls = $.NSMutableArray.array;
  for (var i = 0; i < argv.length; i++) {
    urls.addObject($.NSURL.fileURLWithPath(argv[i]));
  }
  var pb = $.NSPasteboard.generalPasteboard;
  pb.clearContents;
  pb.writeObjects(urls);
}
JXA
EOF
chmod +x "$SCRIPT_PATH"
echo "Готово: $SCRIPT_PATH"

# Хелпер для безопасного добавления блока в JSON/JSONC-массив без потери комментариев
append_jsonc_item() {
  local file="$1"
  local marker="$2"
  local snippet="$3"

  if [ ! -f "$file" ]; then
    printf '[\n%s\n]\n' "$snippet" > "$file"
    echo "Создан: $file"
    return
  fi

  python3 - "$file" "$marker" "$snippet" <<'PY'
import re, sys

path, marker, snippet = sys.argv[1], sys.argv[2], sys.argv[3]

with open(path, "r", encoding="utf-8") as f:
    text = f.read()

if marker in text:
    print(f"Уже настроено: {path}")
    sys.exit(0)

idx = text.rfind("]")
if idx == -1:
    sys.exit(f"Ошибка: {path} не похож на JSON-массив")

before = text[:idx].rstrip()
after = text[idx:]
no_comments = re.sub(r"//[^\n]*|/\*[\s\S]*?\*/", "", before).strip()

if no_comments == "[" or no_comments.endswith(","):
    new_text = before + "\n" + snippet + "\n" + after
else:
    last_nl = before.rfind("\n")
    last_line = before[last_nl + 1:]
    m = re.search(r"//", last_line)
    if m:
        pos = last_nl + 1 + m.start()
        new_text = before[:pos].rstrip() + ", " + before[pos:] + "\n" + snippet + "\n" + after
    else:
        new_text = before + ",\n" + snippet + "\n" + after

with open(path, "w", encoding="utf-8") as f:
    f.write(new_text)
print(f"Обновлён: {path}")
PY
}

# 2. Добавляем задачу в tasks.json
TASK_SNIPPET=$(cat <<EOF
  {
    "label": "$TASK_NAME",
    "command": "/bin/bash",
    "args": ["$SCRIPT_PATH"],
    "reveal": "never",
    "hide": "on_success",
    "use_new_terminal": false,
    "allow_concurrent_runs": false
  }
EOF
)
append_jsonc_item "$TASKS_PATH" "$TASK_NAME" "$TASK_SNIPPET"

# 3. Добавляем биндинг в keymap.json
KEYMAP_SNIPPET=$(cat <<EOF
  {
    "context": "ProjectPanel && not_editing",
    "bindings": {
      "cmd-c": [
        "action::Sequence",
        [
          "project_panel::Copy",
          "workspace::CopyPath",
          ["task::Spawn", { "task_name": "$TASK_NAME" }]
        ]
      ],
      "cmd-x": "project_panel::Cut",
      "cmd-v": "project_panel::Paste"
    }
  }
EOF
)
append_jsonc_item "$KEYMAP_PATH" "$TASK_NAME" "$KEYMAP_SNIPPET"

echo "Настройка завершена. Если tasks.json создавался с нуля, перезапустите Zed."
