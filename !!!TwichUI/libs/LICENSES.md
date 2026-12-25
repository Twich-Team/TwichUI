# Bundled libraries

| Library | License | Notes |
|---|---|---|
| LibStub | Public domain | |
| CallbackHandler-1.0 | BSD (Ace3) | |
| AceComm-3.0 | BSD (Ace3) | |
| ChatThrottleLib | Public domain | |
| LibSharedMedia-3.0 | LGPL v2.1 | unmodified |
| LibSerialize | MIT | **patched**: WoW's Lua raises an error on division by zero, so negative-zero detection and NaN creation were rewritten without dividing. Search for "TwichUI patch". |
| LibDeflate | zlib | |
| LibActionButton-1.0 | BSD (3-clause, text in the file header) | unmodified, minor 171, upstream commit `4fd370a`. Used only through `actionbars/Library.lua`; LibButtonGlow, LibKeyBound and Masque are optional to it and not bundled |

LibSerialize is bundled (not pulled in by the packager) because of that patch.
If you update it, re-apply the patch or check that upstream fixed it.
