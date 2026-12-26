# Binding and Spellcraft Settings Kit 1.0

These files retain the supplied asset manifest and deterministic generator. The 19 packaged TGAs are recorded by SHA-256 in the manifest and registered in Design Tokens under `Settings/`. Their source PNGs mirror their installed locations in `assets/originals/`.

To reproduce the kit in a scratch directory, retain its `art/source` layout. Put the supplied generator in `art/source/` and copy the 14 approved TGAs from `!!!TwichUI/media/Spellcraft/Imbuement/` into `art/source/inputs/`. The kit's generator produces its own `art/runtime`, `art/source/png`, and proof output. The shipped library art is static settings artwork and the registered Spellcraft motion recipes use their existing particle files.
