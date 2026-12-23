#!/bin/bash
cd "$(dirname "$0")"
# Do not start a partially configured suite: env.sh checks the toolchain and libraries.
if ! bash -c 'source env.sh' >/dev/null 2>&1; then
  echo "Test environment is not ready. Run tools/setup-tests.sh (and install its listed apt/pip prerequisites) first."
  exit 1
fi
r=0
for t in run run_pdf run_reader run_server; do
  echo "== $t"
  bash "$t.sh" > "/tmp/mangapad-$t.out" 2>&1
  c=$?
  grep FAIL "/tmp/mangapad-$t.out" || true
  if [ "$c" = 0 ]; then
    tail -1 "/tmp/mangapad-$t.out"
  else
    echo "$t failed; last output lines:"
    tail -12 "/tmp/mangapad-$t.out"
    r=1
  fi
done
exit "$r"
