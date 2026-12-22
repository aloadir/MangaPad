#!/bin/bash
# Checks which PDF pages may skip iOS's slow drawing. qpdf stands in for Apple's PDF library.
. "$(dirname "$0")/env.sh"
python3 make_pdfs.py 2>/dev/null || exit 1
clang++ -std=c++17 -w -c fakecg/cg.cpp -Ifakecg -o $T/cg.o && $OBJC -Ifakecg pdfscan.m ../App/MRPDFScan.m $T/cg.o -o bin/pdfscan $LIBS -lqpdf -lstdc++ && bin/pdfscan $T/pdf/*.pdf
