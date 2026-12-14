#!/usr/bin/env bash
set -euo pipefail

cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."
python3 scripts/checks/check-imports.py

formatter="${QMLFORMAT:-/usr/lib/qt6/bin/qmlformat}"
if ! command -v "$formatter" >/dev/null 2>&1; then
    printf 'Qt 6 qmlformat not found. Set QMLFORMAT to its path.\n' >&2
    exit 1
fi

linter="${QMLLINT:-/usr/lib/qt6/bin/qmllint}"
if ! command -v "$linter" >/dev/null 2>&1; then
    printf 'Qt 6 qmllint not found. Set QMLLINT to its path.\n' >&2
    exit 1
fi

count=0
files=()
while IFS= read -r -d '' file; do
    "$formatter" "$file" >/dev/null
    files+=("$file")
    count=$((count + 1))
done < <(find . -type f -name '*.qml' -not -path './.git/*' -print0)

printf 'QML syntax check passed (%s files).\n' "$count"

# qmllint exits 255 on findings, which would make xargs skip the remaining batches.
printf '%s\0' "${files[@]}" | xargs -0 -n 32 -P "$(nproc)" sh -c '"$@" || exit 1' sh \
    "$linter" --ignore-settings --only-explicit-categories --unused-imports error -I .qml-imports

printf 'QML unused import check passed (%s files).\n' "$count"
