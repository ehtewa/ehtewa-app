#!/bin/sh
# رفع الكود على GitHub بالتوكن المحفوظ في .secrets/gh_token (مش على الريبو).
cd "$(dirname "$0")/.." || exit 1
TOK=$(cat .secrets/gh_token)
exec git push "https://x-access-token:$TOK@github.com/solygalal30-pixel/ehtewa-app.git" main
