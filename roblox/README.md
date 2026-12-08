# Meteor Goo Factory (Roblox)

An original factory tycoon. Meteors crash onto your plot and burst into wobbly goo creatures called **gloops**. You run around catching them, unload them into your hopper, and your bottling plant turns them into cash. Spend the cash on upgrades, recycle the factory for a permanent multiplier, and do it again faster.

Every name, creature and building here is our own. The whole map is built from code, so there are no free models in the game.

## The game loop

1. **Catch.** Meteors land in the back of your plot every few seconds. Each one leaves a gloop. Touch a gloop to suck it into your tank. Only the plot owner can catch their own gloops, so nobody can steal.
2. **Unload.** Step on the green pad by the hopper to empty your tank into the factory.
3. **Process.** The conveyor sends one bottle down the line per tick, and you get paid for each.
4. **Upgrade.** Bigger tank, faster conveyor, more meteors, more luck, better bottles.
5. **Recycle.** At $250K, reset your upgrades and cash for +50% cash forever. Each recycle costs 3x the last.

| Gloop | Base value | Odds at 0 luck |
|---|---|---|
| Gloop | 5 | 60% |
| Fizzpop | 18 | 25% |
| Murkling | 60 | 10% |
| Chimeshard | 250 | 3.8% |
| Golden Gobbet | 1,200 | 1% |
| Void Wisp | 8,000 | 0.2% |

Catching a Golden Gobbet or Void Wisp is announced to the whole server, which is good for clips and for selling luck.

## How it makes Robux

**Game passes** (one time, permanent):

| Pass | What it does | Suggested price |
|---|---|---|
| 2x Cash | Every bottle sells for double | R$199 |
| Auto Vacuum | Gloops fly into the hopper on their own | R$299 |
| Mega Tank | Carry twice as many gloops | R$99 |
| Lucky Charm | +100% luck | R$249 |

**Developer products** (buy again and again):

| Product | What it does | Suggested price |
|---|---|---|
| Pile of Cash | 10 minutes of the buyer's current income | R$25 |
| Vault of Cash | 1 hour of the buyer's current income | R$99 |
| Meteor Storm | 3x meteors and +50% luck for the whole server for 5 minutes | R$49 |

Cash packs scale with the buyer's income, so they stay worth buying at every stage. Meteor Storm helps everyone in the server, which makes the buyer look generous and makes other players want to buy the next one.

The shop shows the exact meteor odds at the player's current luck, because Roblox requires odds to be shown for anything that changes random outcomes.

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
  src/server/Game.server.luau  Plots, meteors, catching, factory, upgrades
  src/server/World.luau      Builds the hub and the 6 plots from parts
  src/server/PlayerData.luau Saving and loading (DataStore)
  src/server/Monetization.luau Game passes and developer products
  src/client/HUD.client.luau Cash bar, upgrade menu, Robux shop, toasts
```

## Getting it into Studio

**Option A, Rojo (recommended).** Install the Rojo plugin in Studio, then in this folder run `rojo serve` and press Connect in the plugin. Edits here show up live in Studio.

**Option B, by hand.** In a new Baseplate place, create these and paste the file contents in:

- `ReplicatedStorage > Shared` (Folder) with a ModuleScript `Config`
- `ServerScriptService > Server` (Folder) with a Script `Game` and ModuleScripts `World`, `PlayerData`, `Monetization`
- `StarterPlayer > StarterPlayerScripts > Client` (Folder) with a LocalScript `HUD`

Then:

1. Game Settings > Security: turn on **Enable Studio Access to API Services** so saving works while testing.
2. Game Settings > Basic Info (or the Creator Dashboard): set max players to **6**, one per plot.
3. Press Play to test.

## Turning on Robux items

1. Publish the place (File > Publish to Roblox).
2. On the Creator Dashboard, open the experience > Monetization, and create the 4 passes and 3 products above.
3. Paste each numeric id into `Config.GamePasses` / `Config.Products` in `Config.luau`. Items with id 0 show as "Coming soon".
4. Test purchases in Studio are free and do not charge Robux.
