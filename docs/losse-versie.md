# Losse versie van het spel

Stand op 29 december 2026 (taak 008). Het spel start zonder Godot, op macOS en Windows. Tests, documenten en demoscènes zitten er niet in.

## Maken
`tools/export.sh`, duurt ongeveer 8 seconden. Nodig: de exportsjablonen van Godot 4.8. Elke keer wordt de map `build/` helemaal opnieuw gemaakt; die gaat niet mee in git.

- macOS: `build/macos/Collateral Benefits.app`
- Windows: `build/windows/Collateral Benefits.exe`

Het spel begint in `office/play_office.tscn`.

## Nog te controleren
- [ ] macOS: dubbelklikken en een ronde spelen. Hij is alleen kort zonder scherm gestart, zonder fouten.
- [ ] Windows: starten op een echte Windows-pc. Dat heeft nog niemand gedaan.

## Op een andere Mac openen
De app is niet ondertekend, dus macOS houdt hem de eerste keer tegen. Op oudere versies werkt rechtsklik en dan Open. Vanaf macOS 15: probeer hem te openen, ga naar Systeeminstellingen, Privacy en beveiliging, en kies daar "Open toch".

## Gekozen door de bouwer, nog aan te passen
- Naam bij het systeem: `com.collateralbenefits.game`. Versienummer: 0.1. Allebei in `export_presets.cfg`.
- De Windows-versie heeft geen eigen icoon. Daarvoor is het programma rcedit nodig.
- `open_office_demo`, het stijlvoorbeeld, zit er niet in. Het spel gebruikt die scène niet.
