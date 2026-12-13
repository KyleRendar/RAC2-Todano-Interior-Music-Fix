# Todano music interior fix

Ratchet & Clank: Going Commando has a music track on Todano that never plays: the
"Megacorp Armory Interior" theme. This mod plays it inside the Sheepinator factory and the rocket
silo (the land mine area), and switches back to the normal track outside.

Works on **US v1.01, US v2.00 and PAL** in [OpenRAC](https://github.com/OpenRAC/OpenRAC). A short
musical transition (Yeedil 22 by default) plays between the two songs on all three.

## Install

In the OpenRAC launcher: **Mods**, **Add from a link**, and paste this repository's address.

## Settings

Changes take effect at the next game start.

- **Sheepinator path**: where the interior song starts. *Factory entrance* (default), *Elevator*
  or *Off*.
- **Rocket silo path**: *Land mine gate* (default), *Elevator* or *Off*.
- **Music transition**: Yeedil 22 (default), Yeedil 24, Boldan's or Notak's.

Respawning at a continue point plays the right song for that spot. Hacking mini-games keep their
own music.

## PCSX2 (pnach)

The `pnach` folder has the same fix as a cheat file for each disc: `SCUS-97268_B3A71D10` (US
v2.00, tested), `SCUS-97268_38996035` (US v1.01) and `SCES-51607_2F486E6F` (PAL), the last two not
tested yet. They are also on the Releases page as `todano-interior-music-pnach.zip`. Put the one for your disc in PCSX2's cheats folder. Tick the entrances cheat **or** the
elevators one, not both.

## Known issue

After a respawn the game briefly restores the song saved at the checkpoint before the mod
corrects it. A fix in the game's own respawn code would remove it.

## For developers

[`docs/handoff-notes.md`](docs/handoff-notes.md) explains the original bug (best explanation from the
decompiled code, not proven), the memory addresses for all three versions and how the transition
clip is borrowed.

Made with the help of an AI (Claude). Licensed under GPL-3.0-or-later.
