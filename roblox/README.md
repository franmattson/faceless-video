# Meteor Goo Factory (Roblox)

An original monster-catching factory game. You clock in from a break-room lobby, ride the elevator down to your own sealed factory floor, and catch the goo monsters (**gloops**) that crawl out of the vents before the shift timer runs out. Unload them into the hopper to bottle them for cash. When the factory closes you ride back up to the lobby to spend what you earned.

Every name, creature and building here is our own. The whole map is built from code, so there are no free models in the game.

## The game loop

1. **Lobby menu.** You spawn into the break room with the menu open: Equipment, Skill Tree and Shop tabs, plus a big **Go to Factory** button.
2. **Elevator down.** A short cinematic: the lobby doors slide open, the screen goes dark with a floor counter (B1, B2, B3), the factory elevator doors slide open, and the camera swoops out over your private factory floor before handing control back. The floor is fully enclosed, with no sky.
3. **Shift.** The timer starts (90s base). Monsters crawl out of 6 wall vents and scurry around, running away when you get close. Every monster has a health bar: beat it down with your weapon until it is **Knocked Out** (it flops over with dizzy stars for 10 seconds, then wakes up at half health). The vacuum only sucks up knocked-out monsters.
4. **Unload.** Stand on the green pad by the hopper. The conveyor turns each monster into cash.
5. **Closing.** 10 seconds before the end, the vents shut and an alarm warns you. Anything still in your tank when the timer ends is lost. Anything in the hopper still gets sold.
6. **Elevator up.** Another cinematic: the doors shut on the factory, the floor counter climbs back to the lobby, and the camera pulls back to the menu with a shift summary: cash, catches, best catch, and Research earned.

**Prestige and deeper floors.** The Prestige tab resets your cash, equipment, weapons and ammo upgrades: you keep skills, Research, the Goo-dex and anything bought with Robux. Each prestige unlocks the next floor down and adds +25% cash on every floor. Pick your floor above the Go to Factory button; the elevator ride counts down to it. Each floor has its own look: B1 bottle racks and ceiling pipes, B2 bubbling sludge pools, rusty barrels and dripping pipes, B3 glowing crystal clusters and stalactites, B4 giant vault doors, gold bar stacks and chandeliers, B5 floating cubes, glowing rifts and a neon floor grid, plus its own materials and lighting tint.

| Floor | Name | Monster value | Monster health | Extra luck | Unlocked at |
|---|---|---|---|---|---|
| B1 | Bottling Floor | x1 | x1 | +0% | start |
| B2 | Sludge Works | x3 | x2 | +25% | Prestige 1 ($250K) |
| B3 | Crystal Caverns | x9 | x4 | +50% | Prestige 2 ($1.5M) |
| B4 | Gold Vault | x27 | x8 | +80% | Prestige 3 ($9M) |
| B5 | The Void | x81 | x16 | +120% | Prestige 4 ($54M) |

Prestiging past 4 keeps adding the +25% cash bonus.

**Global leaderboard.** A board next to every hopper shows the top 10 players by all-time cash earned, across all servers. Before the game is published it shows the players in the current server instead.

**Weapons** (bought with Cash, in order; click or tap to attack, hold for automatic weapons). You carry every weapon you own on a shift (hotbar, keys 1 to 8). Each one except fists has limited ammo per shift; when it runs dry it is dropped and you switch to the best weapon you have left. Every weapon has 6 cash **ammo upgrades** (+35% ammo each) in the Weapons tab. An **End Shift Early** button next to the elevator (hold E or tap) sends you back up before the timer ends; hopper contents still sell, but unload your tank first.

| Weapon | Damage | Attack every | Style | Base ammo per shift | Cost |
|---|---|---|---|---|---|
| Fists | 10 | 0.45s | melee | unlimited | free |
| Bat | 22 | 0.6s | melee, longer reach | 60 swings | $400 |
| Knife | 18 | 0.28s | melee, fast | 100 swings | $1.5K |
| Pistol | 30 | 0.4s | gun | 48 | $5K |
| SMG | 14 | 0.1s | gun, hold to fire | 240 | $15K |
| Assault Rifle | 32 | 0.15s | gun, hold to fire | 180 | $45K |
| Chainsaw | 26 | 0.08s | melee, hits everything in front | 250 fuel | $120K |
| RPG | 600 | 2.5s | explosive splash | 4 rockets | $350K |

**Rare catches feel big.** Monsters have rarity tiers (Common, Uncommon, Rare, Epic, Legendary, Mythic). Epic and up glow through walls, sparkle, and trigger a "crawled out of a vent!" alert. Knockouts punch the camera, and catching a Rare or better throws a full-screen banner with confetti (Legendary and Mythic also flash the screen). The **Goo-dex** tab in the menu fills in as you discover each monster, and every first catch pays bonus Research (1 to 10 by rarity).

**Equipment** (bought with Cash, 6 to 10 levels each): Goo Tank (capacity), Vacuum Nozzle (reach), Grip Boots (speed), Conveyor Motor (processing speed).

**Skill tree** (bought with Research, earned about 1 per 8 catches plus a bonus for rare catches): four branches, Shift (longer shifts), Vents (faster spawns), Luck (rarer monsters) and Value (more cash), plus a Pipe Network capstone that empties your tank from anywhere.

Monsters are built from parts (eyes with pupils, mouths with teeth, spikes, horns, antennae, feet, tails), each species with its own body.

