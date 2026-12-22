#!/bin/bash
cd "$(dirname "$0")"; r=0; for t in run run_pdf run_reader run_server; do echo "== $t"; bash $t.sh > /tmp/mangapad-$t.out 2>&1; c=$?; grep FAIL /tmp/mangapad-$t.out; tail -1 /tmp/mangapad-$t.out; [ $c = 0 ] || { echo "$t failed; see /tmp/mangapad-$t.out"; r=1; }; done; exit $r
