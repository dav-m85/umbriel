#!/usr/bin/env bash
# window-set-urgent and window-unset-urgent drive the same urgency client activation does, so the window, its
# workspace, and focus-clears-urgency must all agree with that path.
set -euo pipefail

readonly CLIENT="${UMBRIEL_UNMAP_CLIENT:-./build-debug/tests/unmap-client}"

cat >> "$UMBRIEL_CONFIG" <<'CFG'

[output.HEADLESS-1]
workspaces = 2
CFG
"$UMBRIEL" msg config-reload > /dev/null

APP_ID=urgent-ipc-target "$CLIENT" urgent-ipc-target > "$UMBRIEL_RUNTIME_DIR/urgent-ipc.log" 2>&1 &
for _ in $(seq 60); do
  id=$("$UMBRIEL" windows --json | jq -r '.[] | select(.app_id == "urgent-ipc-target") | .id')
  [[ -n $id ]] && break
  sleep 0.1
done
if [[ -z ${id:-} ]]; then
  echo "urgent-ipc target did not map"
  exit 1
fi

urgent() { "$UMBRIEL" windows --json | jq -r --arg id "$id" '.[] | select((.id | tostring) == $id) | .urgent'; }
workspace_urgent() { "$UMBRIEL" workspaces --json | jq -r '.[] | select(.name == "1") | .urgent'; }

"$UMBRIEL" msg workspace-switch 2 > /dev/null
"$UMBRIEL" msg window-set-urgent "$id" > /dev/null
if [[ $(urgent) != true || $(workspace_urgent) != true ]]; then
  echo "window-set-urgent did not mark window and workspace: $("$UMBRIEL" workspaces --json)"
  exit 1
fi

"$UMBRIEL" msg window-unset-urgent "$id" > /dev/null
if [[ $(urgent) != false || $(workspace_urgent) != false ]]; then
  echo "window-unset-urgent did not clear window and workspace: $("$UMBRIEL" workspaces --json)"
  exit 1
fi

"$UMBRIEL" msg window-set-urgent "$id" > /dev/null
"$UMBRIEL" msg window-focus "$id" > /dev/null
if [[ $(urgent) != false ]]; then
  echo "focus did not clear IPC-set urgency"
  exit 1
fi

if "$UMBRIEL" msg window-set-urgent 999999 > /dev/null 2>&1; then
  echo "window-set-urgent accepted an unknown window id"
  exit 1
fi
echo "IPC urgency marks window and workspace, unsets, and clears on focus"
