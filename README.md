# Lyonfall

Online open-world souls-like for Roblox, set in the dying kingdom of Lyonesse.
Design doc: Obsidian vault `SecondBrain/01 Projects/Lyonfall/`.

## Stack
- **Luau**, synced into Studio by **Rojo** (code only; the world, terrain and models live in the place file)
- **DataStoreService** for persistence

## Layout
| Folder | Synced to |
|---|---|
| `src/server` | `ServerScriptService.Server` |
| `src/client` | `StarterPlayer.StarterPlayerScripts.Client` |
| `src/shared` | `ReplicatedStorage.Shared` |

## Run
1. `rojo serve` from the repo root.
2. In Studio, open the Lyonfall place and click **Connect** in the Rojo plugin.
