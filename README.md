# Server

A DarkRP server. This repo holds the server's customization; DarkRP itself is stock.

## Layout

- `addons/darkrpmodification/`: the [darkrpmodification](https://github.com/FPtje/darkrpmodification) addon, where jobs, shipments, entities, settings and custom modules go. It's at the upstream defaults for now.

DarkRP itself (`garrysmod/gamemodes/darkrp`) is installed on the server from the game panel and isn't kept here. Don't edit it: anything custom goes in `darkrpmodification`, so DarkRP can be updated without losing changes.

## Deploying

Copy `addons/darkrpmodification/` to `garrysmod/addons/darkrpmodification/` on the server and restart. The server's gamemode is `darkrp`.

## Old MafiaRP (Helix) work

The earlier Helix gamemode was removed in the commit that added this README. To look at it, check out the parent of that commit (main was at `35e407b`).
