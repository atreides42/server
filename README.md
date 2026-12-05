# MafiaRP server

## Layout
```
gamemodes/mafiarp/
  schema/sh_schema.lua        schema info, currency
  schema/sh_orgs.lua          read-only rank helpers (ix.org) and the "rank" character var
  schema/sv_interact.lua      the C menu and accept / decline cards, server side (how to add lines: sh_interact.lua)
  schema/factions/            Civilian (default), Police (whitelisted, ranked), The Family (placeholder
                              family and the template for adding more: sh_family.lua)
  schema/items/               weapons, ammo, consumables (base_consumables), tools
  plugins/mafiacharcreate/    character creation (see its README)
  plugins/mafiaoutfit/        heads and clothing: pick a face, buy clothes, mix and match (see its README)
  plugins/mafiaorgs/          police ranks and invites, family income split, payroll, the Family menu tab
  plugins/mafiagambling/      dice tables run by whoever holds the turf
  plugins/mafiaevidence/      shell casings, fingerprints, detective case files
  plugins/mafiafood/          ingredient suppliers, stoves, recipes, the cooking skill (see its README)
  plugins/mafiaeconomy/       banker NPC, ATMs, bank accounts with an item bank, cash dropped on death
  plugins/mafiastash/         family stashes, break-ins, police raids with a warrant
  plugins/mafiastreet/        robbing the helpless, bribing police, Internal Affairs
  plugins/mafiaturf/          turf capture and income (uses Helix's area plugin)
  plugins/mafiadoors/         properties: door groups a faction owns, shares or sells; door labels; door codes
  plugins/mafiacontracts/     contracts on people's heads, with escrow and refunds
  plugins/mafiadrugs/         drug dealers, delayed crate drops, street buyers per drug
  plugins/mafiacrime/         marked bills, safe and vault heists, business fronts and laundering, lockpicks
  plugins/mafiaphones/        payphones: anonymous tips to police, calls to your family
  plugins/mafiaracket/        protection money from shopkeepers, the numbers game
  plugins/mafianews/          the City Herald: automatic headlines and classified ads
  plugins/mafialaw/           frisking, cuffs and rope, escorting, jail and bail, wanted list
  plugins/mafiawounds/        downed state: bleed out, revive, finish off
  plugins/mafiaui/            shared minimal theme, base panels, HUD, drunk effect, the C menu and accept cards
  plugins/mafiascoreboard/    Tab scoreboard: names and faces only of people you know, police always shown
```

1. **Turf:** `/AreaEdit`, draw a box, set the type to **Turf** and its income. `/TurfSetOwner <turf> <family|none>`; anyone sees who holds what in the C menu.
2. **Jail:** stand in each cell and type `/JailAddSpot`, then stand at the front desk and type `/JailSetRelease`.
3. **Bank:** spawn a *Banker* (NPC who opens accounts) and some *ATM*s from the MafiaRP entities tab, then hold C with the physgun out and right-click > Make Persistent on each.
4. **Heists and fronts:** look at a spot and `/SafeCreate safe [name]` or `/SafeCreate vault [name]`;
   `/FrontCreate <price> <name>` for a business front. `/CrimeRemove` removes what you look at,
   `/FrontSetOwner <family|none>` hands a front over. These save themselves; don't make them persistent.
   Drugs: `/DealerCreate` and `/DrugBuyerCreate <drug>` on the floor you look at (`/DrugNPCRemove` removes one),
   and stand at each drop-off spot for `/DrugDropAdd <name>` (`/DrugDropClear` removes them all).
   `/PayphoneCreate` on a wall or floor for payphones.
   `/ShopkeeperCreate <name>` places a shopkeeper for rackets (`/ShopkeeperRemove` to remove).
   `/ClothierCreate <name> [line]` places a clothing store clerk (`/ClothierRemove` to remove).
   `/DiceTableCreate` places a dice table; put it inside a turf so a family can run it.
   `/StashCreate <family>` places a family's stash somewhere out of the way.
   Kitchens: set the property up first (step 6), then look at each kitchen spot and `/StoveCreate`.
   Stoves link to the property with the nearest door within `mafiaPropertyLinkRange`.
   `/SupplierCreate <name>` places an ingredient supplier. `/FoodRemove` removes the stove or supplier you look at.
   Name an area (`/AreaEdit`) around each so alarms say where they are.
