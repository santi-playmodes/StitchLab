# Què podem aprendre d'Artistic Digitizer, Wilcom EmbroideryStudio i Brother PE-DESIGN

Recerca feta el 13/12/2026 a partir dels manuals en línia.
- [AD] Artistic Digitizer (Janome) v2.5. Base: https://installations.drawstitch.com/Artistic_Digitizer/manuals/v2_5/en/
- [W] Wilcom EmbroideryStudio (e4 a 2025). Base: https://docs.wilcom.com/embroiderystudio/
- [PE] Brother PE-DESIGN 11. Base: http://support.brother.com/g/s/hf/htmldoc/ped/im/ped11/en/PED11_EN/pages/

No hem pogut llegir els PDF complets d'AD (superen els 10 MB); sí la guia ràpida i l'ajuda HTML.
El què costa afegir i per què val la pena és judici nostre, no de les fonts.

## Prioritat 1 — barat i amb molt d'efecte

| Idea | D'on surt | Per què |
|---|---|---|
| **Tipus de teixit** (cotó, lli, texà, punt elàstic, feltre, seda…) que ajusta densitat, compensació d'estirada, base i llargada de punt, i suggereix l'entretela | AD select_fabric_, W properties-9 | Un no expert tria «lli» i ja té valors bons; es pot sobreescriure com ara |
| **Trajectes amagats a la vora** (Wilcom en diu «Trapunto») en emplenats oberts i degradats | W specialty-15, PE BR16_1293518 | Els esvaïments fins al teixit queden més nets: no es veuen fils de recorregut a les zones obertes |
| **Inici i final al centre**, amb marques verda/vermella; recalcular entrades i sortides (tecla J) | W e4 hoops, W connectors-18 | Menys fils llargs i és més fàcil posar el bastidor |
| **Satí amb vores aleatòries per costat** (A, B o tots dos) i «cantonades fetes a mà» | AD satin-fill | Aspecte orgànic, fet a mà |
| **Espaiat fraccional al satí corbat** | W quality-13 | Evita que el costat interior de les corbes s'amuntegui |
| **Contorn de punt recte: l'amplada tria les passades** (simple, doble, triple; satí a partir de 2 mm) | AD outline_running | Més senzill que triar passades |
| **Desplaçament aleatori (0–50 %)** als emplenats decoratius | PE BR16_1293518 | Trenca la regularitat |
| **Emplenat de xarxa (punta)** | AD net_fill | Textura nova, barata d'implementar |
| **Bastidor: la part de fora en vermell**; bastidor automàtic (el més petit que hi càpiga, dels que tens); barra d'estat amb amplada × alçada, punts i angle | AD change_hoop, W hoops-3, AD workspace-tour | Evita errors abans de brodar |
| **Eina de mesurar** (dos clics: llargada i angle) | PE BR04_1895335 | Útil per encaixar al marc |
| **Còpia circular i en graella** | PE ped11 new features | Encaixa amb composicions generatives |

## Prioritat 2 — feina mitjana

| Idea | D'on surt | Per què |
|---|---|---|
| **Panell d'ordre de cosit**: llista de colors i objectes, arrossegar per reordenar, agrupar per color, amagar, «atura abans» (relleu, aplicació) | AD sequence_manager, PE BR04_1827935, W combine-14 | Veure i controlar l'ordre i les parades |
| **Seqüència per objecte**: automàtic, al principi o al final | AD satin-fill / step-fill | Control de capes sense ordre manual |
| **Simulador millor**: velocitat en rpm, saltar per objecte o color, anar a un punt concret, reproduir només la selecció, mode «es mou el bastidor» | AD slow_redraw, PE BR04_1827765, W view-12 | Entendre com cosirà la màquina |
| **Diversos angles en un emplenat**, o **efecte florentí** (una corba guia que doblega les files del tatami o del satí) | W quality-4, W curves-10 | Molt adequat per a l'estil generatiu: punts que flueixen |
| **Emplenat radial** i **emplenat que segueix el contorn combinat amb gir** | W curves-1 | Més textures |
| **Perfils de densitat a mida** (còncau, convex, a mà) per als degradats en capes | W specialty-17 | Afina els degradats de dos fils |
| **Emplenat d'espai / motius**: còpies d'una forma dins d'una altra, escalades i girades a l'atzar | AD space-fill, W motifs-1 | Molt proper a Emily Xie i al collage |
| **Full d'impressió**: plantilla 1:1 amb la graella del bastidor, centre, llista de colors, marca d'inici | AD print_design, PE BR04_1828606 | Col·locar la peça exactament al marc |

## Prioritat 3 — gran

Foto en barres de satí (mono o CMYK), aplicació amb assistent (línia de col·locació, parada, fixació), diversos bastidors per a peces grans, emplenat floral, imprimir i brodar a sobre.

## Usabilitat

- **Mida de la interfície** (text i controls més grans): AD options_view. És el més útil per a gent gran.
- **Pantalla de benvinguda**: nou, obrir, exemples, recents, i bastidor, teixit i fil per defecte (AD, guia ràpida p. 13).
- **Rodeta per canviar valors numèrics**, amb previsualització en directe (AD step-fill).
- **«Auto» amb casella per sobreescriure** a densitat, compensació i base (AD satin-fill). Ja s'assembla al nostre taronja = valor propi.
- **Ajuda en mode cursor «?»** (Shift+F1): cliques qualsevol control i surt l'explicació (AD, guia ràpida).
- **Barra de colors usats** (contorns a dalt, emplenats a sota), amb el color seleccionat ressaltat (AD working-with-colors).
- **Tecles d'una lletra**: alinear (L R T B C), J unir pel més proper, Shift+R simulador (AD, W).
- **Assistents pas a pas** per a tasques concretes (PE BR07_1809016).
