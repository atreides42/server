# MafiaRP server

Garry's Mod Mafia Roleplay server built on the [Helix](https://github.com/NebulousCloud/helix) framework.

## Layout
```
gamemodes/mafiarp/            Helix schema (copy into garrysmod/gamemodes/)
  mafiarp.txt                 gamemode info, derives from helix
  gamemode/                   init.lua / cl_init.lua boilerplate
  schema/sh_schema.lua        schema name and description
  schema/factions/            starting "Civilian" faction (placeholder)
  plugins/mafiacharcreate/    character creation menu (see its README)
```
Helix itself goes in `garrysmod/gamemodes/helix` and isn't part of this repo.
Start the server with `+gamemode mafiarp`.
