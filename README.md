# Ron Showdown

A four-player riichi mahjong parlour for Roblox. Players walk into the hall, sit at a table, and empty seats are filled by bots. A match is an East-only game (*tonpuusen*) with full riichi rules, Elo rating, and animated win celebrations.

![A hand in progress on the Dragon Emperor table](docs/screenshots/dragon-table.jpg)

## Screenshots

<table>
  <tr>
    <td width="50%"><img src="docs/screenshots/table.jpg" alt="Call prompt for Chi and Pon on the club table"></td>
    <td width="50%"><img src="docs/screenshots/riichi.jpg" alt="A bot declares riichi"></td>
  </tr>
  <tr>
    <td align="center"><sub>Calling Chi or Pon on a discard</sub></td>
    <td align="center"><sub>Riichi callout</sub></td>
  </tr>
  <tr>
    <td><img src="docs/screenshots/deal.jpg" alt="The wall assembling at the start of a hand"></td>
    <td><img src="docs/screenshots/score.jpg" alt="Score panel listing yaku, han, fu and points"></td>
  </tr>
  <tr>
    <td align="center"><sub>The table builds the wall and deals</sub></td>
    <td align="center"><sub>Scoring: yaku, han, fu and points</sub></td>
  </tr>
  <tr>
    <td><img src="docs/screenshots/lobby.jpg" alt="The hall with Classic, Ranked and Sultan areas"></td>
    <td><img src="docs/screenshots/collection.jpg" alt="Collection screen previewing table skins"></td>
  </tr>
  <tr>
    <td align="center"><sub>The hall and its three areas</sub></td>
    <td align="center"><sub>Collection: table, tile and celebration skins</sub></td>
  </tr>
</table>

## Features

**Mahjong**
- Full riichi rules: chi, pon, open and closed kan, riichi and double riichi, ippatsu, furiten, dora, ura-dora and red fives.
- Every standard yaku and yakuman, with fu and limit hands (mangan up to yakuman). When a hand can be read more than one way, the highest-paying reading wins.
- East-only matches starting at 25,000 points. The dealer repeats on a win or tenpai.
- Bots that play only from what their own seat can see.

**Modes**

| Area    | Turn / claim timer | Plays for                                                     |
| ------- | ------------------ | ------------------------------------------------------------- |
| Classic | 18 s / 9 s         | Casual play, no rating                                        |
| Ranked  | 15 s / 8 s         | Elo rating and a place on the ladder                          |
| Sultan  | 10 s / 6 s         | The server's single crown, taken from whoever wears it        |

Nothing is staked in any mode, including virtual chips, in line with Roblox's rules on betting.

**Progression**
- Rating is computed as Elo over every pair at the table. The first 5 rated matches are placement matches. Ranks run Bronze, Silver, Gold, Platinum, Diamond and Jade Master, with divisions inside each.
- A global leaderboard is shown on the hall wall and in game.
- Profiles (rating, wins, best hand, owned items) save to DataStores.

**Presentation**
- 6 table skins, 6 tile sets and 7 win celebrations. Every cosmetic is visual only. Tables and tiles are drawn in the viewer's own skins, so nobody sees another player's; win celebrations are seen by the whole table.
- Celebrations are animated in Blender and baked to Luau keyframes. Yakuman wins summon a dragon, a skinned mesh whose spine is posed in code every frame.
- Tile faces are drawn from UI frames and text, and table textures are painted in code at runtime, so no image uploads are needed.
- Emotes at the table, spectating, and AFK autoplay after two timeouts in a row.
- UI in English and Indonesian, picked from the player's locale.
- Keyboard, mouse, touch and gamepad controls.

## Controls

| Action           | Keyboard          | Gamepad |
| ---------------- | ----------------- | ------- |
| Select tile      | `A` / `D`, arrows | D-pad   |
| Discard          | `Enter` / `Space` | `X`     |
| Pass             | `Q`               | `B`     |
| Ron / Tsumo      | `E`               | `Y`     |
| Look around      | `T`               | D-pad up |

Players sit down through the "Sit" prompt at a table or the area buttons in the hall.

## Getting started

### Requirements

