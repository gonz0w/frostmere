# Current content reference

These counts describe the current source catalog. Campaign balance, play time
and hardware support require separate testing. [GitHub Issues](https://github.com/gonz0w/frostmere/issues)
own remaining work; this page is not a backlog.

| Content | Current source | Definition |
| --- | ---: | --- |
| Playable atlas quests | 54 | 13 main, 21 faction, 20 side. Every catalog quest has `status: playable` |
| Gear designs | 148 | Base item definitions, not owned copies or every named quest reward |
| Crafting recipes | 164 | 148 gear, 11 material/refining/ammunition, 5 consumable recipes |
| Enchantment formulas | 13 | Six attribute, two realm, two clan and three expedition formulas |
| Ancestries / starting playstyles | 8 / 8 | Equipment is not class-locked |
| Equipment slots | 9 | Includes main/off hand and jewelry |
| Merchant shops | 5 | Three Frostmere shops and two Wyrmkeep clan merchants |
| Learned spell definitions | 5 | Equipment-specific Chain Lightning is additional |
| Music / sound-effect WAVs | 9 / 32 | Eight exploration/battle loops plus the opening score; 41 files total |

## Sources and interpretation

- [Character catalog](../data/characters.json): `items`, `origins`, `archetypes`, `slots`.
- [Crafting catalog](../data/crafting.json): `recipes`, `enchants`; recipes identify output kinds.
- [Atlas](../data/world_atlas.json): `quests`, their kind, status and prerequisites.
- [Shops](../data/shops.json) and [realm/spell definitions](../data/realms.json).
- [Music](../assets/audio/music) and [effects](../assets/audio/sfx), with runtime
  selection in [audio_director.gd](../scripts/audio_director.gd).

The playable designation includes prerequisites and mutually exclusive outcomes.
It does not promise that every faction ending is available in one save. Some
named places are represented by camps or NPCs inside existing playable regions;
see [the atlas and faction guide](WORLD_DESIGN.md) and [road quests](ROAD_QUESTS.md).
The three destination chapters each include an [optional expedition](WORLD_DESIGN.md#optional-expeditions).

## Player guides

[Adventure](ADVENTURE.md), [characters](CHARACTERS.md), [crafting](CRAFTING.md),
[skills](SKILLS.md), [saving](SAVE_RESUME.md), [music](AUDIO.md) and
[chapter navigation](README.md) describe the current behavior. Historical test
counts and native captures are evidence from development, not fresh verification
or proof of M1, Windows or Linux support.
