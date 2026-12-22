#!/bin/bash
# Plays 40,000 random actions against the real reader, on a headless stand-in for UIKit. Usage: run_reader.sh "1 2 3" (seeds)
. "$(dirname "$0")/env.sh"
$OBJC -O1 -Ifake reader.m fake/fake.m ../App/{MRReader,MRCore,MRStore}.m -o bin/reader $LIBS || exit 1
for s in ${1:-1}; do MANGAPAD_BASE=$(mktemp -d) timeout 280 bin/reader $s 2>&1 | tail -14; [ ${PIPESTATUS[0]} = 0 ] || exit 1; done
