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
  plugins/mafiabootleg/       moonshine stills, liquor runs to speakeasies, police raids
  plugins/mafiacontracts/     contracts on people's heads, with escrow and refunds
  plugins/mafiacrime/         marked bills, safe and vault heists, business fronts and laundering, lockpicks
  plugins/mafiaracket/        protection money from shopkeepers, the numbers game
  plugins/mafianews/          the City Herald: automatic headlines and /Paper ads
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
  Liquor runs: at a warehouse, a family member buys a **Crate of Liquor** (`/PickupCrate`,
  `mafiaRunCost`) addressed to a random speakeasy, shown on their HUD with a marker. "Deliver" it
  there for `mafiaRunPayout`: `mafiaRunTreasuryShare`% to the deliverer's family, the rest to them.
  Whoever holds the crate gets paid, so it can be hijacked; police may get a tip at pickup and can
  seize it as contraband.
  Stills survive server restarts. The bounty isn't paid for a still the officer set up themselves
  (any of their characters) or one younger than `mafiaRaidMinAge` seconds.
- **Heists.** Admins place shop safes and bank vaults (`/SafeCreate`). With **Safecracking Tools** you
  work at one for `mafiaSafeCrackTime` / `mafiaVaultCrackTime` seconds, looking at it the whole time.
  The moment you start, every officer gets an alarm with a marker on their screen. It only works with
  enough police online (`mafiaSafeMinPolice`, `mafiaVaultMinPolice`). It pays **Marked Bills**, then
  sits empty until it restocks.
- **Marked bills and fronts.** Marked bills are contraband and can't be spent. Wash them at a
  **business front** (a till admins place with `/FrontCreate`). A family buys a front from its
  treasury and gets `mafiaFrontIncome` every cycle. Washing at your own family's front returns
  `mafiaLaunderOwnRate`%; anyone else gets `mafiaLaunderRate`% and the rest goes to the owning family.
  Each front washes at most `mafiaLaunderCapacity` an hour. Washing raises the front's heat (owners
  see it); police with `raid` can go through the books, and if the heat is at `mafiaFrontSeizeHeat`
  the family loses the front.
- **Lockpicks.** A **Lockpick Set** opens locked doors or someone else's police cuffs, with a chance
  to fail and a chance to snap.
- **Protection rackets.** Admins place shopkeepers (`/ShopkeeperCreate <name>`). A family member leans
  on one for `mafiaRacketLeanTime` seconds and the shop starts paying that family `mafiaRacketPay` a
  cycle into its till (up to `mafiaRacketTillCap` payments). Someone has to collect in person:
  `mafiaRacketCollectorShare`% goes to the collector, the rest to the treasury. Another family can
  take the shop over, but not while the protecting family has someone within
  `mafiaRacketGuardRadius`. The shopkeeper may call the police while being leaned on, and police can
  take a statement, which breaks the racket if the shopkeeper talks (`mafiaRacketStatementChance`).
- **The numbers.** `/Numbers <three digits> [bet]` at any shopkeeper. The number is drawn every
  `mafiaNumbersInterval` seconds and printed in the paper. All three digits pay `mafiaNumbersOdds`x,
  the last two pay `mafiaNumbersTwoOdds`x. The family protecting that shop takes
  `mafiaNumbersHouseCut`% of every bet. Defaults return about 86% to players on average.
- **Contracts.** `/Contract <name> <amount> [note]` puts a price on someone's head. The money is held
  until the job's done. `/Contracts` opens the board (police can't see it, and nobody sees contracts
  on themselves). One person takes a job at a time and has `mafiaContractTakeMinutes` to do it. The
  killer is paid only if the job is theirs. Untaken contracts are refunded after `mafiaContractHours`,
  even to someone who's offline (they get it when they next load in).
