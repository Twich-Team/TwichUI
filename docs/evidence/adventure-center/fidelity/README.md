# Adventure Center design fidelity review

The December 12, 2026 pass follows the six supplied design boards and the previous Codex simulator comparison package. The Windows review folder is `C:\Users\richa\Downloads\TwichUI Adventure Center Fidelity Review`. Open `Start Here.html` for the comparisons, full-size renders, artwork and notes. `Independent Comparison Sheets.zip` contains the annotated sheets for sharing separately.

## Simulator coverage

`SIMLAB_ASSETS=1 bash tools/simlab/run.sh adventure` renders the addon at 1626 × 968, with a 1280 × 800 window subset, including Overview, Journal and Readiness at scale .72. Live dungeon captures include short partial, short completed, long expanded and long compact. Readiness captures cover a new character, an incomplete profile with an older bank reading, a fully stocked profile and a profile with a temporarily unreadable required count. The populated review fixtures include ten listings, five stored runs and multiple reviewed teammates.

The simulator substitutes game fonts for TwichUI’s addon fonts and injects listing, inventory, character and encounter data. Its Blizzard libraries and art come from different client builds and its addon messaging is shimmed. Screenshots establish composition and relative scale. Typography, live map resolution, actual gameplay scale, client action availability, taint and reload persistence require the client. The supplied Journal Map callout is an entrance inset. The dedicated tab displays authentic client tiles where available. The original tracker concept board was unavailable in the supplied files and review archive. The tracker sheets use the previous rendered tracker, the brief and the new simulator variants.

## Live-client acceptance checklist

1. Open Adventure Center on a fresh character and a populated character. Check Overview hero and shortcut text, navigation counts, narrow-window wrapping, empty-state actions and the contextual Back route. Check at the normal addon scale and the smallest UI scale you use.
2. Open Readiness with an incomplete, complete and partly unreadable profile. Compare the ring, percentage and state to the visible checks. Verify suggested and explicitly selected profiles, the editor, bag counts, first bank reading, stale bank wording, withdraw and shopping lists, the native Auction House search and the existing broker shield at the host’s actual icon sizes.
3. Browse a real listing set with enough rows to scroll. Check level fit and known-player and wishlist indicators, the party inspector, Whisper Leader and Recruit Players. Check the context shortcut and restoration of saved browse filters.
4. Enter a short dungeon, defeat several encounters and finish it. Compare the portraits, checks, count and progress bar. Check time, loot gold, deaths, loot and wishlist indicators, the completed tracker beside the automatic Run Summary, then review the recorded party. Enter a longer dungeon to check overflow, compact and expanded layouts, drag and scale settings.
5. Open Journal Bosses, Loot and Map. Check known portraits, fallback names, role guidance, item quality and native tooltips, wishlisting, map floors and entrance directions. Compare Gear Upgrades to catalogue browse and verify local faction standing and location links.
6. Reopen Player Journal and Run History after a client reload. Confirm private ratings, tags and notes, shared history and the state shown for completed, partial, paused and abandoned runs. Review the Run Summary actions and confirm the journal remains private.

No merge, release or owner acceptance is part of this review.
