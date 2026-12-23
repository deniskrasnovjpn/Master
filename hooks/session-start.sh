#!/bin/bash
# Body of the SessionStart hook of cloud sessions, run by hooks/bootstrap.sh from the freshly fetched
# copy of Master at every session start, resume, /clear and compaction. New sessions start from the
# environment snapshot, whose ~/.claude/CLAUDE.md is that of the last snapshot build; if CLAUDE.md
# of Master differs from it, this script passes its current text to Claude as additionalContext.
# The file itself is left as is: Claude Code has read it before the hook ran.
# Only the hook's JSON goes to stdout; everything else goes to stderr.
set -uo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
exec 3>&1 1>&2

[ -f "$HERE/CLAUDE.md" ] && ! cmp -s "$HERE/CLAUDE.md" "$HOME/.claude/CLAUDE.md" || exit 0

python3 - "$HERE/CLAUDE.md" >&3 <<'PY'
import json, sys
from pathlib import Path

rules = sys.argv[1]
LIMIT = 9800  # Claude Code moves additionalContext over 10,000 characters to a file
out, warning = {"hookEventName": "SessionStart"}, None
ctx = ("Актуальная версия глобальных правил пользователя: файл CLAUDE.md из репозитория "
       "deniskrasnovjpn/Master, подтянутый hook'ом SessionStart. Она полностью заменяет "
       "загруженный ~/.claude/CLAUDE.md — это устаревшая копия из снимка облачного окружения. "
       "Соблюдать эти правила с тем же приоритетом, что и CLAUDE.md.\n\n"
       + Path(rules).read_text(encoding="utf-8"))
if len(ctx) > LIMIT:
    ctx = ("Актуальная версия глобальных правил пользователя (CLAUDE.md из репозитория "
           "deniskrasnovjpn/Master) слишком длинная для передачи hook'ом. Она лежит в "
           f"{rules} и полностью заменяет загруженный ~/.claude/CLAUDE.md — устаревшую копию "
           "из снимка облачного окружения. Прочитать этот файл целиком до начала работы "
           "и соблюдать его с тем же приоритетом, что и CLAUDE.md.")
    warning = (f"Master/CLAUDE.md вместе с заголовком длиннее {LIMIT} символов: hook передаёт "
               "вместо правил ссылку на файл. Сократите CLAUDE.md.")
out["additionalContext"] = ctx
result = {"hookSpecificOutput": out}
if warning:
    result["systemMessage"] = warning
print(json.dumps(result, ensure_ascii=False))
PY
exit 0
