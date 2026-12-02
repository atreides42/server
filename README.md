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
  plugins/mafialaw/           frisking, cuffs and rope, escorting, jail and bail, wanted list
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
  `/Cuff` takes a few seconds of holding them (either side can break it by moving away). Cuffed and
  tied people can't sprint, jump, use weapons or items, and can be led with `/Escort`. Anyone can tie
  someone up with a **Rope** item and anyone else can `/Untie` them; only police (or a lockpick) take
  cuffs off. Restraints drop off on death or after `mafiaRestrainMaxTime`. Disconnecting in police
  cuffs earns `mafiaEvadeJailMinutes` of jail on your next login.
- **Jail.** `/Jail <minutes> [reason]` on a cuffed suspect seizes their contraband and puts them in a
  cell. The sentence only counts down while that character is played, wanderers are put back in a
  cell, and pay stops. Anyone else can `/Bail <name>` at the front desk for `mafiaBailPerMinute` per
  minute left. `/Wanted <name> <reason>` puts someone on a list only police see (in their HUD); jailing
  a wanted person pays the officer `mafiaArrestReward`, jailing anyone else pays nothing.

## Admin setup
1. **Turf:** `/AreaEdit`, draw a box, set the type to **Turf** and its income. `/TurfList`, `/TurfSetOwner <turf> <family|none>`.
2. **Jail:** stand in each cell and type `/JailAddSpot`, then stand at the front desk and type `/JailSetRelease`.
3. **Bank:** spawn a *Banker* (NPC who opens accounts) and some *ATM*s from the MafiaRP entities tab, then right-click > Make Persistent (C menu) on each.
4. **Shops and fences:** use Helix's vendor entity to sell weapons, ammo and stills and to buy moonshine.
5. **Leaders:** `/PlyTransfer` someone into a family, then `/SetRank <name> 6` to make them Don. `/TreasurySet <family> <amount>` (superadmin).
6. All numbers are in the Helix config menu under the *MafiaRP* categories.

Needs Helix's bundled **area**, **stamina**, **strength**, **vendor** and **persistence** plugins enabled (they are by default).

## Commands
| Command | Who |
|---|---|
| `/Invite <player>`, `/Promote <name>`, `/Demote <name>`, `/Uninvite <name>` | ranked members |
| `/AcceptInvite`, `/DeclineInvite`, `/LeaveOrg` | anyone |
| `/FamilyDeposit <amount>`, `/FamilyWithdraw <amount>` | family members (withdraw needs `treasury`) |
| `/Frisk`, `/Confiscate`, `/Cuff`, `/Uncuff`, `/Jail <minutes> [reason]`, `/Unjail <name>` | police |
| `/Wanted <name> <reason>`, `/Unwanted <name>` | police |
| `/Escort` (police for cuffs, anyone for rope), `/Untie`, `/Bail <name>`, `/JailTime` | anyone |
| `/JailAddSpot`, `/JailClearSpots`, `/JailSetRelease` | admins |
| `/TurfList` | anyone |
| `/SetRank`, `/TurfSetOwner`, `/TreasurySet` | admins |

The F1 menu has a **Family** (or **Department**) tab with the roster (including offline members),
promote/demote/remove buttons, and the treasury with its ledger.
