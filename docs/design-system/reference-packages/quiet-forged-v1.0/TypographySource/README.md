# Font provenance and processing

Alegreya is by The Alegreya Project Authors (2011); source project https://github.com/huertatipografica/Alegreya. This package includes the Google Fonts repository's original variable TrueType source at https://github.com/google/fonts/blob/main/ofl/alegreya/Alegreya%5Bwght%5D.ttf (Git blob af2b22024311daaa15ec4ab879bd67f790abb9f1) and its exact OFL notice in `Licenses/Alegreya-OFL.txt` (blob 1a25b6d8a7f84147962200321d2ffa75b960b9af). Derivative static instances at weights 500 and 600 were made using FontTools 4.61.1. The instances were labeled internally **Alegreya TwichUI** to distinguish these build outputs from the upstream font. They retain the upstream copyright and license. The supplied OFL notice does not designate a Reserved Font Name.

Source Sans 3 Regular and Semibold are **unmodified** upstream static TTF files from https://github.com/adobe-fonts/source-sans/tree/release/TTF. Adobe reserves the name "Source"; no modification was made. The exact fetched Github blobs:
- SourceSans3-Regular.ttf: see `QA/font-provenance.json` for the fetched hash.
- SourceSans3-Semibold.ttf: 4aff9a3aea9b5f1e746f03ed40e1b293740dc8a2.
The upstream OFL notice is `Licenses/SourceSans3-OFL.txt`, blob 22c601b82f29fc6bb801445098c9f23ffdca4f94.

The fonts are included under their applicable SIL Open Font License 1.1 notices. Maintain those notices beside any distributed game addon copy; do not relicense the fonts or sell the font files on their own. Treat their in-game compatibility as pending until the client loads all four successfully.

Only `Fonts/*.ttf` and associated notices are runtime distribution inputs. Keep the variable source, scripts and validation logs in development reference storage. The source variable font is not a runtime fallback.

For reproducible Alegreya processing in a copy of the extracted package (FontTools 4.61.1):
```sh
fonttools varLib.instancer TypographySource/Alegreya-wght.ttf wght=500 --static --update-name-table --no-recalc-timestamp -o Fonts/Alegreya-Medium.ttf
fonttools varLib.instancer TypographySource/Alegreya-wght.ttf wght=600 --static --no-recalc-timestamp -o Fonts/Alegreya-Semibold.ttf
python3 TypographySource/name-static-instances.py
```
At 600 weight the upstream STAT table lacks a matching name value; the second command deliberately omits `--update-name-table` and the supplied naming script sets explicit, distinct static names for both derivative instances. This is a naming-table limitation, not a native-rendering validation.
