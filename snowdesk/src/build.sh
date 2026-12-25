#!/bin/sh
# Builds SnowDesk.exe on Linux with mingw-w64.
set -e
x86_64-w64-mingw32-windres snowdesk.rc -O coff -o res.o
x86_64-w64-mingw32-g++ -std=c++17 -O3 -msse4.1 -ffast-math -Wall -municode -mwindows -static -s snowdesk.cpp res.o -o SnowDesk.exe -ldwmapi -lshell32 -lgdi32 -luser32 -ladvapi32 -lole32 -luuid -lwinmm
