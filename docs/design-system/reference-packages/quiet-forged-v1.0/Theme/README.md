# Theme values

`tokens.json` is the machine-readable starting point for this package, not a demand that the live addon parse JSON. Convert/map it into the repository's single authoritative theme registry. Do not leave competing copies of color values in feature modules. Resolve semantic aliases to base or derived palette values and preserve user overrides as a separate layer.

The original ten palette colors and chosen typefaces were agreed in the design discussion. Sizes, spacing, semantic tones, opacity, derived colors, thresholds and motion timings are implementation recommendations for feedback in Design Studio; they are not individually approved final results. The name `twichui-quiet-forged` is an internal proposed ID, not a product-rebranding requirement. Use existing repository naming if more appropriate.

Approved reference hierarchy:
1. Refined Auction House for materials, frame weight and overall restraint.
2. Refined design board for cohesive component/typography language.
3. Refined asset board for modular art families and construction.
4. Reminders reference for settings application and live preview; its brighter gold is deliberately NOT the target.

Do not sample pixels or generated text from mockups as an authority over these tokens. Typography rendered in the design boards is illustrative. Use the actual static font files. Refine provisional values through approved native-client Design Studio feedback and keep the final registry versioned.
