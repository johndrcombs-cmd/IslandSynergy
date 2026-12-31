# IslandSynergy · Crab Champions

An experimental advisor that puts a **gold crown** over the choice that best fits your current build. It looks at chest items, shop offers and, in Long Run mode, portals.

**Version:** 0.4.2 alpha · **By:** [johndrcombs-cmd](https://github.com/johndrcombs-cmd) · [Report a bug](https://github.com/johndrcombs-cmd/IslandSynergy/issues)

[Download the v0.4.2 alpha Vortex ZIP](https://github.com/johndrcombs-cmd/IslandSynergy/releases/download/v0.4.2-alpha/IslandSynergy-0.4.2-alpha-Vortex.zip)

## Install

Install [UE4SS for Crab Champions](https://www.nexusmods.com/crabchampions/mods/39) first. The loader is not bundled.

**Vortex:** Close the game. In your Crab Champions profile, choose **Install From File** and select `IslandSynergy-0.4.2-alpha-Vortex.zip`, not GitHub's source archive. Enable it and deploy. If prompted for the mod type, use **Engine Injector**.

**Manual:**

1. Close the game.
2. Download the ZIP above and extract it.
3. Copy the `CrabChampions` folder into the folder containing `CrabChampions.exe`.
4. Check that `CrabChampions/Binaries/Win64/ue4ss/Mods/IslandSynergy/` contains `enabled.txt` and `Scripts/main.lua`.

`vortex_override_instructions.json` is for Vortex only.

To remove the mod, disable it in Vortex and deploy. For a manual install, delete just the `IslandSynergy` folder and leave the shared loader in place.

## Controls

| Key | Action |
| --- | --- |
| **Ctrl + F4** | Switch between Long Run and Classic |
| **Ctrl + F5** | Show or hide the reasons and warnings |
| **Ctrl + F6** | Turn the advisor on or off |
| **Ctrl + F7** | Export the loaded item list to `%LOCALAPPDATA%\CrabChampions\Saved\Logs\IslandSynergy-items.tsv` |

## How it decides

- **Long Run** (the default) also weighs income, max health, healing and loot, and rates portals. **Classic** scores items for the build alone and gives no portal advice.
- Focus an item in a chest, a shop offer or a portal to get advice.
- If the options are too close, or an item is not recognised, it shows no crown.
- Shop offers need a stronger fit when they would use up most of your crystals.
- Scores are estimates and preferences, not measured DPS.

## Troubleshooting

Check `ue4ss/UE4SS.log` for lines starting with `[IslandSynergy]`. For bug reports, include the game version, the mode you were using and the relevant log lines. Remove private information before sharing.
