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
  plugins/mafiagambling/      dice tables run by whoever holds the turf
  plugins/mafiaevidence/      shell casings, fingerprints, detective case files
  plugins/mafiaeconomy/       banker NPC, ATMs, bank accounts with an item bank, cash dropped on death
  plugins/mafiarespect/       family standing: tiers, perks, /Families
  plugins/mafiastash/         family stashes, break-ins, police raids with a warrant
  plugins/mafiastreet/        robbing the helpless, bribing police, Internal Affairs
  plugins/mafiaturf/          turf capture and income (uses Helix's area plugin)
  plugins/mafiabootleg/       moonshine stills, liquor runs to speakeasies, police raids
  plugins/mafiacontracts/     contracts on people's heads, with escrow and refunds
  plugins/mafiacrime/         marked bills, safe and vault heists, business fronts and laundering, lockpicks
  plugins/mafiaphones/        payphones: anonymous tips to police, calls to your family
  plugins/mafiaracket/        protection money from shopkeepers, the numbers game
  plugins/mafianews/          the City Herald: automatic headlines and /Paper ads
  plugins/mafialaw/           frisking, cuffs and rope, escorting, jail and bail, wanted list
  plugins/mafiawounds/        downed state: bleed out, revive, finish off
  plugins/mafiaui/            shared minimal theme, base panels, HUD, drunk effect
```

## How it plays
- **Factions.** Everyone starts as a Civilian. Families are joined only by invitation (`/Invite`), the
  police by whitelist or invitation. Each faction file has a `FACTION.ranks` table (lowest first) with
  pay and permissions: `invite`, `kick`, `promote`, `treasury`, `frisk`, `raid`. The top rank has all of them.
  You can only manage people below your rank and only promote them to below your own.
  A family Associate has to **make their bones** before anyone can promote them: kill a member of a
  rival family or finish a contract (`mafiaMadeRequired`). The family is told when they do. Being made
  doesn't carry over to another family. Admins can still `/SetRank` anyone.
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
- **Lockpicks.** A **Lockpick Set** opens locked doors, someone else's police cuffs or a cell (see Jailbreaks), with a chance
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
- **Downed, not dead.** A lethal hit puts you on the ground bleeding out for `mafiaBleedTime` seconds:
  no weapons or items, crawling only, colour draining from the screen. Anyone can `/Revive` you,
  police can cuff you (and jailing patches you up), and any more damage finishes you. If you bleed out
  or `/GiveUp`, the kill counts for whoever put you down, so contracts still pay. Off with `mafiaDowned`.
- **Evidence.** Gunfire drops shell casings where the shooter stood, and cracking a safe or picking a
  lock leaves fingerprints on it (unless you carry **Leather Gloves**). Police bag casings with E and
  `/Dust` what they're looking at for prints. Each piece goes into a numbered case file against
  whoever left it, without a name, until `mafiaEvidenceNeeded` pieces point at the same person: then
  the lab names them, they go on the wanted list and the officer gets `mafiaEvidenceReward`. Anyone
  else can pick a casing up to get rid of it, so clean up after a job. `/Evidence` lists open cases.
- **Robbery.** `/Rob` someone tied up, cuffed or downed: after `mafiaRobTime` seconds you take
  `mafiaRobPercent`% of their cash (up to `mafiaRobMax`) and their loot: marked bills, liquor crates
  and moonshine. So a courier on a liquor run is worth jumping. Nobody gets robbed twice inside
  `mafiaRobCooldown`, and some robberies get reported.
- **Bribes.** `/Bribe <amount>` while looking at an officer; they have `mafiaBribeWindow` seconds to
  `/TakeBribe`. Paying off an officer takes your name off the wanted list. `mafiaBribeRisk`% of taken
  bribes reach Internal Affairs a few minutes later: the officer is fined, loses a rank and makes the paper.
- **Dice.** Admins place dice tables (`/DiceTableCreate`). `/Roll <bet>` plays the house: 7 or 11
  on the first throw wins, 2, 3 or 12 loses, anything else is your point and you throw until you make
  it again or hit a 7. Even money, announced to everyone at the table. The house is the family that
  holds the turf the table is on: losses go into the table's float and reach their treasury every
  `mafiaDiceSettleInterval` seconds, wins come out of the float and then the treasury. If the house
  can't cover a bet it's refused, and members can't play their own family's table. Tables off
  anyone's turf are run by the city. Take the turf, take the table.
- **Respect.** Every family has a standing on the street. Taking turf (+25) and holding it (+2 a
  payout), shaking down shops (+10), cracking safes (+5) and vaults (+15), finished contracts (+5),
  liquor runs (+3), buying fronts (+5) and killing rival family members (`mafiaRespectKill`, once per
  victim per 10 minutes) earn it. Losing turf (-15), padlocked fronts (-15), shopkeepers talking (-10)
  and members jailed (-3) cost it, and `mafiaRespectDecay`% cools off every hour. Tiers: Nobodies,
  Known (50), Respected (150), Feared (400), Untouchable (1000). Each tier above the first makes
  protected shops pay `mafiaRespectRacketBonus`% more and shopkeepers `mafiaRespectSilence` points less
  likely to talk. `/Families` shows the standings; the Family tab shows your own.
- **Truces.** An Underboss or Don offers another family a truce (`/Truce <family>`); their Underboss or
  Don has two minutes to `/AcceptTruce <family>`. For `mafiaTruceTime` seconds neither family can take
  the other's turf, shops or stash. Killing one of their members breaks it: the killer's family loses
  `mafiaTruceBreakPenalty` respect and the Herald prints who broke their word.
- **Stashes.** Admins place one per family (`/StashCreate <family>`). Members open it with E: shared
  storage for guns, marked bills and liquor. Rival crews can work the padlock with a Lockpick Set
  (`mafiaStashPickTime` seconds, and the owners are told the moment it starts); if it opens they have
  `mafiaStashLootTime` seconds to take what they can. Police need a **warrant** on the family to raid it,
  and get one for an hour when an informant talks or an evidence case names a family member. A raid
  seizes every piece of contraband inside, pays the usual seizure share and makes the paper.
- **Wiretaps.** With a warrant on any family, police can `/Wiretap` the payphone they're looking at
  for `mafiaWiretapTime` seconds: every family call made from it comes to the police with the
  caller's name. Families can `/Sweep` a phone to find and pull a tap (the police hear it go dead).
- **Police radio.** `/r <message>` (or `/radio`) reaches every officer anywhere. People standing
  right next to an officer hear their side of it. No radio while cuffed or downed.
- **New here?** `/Guide` prints what someone in your position can do.
- **Payphones.** Admins place them (`/PayphoneCreate`). For `mafiaPhoneCost` you can call the police
  (they get what you said and a marker on the phone, but not who you are; staff logs do show it) or
  ring everyone online in your family or department.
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
  a wanted person pays the officer `mafiaArrestReward`, jailing anyone else pays nothing. Every
  jailing goes on the character's record; police see it with `/Record [name]`.
- **Jailbreaks.** Use a Lockpick Set on a prisoner in a cell: `mafiaBreakoutTime` seconds of picking
  that alerts every officer the moment it starts. If it works, the prisoner walks out where they stand
  and goes straight on the wanted list for escaping.
- **Informants.** An officer can `/Interrogate` a family member in their cuffs. They have a minute to
  `/Talk`: every officer hears what the family runs (turf, fronts, shops), its fronts get
  `mafiaInformantHeat` heat, its shopkeepers are `mafiaInformantPressure` points likelier to talk for an
  hour, and the family loses respect. The informant's next sentence is halved. A few minutes later the
  family hears somebody talked, but not who. Once an hour per character.

## Admin setup
1. **Turf:** `/AreaEdit`, draw a box, set the type to **Turf** and its income. `/TurfList`, `/TurfSetOwner <turf> <family|none>`.
2. **Jail:** stand in each cell and type `/JailAddSpot`, then stand at the front desk and type `/JailSetRelease`.
3. **Bank:** spawn a *Banker* (NPC who opens accounts) and some *ATM*s from the MafiaRP entities tab, then right-click > Make Persistent (C menu) on each.
4. **Heists and fronts:** look at a spot and `/SafeCreate safe [name]` or `/SafeCreate vault [name]`;
   `/FrontCreate <price> <name>` for a business front. `/CrimeRemove` removes what you look at,
   `/FrontSetOwner <family|none>` hands a front over. These save themselves; don't make them persistent.
   Liquor runs: stand at each warehouse, `/RunAddPickup <name>`; at each speakeasy, `/RunAddDrop <name>`.
   `/PayphoneCreate` on a wall or floor for payphones.
   `/ShopkeeperCreate <name>` places a shopkeeper for rackets (`/ShopkeeperRemove` to remove).
   `/DiceTableCreate` places a dice table; put it inside a turf so a family can run it.
   `/StashCreate <family>` places a family's stash somewhere out of the way.
   Name an area (`/AreaEdit`) around each so alarms say where they are.
5. **Shops and fences:** use Helix's vendor entity to sell weapons, ammo, stills, rope, lockpicks, gloves and safecracking tools, and to buy moonshine.
6. **Leaders:** `/PlyTransfer` someone into a family, then `/SetRank <name> 6` to make them Don. `/TreasurySet <family> <amount>` (superadmin).
7. All numbers are in the Helix config menu under the *MafiaRP* categories.

Testing: `tests/run.sh` (python3 + luajit) syntax-checks everything and plays out every system in a mock server. See `tests/README.md`.

Needs Helix's bundled **area**, **stamina**, **strength**, **vendor** and **persistence** plugins enabled (they are by default).

## Commands
| Command | Who |
|---|---|
| `/Invite <player>`, `/Promote <name>`, `/Demote <name>`, `/Uninvite <name>` | ranked members |
| `/AcceptInvite`, `/DeclineInvite`, `/LeaveOrg` | anyone |
| `/FamilyDeposit <amount>`, `/FamilyWithdraw <amount>` | family members (withdraw needs `treasury`) |
| `/Frisk`, `/Confiscate`, `/Cuff`, `/Uncuff`, `/Jail <minutes> [reason]`, `/Unjail <name>` | police |
| `/Wanted <name> <reason>`, `/Unwanted <name>`, `/Record [name]`, `/Dust`, `/Evidence`, `/Interrogate` | police |
| `/Talk` | a family member being interrogated |
| `/Revive`, `/GiveUp` | anyone (GiveUp while downed) |
| `/Rob`, `/Bribe <amount>` | anyone but police |
| `/TakeBribe` | police |
| `/PayphoneCreate`, `/PayphoneRemove` | admins |
| `/Escort` (police for cuffs, anyone for rope), `/Untie`, `/Bail <name>`, `/JailTime` | anyone |
| `/JailAddSpot`, `/JailClearSpots`, `/JailSetRelease` | admins |
| `/ShopkeeperCreate <name>`, `/ShopkeeperRemove`, `/DiceTableCreate`, `/DiceTableRemove`, `/StashCreate <family>`, `/StashRemove` | admins |
| `/Roll <bet>` | anyone, at a dice table |
| `/SafeCreate <safe\|vault> [name]`, `/FrontCreate <price> <name>`, `/FrontSetOwner <family\|none>`, `/CrimeRemove` | admins |
| `/TurfList`, `/Families`, `/Guide` | anyone |
| `/Truce <family>`, `/AcceptTruce <family>` | Underboss and Don |
| `/r`, `/Wiretap` | police |
| `/Sweep` | family members |
| `/Contract <name> <amount> [note]`, `/Contracts` | anyone (the board is hidden from police) |
| `/Paper <text>`, `/News`, `/Numbers <digits> [bet]` | anyone |
| `/PickupCrate` | family members, at a warehouse |
| `/RunAddPickup <name>`, `/RunAddDrop <name>`, `/RunClearPoints` | admins |
| `/SetRank`, `/TurfSetOwner`, `/TreasurySet` | admins |

The F1 menu has a **Family** (or **Department**) tab with the roster (including offline members),
promote/demote/remove buttons, the treasury with its ledger, and the family's holdings (respect, turf,
fronts, shops paying protection, dice tables, the stash). An informant gives all of it up.

## Guesses to check in play
Nothing here has been run on a live server yet. These were picked without play-testing:
- **Every number below.** They're starting points for balance, all editable in the Helix config menu.
- **Names:** the three families, their rank titles, the City Herald, and shop/front names you give them.
- **Models:** stock HL2 placeholders for the ATM, safes, vaults, the still, rope, lockpicks, marked
  bills, safecracking tools and the cigar. Swap them for period props when you have a content pack.
- **Weapons:** HL2 weapons stand in for the period guns (see `schema/items/weapons`).
- **Economy flow:** heists pay marked bills that must be washed at a front, so heists feed fronts.
  Payouts that print money (pay, turf, fronts, rackets, runs, bounties) versus sinks (bail, ads,
  account fee, front purchases, washing cuts) haven't been balanced against each other yet.

## Tunable numbers
All in the Helix config menu (F1 > Config), grouped by category.

**MafiaRP Bootlegging**

| Setting | Default | What it does |
|---|---|---|
| `mafiaStillBrewTime` | 300 | Seconds for a still to brew one jar. |
| `mafiaStillMaxJars` | 4 | Jars a still holds before it stops brewing. |
| `mafiaStillLimit` | 2 | Stills one character can have set up at once. |
| `mafiaStillTurfBonus` | 25 | Percent faster brewing when the still is on its owner's family turf. |
| `mafiaRaidReward` | 150 | Money an officer is paid by the city for smashing a still. |
| `mafiaRaidMinAge` | 180 | Seconds a still must have been running before smashing it pays a bounty (stops officers planting their own). |
| `mafiaRunCost` | 300 | What a family member pays at the warehouse for a crate of liquor. |
| `mafiaRunPayout` | 1000 | What a speakeasy pays for a delivered crate. |
| `mafiaRunTreasuryShare` | 50 | Percent of a delivery's payout that goes to the family treasury. The driver keeps the rest. |
| `mafiaRunCooldown` | 900 | Seconds before the same character can pick up another crate. |
| `mafiaRunTipChance` | 35 | Percent chance the police get a tip when a crate is picked up. |

**MafiaRP Characters**

| Setting | Default | What it does |
|---|---|---|
| `mafiaCharacterSlots` | 3 | How many characters each player can have. |
| `mafiaStatPoints` | 20 | Total points a new character can spend across the stat sliders. |
| `mafiaStatSliderMax` | 10 | The highest any single stat slider can go at creation. |
| `mafiaSpeedPerPoint` | 1.5 | Percent added to walk and run speed per point of Speed. |
| `mafiaStaminaRegenPerPoint` | 4 | Percent faster stamina regeneration per point of Stamina. |
| `mafiaAgeMin` | 18 | Youngest age a new character can be. |
| `mafiaAgeMax` | 75 | Oldest age a new character can be. |
| `mafiaRequireFullName` | true | Require a first and last name (two words) when creating a character. |

**MafiaRP Contracts**

| Setting | Default | What it does |
|---|---|---|
| `mafiaContractMin` | 500 | Smallest contract anyone can place. |
| `mafiaContractMax` | 50000 | Largest contract anyone can place. |
| `mafiaContractHours` | 2 | Hours an untaken contract stays on the board before it's refunded. |
| `mafiaContractTakeMinutes` | 20 | Minutes a hitman has to finish a job before it goes back on the board. |
| `mafiaContractPerPlacer` | 2 | Open contracts one character can have placed at once. |

**MafiaRP Crime**

| Setting | Default | What it does |
|---|---|---|
| `mafiaSafeCrackTime` | 45 | Seconds to crack a shop safe. |
| `mafiaSafeMinPolice` | 1 | Police that must be online before a shop safe can be cracked. |
| `mafiaSafePayoutMin` | 400 | Least a shop safe pays out, in marked bills. |
| `mafiaSafePayoutMax` | 900 | Most a shop safe pays out, in marked bills. |
| `mafiaSafeRestock` | 1800 | Seconds before a cracked shop safe has money in it again. |
| `mafiaVaultCrackTime` | 120 | Seconds to crack a bank vault. |
| `mafiaVaultMinPolice` | 3 | Police that must be online before a vault can be cracked. |
| `mafiaVaultPayoutMin` | 3000 | Least a vault pays out, in marked bills. |
| `mafiaVaultPayoutMax` | 6000 | Most a vault pays out, in marked bills. |
| `mafiaVaultRestock` | 3600 | Seconds before a cracked vault has money in it again. |
| `mafiaAlarmDuration` | 180 | Seconds the police keep an alarm marker on their screen. |
| `mafiaFrontIncome` | 100 | Legitimate income a front pays its family's treasury every cycle. |
| `mafiaFrontIncomeInterval` | 600 | Seconds between front income payments (applies after a map change). |
| `mafiaLaunderOwnRate` | 85 | Percent of marked bills a family gets back washing them at its own front. |
| `mafiaLaunderRate` | 65 | Percent of marked bills anyone else gets back. The rest goes to the owning family. |
| `mafiaLaunderCapacity` | 5000 | Most a single front can wash per hour. |
| `mafiaFrontHeatPer1000` | 10 | Heat a front gains per 1000 washed. |
| `mafiaFrontHeatDecay` | 10 | Heat a front loses every 10 minutes. |
| `mafiaFrontSeizeHeat` | 60 | Heat at which a police investigation shuts the front down. |
| `mafiaFrontSeizeReward` | 300 | Paid by the city to the officer who shuts down a front. |
| `mafiaFrontSellPercent` | 50 | Percent of the price a family gets back selling a front. |
| `mafiaLockpickTime` | 10 | Seconds to pick a lock. |
| `mafiaLockpickChance` | 60 | Percent chance a lockpick attempt works. |
| `mafiaLockpickBreak` | 35 | Percent chance the pick snaps on a failed attempt. |
| `mafiaBreakoutTime` | 25 | Seconds of picking a cell lock to break a prisoner out. Police are alerted when it starts. |

**MafiaRP Economy**

| Setting | Default | What it does |
|---|---|---|
| `mafiaDeathDropPercent` | 25 | Percent of cash on hand a character drops when they die. |
| `mafiaBankMax` | 5000000 | Most a character can keep in the bank. |
| `mafiaAccountFee` | 50 | What a banker charges to open an account. |
| `mafiaStartingBank` | 500 | Money the bank puts in a newly opened account. |

**MafiaRP Evidence**

| Setting | Default | What it does |
|---|---|---|
| `mafiaEvidenceCasingInterval` | 4 | A shooter drops at most one casing every this many seconds. |
| `mafiaEvidenceLifetime` | 1200 | Seconds casings and prints stay before they're gone. |
| `mafiaEvidenceMax` | 80 | Most casings lying around the map at once. The oldest go first. |
| `mafiaEvidenceNeeded` | 3 | Pieces of evidence against one person before the lab names them. |
| `mafiaEvidenceCaseTime` | 3600 | Seconds a piece of evidence stays useful in a case file. |
| `mafiaEvidenceReward` | 100 | Paid by the city to the officer whose evidence names a suspect. |
| `mafiaEvidenceBagTime` | 2 | Seconds to bag or pick up a casing. |
| `mafiaEvidenceDustTime` | 4 | Seconds to dust something for prints. |

**MafiaRP Gambling**

| Setting | Default | What it does |
|---|---|---|
| `mafiaDiceMinBet` | 10 | Smallest bet at a dice table. |
| `mafiaDiceMaxBet` | 500 | Largest bet at a dice table. |
| `mafiaDiceCooldown` | 4 | Seconds between one player's rolls. |
| `mafiaDiceSettleInterval` | 600 | Seconds between paying each table's float into its family's treasury. |

**MafiaRP Law**

| Setting | Default | What it does |
|---|---|---|
| `mafiaSeizureReward` | 25 | Percent of seized contraband's value the city pays the officer. |
| `mafiaCuffTime` | 3 | Seconds an officer must hold someone to cuff them. |
| `mafiaTieTime` | 5 | Seconds it takes to tie someone up with rope. |
| `mafiaRestrainMaxTime` | 600 | Seconds before cuffs or rope come off on their own (stops people being left tied up forever). |
| `mafiaJailMaxMinutes` | 15 | Longest sentence an officer can give, in minutes. |
| `mafiaJailRadius` | 600 | How far a prisoner can get from the nearest cell before they're put back. |
| `mafiaBailPerMinute` | 100 | Bail cost per minute of sentence left. |
| `mafiaArrestReward` | 75 | Paid by the city to an officer who jails someone on the wanted list. |
| `mafiaEvadeJailMinutes` | 5 | Minutes in jail for disconnecting while in police cuffs. |
| `mafiaInformantPressure` | 30 | Points added to shopkeepers' chance to talk for an hour after an informant names their family. |
| `mafiaInformantHeat` | 25 | Heat added to each of a family's fronts when an informant names them. |
| `mafiaWantedMinutes` | 30 | Minutes someone stays on the wanted list. |
| `mafiaShotsReported` | true | Police get an alarm when someone is shot dead by anyone but the police. |
| `mafiaShotsReportDelay` | 15 | Seconds before a shooting is reported to the police. |

**MafiaRP News**

| Setting | Default | What it does |
|---|---|---|
| `mafiaNewsAdCost` | 100 | What a classified ad in the paper costs. |
| `mafiaNewsAdCooldown` | 300 | Seconds between ads from the same player. |

**MafiaRP Organisations**

| Setting | Default | What it does |
|---|---|---|
| `mafiaPayInterval` | 600 | Seconds between paychecks. |
| `mafiaInviteTime` | 60 | Seconds a player has to accept an invitation. |
| `mafiaLeaveCooldown` | 900 | Seconds before a character who left or was removed can be invited again. |
| `mafiaMadeRequired` | true | Families can only promote an Associate who has made their bones (killed a rival or finished a contract). |
| `mafiaTreasuryMax` | 1000000 | Most a family treasury can hold. |

**MafiaRP Phones**

| Setting | Default | What it does |
|---|---|---|
| `mafiaPhoneCost` | 1 | What a payphone call costs. |
| `mafiaPhoneCooldown` | 30 | Seconds between calls from the same player. |
| `mafiaWiretapTime` | 1800 | Seconds a wiretap stays on a payphone. |

**MafiaRP Rackets**

| Setting | Default | What it does |
|---|---|---|
| `mafiaRacketPay` | 75 | What a protected shop puts in its till for its family every cycle. |
| `mafiaRacketInterval` | 600 | Seconds between protection payments (applies after a map change). |
| `mafiaRacketTillCap` | 4 | Payments a till holds before the shop stops paying until someone collects. |
| `mafiaRacketCollectorShare` | 25 | Percent of a collection the collector keeps. The rest goes to the treasury. |
| `mafiaRacketLeanTime` | 10 | Seconds of leaning on a shopkeeper to take the shop. |
| `mafiaRacketGuardRadius` | 800 | A shop can't be taken while someone from its family is this close. |
| `mafiaRacketTakeoverCooldown` | 600 | Seconds after a takeover before anyone can lean on the shop again. |
| `mafiaRacketTipChance` | 30 | Percent chance a shopkeeper calls the police while being leaned on. |
| `mafiaRacketStatementChance` | 40 | Percent chance a shopkeeper talks to the police. |
| `mafiaRacketStatementReward` | 150 | Paid by the city to an officer whose statement breaks a racket. |
| `mafiaNumbersInterval` | 1800 | Seconds between draws of the numbers game. |
| `mafiaNumbersMinBet` | 10 | Smallest bet on the numbers. |
| `mafiaNumbersMaxBet` | 200 | Largest bet on the numbers. |
| `mafiaNumbersOdds` | 500 | A straight hit (all three digits) pays this many times the bet. |
| `mafiaNumbersTwoOdds` | 40 | Matching the last two digits pays this many times the bet. |
| `mafiaNumbersHouseCut` | 10 | Percent of every bet that goes to the family protecting the shop it was placed at. |

**MafiaRP Respect**

| Setting | Default | What it does |
|---|---|---|
| `mafiaRespectDecay` | 3 | Percent of each family's respect that cools off every hour. |
| `mafiaRespectRacketBonus` | 10 | Extra percent protected shops pay for each tier above the first. |
| `mafiaRespectSilence` | 5 | Points off a shopkeeper's chance to talk to police for each tier above the first. |
| `mafiaTruceTime` | 3600 | Seconds a truce between two families lasts. |
| `mafiaTruceBreakPenalty` | 30 | Respect a family loses for killing someone from a family they're at truce with. |
| `mafiaRespectKill` | 3 | Respect for killing a member of a rival family (once per victim per 10 minutes). |

**MafiaRP Stash**

| Setting | Default | What it does |
|---|---|---|
| `mafiaStashPickTime` | 20 | Seconds to pick another family's stash padlock. The owners are told when it starts. |
| `mafiaStashLootTime` | 60 | Seconds thieves have to take things after the padlock opens. |
| `mafiaStashRaidTime` | 8 | Seconds police spend searching a stash. |
| `mafiaStashRaidCooldown` | 1800 | Seconds after a raid before the same stash can be raided again. |

**MafiaRP Street**

| Setting | Default | What it does |
|---|---|---|
| `mafiaRobTime` | 6 | Seconds it takes to go through someone's pockets. |
| `mafiaRobPercent` | 50 | Percent of the cash someone carries that a robbery takes. |
| `mafiaRobMax` | 2000 | Most cash one robbery can take. |
| `mafiaRobCooldown` | 900 | Seconds after being robbed before someone can be robbed again. |
| `mafiaRobTipChance` | 25 | Percent chance a robbery gets reported to the police. |
| `mafiaBribeWindow` | 30 | Seconds an officer has to take a bribe. |
| `mafiaBribeRisk` | 15 | Percent chance Internal Affairs finds out about a bribe. |
| `mafiaBribeFine` | 200 | Percent of a discovered bribe the officer is fined (from cash on hand). |

**MafiaRP Turf**

| Setting | Default | What it does |
|---|---|---|
| `mafiaTurfCaptureTime` | 90 | Seconds of uncontested presence to capture a turf. |
| `mafiaTurfMinMembers` | 2 | Family members needed in a turf to start capturing it. |
| `mafiaTurfIncomeInterval` | 600 | Seconds between turf payouts to the owning family's treasury. |
| `mafiaTurfPoliceBlocks` | true | Police in a turf pause any capture there. |

**MafiaRP Wounds**

| Setting | Default | What it does |
|---|---|---|
| `mafiaDowned` | true | A lethal hit downs players instead of killing them. |
| `mafiaBleedTime` | 60 | Seconds a downed player has before they bleed out. |
| `mafiaReviveTime` | 6 | Seconds it takes to get someone back on their feet. |
| `mafiaReviveHealth` | 25 | Health someone has after being revived. |
