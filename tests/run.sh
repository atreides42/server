#!/bin/sh
# Syntax-checks every file, checks the outfit tool on a made-up model, then loads the whole
# gamemode in a mock server and plays out each system. Needs python3 and luajit. Run from anywhere: tests/run.sh
set -e
cd "$(dirname "$0")"
python3 glua_check.py $(find ../gamemodes/mafiarp -name "*.lua")
python3 outfit_tool.py .outfit_out/sh_fixture_man.lua
python3 translate_tree.py ../gamemodes/mafiarp .mirror
OUTFIT_GENERATED=.outfit_out/sh_fixture_man.lua luajit scenarios.lua .mirror
