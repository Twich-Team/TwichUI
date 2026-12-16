# Claude Code adapter

Start with [AGENTS.md](AGENTS.md). Shared policy lives in [docs/engineering-rules.md](docs/engineering-rules.md); feature-specific policy lives in [docs/dev-rules.md](docs/dev-rules.md). There are no additional Claude-specific rules.

Apply the [addon-wide definition of done](docs/testing.md#definition-of-done-for-addon-changes)
to every feature and bug fix. Add regression coverage. Extend TwichUI Test Lab for
new UI functionality. Run `./tests/run.sh development <group>` and the affected
checkpoint. For significant visual changes, use the [native capture and ZIP
workflow](docs/testlab.md#native-visual-sweeps-and-review-zip) and report simulator,
live-client and manual gameplay independently. Use supported Forever addon APIs,
follow Blizzard’s terms and keep testing tools out of production packages.
