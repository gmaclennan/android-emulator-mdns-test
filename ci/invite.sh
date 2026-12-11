#!/usr/bin/env bash
# Two-device CoMapeo invite with Maestro: A creates a project and invites B.
# usage: APP_ID=com.comapeo OUT=dir ci/invite.sh <serial-A> <serial-B>
set -uo pipefail
A=$1 B=$2 APP_ID=${APP_ID:-com.comapeo} PROJECT="CI Project $(date +%H%M%S)"
mkdir -p "$OUT"
run() { # run <serial> <flow> [-e K=V ...]
  local s=$1 f=$2; shift 2
  local t0=$(date +%s)
  if maestro --device "$s" test -e APP_ID="$APP_ID" "$@" --debug-output "$OUT/$s" "flows/$f" > "$OUT/$s-${f%.yaml}.log" 2>&1; then
    echo "ok   $f on $s ($(( $(date +%s) - t0 ))s)"
  else
    echo "FAIL $f on $s ($(( $(date +%s) - t0 ))s)"; tail -15 "$OUT/$s-${f%.yaml}.log"; return 1
  fi
}
t0=$(date +%s)
run "$A" onboarding.yaml -e DEVICE_NAME="CI A" & p1=$!
run "$B" onboarding.yaml -e DEVICE_NAME="CI B" & p2=$!
wait $p1 && wait $p2 || exit 1
run "$A" create-project.yaml -e PROJECT_NAME="$PROJECT" || exit 1
run "$B" join-invite.yaml -e PROJECT_NAME="$PROJECT" & p3=$!
run "$A" send-invite.yaml -e PEER_NAME="CI B"; rA=$?
wait $p3; rB=$?
echo "scenario took $(( $(date +%s) - t0 ))s"
[ $rA = 0 ] && [ $rB = 0 ]
