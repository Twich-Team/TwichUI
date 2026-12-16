# Adventure Center premium pass

Implemented on the existing Adventure Center branch on December 12, 2026. The window brings the nine pages, Dungeon Tracker and Run Summary into the CraftLook material family with original artwork and a shared illustrated navigation rail. The Overview puts current adventures first and labels the next suggested level on upcoming content. It reads dungeon quests by client quest ID when a quest appears under a zone heading.

The Journal, Group Finder, Readiness and Loot Index now carry the selected adventure or item through their normal entry points. Group Finder uses a temporary scope from Journal and Overview and preserves saved filters and existing native actions. Readiness chooses an automatic level-appropriate profile until the character explicitly selects a saved profile. Contextual readiness checks can preview a different adventure. The Loot Index only offers an upgrade verdict when the client can resolve equipment restrictions and the shared gear comparison has enough information.

Run History, Player Journal and the live tracking views distinguish paused, cleared, partial and completed activity. Empty pages explain how to get started, and the party review continues to write only to local Adventure Center records. The replacement Readiness shield uses the existing optional LibDataBroker feed.

## Game reference coverage

- The nine launch dungeons use Blizzard's suggested levels, locations and access notes. These are planning ranges. For example, the level-14 Horde journey now shows Ragefire Chasm, followed by Ruins of Lordaeron and Wailing Caverns. [Blizzard's launch dungeon briefing](https://news.blizzard.com/en-us/article/24301455/explore-the-new-dungeons-of-world-of-warcraft-forever)
- The new Barrow Deeps and Hyjal Summit pages use published raid sizes and entrance areas. The addon retains the Classic raid references for browsing and uses the confirmed Forever raids for live recommendations. [Blizzard's raid briefing](https://worldofwarcraft.blizzard.com/en-us/news/24303009/resumen-de-las-bandas-de-world-of-warcraft-forever-ubicaciones-tama%C3%B1o-de-las-bandas-y-armonizaci%C3%B3n)
- New dungeon Map IDs and encounter names were checked against published client extracts. The new raid entries contain selected officially identified encounters and show recorded kills while their full clear requirements are still unknown. Classic notes, item drops and quests keep their reference labels. Forever-specific map tiles and entrance pins depend on available client data. [Forever client encounter extraction](https://foreverdiff.com/dungeons/), [Forever dungeon Map IDs](https://github.com/fitzforge/polestar/blob/next/docs/RECORDING.md), [71346 raid Map ID extraction](https://wowforeverprogress.com/en/news/raid-haritalari-oyunda-hyjal-summit-barrow-deeps-build-71346), [Blizzard encounter hotfixes](https://us.forums.blizzard.com/en/wow/t/wow-forever-hotfixes-december-11-2026/2403040/)
- Reputation includes 15 additional curated reward references and indicates their beta provenance next to live standing. Verified live loot tables and vendor inventories remain incomplete. [Published Forever beta client extraction](https://wowreputations.com/forever/)

The [artwork inventory and prompts](../assets/adventure-center/README.md) cover the rendered sources and the runtime build. The [capture index](evidence/adventure-center/premium/README.md) lists baseline, fresh and populated comparisons.

## Focused in-game acceptance

1. Open on a leveling character and follow a current adventure from Overview through Journal quests, an item wishlist toggle, Readiness and scoped Group Finder. Return to the previous page and check that saved Group Finder filters still apply.
2. Open the bank with a shortage, compare bags, remembered bank counts and the shopping list, then test the Readiness feed in the owner’s broker display at its normal icon size. Confirm the selected profile and its edits survive relogging.
3. On an actual run, confirm boss, loot, death and quest updates, then reload, leave and re-enter. Verify complete and partial outcomes, the party review, and the same records in History, Player Journal and Progression.
4. At normal and reduced UI scale, check production fonts, text wrapping, native item tooltips and map opening. Verify whisper, invite and native listing behavior from a current listing using the real client.

The simulator uses synthetic character, group, run and inventory data and substitutes installed game fonts for the addon fonts. Live Blizzard listings, secure actions, client reload persistence, current drop tables and map availability still need the owner's game-client checks.