5. **Shops and fences:** use Helix's vendor entity to sell weapons, ammo, rope, lockpicks, gloves, safecracking tools and liquor.
6. **Properties:** with the physgun out, press R on each door of a building to select it (selected doors glow),
   then Shift+R to name the property and pick the faction that owns it. Shift+R on a door of an existing property
   (nothing selected) opens it to rename, change owner, add or drop doors, or delete. `/DoorSetFaction <faction>`
   on one door still works; `/PropertyList` lists them all. Families have no ranks, so make someone the family's
   head with `/FactionSetHead <character>`: heads can share a property with another faction or sell it to one
   from the C menu (the police's top rank already can). Members see their faction's doors when they look at
   them, guests see the ones shared with them, police doors show to everyone.
   **Door codes:** stand outside a property door with it shut and `/DoorKeypad` to let it take a code (again to stop).
   The owning faction's head then sets the code from the C menu on the door. A coded door locks itself: members of the
   owning and sharing factions walk in, others punch in the code (C on the door), and from inside it always opens.
7. **Members:** `/PlyWhitelist <player> <family>` lets someone make a family character; `/PlyTransfer` moves one in or out.
8. All numbers are in the Helix config menu under the *MafiaRP* categories.

Heads and clothing: build the rigs and parts with `tools/outfit` (see `tools/outfit/README.md`).

Testing: `tests/run.sh` (python3 + luajit) syntax-checks everything and plays out every system in a mock server. See `tests/README.md`.

Needs Helix's bundled **area**, **stamina**, **strength**, **vendor** and **persistence** plugins enabled (they are by default).

## Menus
Players don't type commands. **C** opens a small menu for whatever you're looking at; the server
decides what's on it and checks everything again when you pick a line. Offers that need an answer
(invites, envelopes, deals) show the other person a card to accept (**F3**) or decline (**F2**).
With the physgun or toolgun out, C is sandbox's context menu as usual.

| Look at | Lines (only the ones you're allowed show up) |
|---|---|
<<<<<<< HEAD
| a person | police: frisk, seize contraband, cuff / uncuff, book into jail, release, offer a deal, wanted list, record. Department ranks: invite, promote, demote, remove. Anyone: introduce yourself, hand over cash, untie, lead / let go, patch up someone downed, rob someone helpless, hold out an envelope to a cop |
=======
| a person | police: frisk, seize contraband, cuff / uncuff, book into jail, release, offer a deal, wanted list, record. Department ranks: invite, promote, demote, remove. Anyone: untie, lead / let go, patch up someone downed, rob someone helpless, hold out an envelope to a cop |
| a door with a keypad | punch in the code. Owning faction's head: put a code on, change it, take it off |
>>>>>>> origin/main
| a payphone | police: tap the line. Family: check it for a tap |
| a dice table | roll against the house |
| a shopkeeper | play the numbers |
| anything else (police) | dust for prints |
| nothing | your own: introduce yourself to everyone nearby, give up (while downed), let go, jail time, post bail (at the front desk), leaving the department, the contract board and putting out a contract, the paper and classified ads, police lookups by name (record, wanted list, release, case files), your cooking, your faction's properties (heads: share, stop sharing, sell to another faction), turf, "What can I do here?" |

E still opens suppliers, stoves, shopkeepers' windows, stashes, safes and phones.
Plugins add lines with `ix.interact.Add` (see `schema/sh_interact.lua`).

## Admin commands
| Command | Who |
|---|---|
| `/JailAddSpot`, `/JailClearSpots`, `/JailSetRelease` | admins |
| `/PayphoneCreate`, `/PayphoneRemove` | admins |
| `/ShopkeeperCreate <name>`, `/ShopkeeperRemove`, `/DiceTableCreate`, `/DiceTableRemove`, `/StashCreate <family>`, `/StashRemove` | admins |
| `/SafeCreate <safe\|vault> [name]`, `/FrontCreate <price> <name>`, `/FrontSetOwner <family\|none>`, `/CrimeRemove` | admins |
| `/DealerCreate`, `/DrugBuyerCreate <drug>`, `/DrugNPCRemove`, `/DrugDropAdd <name>`, `/DrugDropClear` | admins |
| `/SetRank`, `/TurfSetOwner` | admins |
| `/DoorSetFaction [faction]`, `/DoorKeypad`, `/PropertyList`, `/FactionSetHead <character>` (plus the physgun tool: R / Shift+R on doors) | admins |
| `/StoveCreate`, `/SupplierCreate <name>`, `/FoodRemove`, `/CookSetXP <character> <xp>` | admins |
| `/r` | police (radio chat) |

The F1 menu has a **Family** (or **Department**) tab with the roster (including offline members),
promote/demote/remove buttons for the police, and the family's holdings (turf, fronts, shops paying protection,
dice tables, the stash). An informant gives all of it up. Families have no shared fund: turf, front income, the
numbers cut and dice takings are split between the members online when they come in, a racket collector keeps
the till, and fronts are bought out of the buyer's own pocket.

## Guesses to check in play
Nothing here has been run on a live server yet. These were picked without play-testing:
- **Keys:** C for the interaction menu, F1 for the main menu (inventory, character), F4 for third person, F3 / F2 to accept / decline a card. Check they don't clash with binds players already use.
- **Every number below.** They're starting points for balance, all editable in the Helix config menu.
- **Names:** the placeholder family, the police rank titles, the City Herald, and shop/front names you give them.
- **Models:** stock HL2 placeholders for the ATM, safes, vaults, dealers, buyers, drug packages and drugs, rope, lockpicks, marked
  bills, safecracking tools and the cigar. Swap them for proper props when you have a content pack.
- **Food:** the 1990s Jersey menu, ingredient prices (`ITEM.price` in `plugins/mafiafood/items/ingredients`),
  recipe yields, times and experience, skill thresholds and quality grades (`sh_recipes.lua`), and how
  much each meal heals and fills (`items/meals`). Hunger: a full stomach lasts two hours of play and a plain portion fills a quarter. Models for the stove, supplier and food are HL2 stand-ins.
- **Weapons:** HL2 weapons stand in for the real guns (the MAC-10 is the HL2 SMG) (see `schema/items/weapons`).
- **Economy flow:** heists pay marked bills that must be washed at a front, so heists feed fronts.
  Payouts that print money (pay, turf, fronts, rackets, drug sales, bounties) versus sinks (bail, ads,
  account fee, front purchases, washing cuts, drug orders) haven't been balanced against each other yet.

## Tunable numbers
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
| `mafiaFrontIncome` | 100 | Legitimate income a front pays every cycle, split between its family's online members. |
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

**MafiaRP Drugs**

| Setting | Default | What it does |
|---|---|---|
| `mafiaDrugDeliveryTime` | 600 | Seconds between ordering from a dealer and the crate being dropped off. |
| `mafiaDrugOrderMax` | 20 | Most units of a drug one order can be. |
| `mafiaDrugOrderCooldown` | 900 | Seconds after ordering before the same character can order again. |
| `mafiaDrugCrateLifetime` | 1200 | Seconds a dropped crate waits before someone else takes it away. |
| `mafiaDrugDropTipChance` | 25 | Percent chance the police get a tip when a crate is dropped off. |
| `mafiaDrugSaleTipChance` | 10 | Percent chance a sale to a buyer gets the seller put on the wanted list. |
| `mafiaDrugBuyersRefuseFamilies` | true | Buyers won't take drugs from family members, so the families have to sell through other players. |

Drug prices live on each item in `plugins/mafiadrugs/items/drugs/` (add a drug by copying one):

| Drug | Dealer price | Street price (buyer pays) |
|---|---|---|
| Bag of Weed | 40 | 100 |
| Vials of Crack | 60 | 150 |
| Eight-Ball of Cocaine | 150 | 350 |
| Bundle of Heroin | 200 | 450 |

**MafiaRP Economy**

| Setting | Default | What it does |
|---|---|---|
| `mafiaDeathDropPercent` | 25 | Percent of cash on hand a character drops when they die. |
| `mafiaBankMax` | 5000000 | Most one bank account can hold. |
| `mafiaAccountMax` | 2 | How many bank accounts one character can open (each has its own balance and a 15-slot safe deposit box). |
| `mafiaAccountFirstFee` | 1000 | What a banker charges to open a character's first account. |
| `mafiaAccountExtraFee` | 10000 | What a banker charges for every account after the first. |
| `mafiaStartingBank` | 0 | Money the bank puts in a character's first account when it opens. |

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

**MafiaRP Food**

| Setting | Default | What it does |
|---|---|---|
| `mafiaPropertyLinkRange` | 1500 | How far a stove can be from a property's nearest door to be linked to it. |
| `mafiaSupplierOwnersOnly` | true | Only members of a faction that owns a property can buy from suppliers. |
| `mafiaSupplierPricePercent` | 100 | Percent of each ingredient's listed price suppliers charge. |
| `mafiaCookBurnChance` | 25 | Percent chance a Novice burns a dish. Each skill level takes mafiaCookBurnPerLevel off. |
| `mafiaCookBurnPerLevel` | 5 | Percent less chance of burning a dish per skill level. |
| `mafiaCookExtraPerLevel` | 8 | Percent chance per skill level of an extra portion. |
| `mafiaCookXPPercent` | 100 | Percent of each recipe's listed experience that cooking it gives. |
| `mafiaFedMinutes` | 10 | Minutes a meal keeps you well fed. |
| `mafiaFedRegen` | 1 | Health a well fed character gets back every 10 seconds. |
| `mafiaHungerMinutes` | 120 | Minutes of play for a full stomach to empty. 0 turns hunger off. |
| `mafiaStarveDamage` | 2 | Health a starving character loses every minute. |
| `mafiaStarveFloor` | 30 | Starving never takes health below this. |

**MafiaRP Gambling**

| Setting | Default | What it does |
|---|---|---|
| `mafiaDiceMinBet` | 10 | Smallest bet at a dice table. |
| `mafiaDiceMaxBet` | 500 | Largest bet at a dice table. |
| `mafiaDiceCooldown` | 4 | Seconds between one player's rolls. |
| `mafiaDiceSettleInterval` | 600 | Seconds between splitting each table's float between its family's online members. |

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

**MafiaRP Outfits**

| Setting | Default | What it does |
|---|---|---|
| `mafiaOutfitCorpseTime` | 120 | Seconds a dressed body stays on the ground after death. |
| `mafiaClothierPricePercent` | 100 | Percent of each clothing item's price that clothing stores charge. |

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
| `mafiaTurfIncomeInterval` | 600 | Seconds between turf payouts to the owning family's online members. |
| `mafiaTurfPoliceBlocks` | true | Police in a turf pause any capture there. |

**MafiaRP Wounds**

| Setting | Default | What it does |
|---|---|---|
| `mafiaDowned` | true | A lethal hit downs players instead of killing them. |
| `mafiaBleedTime` | 60 | Seconds a downed player has before they bleed out. |
| `mafiaReviveTime` | 6 | Seconds it takes to get someone back on their feet. |
| `mafiaReviveHealth` | 25 | Health someone has after being revived. |
