#!/usr/bin/env bash
# smoke-deps: python
# James Brain budget (James, 2026-12-06): a script under james-brain/ is refused (exit 75, no Claude call) while
# the brain is paused after a usage-limit error or has used its 40 calls this hour, and the photo launcher waits.
# Saves and restores the live rate and pause files, so it is safe to run any time.
set -u
cd "$(dirname "$0")"
WRAP="$PWD/claude-p"
T=$(mktemp -d)
RATE=/tmp/claude-p-brain-rate
PAUSE=/tmp/claude-p-brain-pause
[ -f "$RATE" ] && cp "$RATE" "$T/rate.bak"     # the files may not exist yet; that is normal
[ -f "$PAUSE" ] && cp "$PAUSE" "$T/pause.bak"
restore() {
  if [ -f "$T/rate.bak" ]; then cp "$T/rate.bak" "$RATE"; else rm -f "$RATE"; fi
  if [ -f "$T/pause.bak" ]; then cp "$T/pause.bak" "$PAUSE"; else rm -f "$PAUSE"; fi
  rm -rf "$T"
}
trap restore EXIT

mkdir -p "$T/james-brain/ingest"
printf '%s\n' "import subprocess, sys" \
  "r = subprocess.run([sys.argv[1], '-p', 'say ok'], capture_output=True, text=True, stdin=subprocess.DEVNULL, timeout=30)" \
  "print(r.returncode)" > "$T/james-brain/ingest/fake_brain_job.py"
fail=0
check() { if [ "$2" = "$3" ]; then echo "ok   $1"; else echo "FAIL $1: got $2, wanted $3"; fail=1; fi; }

python3 -c "import json,time;open('$PAUSE','w').write(json.dumps({'until':time.time()+600,'why':'smoke test'}))"
check "paused brain job is refused" "$(python3 "$T/james-brain/ingest/fake_brain_job.py" "$WRAP")" 75
CLAUDE_P_BRAIN_CHECK=1 "$WRAP" >/dev/null; check "budget check says paused" $? 75
rm -f "$PAUSE"

echo "$(date +%Y-%m-%dT%H),40" > "$RATE"
check "brain job over the hourly cap is refused" "$(python3 "$T/james-brain/ingest/fake_brain_job.py" "$WRAP")" 75
out=$(bash "$HOME/apps/james-brain/bin/brain-photos-sync" 2>&1)
case "$out" in *"photos sync waits"*) check "photo launcher waits" yes yes;; *) check "photo launcher waits" "$out" "a wait line";; esac

echo "$(date +%Y-%m-%dT%H),0" > "$RATE"
CLAUDE_P_BRAIN_CHECK=1 "$WRAP" >/dev/null; check "budget check says ok under the cap" $? 0

[ $fail = 0 ] && echo "OK: James Brain budget holds (pause, 40-an-hour cap, photo launcher waits)"
exit $fail
