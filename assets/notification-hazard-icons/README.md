# TwichUI Notifications & Hazard Alerts Icons v1.0

Nine original Quiet Forged settings-card icons, matching the Quality of Life Icons v1.0 family. Only the nine files in `runtime/` are game assets. Each is a 64×64 uncompressed 32-bit TGA with transparent background and consistent padding.

## Integration
- Map each existing card to its named asset using manifest.json. Use the existing canonical shared icon/media resolver and media directory; do not introduce a separate registry.
- Preserve card behavior and existing configuration data. Do not change live gameplay warning art unless separately approved.
- Use the same setting-card icon dimensions, alignment and disabled treatment as Quality of Life. Preserve aspect ratio; do not add square backplates.
- Only ship assets that are referenced and used. Archive the source sheet, preview, README and manifest outside the distributed addon.
- Capture native screenshots of both pages. Confirm correct icon mapping, texture loading, scale, contrast and legibility. These files passed offline validation; native client validation remains pending.

## Mapping
- Notifications / Zone arrival: `runtime/notification-zone-arrival.tga`
- Notifications / Friend login: `runtime/notification-friend-login.tga`
- Notifications / New training: `runtime/notification-new-training.tga`
- Notifications / Party deaths: `runtime/notification-party-deaths.tga`
- Notifications / All cards: `runtime/notification-all-cards.tga`
- Hazard Alerts / Fire: `runtime/hazard-fire.tga`
- Hazard Alerts / Electricity: `runtime/hazard-electricity.tga`
- Hazard Alerts / Shadow: `runtime/hazard-shadow.tga`
- Hazard Alerts / General hazard: `runtime/hazard-general.tga`
