# Adventure Center artwork

The original ImageGen outputs are kept here with their full prompts and generation IDs in [sources.json](sources.json). The runtime conversion is `python3 tools/make_adventure_art.py` from the repository root. It uses Pillow, preserves icon alpha, crops scenes to fixed texture ratios and packs WoW-compatible TGA files under `!!!TwichUI/media/adventure/`. The original Group Finder paintings are still used for the numbered legacy banner set.

| Source | Runtime use |
|---|---|
| `readiness-source.png` | Rendered check-mark shield for the 64 px LibDataBroker texture and the Readiness navigation, shortcuts and headers |
| `emblems-source.png` | Wayfinder crest, group, open journal, chest, hourglass, traveler, milestone, pennant and quest scroll in 128 px and 32 px textures |
| `readiness-bezel-source.png` | Transparent painted 256 px readiness bezel. The neutral 256 px track and 512 px fill atlas are generated from geometry and tinted at runtime according to the live result. |
| `defeat-mark-source.png` | Transparent green 64 px encounter-clear seal. The tracker displays it at 29 UI units over defeated portraits. |
| `wishlist-source.png` | Wishlist and private rating star with bright and muted runtime states |
| `welcome-source.png`, `support-scenes-source.png` | Welcome scenery, Player Journal illustration, navigation landscape and Onyxia's Lair |
| `portrait-archetypes-source.png` | Archived Tauren Druid and Human Paladin artwork from the earlier design pass |
| `dungeon-scenes-source.png`, `campaign-scenes-source.png`, `more-dungeons-source.png` | Dungeon artwork and the first-run camp |
| `raids-source.png`, `forever-journeys-source.png`, `forever-endgame-source.png` | Additional dungeon and raid banners and selected square thumbnails |
| `ragefire-landscape-source.png`, `gnomeregan-landscape-source.png`, `uldaman-landscape-source.png`, `waygate-landscape-source.png` | Dedicated landscapes and the shared Waygate scene. Each 1774 × 887 master yields a 1024 × 512 runtime banner. |
| `faction-scenes-source.png` | Hydraxian Waterlords, Argent Dawn, Thorium Brotherhood and Cenarion Circle |
| `bosses-source.png`, `blackrock-bosses-source.png` | Illustrated encounter portraits for Ragefire Chasm and selected Blackrock Depths bosses |

The paintings are illustrative. Journal maps and item tooltips use native client data. Adventure Center's 64 × 64 dungeon and raid thumbnails are separate textures with a shared TwichUI runtime border. The shell, tables and buttons use CraftLook. `.pkgmeta` excludes these sources and this documentation from the addon package.

## Portraits

The player's portrait uses the client's current character appearance within a TwichUI frame. When the client portrait is unavailable, the frame displays the class badge. The archived archetypes are outside the runtime conversion.

Adventure Center uses approved illustrations for four Ragefire Chasm and four Blackrock Depths encounters. For other encounters it queries the native Journal display. It can use an identity-checked native model from a pinned, licensed Forever reference snapshot when the Journal does not provide a display. Encounters without a confirmed model use a neutral journal emblem with the encounter name. [Portrait data generator](../../tools/adventure_portraits.py) · [Efficient Games attribution](../../licenses/EfficientGames-Forever.txt)

## Dungeon and raid banner inventory

The current playable catalog has 32 instances. `UI.BannerPath` selects the following artwork. The generator writes uncompressed 24-bit RGB TGA textures. Journal crops to its frame's proportions. At a wider Journal size, a 512 px banner can look softer than the dedicated 1024 px banners. The native 10:45 retest shows this difference between Hall of Thanes and Ragefire Chasm.

| Runtime texture | Playable coverage | Source |
|---|---|---|
| Dedicated 1024 × 512 | Ragefire Chasm, Gnomeregan, Uldaman, Razorfen Kraul, Razorfen Downs, Maraudon, Sunken Temple, both Blackrock Spire wings, Dire Maul, Stratholme, City of Dalaran, Blackmaw Hold, The Barrow Deeps | Dedicated ImageGen masters with matching 2:1 runtime crops |
| Dedicated 512 × 256 | Deadmines, Wailing Caverns, Shadowfang Keep, Blackfathom Deeps, Stormwind Stockade, Scarlet Monastery, Zul'Farrak, Blackrock Depths, Scholomance, Onyxia's Lair, The Drowned City, Hyjal Summit, Alcaz Prison, Ruins of Lordaeron, The Shaper's Terrace, Krol'dok Stronghold, The Hall of Thanes | Individual landscape scenes cropped from sheets |
| Preserved Wetlands banner | Excavation Site: Wetlands | Existing 512 × 256 instance painting, selected directly in V2 |

Archived journal entries can still use their existing scene banners. Review the 512 px tier at the largest supported Journal size before replacing approved artwork. Add an individual landscape master to `LANDSCAPES` when a banner needs more definition or an instance currently uses Waygate.

V2 adds original full-bleed artwork for Raid Gear, Potential Upgrades and the Progression header. The curated Timbermaw, Brood of Nozdormu, Zandalar, Watchers, Guardians of Hyjal and Barkskin views have separate faction scenes. The two Loot Index cards render at 512 × 256, Progression at 1024 × 256, and the faction art at 1024 × 512. Reproducible inputs and the built-in ImageGen prompt records are in [sources.json](sources.json).
