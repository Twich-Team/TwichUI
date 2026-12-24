# Sharing Center — approved interaction model

## Visual language
Quiet Forged: charcoal slate, aged brass fine trim, muted blue selection, cream typography; one obvious action per view, visually consistent padding, compact labels and semantic icons. No invented shadows, borders or arbitrary button variants. Use existing shared shell, table rows, hover/focus, scrollbar, dropdown, search, modal, notification, icon button, progress and text styles. Match approved boards' hierarchy rather than their illustrative type size, heavy borders, icon substitutions or sample names. Do not emulate external software. All layouts scale on 3440x1440 and 1920x1080 with one responsive system. Use fade artwork within cards (already baked into textures), not a hard overlay boundary. Keep text and buttons live and accessible. Art is decorative (no baked labels).

## Entry points / navigation
- First-class Sharing under Profiles in Settings Center (peer destination, not hidden in Profile settings); search and existing commands reach it. A Home shortcut if useful; avoid duplicate clutter.
- Shared brass three-node ShareConfiguration icon at the same relative position in feature headers, builders, profile pages, and context menus. Show only actually supported nonempty scopes. Use tooltip 'Share [scope]'. No dead controls.
- Share Center: two illustrated action cards 'Share my setup' / 'Choose a feature', inbox/activity/saved setups. Show meaningful availability, not long setup instructions. Clicking feature share opens the same canonical flow pre-scoped, without detouring through settings hierarchy. Feature/rule identity and selection should persist when returning.
- Use actual player name and native available portrait or neutral icon. No realm strings unless disambiguation is strictly necessary; don't invent presence for an unknown player. Friends/group/target where legitimately available; typed exact recipient fallback. Explicitly choose Direct by default; group/guild only in advanced settings with explicit audience review. Never use group/guild fallback silently.

## Sending
1. Select a complete eligible UI setup, feature, rule, or layout; name and concise summary. Full setup default includes eligible TwichUI config only; optional eligible third-party profiles, layouts and validated supported integrations, individually indicated with freshness/compatibility. User may opt in to third-party settings; remember deliberate preferences only, never auto-select arbitrary saved tables. Expose detailed content review under Customize, not dozens of initial switches.
2. Choose recipient; display exact recipient identity, known availability, or unknown. Show upload size/estimated time only if credible. Capture export snapshot, validate it, freeze offer manifest and bind recipient/transfer ID.
3. Send invitation. Nothing is applied at destination automatically. Both see invitation state, explicit acceptance or rejection, then transfer status. Closing a window may continue transfer without losing status. Cancel/stop is immediate locally; send best-effort cancellation to peer, invalidate later chunks, and clean up.
4. Show truthful progress/stages; distinguish local send completion, receiver verification/receipt and optional receiver apply. No success based on local bytes alone.

## Receiving
- Quiet incoming invitation (nonintrusive; queue/defer combat notifications if appropriate), sender, scope, name, concise size if known, Review/Decline. Accept download after seeing offered manifest; never download or apply unsolicited payload. Dismiss UI is not consent.
- Receive and verify data; stage in isolated inbox. Show Ready, Needs update, Missing addon, Manual import, Incompatible, Invalid or Already present per part, with detail tooltips and meaningful actions. If no data yet, label offer metadata clearly.
- Full setup: recommended new profile, unique conflict-safe naming and clear current-profile/activation outcome. 'Save as new profile' vs 'Apply to existing profile' must be explicit; if applying existing, identify affected linked characters, account scope, changed fields and require confirmation. No implicit reset/switch. Keep active profile unchanged unless explicitly requested. Never silently overwrite an existing profile.
- Scope-specific imports: choose relevant target; preserve other settings; rule import added disabled by default with conflict rename/replace only via explicit review; keep feature scope and references validated. Missing/incompatible parts excluded until resolved, never silently coerced. Show what will be skipped, what needs reload, and what requires manual work.
- Before apply, verify unchanged target fingerprint, create durable recovery snapshot using existing persistence primitives, validate plan. If any required step fails, no partial silent state; stage transaction safely and rollback where supported. Show explicit pending reload/activation/manual step, not completed if pending. If rollback is imperfect across external APIs, disclose before consent; preserve backup and guide recovery. Verify resulting settings; avoid claiming all succeeded if any did not.
- Clear successful/partial/failed report, Undo or Restore using existing recovery service with reason and affected scope; do not destroy existing named snapshots. Individual users can stop receiving invitations. Ignore spoofed, stale, duplicate or wrong-recipient messages.

## Transfer lifecycle / status language
One canonical coordinator and UI view model for BOTH local roles (sender and receiver). Illustrative states:
```
draft -> validating -> offer pending -> accepted -> transferring
  -> verifying -> received (not applied) -> review pending -> applying
  -> applied | partially applied | pending reload/manual step | failed
offer may be declined, expire or be cancelled; transfer can be interrupted,
retrying, cancelled or terminal failure; apply can be blocked or rolled back.
```
- One correlation ID per offer, explicit scope type + schema/protocol version, normalized recipient and immutable manifest/hash, bounded retries/backoff, timeouts and stale session cleanup.
- Retry transient failure automatically where supported with bounded attempts, honest reason and manual retry/stop. Retry must not duplicate accepted/imported content or reuse stale consent; re-offer as required. Resume only if current validated protocol actually supports missing-chunk resumption. Otherwise clearly say restart. If client disconnect/reload cannot be resumed safely, display interrupted and offer restart. Do not fake persistence or resume.
- Show progress only from measured data; if progress is uncertain use stages/indeterminate. Both users share same status vocabulary; sender receipt and receiver apply are separate. Unattended commit never occurs. Do not send unrelated private data or enable received rules automatically.
- Activity/history is bounded, lightweight, privacy-conscious; separate incoming/outgoing, status, timestamp, inspect/retry/cancel if applicable. Saved setups immutable or explicitly refreshed; inspect contents and capture freshness. No background polling burden or new always-on dependencies.

## Mockup corrections
- All navigation and share buttons use approved ShareConfiguration glyph, not envelope/paper-plane substitutes from render. Use send glyph only for the action, not brand identity.
- No generated character paintings in production; native actual portraits or neutral fallback. No fabricated online status.
- Transfer board: bottom interruption and completion are alternatives, not simultaneous cards in active transfer window. Cancel is secondary/destructive with shared approved treatment, not visually primary gold. Run in background is non-destructive and should be the default safe dismissal action while actively transferring.
- Receiving: the two radio choices pictured do not accurately express profile activation; distinguish save/import target, current profile modification and activation explicitly; do not claim safe recovery if snapshot creation failed. Optional external imports may carry independent limitations.
- Sharing Center card titles need not repeat button text; remove duplicate filler. Show no empty Activity strip if the tab itself suffices; use meaningful empty states. Use one common tab pattern throughout.
- Unified transfer mini-notification/indicator opens the same activity entry; no duplicate legacy flow. Advanced diagnostics as secondary detail only.
