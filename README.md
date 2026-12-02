# MafiaRP server

Garry's Mod Mafia Roleplay server built on the [Helix](https://github.com/NebulousCloud/helix) framework.
Helix itself goes in `garrysmod/gamemodes/helix` and isn't part of this repo. Start the server with `+gamemode mafiarp`.

**Design rule:** the server decides everything (money, ranks, turf, checks). The client only draws
UI and does what movement prediction needs. Files are prefixed by realm: `sv_` server, `cl_` client, `sh_` both.

## Layout
```
gamemodes/mafiarp/
  schema/sh_schema.lua        schema info, currency
  schema/sh_orgs.lua          read-only rank helpers (ix.org) and the "rank" character var
  schema/factions/            Civilian (default), Police (whitelisted), Vitale, Moretti, O'Rourke
  schema/items/               weapons, ammo, consumables (base_consumables), the still
  plugins/mafiacharcreate/    character creation (see its README)
  plugins/mafiaorgs/          ranks, invites, family treasury, payroll, the Family menu tab
  plugins/mafiaeconomy/       banker NPC, ATMs, bank accounts with an item bank, cash dropped on death
  plugins/mafiaturf/          turf capture and income (uses Helix's area plugin)
  plugins/mafiabootleg/       moonshine stills and police raids
  plugins/mafialaw/           police /Frisk and /Confiscate
  plugins/mafiaui/            shared minimal theme, base panels, HUD, drunk effect
```

## How it plays
- **Factions.** Everyone starts as a Civilian. Families are joined only by invitation (`/Invite`), the
  police by whitelist or invitation. Each faction file has a `FACTION.ranks` table (lowest first) with
  pay and permissions: `invite`, `kick`, `promote`, `treasury`, `frisk`, `raid`. The top rank has all of them.
  You can only manage people below your rank and only promote them to below your own.
- **Money.** Payroll runs for everyone at once every `mafiaPayInterval` seconds. Civilians and police are
  paid by the city; family members are paid from the family treasury, top ranks first. Treasuries fill from
  deposits and turf income and keep a 30-line ledger. A share of cash on hand (`mafiaDeathDropPercent`)
  drops when you die.
- **Bank.** Talk to a banker NPC to open an account (`mafiaAccountFee`, and the bank credits
  `mafiaStartingBank`). Then any ATM lets you deposit and withdraw, and open your safe deposit box: a 6x5
  item bank that only you can open. Money and items in the bank are safe.
- **Turf.** Families capture turf by having `mafiaTurfMinMembers` members inside for `mafiaTurfCaptureTime`
  seconds with no defenders, rivals or police present. Owned turf pays its `income` into the treasury.
- **Bootlegging.** The Copper Still brews moonshine (contraband) over time, faster on your family's turf.
  Anyone can take the jars, the owner packs it up with Alt+E, and police smash it for a bounty.
  Stills survive server restarts. The bounty isn't paid for a still the officer set up themselves
  (any of their characters) or one younger than `mafiaRaidMinAge` seconds.
- **Law.** Police `/Frisk` and `/Confiscate` contraband from the person they look at, for a share of its value.

## Admin setup
1. **Turf:** `/AreaEdit`, draw a box, set the type to **Turf** and its income. `/TurfList`, `/TurfSetOwner <turf> <family|none>`.
2. **Bank:** spawn a *Banker* (NPC who opens accounts) and some *ATM*s from the MafiaRP entities tab, then right-click > Make Persistent (C menu) on each.
3. **Shops and fences:** use Helix's vendor entity to sell weapons, ammo and stills and to buy moonshine.
4. **Leaders:** `/PlyTransfer` someone into a family, then `/SetRank <name> 6` to make them Don. `/TreasurySet <family> <amount>` (superadmin).
5. All numbers are in the Helix config menu under the *MafiaRP* categories.

Needs Helix's bundled **area**, **stamina**, **strength**, **vendor** and **persistence** plugins enabled (they are by default).

## Commands
| Command | Who |
|---|---|
| `/Invite <player>`, `/Promote <name>`, `/Demote <name>`, `/Uninvite <name>` | ranked members |
| `/AcceptInvite`, `/DeclineInvite`, `/LeaveOrg` | anyone |
| `/FamilyDeposit <amount>`, `/FamilyWithdraw <amount>` | family members (withdraw needs `treasury`) |
| `/Frisk`, `/Confiscate` | police |
| `/TurfList` | anyone |
| `/SetRank`, `/TurfSetOwner`, `/TreasurySet` | admins |

The F1 menu has a **Family** (or **Department**) tab with the roster (including offline members),
promote/demote/remove buttons, and the treasury with its ledger.