- [Roblox Studio](https://create.roblox.com/)
- [Rokit](https://github.com/rojo-rbx/rokit), which installs the pinned toolchain in [rokit.toml](rokit.toml): Rojo, Lune, Selene, StyLua and luau-lsp
- The Rojo plugin for Studio (`rojo plugin install`)

### Setup

```sh
rokit install

# Option A: live-sync into Studio
rojo serve
# then open a place in Studio and click Connect in the Rojo plugin

# Option B: build a place file
rojo build -o build/ron-showdown.rbxl
```

Press **Play** in Studio. In Studio every cosmetic is unlocked for testing (`STUDIO_UNLOCKS_EVERYTHING` in [Config.luau](src/shared/Config.luau)); this never applies on a live server.

### Publishing

Unpublished places have no DataStores, so the game runs but doesn't save. On a published experience:

1. **Game Settings > Security**: enable *Enable Studio Access to API Services* and *Allow Mesh / Image APIs*. Meshes and textures are generated at runtime and need the second setting. Without it, the game falls back to plain parts and built-in materials.
2. **Monetization > Passes**: create a pass for each paid cosmetic and paste its id into `passId` in [Catalog.luau](src/shared/Catalog.luau). Items with `passId = 0` show as "coming soon".
3. Optional: upload the textures in [assets/](assets/) and paste their ids into [Assets.luau](src/client/Assets.luau) to replace the fallback particles.

## Project structure

```
src/
├── shared/            ReplicatedStorage.Shared
│   ├── Mahjong/       Pure rules engine, no Roblox APIs
│   │   ├── Tiles      Tile ids, kinds and parsing
│   │   ├── Shanten    Distance to tenpai, solved per suit and memoised
│   │   ├── Yaku       Yaku, fu and point calculation
│   │   ├── Round      One hand as a state machine (legal moves → apply → events)
│   │   ├── Match      East-only match flow and dealer rotation
│   │   └── Bot        Bot decision making
│   ├── Config         Timers, table layout, rating constants
│   ├── Catalog        Every cosmetic item
│   ├── Rating, Ranks  Elo maths and rank ladder
│   └── Net            Remote event names shared by client and server
├── server/            ServerScriptService.Server
│   ├── TableService   Seating, bots, timers, what each seat may see
│   ├── DataService    Profiles and autosave
│   ├── Leaderboard    Global ladder
│   ├── Crown          Sultan crown
│   ├── ShopService    Game pass ownership
│   └── World          Builds the hall
└── client/            StarterPlayerScripts.Client
    ├── TableView      Draws a table from server views and animates tiles
    ├── Hud, Ui        Interface
    ├── Celebration    Win animations, played from Baked/Clips
    ├── Dragon, Blaze  The dragon and the fire along its back
    ├── Fx             Particles and screen effects
    ├── Materials      Procedural PBR textures
    └── Baked/         Mesh and animation data generated by Blender
blender/               Scripts that author meshes, textures and celebrations
assets/                Exported .glb meshes and particle textures
tests/                 Lune test suites
```

The server is authoritative. Clients never decide anything about the rules: each update sends the view a seat may see, and the client only animates tiles to where they belong.

## Tests

The rules engine has no Roblox dependencies, so it runs headless under [Lune](https://lune-org.github.io/docs).

```sh
lune run tests/rules                  # yaku, fu, scoring, rating and edge cases
lune run tests/shanten_brute [seed]   # fast shanten solver against a brute-force reference
lune run tests/simulate [seed] [n]    # bots play n full matches while invariants are checked
```

## Development

```sh
stylua src tests     # format
selene src           # lint
```

### Regenerating assets

Meshes, particle textures and celebration clips are generated from scripts in [blender/](blender/). Each writes its output to [assets/](assets/) and/or [src/client/Baked/](src/client/Baked/):

```sh
blender -b --python blender/models.py          # meshes → assets/*.glb + Baked/Meshes
python blender/dragon.py                       # assets/dragon.glb → rig, texture and Baked/Dragon (numpy, scipy, pillow, zstandard)
blender -b --python blender/textures.py        # particle textures → assets/fx_*.png
blender -b --python blender/celebrations.py    # win animations → Baked/Clips
```

## Configuration

Values worth tuning (mode timers, table positions, rating K-factors, celebration lengths, emotes) live in [src/shared/Config.luau](src/shared/Config.luau).
