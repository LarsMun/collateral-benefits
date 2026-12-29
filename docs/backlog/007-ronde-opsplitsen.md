# 007 Kantoorronde opsplitsen
Status: klaar om te bouwen
Agent: bouwer, daarna nakijker
Controle: alles
Raakt: office/office_round.gd, office/accidents/, office/furniture/

## Waarom
Nodig voor een tweede level. `office_round.gd` doet nu alles: ongevallen ophangen, plannen, getuigen, alarm, betaling en het einde. Ongevallen en plannen verwijzen bovendien met vaste paden naar meubels.

## Klaar als
- Het opbouwen van de ronde, de afrekening en de stand van de ronde zijn aparte onderdelen.
- Een meubel geeft zelf aan welk ongeval erbij hoort. Er staan geen vaste paden zoals `Floor/Rooms/Kantine/...` meer in de code.
- De speler merkt er niets van.

## Hoort er niet bij
Een tweede level, nieuwe ongevallen.