- **The City Herald.** Big events print a headline card at the top of everyone's screen: vaults and
  safes cracked, turf changing hands, fronts shut down, wanted people jailed, contract killings.
  `/Paper <text>` buys a classified ad (`mafiaNewsAdCost`), `/News` lists recent headlines. Players can
  turn the cards off in their options.
- **Law.** Police `/Frisk` and `/Confiscate` contraband from the person they look at, for a share of its value.
  `/Cuff` takes a few seconds of holding them (either side can break it by moving away). Cuffed and
  tied people can't sprint, jump, use weapons or items, and can be led with `/Escort`. Anyone can tie
  someone up with a **Rope** item and anyone else can `/Untie` them; only police (or a lockpick) take
  cuffs off. Restraints drop off on death or after `mafiaRestrainMaxTime`. Disconnecting in police
  cuffs earns `mafiaEvadeJailMinutes` of jail on your next login.
- **Jail.** `/Jail <minutes> [reason]` on a cuffed suspect seizes their contraband and puts them in a
  cell. The sentence only counts down while that character is played, wanderers are put back in a
  cell, and pay stops. Anyone else can `/Bail <name>` at the front desk for `mafiaBailPerMinute` per
  minute left. Shootings by anyone but the police are reported to them with an alarm after
  `mafiaShotsReportDelay` seconds. `/Wanted <name> <reason>` puts someone on a list only police see (in their HUD); jailing
  a wanted person pays the officer `mafiaArrestReward`, jailing anyone else pays nothing.

## Admin setup
1. **Turf:** `/AreaEdit`, draw a box, set the type to **Turf** and its income. `/TurfList`, `/TurfSetOwner <turf> <family|none>`.
2. **Jail:** stand in each cell and type `/JailAddSpot`, then stand at the front desk and type `/JailSetRelease`.
3. **Bank:** spawn a *Banker* (NPC who opens accounts) and some *ATM*s from the MafiaRP entities tab, then right-click > Make Persistent (C menu) on each.
4. **Heists and fronts:** look at a spot and `/SafeCreate safe [name]` or `/SafeCreate vault [name]`;
   `/FrontCreate <price> <name>` for a business front. `/CrimeRemove` removes what you look at,
   `/FrontSetOwner <family|none>` hands a front over. These save themselves; don't make them persistent.
   Liquor runs: stand at each warehouse, `/RunAddPickup <name>`; at each speakeasy, `/RunAddDrop <name>`.
   `/ShopkeeperCreate <name>` places a shopkeeper for rackets (`/ShopkeeperRemove` to remove).
   Name an area (`/AreaEdit`) around each so alarms say where they are.
5. **Shops and fences:** use Helix's vendor entity to sell weapons, ammo, stills, rope, lockpicks and safecracking tools, and to buy moonshine.
6. **Leaders:** `/PlyTransfer` someone into a family, then `/SetRank <name> 6` to make them Don. `/TreasurySet <family> <amount>` (superadmin).
7. All numbers are in the Helix config menu under the *MafiaRP* categories.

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
| `/ShopkeeperCreate <name>`, `/ShopkeeperRemove` | admins |
| `/SafeCreate <safe|vault> [name]`, `/FrontCreate <price> <name>`, `/FrontSetOwner <family|none>`, `/CrimeRemove` | admins |
| `/TurfList` | anyone |
| `/Contract <name> <amount> [note]`, `/Contracts` | anyone (the board is hidden from police) |
| `/Paper <text>`, `/News`, `/Numbers <digits> [bet]` | anyone |
| `/PickupCrate` | family members, at a warehouse |
| `/RunAddPickup <name>`, `/RunAddDrop <name>`, `/RunClearPoints` | admins |
| `/SetRank`, `/TurfSetOwner`, `/TreasurySet` | admins |

The F1 menu has a **Family** (or **Department**) tab with the roster (including offline members),
promote/demote/remove buttons, the treasury with its ledger, and the family's holdings (turf, fronts,
shops paying protection).
