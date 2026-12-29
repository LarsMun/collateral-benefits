# Architectuur

Besloten door Lars op 29 december 2026: een strikte scheiding tussen alle onderdelen, zodat alles herbruikbaar is in nieuwe levels.

## Zes lagen

| Laag | Wat erin zit |
|---|---|
| 6. Levels | Alleen inrichting en keuzes: plattegrond, personeel, ongevallen, opdracht |
| 5. Spelregels en schermen | Ronde, opdracht, dossier, betaling, klembord |
| 4. Ongevallen | Elk ongeval op zichzelf, met zijn puzzel en voorwerpen |
| 3. Mensen en speler | Personeel, getuigen, vechten, gereedschap |
| 2. Wereld | Ruimtes, plekken, meubels, looproutes, camera |
| 1. Basis | Eigenschappen, sabotage, teksten, geluid, effecten |

**Namen:** code onder de levellaag zoekt nooit op een naam uit een level, zoals een kamer of een pad. Een bestand mag namen uit zijn eigen scène gebruiken, en een ongeval mag de onderdelen van zijn eigen meubel bij naam kennen (de stoel zijn `Seat`, de emmer zijn `Mop`). Al het andere vindt het via een groep of een plek die het voorwerp zelf aangeeft.

**De regel:** een onderdeel kent alleen zijn eigen laag en de lagen eronder. Naar boven praten kan alleen via signalen. Binnen laag 4 kennen ongevallen elkaar niet. Binnen laag 3 kennen personeel en speler elkaar alleen via een gedeelde basis, niet rechtstreeks.

Een test bewaakt dit. Een uitzondering moet in de lijst bij die test staan, met de reden. Die lijst mag alleen korter worden.

**De grens:** iets dat maar op één plek wordt gebruikt, maken we niet alvast algemeen.

## Een NPC

Iedereen is dezelfde persoon met vier dingen die los van elkaar staan.

| | Voorbeeld | Verandert tijdens een ronde? |
|---|---|---|
| Rol | bewaker, schoonmaker, klusjesman, chef | nee |
| Persoonlijkheid | roker, prater, paniekzaaier | nee |
| Toestand | rustig, ongerust, geschrokken, in alarm, jagend, vechtend, bewusteloos, dood | ja |
| Wat hij weet | heeft de speler gezien, heeft een lichaam gevonden | ja |

- De toestanden (`Person.State`): rustig (`CALM`); ongerust (`UNEASY`), argwaan boven nul; geschrokken (`FRIGHTENED`), rent na een ongeval naar een schuilplek; in alarm (`ALARMED`), slaat alarm of luistert naar een excuus; jagend (`HUNTING`), een bewaker in dienst; vechtend (`FIGHTING`), een collega die op geweld reageert; bewusteloos (`UNCONSCIOUS`); dood (`DEAD`). Voelt iemand meer tegelijk, dan telt de sterkste.
- Er is precies één toestand per persoon, op één plek. Iedereen mag hem lezen en krijgt een signaal als hij verandert.
- Getuige zijn is geen toestand maar iets wat hij weet: een bewusteloze getuige blijft getuige.
- Een rol is een invulblad, geen code (`people/roles/*.tres`): kleding, werkplek en dagindeling, hoe hij reageert, hoe sterk hij is, en welke persoonlijkheden hij kan hebben. Toegang en bezittingen zijn geen velden: personeel heeft nergens een verbod, en wat iemand bij zich heeft hoort bij zijn dagritme (de gereedschapskist van de klusjesman).
- Elke rol krijgt een persoonlijkheid. De rol geeft de basiskansen in een gevecht, de persoonlijkheid verschuift die. Alleen echt nieuw gedrag wordt gebouwd, en is daarna voor elke rol te gebruiken.
