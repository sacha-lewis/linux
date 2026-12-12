#!/usr/bin/env bash
# Reads ./profile and runs scripts/<name>.sh for each active line, in order.
# Lines starting with # (including "# --- Heading ---") and blank lines are skipped.
# A script that prints "already installed" is counted as already installed.
# Exits non-zero if any script failed or was missing.
set -euo pipefail

cd "$(dirname "$0")"

if [[ ! -f profile ]]; then
    echo "No profile found: copy profile.example to profile first." >&2
    exit 1
fi

done_list=()
skipped_list=()
failed_list=()

while IFS= read -r line <&3 || [[ -n "$line" ]]; do
    name="$(echo "$line" | xargs)"
    [[ -z "$name" || "$name" == \#* ]] && continue

    script="scripts/$name.sh"
    echo "==> $name"
    if [[ ! -f "$script" ]]; then
        echo "error: $script not found" >&2
        failed_list+=("$name (no script)")
        continue
    fi

    if output="$(bash "$script" 2>&1 | tee /dev/stderr; exit "${PIPESTATUS[0]}")"; then
        if grep -qi "already installed" <<<"$output"; then
            skipped_list+=("$name")
        else
            done_list+=("$name")
        fi
    else
        failed_list+=("$name")
    fi
done 3< profile

echo
echo "Summary"
echo "  done:              ${done_list[*]:-none}"
echo "  already installed: ${skipped_list[*]:-none}"
echo "  failed:            ${failed_list[*]:-none}"

[[ ${#failed_list[@]} -eq 0 ]]
