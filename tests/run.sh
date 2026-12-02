#!/bin/sh
# Syntax-checks every file, then loads the whole gamemode in a mock server and plays out each system.
# Needs python3 and luajit. Run from anywhere: tests/run.sh
set -e
cd "$(dirname "$0")"
python3 glua_check.py $(find ../gamemodes/mafiarp -name "*.lua")
python3 translate_tree.py ../gamemodes/mafiarp .mirror
luajit scenarios.lua .mirror
