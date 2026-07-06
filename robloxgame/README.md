# Game Name

A round-based survival/chase game. Each round drops players into a random map with a random monster hunting them. Survive until the round timer runs out to earn rewards. Parkour movement (wall climbing, sprinting) gives players tools to escape.

## Overview

- **Genre:** Round-based survival horror / chase (Flee the Facility-style)
- **Platform:** Roblox
- **Engine:** Roblox Studio

## Core Gameplay

### Round Flow
- Players queue in a lobby between rounds.
- At round start, the server randomly selects one map and one monster from the available pools.
- One player (or an NPC/AI) is assigned as the monster; everyone else is a survivor.
- Round ends when the timer expires (survivors win) or all survivors are caught (monster wins).
- Rewards (currency/XP) are granted based on survival time, with a bonus for lasting the full round.

### Monsters & Maps
- Monster and map selection should be data-driven (a `ModuleScript` list of monster/map configs) so new ones can be added without touching core round logic.
- Each monster can have its own stats/abilities (speed, ability cooldowns, etc.) layered on a shared base monster controller.

### Parkour Movement
- **Sprinting:** hold to move faster, drains stamina.
- **Wall climbing:** climb short walls/ledges, drains stamina.
- **Stamina bar:** shared resource for sprint + climb; regenerates when not in use; exhausted stamina should block/limit both abilities.

## Project Structure

```
src/
  client/     -- LocalScripts, UI (stamina bar, round timer, HUD), input handling
  server/     -- Round manager, monster/map selection, stamina + parkour validation, reward granting
  shared/     -- ModuleScripts shared between client and server (configs, constants, monster/map data)
```

## Getting Started

1. Clone this repository.
2. Open the project in Roblox Studio (e.g. via [Rojo](https://rojo.space/) if you're syncing from the filesystem).
3. Press Play to test locally.

## Project Structure

```
src/
  client/     -- LocalScripts, UI, client-side logic
  server/     -- Server-side scripts, game logic
  shared/     -- ModuleScripts shared between client and server
```

## Development

- Describe your build/sync tooling here (e.g. Rojo, Wally for packages).
- Describe testing setup, if any.

## Contributing

Notes on branching, code style, or review process go here.

## License

Specify a license, or note that this project is private/unlicensed.