| Monster | Found on | Rarity | Health | Base value |
|---|---|---|---|---|
| Gloop | every floor | Common | 20 | 5 |
| Fizzpop | every floor | Uncommon | 45 | 18 |
| Murkling | every floor | Rare | 120 | 60 |
| Chimeshard | every floor | Epic | 260 | 250 |
| Golden Gobbet | every floor | Legendary | 700 | 1,200 |
| Void Wisp | every floor | Mythic | 2,000 | 8,000 |
| Corky (a walking goo bottle) | B1 only | Uncommon | 60 | 25 |
| Sludgemaw (big toothy mouth, horns) | B2 only | Rare | 180 | 90 |
| Prismite (glass cube, glowing core) | B3 only | Epic | 400 | 350 |
| Coinmunch (gold, coin in its mouth) | B4 only | Legendary | 900 | 1,500 |
| Riftling (three eyes, rings, tail) | B5 only | Mythic | 2,500 | 10,000 |

Health and value are then multiplied by the floor. The Goo-dex shows a 3D preview of each (a black silhouette until discovered) and which floor it lives on.

Catching a Golden Gobbet or Void Wisp is announced to the whole server.

## How it makes Robux

**Game passes** (one time, permanent):

| Pass | What it does | Suggested price |
|---|---|---|
| Starter Pack | One time: Bat, Knife and Pistol, $10,000, 10 Research, 3 Frenzy shifts, exclusive Goo Glow weapon skin (offered on the main menu) | R$149 |
| 2x Cash | Every monster sells for double | R$199 |
| Hopper Drone | Every 5s your tank is flown to the hopper | R$199 |
| Mega Tank | Carry twice as many monsters | R$99 |
| Lucky Charm | +100% luck | R$249 |
| Double Overtime | +60s on every shift | R$149 |
| Bottomless Mags | +50% ammo on every weapon | R$199 |
| Goo Roomba | A robot that scoops up knocked-out monsters (3 at a time) and drives them to the hopper | R$399 |

**Developer products** (buy again and again):

| Product | What it does | Suggested price |
|---|---|---|
| Pile of Cash | About 3 shifts' worth of the buyer's cash | R$25 |
| Vault of Cash | About 15 shifts' worth | R$99 |
| Ammo Refill | Refill every weapon mid-shift (button on the shift HUD) | R$19 |
| Research Grant | +5 Research for the skill tree | R$49 |
| Monster Frenzy | Next 3 shifts: 3x spawns and +50% luck | R$49 |

The shop shows the exact monster odds at the player's current luck, because Roblox requires odds to be shown for anything paid that changes random outcomes.

## Safety of purchases

- All prices, upgrades and grants are decided on the server. The client only asks.
- Developer products are granted in `ProcessReceipt`, which only returns `PurchaseGranted` after the grant is saved, and remembers receipt ids so a purchase is never granted twice.
- Game pass ownership is checked with `UserOwnsGamePassAsync` when you join, and updated right after an in-game purchase.
- If a player's save fails to load, the game never overwrites their real save with an empty one.

## Project layout (Rojo)

```
roblox/
  default.project.json      Rojo map of folders to Studio
  src/shared/Config.luau     All balance numbers, prices and Robux ids
  src/server/Game.server.luau  Lobby, shifts, monsters, catching, equipment, skills
  src/server/World.luau      Builds the sealed lobby and 8 factory floors
  src/server/PlayerData.luau Saving and loading (DataStore)
  src/server/Monetization.luau Game passes and developer products
  src/server/Leaderboard.luau Global top 10 board (OrderedDataStore)
  src/server/Weapons.luau    Weapon models and server-side hit detection
  src/client/Combat.client.luau Attacking, hit effects, damage numbers, catch banner
  src/client/Menu.client.luau Lobby menu, skill tree, shop, shift HUD, summary
```

## Getting it into Studio

**Option A, Rojo (recommended).** Install the Rojo plugin in Studio, then in this folder run `rojo serve` and press Connect in the plugin. Edits here show up live in Studio.

**Option B, by hand.** In a new Baseplate place, create these and paste the file contents in:

- `ReplicatedStorage > Shared` (Folder) with a ModuleScript `Config`
- `ServerScriptService > Server` (Folder) with a Script `Game` and ModuleScripts `World`, `PlayerData`, `Monetization`, `Leaderboard`, `Weapons`
- `StarterPlayer > StarterPlayerScripts > Client` (Folder) with LocalScripts `Menu` and `Combat`

Then:

1. Saving only works once the place is published. After publishing, turn on Game Settings > Security > **Enable Studio Access to API Services**. Before that the game runs fine but progress resets each test.
2. Game Settings > Basic Info (or the Creator Dashboard): set max players to **8**, one per factory floor.
3. Press Play to test.

## Turning on Robux items

1. Publish the place (File > Publish to Roblox).
2. On the Creator Dashboard, open the experience > Monetization, and create the 8 passes and 5 products above.
3. Paste each numeric id into `Config.GamePasses` / `Config.Products` in `Config.luau`. Items with id 0 show as "Coming soon".
4. Test purchases in Studio are free and do not charge Robux.

All prices above are placeholders to review before launch.

## Random shift events (free)

All tunable in `Config.Boss`, `Config.RandomFrenzy` and `Config.Modifiers`.

- **Boss**: about 1 in 8 shifts (never in a player's first 5 shifts, never two shifts in a row), a giant version of the floor's signature monster breaks out mid-shift. It chases you and stomps (a short slow-down), has a big health bar, and escapes after 75s. Beating it pays 40x the signature monster's value, 2 + floor Research, and it bursts into 5 knocked-out minis to vacuum up.
- **Goo Frenzy**: about 1 in 3 shifts, 20 seconds of triple spawns and extra luck.
- **Shift modifiers**: about 1 in 3 shifts gets one of Double Rares (+100% luck), Stampede (faster spawns and monsters), Gold Rush (1.5x sell value) or Blackout (factory lights die the moment you step off the elevator, a red BLACKOUT banner flashes, you get a flashlight that aims at your mouse or last tap, monster eyes glow, and everything sells for 1.5x).
