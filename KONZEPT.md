# Konzept: The Brutal Life of the King's Gladiator v0.1

> Nordstern (Gesamtvision): `docs/VISION.md` · Kritik und Begründungen: `docs/REVIEW_2026-12-01.md` · Bild-Prompts: `docs/BILD-PROMPTS.md` · Story-Entwurf: `docs/STORY.md`
> (F) = festgelegt · (T) = Startwert, wird im Playtest getunt · (S) = Vorschlag von Claude, gilt bis Fabi entscheidet (siehe §12)
>
> **Feature-Freeze v0.1 (F):** Keine neuen Systeme mehr in v0.1. Neue Gegner, Karten oder Menüs nur, wenn sie bestehende Systeme nutzen oder anzeigen. Neue Ideen → `PARKPLATZ.md`, Prüfung nach dem Playtest.
>
> **Tuning-Regel (F):** Ist die Heilung zu schwach im Verhältnis zum Gegnerschaden, wird die **Heilung gebufft, nicht die Gegner generft**.

## 1. Ziel und Hypothese (inkl. Erfolgskriterien für den Playtest)

**Hypothese:** Ein übermächtiger Gladiator zerlegt aus der **Ego-Perspektive** mit einem Zweihandschwert Horden in einer einzigen Arena. Er ist so groß, dass er über die Köpfe der Menge blickt. Die Gegner sind zerbrechlich, aber tödlich: Wer unbedacht in die Menge rennt, stirbt. Er pariert und kontert, statt auszuweichen. Das Spiel belohnt zwei entgegengesetzte Wege:
- **Leiden:** Erlittene Treffer füllen seine **Frustration**. Ist die Leiste voll, bricht automatisch der Berserker aus, und durch Kills holt er sich einen Teil seines Lebens zurück.
- **Perfektion:** Paraden, Konter und saubere Kills ohne Treffer begeistern das **Publikum**, das ihm Essen und Trinken als Buffs zuwirft.

Jeder Tod hinterlässt eine **Narbe**, die gegen genau diesen Feind härter macht, und der **Hass** auf den König wächst. Das macht über mehrere Runs à ~10 Minuten Spaß.

v0.1 ist ein **Graukasten-Prototyp** (Grundformen, keine Grafik). Er beantwortet nur: Macht der Kern-Kampf Spaß?

**Erfolgskriterien (3–5 Tester, je 3 Runs):**
| Kriterium | Ziel |
|---|---|
| Startet freiwillig einen 4. Run | ≥ 3 von 5 |
| Mittlere Run-Dauer | 8–14 min |
| "Ich habe mich übermächtig gefühlt" (1–5) | Ø ≥ 4 |
| "Mein Tod war fair" (ja/nein) | ≥ 70 % ja. **Wichtigster Messwert für die Ego-Perspektive** |
| "Ich wurde von hinten getroffen, ohne es kommen zu sehen" (ja/nein) | ≤ 30 % ja |
| Übelkeit / Kopfschmerzen beim Spielen | kein Tester |
| Jeder Angriff (Tap, Cleave, Stoß, Konter) wird genutzt | jeder ≥ 10 % aller Kills |
| Erfolgreiche Paraden | Median ≥ 1 pro Minute |
| Speer-Anstürme pariert oder ausgewichen (nicht getroffen) | ≥ 50 % ab dem 2. Run |
| Berserker ausgelöst | Median ≥ 3 pro Run |
| Publikums-Geschenk erhalten | bei ≥ 3 von 5 Testern mind. 1× pro Run (selten, aber erreichbar) |
| Bildrate bei 60 Gegnern | ≥ 60 FPS auf Mittelklasse-PC |

## 2. Nicht in v0.1 (ausdrücklich NICHT bauen)

- ~~Kettenmesser (zweite Waffe) und Waffenwahl beim Run-Start → v0.2~~ **Vorgezogen (Fabi 2026-12-08, §12 #24):** Auf dem Experiment-Zweig gibt es die Waffenwahl vor jedem Run mit Zweihandschwert, Rundschild und Kettenmesser (§3).
- Eigene Sprungtaste (die Schockwelle kommt über das Upgrade "Sprungschlag", siehe §3)
- Zwischensequenzen, Story-Texte, Berater; der König als Figur in der Loge → v0.2
- Bosse 2–5 und deren Tore (nur Boss "Der Riese")
- Arena-Veränderung pro Akt, Wetter
- Publikum als 3D-Modell (in v0.1 nur Geräusche, Gunst-Leiste und geworfene Geschenke)
- **Heilung außerhalb des Berserkers** (F: der Berserker ist die einzige Heilquelle)
- Freischaltungen über Hass-Meilensteine (→ fertiges Spiel, siehe Parkplatz)
- Andere Kameras (Third-Person und Draufsicht verworfen, siehe `ENTSCHEIDUNGEN.md`). **Ausnahme (2026-12-30):** Third-Person als Test-Option per V (Z-010)
- Echte Grafik, Animationen, Musik (nur Platzhalter-Sounds)
- Gore, Zerstückelung, Ragdolls
- Gamepad, Steam-Anbindung, Achievements, Einstellungsmenü (außer Lautstärke, Sichtfeld, Mausempfindlichkeit)
- Seltenheitsstufe "Schwüre" im Upgrade-Pool
- Online-Analytics

## 3. Kernschleife und Regeln (mit Zahlen)

**Schleife:** Run starten → Wellen aus Toren überleben (Parade, Konter, Fähigkeiten) → Treffer füllen Frustration → Berserker bricht aus und holt Leben zurück · Perfektes Spiel füllt Gunst → Publikum wirft Buffs → XP-Kugeln → Level-up mit 3 Karten → Riese besiegen oder sterben → Narbe + Hass steigt → neuer Run.

### Grundprinzip Gegner (F)
- **Zerbrechlich, aber tödlich:** Wer unbedacht in die Menge rennt und nur draufschlägt, überlebt keine 5 Sekunden.
- Gefahr kommt über **hohen Schaden und Masse**, nicht über viel HP. Gegner sterben in 2–3 Treffern.
- **Am Anfang nicht mit einem Treffer tot (F, Fabi 2026-12-02):** Kein einzelner Angriff tötet einen Rekruten, erst Kombos. Ausnahmen: der Konter, und ein voll aufgeladener Stoß tötet einen Magier. Später im Run wächst der Schaden so, dass Kombos kürzer werden (siehe PARKPLATZ "Balance-Idee").
  - **Experiment 2026-12-03 (Zweig `experiment/rage-balance`): früh noch zäher.** Fabi: „Am Anfang 5 Cleaves für einen normalen Soldaten.“ Rekrut 100 HP = 5 Taps oder 5 volle Cleaves (der volle Cleave macht so viel wie ein Tap, trifft aber alle im Bogen). Der Konter tötet weiterhin. Erst mit mehr Schaden im Lauf des Runs (Test-Phasen Mid/Late, später Level-ups) tötet ein voller Cleave. Grund: Kiten und Cleave-Spammen war von Anfang an zu stark und nach 5 Minuten langweilig.
- **Größe spürbar machen (F):** Gegner blicken zum Spieler hoch, ihre Schläge zielen auf Brust- und Bauchhöhe, getroffene Gegner fliegen sichtbar nach hinten weg.
- **Angriff (T, gebaut in M3):** Ein Rekrut holt 0,5 s sichtbar aus (Waffe hoch), die letzten 0,3 s blitzt er golden, dann schlägt er zu (1 s Takt). **Experiment 2026-12-03 (Fabi: „sie sammeln sich erst und greifen zu spät an“):** Er holt schon aus, während er die letzten Schritte heranläuft (bis 1 m vor dem Körperkontakt statt 0,2 m), trifft bis 0,9 m Abstand, holt 0,45 s aus und schlägt im 0,8-s-Takt. Rekruten bremsen erst 0,4 m vor dem Spieler ab statt 1 m. Wer beim Zuschlagen außer Reichweite ist (zurückgewichen oder vom Cleave weggestoßen), wird nicht getroffen. Eigene Treffer unterbrechen das Ausholen **nicht**: Wer nur draufschlägt, wird trotzdem getroffen.
- **Salve oder Lücke (Experiment 2026-12-03):** Zwei Gegner-Schläge kommen entweder im selben Moment an (eine Parade wehrt alle ab, Horden-Regel) oder mindestens 0,4 s auseinander (Zeit für die nächste Parade). Wer sonst dazwischen träfe, holt etwas länger aus. Grund (Fabi): „Ich pariere einen und werde vom nächsten getroffen.“
- **Angriffs-Token (F):** Höchstens 4 Gegner (Experiment: in allen Phasen 4) greifen gleichzeitig im Nahkampf an, die anderen kreisen und drängen nach. Ein freies Token bekommt, wer am längsten wartet. Gegner außerhalb des Sichtfelds holen 0,3 s länger aus. Grund: In der Ego-Perspektive sieht man nicht, was hinter einem ist. Ohne diese Regel stirbt man an Treffern, die man nie sehen konnte. Rechnung: 4 Rekruten × 8 Schaden/s = 32 Schaden/s, man ist also nach ca. 3 s tot. Das Grundprinzip bleibt erfüllt.

### Arena (F)
- Ovale, geschlossene Fläche, ca. 60 × 40 m, flacher Boden, 2–4 Säulen als Hindernisse (T).
- 4 normale Tore an den Rändern + 1 großes Riesentor.
- Kein Pathfinding: Gegner laufen per Steering + Separation direkt zum Spieler.

### Spieler (T)
| Wert | Start |
|---|---|
| HP | 100 |
| Laufgeschwindigkeit | 6,0 m/s vorwärts/seitwärts, 80 % rückwärts (F) |
| Größe | 1,3× Gegnergröße, Augenhöhe 2,2 m. Gegner-Köpfe auf ca. 1,7 m → man blickt über die Menge auf Magier in der hinteren Reihe |

### Abklingzeiten statt Ausdauer (Experiment 2026-12-09, Fabi: „mach das“)
- **Fabi 2026-12-09, vierte Runde:** Man hat nur noch die aufgeladenen Angriffe benutzt, darum sind **Tap, Aufladen und Ausdauer raus**. Jede Waffe hat zwei Angriffe und eine Ulti. Ziel: das Gefühl von Stärke wie bei Vampire Survivors (LMB ohne Abklingzeit, „OP werden ist gewollt“), schwer wird es über die Masse (§3 Wellen).
- **LMB = Hauptangriff:** geht beim Klicken sofort los, mit voller Kraft. **LMB halten = Dauerangriff** (ein Schlag nach dem anderen). Keine Abklingzeit, nur die Dauer des Schlags bremst. Klicks während eines Schlags werden gemerkt.
- **RMB = Bewegungs-Fähigkeit mit Abklingzeit** (Schwert 2,5 s, Schild 3 s, Kettenmesser 2 s). Ein Klick bis 0,4 s vor dem Ende der Abklingzeit wird gemerkt und geht los, sobald sie um ist. Jede Waffe hat eine Karte, die die Abklingzeit pro Stufe um 20 % kürzt: **voll ausgebaut (5 Stufen) = keine Abklingzeit** (wie ein Ausweichen).
- **Q = Ulti** mit 30 s Abklingzeit, zwei Phasen, die ganze Zeit (Schild: Phase 1) unverwundbar. Am Run-Start bereit.
- Rage: Rechtsklick sofort bereit, alle Abklingzeiten laufen doppelt so schnell. Fluch Erschöpfung: Abklingzeiten laufen nur ×0,4. Geschenk Wein: Abklingzeiten ×2. Karte „Cooldown“ (alle Waffen): −8 % auf RMB und Ulti pro Stufe.
- Parade und Konter kosten wie vorher nichts. Nach einer Fehlparade werden Klicks aus der Erholung nicht nachgeholt.
- **Anzeige:** Bogen rechts am Fadenkreuz füllt sich, solange der Rechtsklick abklingt, und blinkt, wenn er wieder bereit ist. Unten links statt der Ausdauer-Leiste die Ulti-Leiste: grau mit Sekunden, bereit = gold mit „Q  Name“. Der Bogen links am Fadenkreuz blinkt, wenn die Ulti bereit wird.
- ~~Alte Regel (bis zur dritten Runde 2026-12-09):~~ Ausdauer max. 100, 8/s, Tap und Parade kostenlos, alles andere kostet Ausdauer, keine Abklingzeiten (Fabi 2026-12-02).

### Zweihandschwert (F Bewegungsset, T Zahlen) – Fläche
| Aktion | Eingabe | Werte (Stand vierte Runde, 2026-12-09) |
|---|---|---|
| Cleave | LMB | 20 Schaden an alle im Bogen 150° vorne bis 4 m (5 Cleaves pro Rekrut), 0,55 s pro Schlag, 1,5 m Rückstoß. Halten = Dauer-Cleave. Der Frontschild des Schildträgers halbiert ihn von vorne |
| Stoß-Dash | RMB | 7 m in Blickrichtung (28 m/s), **läuft durch die Menge**: jeder Gegner auf der Bahn bekommt 35 Schaden und wird zur Seite geschoben (Fabi 2026-12-09, vierte Runde: „wenn man durch eine Gegnermenge durchdasht, bekommen alle Damage“, vorher die Karte Piercing Thrust). Tötet einen Magier (30 HP). 2,5 s Abklingzeit. Keine Unverwundbarkeit |
| Klingensturm (Ulti) | Q | Phase 1: 2,5 s wirbeln, alle 0,25 s bekommt jeder im Umkreis 3,5 m 12 Schaden. Phase 2: Abschluss-Schlag auf den Boden, 50 Schaden im Umkreis 6 m, 3 m Rückstoß. Unverwundbar. 30 s Abklingzeit |
| ~~Bis zur dritten Runde~~ | | ~~Tap (LMB kurz, 20 Schaden, Einzelziel), aufgeladener Cleave (LMB halten, 12 → 20), Stoß-Dash aufladbar (2,5 → 7 m, hielt am ersten Gegner an), alles mit Ausdauer~~ |

### Waffenwahl (Experiment 2026-12-08, Fabi: „Jetzt bauen“, §12 #24)
- Vor jedem Run (Spielstart, Neustart nach dem Tod, neue Test-Phase) wählt man eine von drei Waffen: **Zweihandschwert** (Fläche), **Rundschild** (Kontrolle und Masse) oder **Kettenmesser** (mehrere Einzelziele und Bewegung). Das Spiel pausiert. Wahl per Klick oder Taste 1/2/3, Enter nimmt die zuletzt gewählte Waffe. 0,3 s Sperre nach dem Öffnen.
- Für alle Waffen gleich (seit der vierten Runde (2026-12-09)): LMB sofort und ohne Abklingzeit, RMB mit Abklingzeit, Q = Ulti, Parade und Konter-Stich, Rage.
- Die Level-up-Karten passen zur Waffe (`waffe_tag` in `data/upgrades.csv`): Werte- und Rage-Karten gibt es immer, Fähigkeits-Karten nur für die Waffe in der Hand.
- Fliegt die Waffe gerade (Schildwurf, Messerwurf), sind die Hände leer: kein Angriff und keine Parade, bis sie zurück ist. Klicks in dieser Zeit werden gemerkt.

### Rundschild (Experiment 2026-12-08, umgebaut 2026-12-09 (vierte Runde), T Zahlen, §12 #9) – Kontrolle und Masse
| Aktion | Eingabe | Werte (Stand vierte Runde, 2026-12-09) |
|---|---|---|
| Schildwurf | LMB | Fliegt sofort (Fabi 2026-12-09, vierte Runde: schneller fliegen, schneller zurück, dafür weniger Schaden): geradeaus bis 12 m mit 40 m/s, zurück mit 45 m/s zum Spieler, **egal wo er inzwischen steht** (Hin und zurück unter 1 s). Jeder Gegner auf dem Hin- und auf dem Rückweg bekommt je 12 Schaden. Halten = ein Wurf nach dem anderen. Geht durch den Frontschild |
| Schildansturm | RMB | Dash 10 m (24 m/s), **hält nicht an**. Jeder Gegner auf dem Weg wird zur Seite geschoben, bekommt 12 Schaden und ist 1,5 s betäubt. 3 s Abklingzeit. Keine Unverwundbarkeit |
| Schildbeben (Ulti) | Q | Phase 1: Schild auf den Boden (0,3 s, unverwundbar): jeder im Umkreis 7 m bekommt 25 Schaden, 1 m Rückstoß und ist 2,5 s betäubt. Phase 2: Der Schild fliegt von selbst von Betäubtem zu Betäubtem (die 8 nächsten, 50 m/s, je 35 Schaden), dann zurück. 30 s Abklingzeit |
| Parade | Leertaste | Parierfenster ×1,4 (0,35 statt 0,25 s), sonst wie beim Schwert |
| ~~Bis zur dritten Runde~~ | | ~~Schildschlag (Tap, 16), Schildwurf aufladbar (14 → 24, 20 m/s), Ansturm aufladbar (4 → 10 m), Ausdauer~~ |

### Kettenmesser (Experiment 2026-12-08, umgebaut 2026-12-09 und vierte Runde, T Zahlen, §12 #3) – mehrere Einzelziele
> **Seit 2026-12-28 aus dem Spiel, ersetzt durch den Kriegshammer** (siehe „Nach dem ersten Playtest“). Dieser Abschnitt und alle Messer-Karten sind nur noch zum Nachlesen da.

| Aktion | Eingabe | Werte (Stand vierte Runde, 2026-12-09) |
|---|---|---|
| Messerwurf | LMB | Fliegt sofort geradeaus (16 m, 90 m/s) und durchbohrt **alle Gegner auf der Linie** (je 30 Schaden), die Kette holt es zurück (120 m/s). Halten = ein Wurf nach dem anderen. Der Frontschild des Schildträgers halbiert ihn von vorne |
| Kettenzug | RMB | **Fast ein Teleport** (Fabi 2026-12-09, vierte Runde: „wirklich fast instant“): Ziel = Gegner am nächsten am Fadenkreuz (bis 12 m, ±7°). Der Haken fliegt 400 m/s, die Kette zieht den Gladiator mit 140 m/s heran (9 m in unter 0,2 s). Gegner auf dem Weg: 12 Schaden. Ziel: 70 Schaden (tötet Magier und Speerkämpfer, mit Karte Chain Damage auch Rekruten). 2 s Abklingzeit, **stirbt das Ziel, ist der Kettenzug sofort wieder bereit**. Kein Ziel = Fehlwurf, nur 0,5 s Abklingzeit |
| Todesreigen (Ulti) | Q | Phase 1 (0,25 s): Die 6 Gegner am nächsten am Fadenkreuz (bis 25 m, Bogen 120°) werden markiert und bleiben 3 s betäubt stehen. Phase 2: Die Kette zieht den Gladiator von Ziel zu Ziel (nächstes zuerst), jedes bekommt 120 Schaden. Unverwundbar. Geht nur mit mindestens einem Gegner vorne. 30 s Abklingzeit |
| ~~Bis zur dritten Runde~~ | | ~~Schnellwurf (Tap, 14, erster Gegner), schwerer Wurf aufladbar (30 → 75), Kettenzug aufladbar (25 → 70, Kill gibt Ausdauer zurück)~~ |

**Fabi 2026-12-09 (dritte Runde):** Das Messer fühlte sich am schwächsten an, gegen große Wellen fehlte es. Es bleibt Einzelziel-Schaden, soll aber die schwachen Gegner mit einem Treffer herausnehmen: Magier (30 HP) und Speerkämpfer (50 HP) sterben an einem Kettenzug, mit einer Karte Chain Pull Damage auch Rekruten (100 HP). Die grüne HP-Leiste zeigt das (auch ohne Vortreffer).

### Parade und Konter (F Regeln, T Zahlen)
> **Zahlen und Konter seit 2026-12-28 neu**, siehe „Nach dem ersten Playtest“.

- **Leertaste.** Parierfenster 0,25 s, gilt für den 180°-Bogen in Blickrichtung. Bewusst breiter als das Sichtfeld (95°): Angriffe aus dem Augenwinkel sind parierbar.
- **Horden-Regel (F):** Im Fenster werden **alle** Nahkampftreffer von vorne pariert, nicht nur einer.
- Fehlparade (nichts getroffen): 0,4 s Erholung, kein Angriff möglich, 50 % Laufgeschwindigkeit. Kein Cooldown, keine Ausdauer.
- Erfolg: Angreifer 1,0 s betäubt und 1 m zurückgestoßen, Hitstop 0,08 s, **Frustration +5 %** (F), Konterfenster 0,8 s. **Experiment 2026-12-03:** Er taumelt nur 0,3 m zurück (bleibt vorne stehen, damit die Menge nicht dazwischen läuft), statt Frustration +5 % verkürzt jede Parade das Rage-Abklingen um 3 s.
- **Konterschlag:** LMB im Konterfenster = 96 Schaden (4× Tap) auf das nächste betäubte Ziel vorne (bis 3 m). **Experiment 2026-12-03 (Fabi): Konter-Stich.** Ein Stich (eigene Animation) mit kurzem Ausfallschritt zum Betäubten (höchstens 1,2 m, nie in ihn hinein), bis 2,5 m Reichweite, 100 Schaden (tötet in der frühen Phase). Während des ganzen Konters (0,4 s) ist der Gladiator unverwundbar. Ignoriert den Schild des Schildträgers. Ein Konter pro Parade. Das Konterfenster zeigt ein goldener Ring am Fadenkreuz, der abläuft.
- Parieren geht auch aus dem Aufladen heraus (bricht es ab) und direkt nach dem Treffer eines eigenen Schlags. Nach einer erfolgreichen Parade ist man sofort bereit für den Konter, das Parierfenster läuft trotzdem zu Ende (Horden-Regel).
- **Lesbarkeit:** Parierbare Angriffe (alle Waffenschläge) blitzen 0,3 s vorher **golden**. Nicht parierbar und **rot** markiert: Magier-Geschosse, Stampfer und Steinwurf des Riesen.
- **Warnung außerhalb des Sichtfelds (F, Pflicht in Ego-Perspektive):** Holt ein Gegner außerhalb des Sichtfelds zum Angriff aus, erscheint am Bildrand ein goldener bzw. roter Pfeil in seiner Richtung, dazu ein Richtungston (3D-Audio). Nach einem Treffer zeigt ein roter Bogen am Bildrand, woher er kam.

### Rage-Modus (Experiment 2026-12-03, Zweig `experiment/rage-balance`, Fabis Idee)
> **Seit 2026-12-28 geht Rage immer, ohne die Grenze bei 20 % Leben**, siehe „Nach dem ersten Playtest“.

Ersetzt auf diesem Zweig Frustration, Berserker, Kill-Heal und Heil-Reserve (die drei Abschnitte darunter). Übernimmt Fabi das Experiment, werden sie gestrichen. Ziel: das „Hauptcharakter“-Gefühl, sich durch die Menge zu schlachten und dabei Schaden und Heilung auszubalancieren.
- **Auslöser (Fabi 2026-12-08): Taste E.** Geht nur, solange das Leben bei **20 %** (T) oder darunter liegt und Rage bereit ist. Dann steht pulsierend in der Bildmitte „Press E to unleash RAGE“, die Rage-Leiste zeigt „RAGE! Press E“. Von selbst bricht Rage nicht mehr aus (bis 2026-12-08 zündete der Treffer unter 20 %). Ein tödlicher Treffer rettet nicht.
- **Rage (8 s, T):** Beim Ausbruch ein Schrei: Gegner im Umkreis von 4 m fliegen 3 m weg und sind 0,6 s betäubt. Ausdauer sofort voll und lädt 2,5× so schnell (seit der vierten Runde (2026-12-09): Rechtsklick sofort bereit, alle Abklingzeiten laufen doppelt so schnell). Schläge 30 % schneller, 15 % schneller laufen. Roter Bildrand mit Herzschlag-Pulsieren.
- **Lebensraub (einzige Heilung im Spiel):** Jeder Treffer im Rage heilt einen Anteil des verursachten Schadens: Tap 40 % · Stoß 40 % · Konter 50 % · Cleave 15 % pro getroffenem Gegner. Seit der vierten Runde (2026-12-09): Cleave 15 %, Stoß 30 %, Konter 50 %, Klingensturm 15 %, Schild (Wurf, Ansturm, Beben) 15 %, Messerwurf und Kettenzug 40 %, Todesreigen 30 %, jeweils pro getroffenem Gegner. Überschüssiger Schaden an einem fast toten Gegner zählt nicht. **Pro Treffer statt pro Kill**, weil frühe Gegner 5 Treffer brauchen: Man sieht die HP mit jedem Schlag steigen, und es funktioniert auch gegen Bosse. Über einen ganzen Gegner gerechnet heilt es gleich viel wie die alte Kill-Heal-Tabelle.
- **Abklingen (25 s, T):** Danach keine Rage und keine Heilung. Fällt man jetzt unter 20 %, rettet nichts: zurückziehen, während Magier und Bogenschützen weiter schießen. Die HP-Leiste pulsiert dann als Warnung. **Jede gelungene Parade verkürzt das Abklingen um 3 s** (Grund zum Parieren).
- Danach wieder bereit: Liegt das Leben unter 20 %, geht E sofort wieder. Die Schleife „bis zur Schwelle kämpfen, Rage, wiederholen“ ist gewollt (Fabi 2026-12-08: Sie hat Risiko, weil jeder Fehler im Abklingen tödlich sein kann).
- **Rage-Karten (Fabi 2026-12-08, §3 Level-up):** Dauer +1,5 s, Abklingen −3 s (nie unter 5 s), Stärke +20 % Schaden im Rage. Die 20-%-Schwelle verschieben gibt es nicht (Fabi: „Quatsch“).
- **Anti-Exploit:** Statt der Heil-Reserve begrenzt das Abklingen, wie oft man heilen kann. Absichtlich auf 20 % fallen ist riskant, weil der nächste Fehler im Abklingen tödlich sein kann.
- Gilt für alle Waffen (Tempo, Laden, Lebensraub), Narben bleiben die Meta-Progression.
- HUD: Rage-Leiste über der HP-Leiste (bereit = dunkelrot „RAGE ready at 20% HP“, auslösbar „RAGE! Press E“, aktiv = leuchtend rot und läuft ab, Abklingen = grau mit Sekunden). In der HP-Leiste ein Strich an der 20-%-Schwelle.

### Test-Spielphasen (Experiment 2026-12-03, nur zum Testen)
Knöpfe **Early / Mid / Late** im Pausenmenü. Ein Klick startet einen neuen Run bei der ersten Welle der Phase (Welle 1, 4 oder 7). Jedes Spiel beginnt in Early.
**Seit Fabi 2026-12-08:** Die Phase macht den Spieler nicht mehr stärker (bis dahin Spieler-Schaden ×1 / ×2,5 / ×5). Stärker wird man nur über die Karten der einzelnen Fähigkeiten. Damit Mid und Late trotzdem testbar sind, startet der Run mit so vielen Kartenwahlen, wie man bis dahin ungefähr gehabt hätte. Den Gegner-Schaden regelt die Welle (§3 Wellen), nicht mehr die Phase.
| Phase | Kartenwahlen beim Start | Gegner gleichzeitig (nur alter Strom) | Magier (alter Strom) | Angreifer gleichzeitig |
|---|---|---|---|---|
| Early | 0 | 8 | 1 | 4 |
| Mid | 5 | 30 | bis 3 | 4 |
| Late | 10 | 60 | bis 6 | 4 |

### Frustration (Leiste im Run) und Berserker (F Regeln, T Zahlen)
- Leiste 0–100 %, startet jeden Run bei 0.
- Füllt sich durch **erlittene Treffer**: +1,5 % pro 1 % Max-HP verloren (voll nach 67 % Max-HP Schaden, über Heilungen hinweg summiert).
- Füllt sich durch **erfolgreiche Paraden**: +5 % pro Parade.
- **Bei 100 % bricht der Berserker automatisch aus.** Fällt das auf ein Level-up, startet er direkt nach der Kartenwahl. Während des Berserkers füllt sich die Leiste nicht.
- Berserker: 6 s, +25 % Schaden, +25 % Angriffstempo, +15 % Laufgeschwindigkeit, Ausdauer beim Start voll, roter Bildrand.

### Kill-Heal (F)
- **Der Berserker ist die einzige Heilquelle im Spiel.** Heilung pro Kill = Heilfaktor × Max-HP des getöteten Gegners.
- Heilfaktor je Angriff (T): Tap 40 % · Konter 60 % · Stoß 40 % · Cleave 15 % pro Gegner. Einzelziel heilt mehr pro Kill, Fläche weniger. **In M5 neu tunen:** Rekruten haben seit 2026-12-02 70 statt 20 HP, die Heilung pro Kill wäre sonst 3,5× so hoch. Die Heil-Reserve deckelt sie aber ohnehin.
- **Heil-Reserve (Anti-Exploit):** Im Berserker kann man höchstens **70 %** (T) des Schadens zurückholen, der seit dem letzten Berserker erlitten wurde. Anzeige: dunkelroter, "zurückholbarer" Abschnitt in der HP-Leiste (Vorbild: Rally-System aus Bloodborne). Solange der Wert unter 100 % liegt, ist absichtlich Schaden nehmen immer ein Netto-Verlust.
- Rechnung: Pro Frustration-Zyklus verliert man netto `67 × (1 − Reserve)` HP. Bei 70 % sind das 20 HP, also ca. 5 Zyklen bis zum Tod. Ist das im Playtest zu wenig, wird nach der Tuning-Regel die Reserve erhöht (z. B. 80 % → 13 HP pro Zyklus), nicht der Gegnerschaden gesenkt.
- Keine Begrenzung auf eine Anzahl Ziele: Die Heil-Reserve deckelt die Gesamtheilung, die Ausdauerkosten deckeln das Cleave-Tempo.

### Gunst des Publikums (F)
> **Experiment 2026-12-05 (gebaut auf dem Zweig `experiment/rage-balance`, Fabis Idee §12 #17): Gunst als Pflicht-Leiste.** Dort gilt statt der Regeln darunter:
> - Leiste oben in der Mitte („CROWD“), startet jeden Run bei **60**, sinkt **2 pro Sekunde**, solange Gegner leben. Die ersten **5 s** eines Runs sinkt sie nicht.
> - Füllen: **+0,5 pro getroffenem Gegner** (bis 2026-12-27 +1), **+4 pro Kill**, **+3 pro Parade**. Erlittene Treffer kosten nichts mehr (der Kombo-Teil und „Treffer halbiert“ fallen weg).
> - **Überladung 100–120:** Darüber steigt sie nur halb so schnell (weißer Abschnitt hinter dem Strich bei 100). Bei **120**: „The crowd cheers!“, ein **Geschenk** und zurück auf **60** (bis 2026-12-27 auf 100, da kam alle 7 s eins). **Mit jeder Welle verlangt das Publikum mehr:** Alles füllt weniger (Welle 1 geteilt durch 1,0 bis Welle 8 geteilt durch 3,2, beim Riesen durch 0,6). So kommt etwa jede Minute ein Geschenk.
> - **Geschenk (Wurf und Aufheben gebaut 2026-12-27, Werte T):** Das Publikum wirft es von der Mauer im Bogen in die Arena (1,1 s Flug). Es landet 3–5 m vor dem Spieler im Bild, liegt 8 s (die letzten 2 s blinkt es) und wird durch Drüberlaufen aufgehoben (1,2 m, so groß ist der grüne Ring am Boden). Erst dann wirkt es 12 s, zufällig Wein (Abklingzeiten ×2 schneller), Fleisch (+30 % Schaden) oder Trauben (Parierfenster +50 %). Eine dünne grüne Lichtsäule zeigt es in der Menge, ein kleiner grüner Pfeil am Bildrand, wenn es außerhalb des Bilds liegt. Anzeige der Wirkung links unten in Grün.
> - **Unter 25** blinkt die Leiste rot. **Bei 0** drückt der König den Knopf (Implantat, docs/STORY.md): Todesbildschirm „The crowd grew bored“, Run vorbei.
> - Rechnung Early: Wer durchgehend tappt, füllt ca. 4 pro Sekunde (5 Treffer + Kill in ca. 2,3 s), die Leiste steigt also netto um ca. 2 pro Sekunde. 10 s Weglaufen kosten 20.
> - Zahlen in `balance.json` unter `favor` und `gifts`.

Belohnung für perfektes Spiel, Gegenstück zur Frustration.
- Leiste 0–100, startet jeden Run bei 0.
- Füllt sich (T): erfolgreiche Parade +5 · Konter-Kill +5 · Stoß-Kill an einem Magier +5 · Mehrfach-Kill (≥ 5 Kills innerhalb 1 s) +8 · jeder andere Kill +0,5.
- **Jeder erlittene Treffer halbiert die Gunst.** Das Publikum will eine saubere Vorstellung.
- Bei 100: Jubelsturm, ein Geschenk fliegt im Bogen in die Arena (landet 3–5 m vor dem Spieler **im Sichtfeld**, liegt 8 s, Aufheben durch Drüberlaufen), Gunst springt auf 0.
- **Geschenke (nur Buffs, keine Heilung), je 12 s (T), zufällig:**
  | Geschenk | Wirkung |
  |---|---|
  | Weinschlauch | Ausdauer-Regeneration ×2 |
  | Fleischkeule | +30 % Schaden |
  | Trauben | Parierfenster +50 % (0,25 → 0,375 s) |

### Hass und Narben (Meta über den Tod hinaus, gespeichert) (F)
- Anforderung: Etwas wird über den Tod hinaus übernommen und macht den nächsten Run etwas leichter, darf aber nicht zu stark werden.
- **Narbe:** Jeder Tod hinterlässt eine Narbe vom Gegnertyp, der den tödlichen Treffer gesetzt hat (Rekrut, Schildträger, Speerkämpfer, Hofmagier, Riese).
  - Pro Narbe: −4 % Schaden von diesem Gegnertyp (T). Max. 5 Narben pro Typ (= −20 %).
  - Nur wenn der Run mindestens Welle 3 erreicht hat. Frühes Sterben bringt nichts → kein Narben-Farmen.
  - Jede Narbe speichert: Gegnertyp, Run-Nr., erreichte Welle, Datum.
- **Körperstellen (F):** Rekrut → Unterarme und Handrücken (**im Spiel an den eigenen Händen sichtbar**) · Schildträger → Schultern · Speerkämpfer → Brust und Bauch · Hofmagier → Gesicht und Hals (Brandnarben) · Riese → Rücken. Positionen in `data/scars.csv`.
- **Hass** = Anzahl aller Narben (0–25). In v0.1 nur Anzeige und Erzählung, keine eigene Wirkung.
- **Narben-Ansicht im Menü (F):** Da man im Spiel nur die Hände sieht, zeigt das Menü den ganzen Gladiator.
  - Erreichbar über Hauptmenü und Pausenmenü (Esc).
  - Graukasten-Modell des Gladiators, mit der Maus drehbar, alle Narben an ihren Körperstellen.
  - Maus über eine Narbe → Infokasten: `Scar of the Spear — Run 7, Wave 5`.
  - Daneben: Hass-Wert und Schutz pro Gegnertyp (z. B. `Spearmen −8 % (2/5)`).
- **Todesbildschirm:**
  `Your hatred for the King grows.`
  `Scar of the Spear — 4% less damage from Spearmen (2/5)`

### Gegner (T)
| Typ | HP | Tempo | Schaden | Parierbar? | Verhalten |
|---|---|---|---|---|---|
| Rekrut (Futter) | 70 | 3,5 m/s | 8 pro Schlag, 1 s (**seit 2026-12-10: 4 pro Schlag, 0,55 s Takt**) | ja | Läuft direkt auf Spieler zu |
| Schildträger | 80 | 2,5 m/s | 20 pro Schlag, 1,5 s (**seit 2026-12-10: 8 pro Schlag, 1,0 s Takt**) | ja | Halber Rückstoß, Frontschild halbiert Tap-Schaden |
| **Speerkämpfer** | 40 | 3,0 m/s, Ansturm 10 m/s (**seit 2026-12-10: 13 m/s, verfolgt den Spieler**) | Ansturm 25 + 2 m Rückstoß; danach Stich 10 pro 1,2 s (**seit 2026-12-10: Stich 5 pro 0,75 s**, Ansturm bleibt 25) | ja | Siehe unten |
| Hofmagier (Caster) | 50 | 3,0 m/s | 15 pro Geschoss | nein | Hält 10–14 m Abstand und weicht der Menge aus (steht dahinter, nie mittendrin). **Experiment 2026-12-05 (§12 #18, gebaut): statt Geschossen Zauber nach der Nahkampf-Regel** (siehe „Hofmagier zaubern“ unter der Tabelle). Alt: Geschoss alle 3 s, 8 m/s, gut sichtbar. Ein voll aufgeladener Stoß tötet ihn (Stoß 55, alt: Einschlag 40 + Rückweg 15) |
| **Der Riese** (Boss) | 1500 | 2,0 m/s | 30–50 | nur Schwung | Stampfer (Kreis 4 m, 1,2 s Vorwarnung, rot), Schwung (Bogen 180°, 0,9 s, golden), Steinwurf (Zielkreis, 1,5 s, rot) |

HP von Schildträger, Speerkämpfer und Riese stammen noch aus der Zeit vor dem 2026-12-02 (Rekrut 20 HP) und werden beim Bau (M4/M7) an die neuen Rekruten-HP angepasst.

**Gebaut in M4 (2026-12-07, Zweig `experiment/rage-balance`, Werte T):** Schildträger 200 HP (2× Rekrut), 2,5 m/s, 20 Schaden im 1,5-s-Takt. Der Frontschild halbiert den Tap nur von vorne (Bogen 120°), Cleave, Stoß und Konter gehen durch. Er dreht sich nur 150°/s zum Spieler, darum lohnt der Weg in seinen Rücken. Jeder Rückstoß wirkt auf ihn nur halb. Speerkämpfer 50 HP (ein voller Stoß tötet ihn vorher), Stich 10 im 1,2-s-Takt. Dreht sich der Spieler weg, während er den Speer senkt, bricht er ab. **Phalanx:** Bereite Speerkämpfer, die näher als 4 m beieinanderstehen, stürmen gemeinsam. Eine Parade stoppt alle, **ohne Parade zählt nur ein Treffer** (25 + Rückstoß, die anderen laufen ins Leere, §12 #21). Zahlen in `balance.json` unter `enemies.shield` und `enemies.spear`.

**Gegner-Schaden: kleine Treffer, schnellere Schläge, Masse (Fabi 2026-12-10, gebaut, T):** Vorher kostete ein Treffer in späten Wellen bis zu 20 % der HP (Rekrut 8 × Welle 1,5 × Segen fury 1,5). Man fiel oft in einem Schlag von über 20 % auf 0 und konnte den Rage nicht mehr zünden. Jetzt: Rekrut 4 (Welle 8: 6,4), Schildträger 8, Speer-Stich 5. Dafür schlagen alle schneller (Rekrut 0,55 s statt 0,8 s Takt) und mehr greifen gleichzeitig an (Angriffs-Token Early 5, Mid 6, Late 7 statt 4). Der Schaden kommt über die Masse: Wer umzingelt ist, verliert schnell HP, aber in kleinen Stücken, die man sieht. **Höchstens 2 Schläge pro Salve** (`enemy_attacks.max_salvo`): Weitere reihen sich 0,4 s dahinter ein, sonst addieren sich viele kleine Treffer wieder zu einem großen Stück (im Test starb der Bot so ohne Rage, obwohl er alle 0,15 s nachschaute). Die Horden-Regel der Parade gilt weiter: Eine Parade wehrt die ganze Salve ab. Ausnahme beim Schaden: der Speer-Ansturm bleibt bei 25 (Strafe fürs Ignorieren). Gemessen im M4-Check (Welle 5, mitten in der Menge, nur LMB, keine Parade): tot nach 5–9 s, mit Rage nach 12–17 s, Rage zündet jetzt in jedem Lauf rechtzeitig.

**Speerkämpfer:** Zwingt zum Parieren oder Ausweichen.
- **Seit Fabi 2026-12-10 (gebaut, T): Der Ansturm verfolgt den Spieler.** Er lenkt die ganze Zeit nach (13 m/s, schneller als jeder Spieler), Weglaufen oder ein Schritt zur Seite helfen nicht mehr. Fabi: „Es ist eigentlich nicht so schwer, den zu verteidigen. Entweder man parryt oder man dasht raus. Um das zu ignorieren, will ich punishen.“ Gegenspiel:
  - **Parieren** wie bisher: 2 s betäubt, Konter.
  - **Rechtsklick-Ausweichen** (Stoß-Dash, Schildansturm, Kettenzug), ab dem Speer-Senken bis zum Treffer: Er verliert den Spieler aus den Augen, stürmt geradeaus zu der Stelle, an der der Spieler beim Ausweichen stand, und noch 4 m weiter. Danach 1 s Erholung, Rücken frei. Andere Bewegungen (Sprungschlag, Konter-Ausfallschritt) zählen nicht.
  - Oder ihn vorher töten (Stoß, Kettenzug).
  - Der Text darunter (geradeaus, seitlich aus der Bahn gehen) ist der alte Stand.
- Bleibt in 8–12 m Abstand stehen, senkt den Speer 0,6 s (goldenes Aufblitzen, Kampfschrei), stürmt dann **geradeaus** los: 10 m/s, max. 14 m, **lenkt im Ansturm nicht nach**. Läuft durch eigene Leute hindurch.
- **Stürmt nur los, wenn er im Sichtfeld des Spielers steht (F).** Der Ansturm ist der Parier-Moment, also muss man ihn sehen können. Hinter dem Spieler positioniert er sich nur.
- Gegenspiel: Parieren → 2,0 s betäubt (doppelt so lange wie normal), Konter möglich. Oder seitlich aus der Bahn gehen → er läuft vorbei und braucht 1,0 s Erholung, Rücken ist frei. **Parier-Zone 1 m breiter als der Treffer (Fabi 2026-12-08):** Läuft er knapp vorbei, kann man ihn trotzdem parieren (vorher verfehlten Speerkämpfer den Spieler, und die Parade ging ins Leere). Oder per Stoß vorher töten.
- **Treffer betäubt (Fabi 2026-12-09, gebaut, T):** Trifft der Ansturm, fliegt der Spieler 2 m zurück und ist danach 1,0 s betäubt: nicht laufen, nicht angreifen, nicht parieren (Anzeige „Stunned“ links unten). Harter Stun, weil der Ansturm pariert werden soll.
- Nach dem Ansturm kämpft er wie ein Rekrut, nächster Ansturm frühestens nach 5 s.
- **Nacheinander statt Phalanx (Fabi 2026-12-09, gebaut, T):** Es stürmt immer nur einer, der nächste frühestens 2 s nach dem Ende des letzten Ansturms. In den Wellen kommen Speerkämpfer einzeln (3–4 s Abstand) aus allen Toren. Grund: 5 auf einmal ohne Parade = sofort tot. Sie sollen viel Schaden machen, aber nicht töten (zumindest früh und in der Mitte). Die Phalanx-Regel steckt noch im Code (`phalanx_radius` > 0 schaltet sie wieder an).
- **Schmaler Pfeil am Bildrand (Fabi 2026-12-09, gebaut):** Steht ein Speerkämpfer bereit, aber außerhalb des Sichtfelds (er stürmt erst, wenn man hinschaut), zeigt ein schmaler heller Pfeil am Bildrand in seine Richtung. Hindrehen, Ansturm abwarten, parieren.

XP-Kugeln: Rekrut 1, Schildträger 4, Speerkämpfer 3, Magier 3, Riese 0 (Sieg beendet den Run).

**Hofmagier zaubern (Experiment 2026-12-05, Fabis Regel aus §12 #18, Zweig `experiment/rage-balance`):**
- Jeder Magier bleibt alle 4–6 s (der erste Zauber nach 2 s) stehen und lässt vor sich 1,5 s lang eine Kugel wachsen. Beim Zaubern steht er still: ein Ziel für den Stoß-Dash.
- **Nahkampf-Regel:** Hat der Spieler in den letzten 3 s einen Gegner im Umkreis von 5 m getroffen, ist der Zauber ein **Segen** (Kugel blau): Alle Rekruten im Umkreis von 6 m um den Spieler bekommen 6 s lang einen blauen Ring um die Brust und zufällig einen Buff: **fury** (Schaden ×1,5), **haste** (nach dem Schlag doppelt so schnell wieder bereit, Laufen ×1,25) oder **armor** (nehmen nur 60 % Schaden). Das Ausholen bleibt gleich lang, die Parade bleibt lesbar.
- Sonst ist der Zauber ein **Fluch** (Kugel lila, nicht ausweichbar): zufällig **Brennen** (3 HP/s für 5 s, kann Rage auslösen), **Verlangsamung** (60 % Laufen für 4 s, der Stoß-Dash bleibt schnell, damit kann man fliehen) oder **Erschöpfung** (Ausdauer lädt 6 s lang nicht). Derselbe Fluch noch mal startet die Zeit neu.
- Die Kugel zeigt live, was passieren würde. Entschieden wird beim Fertigwerden: Wer rechtzeitig in den Nahkampf geht, macht aus dem Fluch einen Segen für die Menge.
- **Abbrechen:** Ein Treffer am Magier (auch ein Tap), sein Tod oder der Rage-Schrei bricht den Zauber ab. Danach wartet er 2,5 s.
- **Anzeigen:** oben unter dem Kill-Zähler, solange Magier leben: „Mages are cursing you - fight up close!“ (lila) bzw. „Mages are empowering the crowd - kill them!“ (blau). Aktive Flüche mit Restzeit über der Rage-Leiste. Beim Fluch blitzt der Bildrand lila, beim Brennen bleibt er schwach lila.
- In der Test-Phase Early kommt jetzt 1 Magier (vorher keiner), damit man die Regel von Anfang an spürt.
- **Fernzauber (Fabi 2026-12-09, gebaut, T):** Ist der Spieler nicht im Nahkampf, flucht der Magier nicht mehr immer:
  - **Schutzschild** (Chance 35 %, nur wenn es einen anderen Magier ohne Schild gibt): Er legt eine blaue Blase auf den Magier, der am nächsten am Spieler steht (10 s). Treffer aus der Ferne (weiter als 5 m) machen nur 35 % Schaden, nach 3 Fern-Treffern platzt der Schild. Ein Treffer aus der Nähe geht voll durch und lässt ihn sofort platzen. Grund (Fabi): Mit dem Messer soll man Magier nicht einfach aus der Ferne wegschießen, sondern mit RMB rangehen oder vorher den Schild zerstören. Fabi wollte Schadens-Reduktion statt „erster Treffer wird geblockt“.
  - **Segen für Speerkämpfer** (Fabi 2026-12-09, dritte Runde, Chance 35 %, gebaut, T): Die 2 Speerkämpfer am nächsten am Magier ohne Segen bekommen 10 s lang einen zufälligen Segen (blauer Ring): **fury** = Ansturm ×1,5 Schaden, **haste** = nächster Ansturm nach der halben Abklingzeit (und schneller laufen), **armor** = nehmen 60 % Schaden. Auch der Nahkampf-Segen trifft jetzt Speerkämpfer in der Nähe. Darum kommen die Magier in jeder Welle vor den Speerkämpfern.
  - **Sprint-Segen** (Chance 35 %): Die 3 Rekruten am nächsten am Magier, die noch nicht beim Spieler sind, rennen 4 s lang mit 2,2-fachem Tempo auf ihn zu.
  - Sonst ein Fluch wie bisher (Verlangsamung ist der Bremse-Effekt der Magier).
- Zahlen in `balance.json` unter `mage_spells`.

### Wellen (T)
- 8 Wellen à ca. 60–75 s, dann öffnet sich das Riesentor. Ziel-Run-Dauer ca. 10–12 min.
- Nächste Welle startet, sobald ≤ 10 % der aktuellen Welle leben **oder** der Wellen-Timer abläuft. Keine Pausen.
- **Während des Riesen-Kampfs** kommt alle 3 s ein Rekrut aus einem normalen Tor. Sonst gäbe es im Berserker gegen den Boss nichts zu töten und damit keine Heilung.
- Wellen sind **fest geskriptet** (gleiche Zusammensetzung pro Run), damit Muster lernbar sind. Zufall nur bei Upgrade-Karten und Geschenken.
- Welle 1–2 nur Rekruten und Schildträger. Speerkämpfer und Hofmagier ab Welle 3 (T). Das kostet in v0.1 nichts und bereitet die spätere Story-Wende vor (`docs/STORY.md`).
- **Maximal 60 Gegner gleichzeitig** (T). In der Ego-Perspektive ist mehr nicht lesbar. **Seit der vierten Runde (2026-12-09): 90** (Masse statt Schaden, §12 #30).
- **Gebaut in M4 (2026-12-07):** 8 Wellen in `data/waves.csv` (20 bis 90 Gegner), jede höchstens 70 s. Die nächste Welle kommt, wenn höchstens 10 % der Welle leben **und** alle ihre Gegner da waren, oder nach 70 s. ~~Phalanx ab Welle 6~~ (seit 2026-12-09: Speerkämpfer einzeln, Magier vor ihnen). Nach Welle 8 steht „The Giant's gate opens...“, der Riese kommt in M7. Anzeige oben links neben dem Kill-Zähler („Wave 3/8“ und Restzeit), großes „WAVE 3“ beim Start. F1 überspringt eine Welle. Jede neue Welle gibt der Gunst 5 s Schonzeit.
- **Test-Phasen und Wellen:** Die Phase folgt der Welle (Welle 1–3 Early, 4–6 Mid, 7–8 Late, `waves.phase_by_wave`). Die Knöpfe im Pausenmenü starten einen neuen Run bei Welle 1, 4 oder 7.
- **Gegner-Schaden pro Welle (Fabi 2026-12-08, Schwierigkeits-Hebel, T):** ×1,0 · 1,1 · 1,25 · 1,4 · 1,6 · 1,8 · 2,1 · 2,5 (Welle 1–8, `waves.enemy_damage_by_wave`). Fehler sollen später immer härter bestraft werden, perfektes Spiel (Parade, Ausweichen) bleibt schadlos. Der Spieler wächst nur über Karten. **Seit der vierten Runde (2026-12-09) flacher: ×1,0 · 1,05 · 1,1 · 1,2 · 1,3 · 1,4 · 1,5 · 1,6.** Fabi: Die Gegner sollen über die Masse schwer werden, nicht über ihren Schaden. Dafür in Welle 3–8 je 50 % mehr Rekruten (schneller hintereinander, `waves.csv`), Welle 8 hat jetzt 122 Gegner.
- **Angepasst nach Bot-Runs (2026-12-27, Zweig `experiment/vollgas`, T):** Welle 1–4 kommen dichter (Welle 1 dauert 32 statt 60 s), ab Welle 4 rund 25–65 % mehr Rekruten (Welle 8: 154 Rekruten). Zu Beginn jeder Welle fliegen alle liegen gebliebenen XP-Kugeln zum Spieler. Tote bleiben 3 s liegen. Schaden: Cleave 25 (vorher 20), Messerwurf 22 (30), Schildwurf 14 (12), Seiten-Messer von Fan of Knives ×0,5 (0,7).

### Vollgas-Ausbau (Experiment 2026-12-27, Zweig `experiment/vollgas`, Fabi: „implementieren, was du willst“)
- **Start in Welle 1 ohne Start-Karten.** Ein ganzer Run dauert etwa 7–9 Minuten.
- **Riese:** 6000 HP, Keulenschwung (golden, parierbar, danach 2,6 s betäubt), Stampfer (roter Kreis 5,2 m), Felswurf (rote Kreise, nur auf Abstand). Unter 50 % Leben wütend: schneller, kürzere Pausen. Dazu bis zu 12 Rekruten und Schildträger. Zahlen in `balance.json` unter `giant`. Ersetzt die alten Werte in der Gegner-Tabelle.
- **Kill-Serie:** Kills ohne längere Pause (3,6 s, höhere Stufen kürzer) geben 5 % Tempo pro Stufe, ab 8, 20, 40, 70 und 120 Kills (höchstens 25 %). Ein Treffer kostet die Hälfte der Restzeit. Zahlen unter `streak`.
- **Hauptmenü, Run-Ergebnis, Narben und Hass** wie unter „Hass und Narben“ beschrieben. Rekruten-Narben sieht man an den eigenen Händen und Unterarmen.
- **Hinweise** für neue Spieler: höchstens 9 s am Stück, höchstens 3-mal, danach nie wieder.
- **Schwierigkeit gemessen mit einem Bot** (`python tools/bot_table.py`, 36 Runs): „neu“ stirbt meist in Welle 4–7 und gewinnt nie, „normal“ gewinnt 3 von 12, „gut“ 7 von 12. Das Kettenmesser ist noch am stärksten (6 von 12 Siegen, Schwert und Schild je 2 von 12). Der Bot ist kein Mensch, die Zahlen zeigen nur die Richtung.

### Nach dem ersten Playtest (Fabi 2026-12-28, Zweig `experiment/vollgas`, F Regeln, T Zahlen)
Gilt vor allen älteren Angaben zu Rage, Parade, Konter, dritter Waffe und Fernkämpfern.
- **Rage (E) geht immer**, wenn er nicht läuft oder abklingt. Beim Zünden sofort +30 HP, Schrei (4 m), 8 s lang Lebensraub, schneller schlagen und laufen. Dann 32 s Abklingzeit (Karte −3 s pro Stufe, nie unter 10 s, jede Parade −3 s). Wer in der Zeit wenig Leben hat, hat ein Problem, so gewollt. Der Hinweis in der Bildmitte kommt nur noch unter 35 % Leben.
- **Parade (Leertaste):** Fenster 0,5 s (Schild ×1,4), aus jeder Richtung, für beliebig viele Schläge. Bis 0,12 s nach dem Treffer rettet die Taste noch (der Schaden wartet so lange). Geht mitten im eigenen Schlag (der Hieb zählt trotzdem) und mit dem Schild in der Luft (er ist sofort zurück). Erfolg: 0,6 s unverwundbar, Angreifer 1,6 s betäubt, Druckwelle betäubt alle im Umkreis 2,6 m für 0,9 s, Konterfenster 1,5 s. Fehlparade: 0,25 s Pause, 70 % Lauftempo.
- **Konter (LMB nach der Parade):** 300 Schaden auf den nächsten Betäubten, Ausfallschritt bis 2 m, dazu die **goldene Welle**: 120 Schaden an alle im Bogen 120° bis 9 m, wirft sie weg und betäubt. Unverwundbar bis 0,35 s danach. Karte Konterkunst: Die Welle läuft rundherum.
- **Zweihandschwert:** Dreier-Kombo, jeder Schlag sichtbar von rechts nach links, 25 Schaden. Der dritte macht das 1,5-Fache und reicht 0,7 m weiter.
- **Kriegshammer** (langsam und schwer, `hammer` in `balance.json`):
  | Aktion | Eingabe | Werte |
  |---|---|---|
  | Bodenschlag | LMB | 42 Schaden im Umkreis 2,5 m vor den Füßen, 0,85 s pro Schlag, wirft weg und betäubt kurz. Jeder dritte Schlag ×1,3 und reißt einen Erdspalt auf (10 m Linie, 90 % Schaden) |
  | Hammersprung | RMB | Sprung zum Punkt unter dem Fadenkreuz, bis 9 m, in der Luft unverwundbar. Einschlag 60 Schaden im Umkreis 3,8 m, 0,9 s betäubt. 4,5 s Abklingzeit |
  | Himmelsfall (Skyfall) | Q | Phase 1: alle im Umkreis 10 m schweben 0,95 s in der Luft. Phase 2: 130 Schaden, Blitze, Überlebende 1,5 s betäubt. Unverwundbar. 30 s Abklingzeit |

  Karten: Smash Damage/Radius, Leap Damage/Range/Cooldown, Skyfall Damage/Radius, dazu 4 Verwandlungen: **Earthsplitter** (jeder Schlag reißt den Spalt auf), **Gravity Well** (der Landeplatz zieht Gegner an), **Tremor** (die Landestelle bebt 3-mal nach), **Thunderstorm** (nach dem Himmelsfall 10 Blitze).
- **Bogenschützen** (ab Welle 3, 45 HP, `enemies.archer`): halten 11–15 m Abstand, zielen 1 s, blitzen 0,4 s vorher golden. Der Pfeil fliegt sichtbar (21 m/s, 8 Schaden × Welle). **Parade schickt ihn zurück und tötet den Schützen.** Rechtsklick und alles Unverwundbare lässt ihn vorbeifliegen. Sie schießen nur, wenn sie im Bild stehen und keine Säule im Weg ist, höchstens 2 zielen gleichzeitig. Ein Treffer unterbricht das Zielen.
- **Magier** bleiben Helfer (Segen, Flüche, Schutzschild) und greifen nicht selbst stärker an (Fabi: „Wir können es auch so lassen“).
- **Gefühl:** Zeitstopps von 0,04–0,14 s, Kamera geht mit dem Schlag mit, Wackeln höchstens etwa 1 Grad, dazu Effekte im Raum (Erdbrocken, Risse, Wellen) und große Rufe („COUNTER x12“, „RETURN TO SENDER“).
- **Bot nach dem Umbau** (36 Runs): „neu“ 0 von 12 Siegen, „normal“ 1, „gut“ 11.

### Nach dem zweiten Playtest (Fabi 2026-12-28 abends, Zweig `experiment/vollgas`, F Regeln, T Zahlen)
Fabi: „Das Game gehört jetzt dir … Das Hauptziel des Spiels ist immer, die Massen zu killen.“ Gilt vor allen älteren Angaben zu Parade, Konter, Schwert, Schild, Speerkämpfern und Riese.
- **Golden = jetzt drücken.** Alles, was golden leuchtet und nah ist, ist beim Druck auf die Leertaste **sofort** pariert, nicht erst wenn der Schlag ankommt. Eine Spur zu früh gedrückt zählt, sobald der Erste aufleuchtet. Wer auf Gegner zurennt, bringt sie dazu, schon vorher auszuholen: hinrennen, parieren, kontern.
- **Gegner greifen etwas schneller an:** Rekrut holt 0,48 s aus (vorher 0,55), Pause danach 0,12 s.
- **Konter schwächer:** 80 Schaden (vorher 300), goldene Welle 55 (vorher 120). Ein Rekrut (100 HP) fällt beim **zweiten** Konter. Schwache Gegner (Magier, Schützen, Speerkämpfer) sterben weiter sofort. Karte **Riposte** +30 % pro Stufe: Ab Stufe 3 reicht wieder einer.
- **Tornado (F oder Maustaste 4, alle Waffen):** fliegt zum Fadenkreuz (bis 13 m), zieht 2,2 s lang alle im Umkreis 8 m auf einen Haufen, hebt die in der Mitte hoch und lässt sie betäubt fallen. Danach LMB, RMB oder Q in den Haufen. Bricht Ansturm und Zauber ab. 13 s Abklingzeit. Man kämpft dabei normal weiter.
- **Zweihandschwert:** 30 Schaden, eine volle Dreier-Kombo (30 + 30 + 45) fällt einen Rekruten. Der dritte Schwung schickt eine **Sichelwelle** (9 m, 80°) durch die Menge und heilt 1 HP pro Getroffenem (höchstens 4). **Momentum:** Jeder Treffer ohne Pause macht das Schwert 5 % schneller, höchstens 8-mal.
- **Schild:** Wurf 20 Schaden (vorher 14). Jeder dritte Wurf **platzt** am weitesten Punkt in einen Schockring (3,2 m). Ansturm 22 Schaden.
- **Speerkämpfer:** Wer den Speer gesenkt hat, stürmt los, auch wenn man wegschaut. Er zielt erst beim Losstürmen, ist sehr schnell (19 m/s, Laufen 6 m/s), trifft breiter und leuchtet den ganzen Weg golden. Es hilft nur **parieren** oder **während des Ansturms wegdashen**. Zu früh dashen zählt nicht mehr. Treffer: 22 Schaden und 0,9 s betäubt.
- **Alarm:** Bogenschützen und Speerkämpfer haben je einen eigenen Alarmton aus ihrer Richtung und ein goldenes „!“ über dem Kopf. Um fliegende Pfeile zieht sich ein goldener Kreis zusammen.
- **Riese mit Haltungs-Leiste** (`giant` in `balance.json`):
  - Solange er steht, macht jeder Treffer nur 40 % Schaden. Die goldene Leiste unter seinem Leben füllt sich vor allem durch Können: Parade 30, zurückgeworfener Felsen 34, parierte Bodenwelle 14, Konter 12, Treffer nur wenig (90 Punkte brechen ihn).
  - Volle Leiste: Er bricht 5 s zusammen und nimmt 160 % Schaden. Linksklick aus der Nähe = **Gnadenstoß**, kostet ihn mindestens 15 % seines Lebens. Danach steht er auf, die nächste Leiste ist 15 % länger.
  - Neue Angriffe: goldene **Bodenwelle** über die ganze Arena (parieren oder durchdashen), **Sprung** auf jeden, der länger als 2,4 s weit weg bleibt, **zweiter Schwung** direkt nach dem ersten. Felsen sind jetzt golden: Wer kurz vor dem Einschlag pariert, wirft sie zurück.
- **Fähigkeiten-Leiste** unten in der Mitte: RMB, F, Q, E mit Bild, Taste und Uhr. Sind Ulti oder Tornado länger bereit und viele Gegner nah, erscheint groß „[Q] BLADESTORM“ (in Fabis echten Runs wurde Q kein einziges Mal benutzt).
- **13 neue Karten** (jetzt 58): für alle Riposte, Wide Tornado, Storm Caller, Fire Tornado, Thunderclap, Volatile Corpses (Tote explodieren), Wrath of Jupiter (Blitz alle 11 Kills), Blood Harvest (Kill heilt). Schwert: Crescent Moon, Echo Blade, Bloodrush. Schild: Shatterpoint, Twin Shields.
- **Endlos-Modus** (Knopf „Endless“ im Hauptmenü, zum Testen des Late Games, Zahlen unter `endless`):
  - Startet mit Late-Game-Karten für die gewählte Waffe und 3 freien Kartenwahlen.
  - Der Nachschub verdoppelt sich alle 28 s (1,6 bis 60 Gegner pro Sekunde), höchstens 300 gleichzeitig. Mehr Kills = mehr XP = mehr Karten.
  - Alle 30 s eine neue Stufe: Gegner rennen schneller (+9 %), schlagen härter (+16 %), mehr gleichzeitig, ab Stufe 5 halten sie mehr aus (+14 %). Alle 3 Stufen kommt ein Riese.
  - Eigene Bestwerte (Zeit, Kills), keine Narben.
- **Gemessen:** 36 ganze Runs mit dem Bot: „neu“ gewinnt 0 von 12, „normal“ 4 von 12, „gut“ 11 von 12. Alle drei Waffen gewinnen jetzt (Schwert 4, Schild 7, Hammer 4 von 12, vorher Schwert 0). Der meiste Schaden kommt von Speerkämpfern (46 %) und dem Riesen (23 %). Endlos-Modus: Ein schwacher Bot starb beim Einstieg in Sekunde 150 nach 30 s, die besseren hielten die gemessenen 65 s durch und schafften rund 30 Kills pro Sekunde. 300 Gegner: 104 Bilder pro Sekunde, während ein anderes Spiel offen war.

### Nach dem dritten Playtest (Fabi 2026-12-28 spätabends, gebaut 2026-12-29, Zweig `experiment/vollgas`, F Regeln, T Zahlen)
Fabi hat im Endlos-Modus mit dem Hammer 7:05 min überlebt (15 689 Kills): „extrem satisfying“, aber „ich glaube, ich kann gar nicht sterben“. Gilt vor allen älteren Angaben zu Tornado, Hammersprung, Karten-Anzahl, Riese und Endlos-Modus.
- **Tornado zieht nur noch, kein Schaden.** Er fliegt zum Fadenkreuz (bis 16 m), zieht 2,4 s lang alle im Umkreis **11 m** (vorher 8) auf einen Haufen und verschwindet. Alle bleiben **am Boden stehen** und sind danach noch 0,9 s benommen: Zeit für Sprung, Schlag oder Q. 12 s Abklingzeit. Seine Karten machen ihn größer, schneller bereit oder schwächen die Gezogenen, statt selbst zu töten.
- **Hammersprung hoch und lang:** 6 m hoch, bis 14 m weit, etwa 1 s in der Luft. Ein Kreis am Boden zeigt die Landung, sie folgt bis zum Schluss dem Blick (13 m/s Lenken). Noch einmal klicken = sofort runter.
- **5 Plätze für lila Fähigkeiten.** Die meisten haben 3 Stufen. Sind alle Plätze voll, ersetzt eine neue Fähigkeit eine alte und **übernimmt deren Stufe**. So gibt es nicht mehr „immer Lila nehmen“, sondern eine Wahl.
- **Man sieht, was man hat:** Liste der Fähigkeiten unten rechts (Bild, Name, Stufe, blitzt beim Auslösen), im Pausenmenü „Your Build“ mit allen Karten.
- **Waffen als Kit:** Die Waffenwahl zeigt pro Waffe LMB, RMB und Q mit Bild, Taste und Satz. Q trägt das Schild **ULTIMATE**. Darunter, was jede Waffe kann: Parade, Tornado, Rage.
- **Riese ist die größte Gefahr** (`giant`):
  - **Betäubungs-Schrei:** Er holt 1,4 s sichtbar Luft (roter Kegel am Boden, 80°, 13 m). Wer beim Schrei noch im Kegel steht, ist **2,2 s betäubt**, und in der Zeit greifen 8 Gegner mehr gleichzeitig an, schneller als sonst. Retten: aus dem Kegel laufen, durchdashen, in der Luft sein, oder mit **Rage (E)** die Betäubung brechen. Danach 2,5 s Schutz vor der nächsten langen Betäubung.
  - Alle anderen Treffer tun mehr weh und betäuben kurz: Keule 20 (0,3 s), Sprung 23 (0,7 s), Stampfer 27 (0,8 s). Im Endlos-Modus wächst sein Schaden mit den Stufen mit (höchstens ×6).
- **Neuer Gegner: Champion** (schwarze Rüstung, Doppelaxt, 750 HP, 20 Schaden). Normale Treffer unterbrechen ihn nicht. **Parieren** knackt seine Rüstung: 2,4 s betäubt und 60 % mehr Schaden. Sein Tod heilt 12 HP. Kommt in Welle 7 und 8 und im Endlos-Modus.
- **Endlos-Modus wird wirklich schwer** (`endless`):
  - Ab Stufe 5 hat jede Stufe ein Thema: Speer-Sturm, Pfeilregen, Schildwall, Champions oder Blutmond (Himmel wird rot, Gegner schneller und härter, Heilung halb).
  - Pro Stufe halten Gegner mehr aus (+18 %), lassen sich schlechter wegstoßen (bis −75 %) und kürzer betäuben. Heilung wird schwächer, Level-ups und Geschenke werden seltener.
  - **Ab Stufe 8 (3:30 min) „Nightmare“:** Schaden und Zähigkeit wachsen pro Stufe noch einmal um 20 %, Betäuben und Wegstoßen helfen kaum noch. Ab hier reicht bald ein Fehler.
  - **Lebensraub im Rage ist gedeckelt:** höchstens 11 % des Lebens pro Sekunde. Blood Harvest ebenso. Vorher war man mit genug Gegnern unsterblich.
  - Start nur noch mit 2 fertigen Fähigkeiten, dazu 3 freie Wahlen.
- **Schwert und Schild näher am Hammer** (der bleibt, wie er ist): Stoß 48 Schaden (vorher 35), Klingensturm 3,8 m und 15 pro Treffer, mit Wirbel und Abschluss-Beben im Bild. Der dritte Schwung heilt bis zu 9 HP (vorher 4). Schildwurf 24 (vorher 20) und breiter, platzt mit 3,8 m, und mit dem Schild in der Hand tun alle Treffer 20 % weniger weh.
- **Kein Ruckeln mehr bei Massen:** XP-Kugeln, Figuren und Effekte sparsamer gerechnet.
- **Gemessen:** Bot, 18 ganze Runs im normalen Modus: „normal“ gewinnt 4 von 9, „gut“ 9 von 9, mit allen drei Waffen etwa gleich oft. Endlos-Modus (9 Runs „gut“): alle enden, zwischen 2:04 und 6:09 min, die Mitte liegt bei 3:58 (Schwert), 4:47 (Schild) und 3:42 (Hammer). Vorher standen einzelne Runs nach 4:20 noch bei vollem Leben. Der meiste Schaden kommt von Speerkämpfern (43 %) und dem Riesen (29 %). Bildrate spät im Endlos-Modus mit 140 bis 230 Gegnern: 144 bis 158 pro Sekunde, während Albion Online offen war, M1 mit 100 Gegnern 161. Alle Checks bestanden (26 Teile, 760 Prüfungen, dazu M1).

### Nach dem vierten Playtest (Fabi 2026-12-30, Zweig `experiment/vollgas`, Plan in `ZIELE.md` Z-001 bis Z-010, F Regeln, T Zahlen)
Fabis Befund: „LMB halten und alle Abilities spammen“ reicht, der Spieler ist zu stark, „es fehlt der Purpose“, im Endlos-Modus ruckelt es nach 4 min. Die Fähigkeiten und Builds gefallen ihm („macht es echt unique“), Shield Surf und der Champion auch. Gilt vor allen älteren Angaben zu Abklingzeiten, Tornado, Hammersprung, Gnadenstoß, Arena-Größe und Kamera.
- **Masse für das Gefühl, Elite für die Gefahr:** Rekruten bleiben zerbrechlich und kommen zahlreicher. Schildträger, Speerkämpfer, Champion und Bosse halten pro Welle bzw. Endlos-Stufe mehr aus.
- **Untergrenzen für Abklingzeiten:** Rechtsklick jeder Waffe mindestens 2 s. Alle anderen Abklingzeiten höchstens 50 % unter ihrem Startwert, egal wie viele Karten oder Level-ups. (Ursache des Spams: Das Wachstum beim Level-up trieb die Rechtsklick-Karten auf −100 %.)
- **Halten = mehr:** F halten lädt den Tornado auf (Radius wächst bis über die ganze Arena, Startwert 2 s, langsamer beim Aufladen). Beim Hammer lädt Rechtsklick halten den Sprung auf: kurz = flacher Smash mit mehr Schaden, lang = hoher, weiter Sprung zum Fadenkreuz. Höchstens 0,8 s in der Luft. Schwert-Stoß und Schildansturm bleiben ein Klick.
- **Boss-Hinrichtung mit E:** Ist die Haltung eines Bosses gebrochen, erscheint in Reichweite „E: Execute“. E = Kamerafahrt, Spieler unverwundbar, ein großer Schlag. Linksklick macht auf den gebrochenen Boss nur normalen Schaden. Nur in dieser Lage hat die Hinrichtung auf E Vorrang vor Rage.
- **Karten klar unterscheidbar:** Aktiv (eigene Taste, Abklingzeit), Passiv (wirkt von selbst), Verwandlung (ändert eine vorhandene Taste), jede mit eigener Rahmenform und eigenem Bild.
- **Arena 120 × 80 m mit 8 Toren**, neue Gegner bevorzugt aus den 2 Toren in Spielernähe.
- **Leistung:** Die Gegner-Obergrenze richtet sich nach der Bildrate (Ziel: nie länger als 1 s unter 60). Ist sie erreicht, steigert sich der Endlos-Modus über Leben, Schaden und Anteil der Elite-Gegner statt über noch mehr Gegner.
- **Fernkampf-Boss „Hofzauberer“:** wirft rote, nicht parierbare Skillshots (Linie, Regen aus Kreisen, Ring, der sich ausbreitet), hält Abstand und versetzt sich weg, wenn man zu nahe kommt. Kein Angriff nimmt ihm mehr als 10 % Leben, außer der Hinrichtung. **Der Run hat zwei Akte:** Welle 1–4 → Riese, Welle 5–8 → Hofzauberer als Endboss. Im Endlos-Modus kommen beide abwechselnd.
- **Third-Person als Test-Option:** Taste V und Menü, Spielerfigur aus dem Figuren-Baukasten, Ego-Perspektive bleibt Standard.

### Level-up (T)
- XP für Level L: `5 + 4 × (L − 1)`. Ziel: ca. 10–12 Level-ups pro Run.
- **Gebaut in M5 (2026-12-07, Zweig `experiment/rage-balance`, Werte T):** Formel `5 + 6 × (L − 1)` statt `+ 4`. Grund: Alle 8 Wellen geben zusammen 588 XP. Mit `+ 4` wären das ca. 16 Level-ups, mit `+ 6` sind es 13 (bis Welle 6: 10), und nicht jede Kugel wird eingesammelt. XP-Kugeln (grün, Schildträger-Kugeln größer und heller) springen beim Tod kurz hoch und schweben dann über dem Boden. Im Sammelradius (2 m, Karte +0,8 m) fliegen sie zum Spieler. Kartenwahl: 3 Karten nebeneinander, Spiel pausiert, Wahl per Klick oder Taste 1/2/3. Die ersten 0,45 s zählt keine Eingabe (wer gerade kämpft und klickt, wählt sonst aus Versehen). Mehrere Level-ups auf einmal = mehrere Auswahlen hintereinander. Karte „Max-HP“ heilt die +20 gleich mit. Gebaut waren die 6 Werte- und 2 Waffen-Karten (KONZEPT §6 Schritt 9), seit 2026-12-08 17 Karten (unten), die Verhaltens-Karten kommen in M6. Zahlen in `balance.json` unter `xp` und `level_up`, Karten in `data/upgrades.csv`. **XP-Leiste** dünn am unteren Bildrand, rechts darüber „LV 3“. **F2** löst ein Level-up aus. **Seit der vierten Runde (2026-12-09) `+ 8`:** Die Wellen geben jetzt 716 XP (mehr Rekruten), mit `+ 8` sind das 13 Level-ups (bis Welle 6: 9).
- **Schaden pro Fähigkeit statt allgemein (Fabi 2026-12-08, §12 #23 entschieden):** Jede Fähigkeit hat eigene Karten. Zwei Spielweisen: **Tap + Stoß** (Bewegung, Einzelziel; Tap Damage voll ausgebaut = ein Tap tötet einen Rekruten) oder **Cleave** (Fläche). Der Cleave-Schaden wächst bewusst langsamer als der Einzelziel-Schaden. Es gibt keinen Spieler-Schaden mehr aus den Test-Phasen.
- **Stand vierte Runde 2026-12-09, ergänzt 2026-12-24 (44 Karten, Abklingzeiten und Ulti statt Ausdauer und Aufladen, Werte T, `data/upgrades.csv`).** Die Tabellen weiter unten sind der alte Stand bis zur dritten Runde.
  | Karte | Waffe | Pro Stufe | Max. Stufe |
  |---|---|---|---|
  | Max HP / Cooldown / Attack Speed / Running Speed / Pickup Radius | alle | +20 HP / −8 % Abklingzeit (RMB und Ulti) / +10 % Angriffstempo (LMB) / +6 % / +0,8 m | 5 / 5 / 5 / 5 / 3 |
  | Cleave Damage / Cleave Radius | Schwert | +25 % / +0,4 m | 5 |
  | Thrust Damage / Thrust Distance / Thrust Cooldown | Schwert | +40 % / +15 % / −20 % (Stufe 5 = keine Abklingzeit) | 5 |
  | Bladestorm Damage / Bladestorm Duration | Schwert (Ulti) | +25 % / +0,5 s | 5 / 4 |
  | Shield Throw Damage / Shield Throw Range | Schild | +25 % / +15 % | 5 |
  | Shield Charge Distance / Stun / Cooldown | Schild | +15 % / +0,3 s / −20 % (Stufe 5 = keine Abklingzeit) | 5 |
  | Quake Damage / Quake Radius | Schild (Ulti) | +25 % / +1 m | 5 / 4 |
  | Knife Throw Damage | Kettenmesser | +25 % | 5 |
  | Chain Range / Chain Pull Damage / Chain Pull Cooldown | Kettenmesser | +2 m / +50 % / −20 % (Stufe 5 = keine Abklingzeit) | 4 / 5 / 5 |
  | Death Dance Damage / Death Dance Targets | Kettenmesser (Ulti) | +25 % / +2 Ziele | 5 / 4 |
  | RAGE Duration / Cooldown / Power | Rage | +1,5 s / −3 s / +20 % | 4 / 5 / 5 |
  Dazu 12 Verwandlungs-Karten (4 pro Waffe) und 4 Verhaltens-Karten für alle Waffen (beides unten). Mit jeder Waffe sind 22–23 Karten im Angebot.
- **Verhaltens-Karten für alle Waffen (F, Fabi 2026-12-24, F-013, gebaut, Werte T):** an Rage und Abklingzeiten angepasst, Jähzorn entfällt.
  | Karte | Wirkung | Max. Stufe |
  |---|---|---|
  | **Blutrausch** (Blood Frenzy) | Jeder Kill im Rage verlängert ihn um 0,25 s pro Stufe, höchstens +6 s pro Rage | 3 |
  | **Konterkunst** (Art of the Counter) | Der Konter trifft zusätzlich alle im Umkreis von 2 m um den Gladiator mit vollem Konter-Schaden | 1 |
  | **Vergeltung** (Retribution) | Jeder abgewehrte Schlag verkürzt die Rechtsklick-Abklingzeit um 1 s pro Stufe | 2 |
  | **Liebling der Massen** (Crowd Favorite) | Treffer, Kills und Paraden füllen die Gunst um 20 % mehr pro Stufe | 3 |
- **Alter Stand: Gebaut auf dem Zweig (2026-12-08, 17 Karten, Werte T, `data/upgrades.csv`):**
  | Karte | Kategorie | Pro Stufe | Max. Stufe |
  |---|---|---|---|
  | Max HP | Werte | +20 HP | 5 |
  | Max Stamina | Werte | +20 | 5 |
  | Stamina Regeneration | Werte | +1,5/s | 5 |
  | Running Speed | Werte | +6 % | 5 |
  | Pickup Radius | Werte | +0,8 m | 3 |
  | Tap Speed | Fähigkeit (Tap) | +12 % Tempo | 5 |
  | Tap Damage | Fähigkeit (Tap) | +80 % | 5 |
  | Cleave Damage | Fähigkeit (Cleave) | +50 % | 5 |
  | Cleave Radius | Fähigkeit (Cleave) | +0,4 m | 5 |
  | Cleave Charge Speed | Fähigkeit (Cleave) | lädt 25 % schneller (vorher 20 %) | 5 |
  | Thrust Charge Speed (2026-12-09) | Fähigkeit (Stoß) | −25 % Ladezeit, Stufe 4 = sofort beim Drücken | 4 |
  | Cleave Stamina Cost | Fähigkeit (Cleave) | −4 Ausdauer | 5 |
  | Thrust Damage | Fähigkeit (Stoß) | +60 % | 5 |
  | Thrust Distance | Fähigkeit (Stoß) | +15 % Weite | 5 |
  | Thrust Stamina Cost | Fähigkeit (Stoß) | −3 Ausdauer | 5 |
  | RAGE Duration | Rage | +1,5 s | 4 |
  | RAGE Cooldown | Rage | −3 s (nie unter 5 s) | 5 |
  | RAGE Power | Rage | +20 % Schaden im Rage | 5 |
  Jede Auswahl hat mindestens 1 Werte-Karte und 1 Fähigkeits- oder Rage-Karte.
- **Karten für Rundschild und Kettenmesser (2026-12-08, je 7, Werte T).** Die Schwert-Karten oben kommen nur mit dem Schwert. Pro Waffe sind 15–17 Karten im Angebot:
  | Karte | Waffe | Pro Stufe | Max. Stufe |
  |---|---|---|---|
  | Shield Bash Damage | Schild | +60 % | 5 |
  | Shield Throw Damage | Schild | +40 % | 5 |
  | Shield Throw Range | Schild | +15 % Weite | 5 |
  | Shield Throw Stamina Cost | Schild | −4 Ausdauer | 5 |
  | Shield Charge Distance | Schild | +15 % Weite | 5 |
  | Shield Charge Stun | Schild | +0,3 s Betäubung | 5 |
  | Shield Charge Stamina Cost | Schild | −4 Ausdauer | 5 |
  | Shield Throw Charge Speed (2026-12-09) | Schild | lädt 25 % schneller | 5 |
  | Quick Shield Charge (2026-12-09) | Schild | −25 % Ladezeit des Ansturms, Stufe 4 = sofort beim Drücken | 4 |
  | Quick Throw Speed | Kettenmesser | +12 % Schnellwurf-Tempo | 5 |
  | Quick Throw Damage | Kettenmesser | +60 % | 5 |
  | Heavy Throw Damage | Kettenmesser | +40 % | 5 |
  | ~~Heavy Throw Pierce~~ | Kettenmesser | entfällt (2026-12-09: der schwere Wurf durchbohrt jetzt alle) | – |
  | Heavy Throw Charge Speed (2026-12-09) | Kettenmesser | lädt 25 % schneller | 5 |
  | Chain Range | Kettenmesser | +2 m | 4 |
  | Chain Pull Damage | Kettenmesser | +50 % | 5 |
  | Chain Pull Stamina Cost | Kettenmesser | −3 Ausdauer | 5 |
  | Chain Pull Charge Speed (Fabi 2026-12-09) | Kettenmesser | −25 % Ladezeit des Kettenzugs, Stufe 4 = sofort voll (nur antippen, immer voller Schaden) | 4 |
- ~~**Lade-Karten**~~ (seit der vierten Runde (2026-12-09) raus, es gibt kein Aufladen mehr) **(Fabi 2026-12-09, dritte Runde, gebaut):** Gegen Ende soll sich Laden wie ein längeres Klicken anfühlen, nicht wie Halten. Jede Waffe hat eine LMB-Lade-Karte (+25 % Tempo pro Stufe, 5 Stufen = 2,25-fach) und eine RMB-Lade-Karte (−25 % Ladezeit, Stufe 4 = **RMB geht sofort beim Drücken los**, wie ein Ausweichen ohne Abklingzeit, nur die Ausdauer bremst). Ein Klick kürzer als 0,18 s bleibt immer ein Tap (Tap-Schutz), damit Tap-Spieler nicht aus Versehen laden.
- **Verwandlungs-Karten seit der vierten Runde (2026-12-09): je eine pro Waffe für LMB, RMB und Ulti, seit 2026-12-24 eine zweite für den RMB** (Werte T in `balance.json` unter `transforms`):
  | Karte | Waffe | Wirkung |
  |---|---|---|
  | **Sprungschlag** (LMB) | Schwert | Jeder Cleave wird zum Sprung zum Punkt unter dem Fadenkreuz (max. 6 m) mit Schockwelle bei der Landung (Radius 4 m, 40 Schaden × Cleave Damage) |
  | **Wirbelstoß** (RMB, neu) | Schwert | Am Ende des Stoß-Dashs dreht sich der Gladiator und trifft alle im Umkreis 3,5 m (Schaden wie der Stoß) |
  | **Blutspur** (RMB, 2026-12-24) | Schwert | Der Stoß-Dash hinterlässt eine Spur, die 2 s liegen bleibt. Wer darauf steht, bekommt alle 0,5 s 15 Schaden × Thrust Damage. Mehrere Spuren übereinander zählen einfach |
  | **Vortex** (Ulti, neu) | Schwert | Der Klingensturm zieht Gegner im Umkreis 9 m zu sich in den Wirbel |
  | **Ricochet Shield** (LMB) | Schild | Der Schildwurf springt von Gegner zu Gegner (bis 5 Ziele) |
  | **Bulldozer** (RMB) | Schild | Der Ansturm schiebt die Gegner vor sich her, am Ende fliegen sie weg (+20 Schaden) und sind **2 s betäubt** (Fabi 2026-12-09, vierte Runde: damit sie nicht sofort zurückschlagen, Zeit für den Linksklick) |
  | **Schockwelle** (RMB, 2026-12-24) | Schild | Am Ende des Ansturms fliegen alle im Umkreis 4 m 2,5 m weg und sind 1 s betäubt, kein Schaden |
  | **Nachbeben** (Ulti, neu) | Schild | Das Schildbeben bebt 2 weitere Male (im Abstand von 1 s, je 60 % Schaden, betäubt erneut) |
  | **Fan of Knives** (LMB) | Kettenmesser | Jeder Messerwurf wirft 3 Messer im Fächer (12°), die Seiten-Messer machen 70 % Schaden |
  | **Chain Reaction** (RMB) | Kettenmesser | Tötet der Kettenzug sein Ziel, hakt die Kette sofort beim nächsten Gegner ein (bis 3 Mal) |
  | **Würgekette** (RMB, 2026-12-24) | Kettenmesser | Überlebt das Ziel den Kettenzug, ist es 1,5 s gefesselt (betäubt, zwei Kettenringe um den Körper) |
  | **Endloser Reigen** (Ulti, neu) | Kettenmesser | Jeder Kill im Todesreigen markiert den nächsten Gegner im Umkreis 12 m (bis 20 Ziele insgesamt) |
  Gestrichen: Piercing Thrust (jetzt Grundregel des Stoßes), Blink Chain (der Kettenzug ist jetzt immer so schnell).
- **Alter Stand: Verwandlungs-Karten (Fabi 2026-12-09, §12 #27, gebaut, Werte T in `balance.json` unter `transforms`):** Kategorie Verhalten, Stufe max. 1, Gewicht 8 (Werte-/Waffen-Karten 10). Sie ändern, wie eine Fähigkeit funktioniert:
  | Karte | Waffe | Wirkung |
  |---|---|---|
  | **Ricochet Shield** | Schild | Der Schildwurf springt beim ersten Treffer zum nächsten noch nicht getroffenen Gegner (bis 8 m weiter), bis 5 Ziele getroffen sind, dann fliegt er zurück |
  | **Bulldozer** | Schild | Der Schildansturm schiebt die Gegner vor sich her statt zur Seite. Am Ende fliegen sie 4 m weg (+20 Schaden) und sind betäubt |
  | **Sprungschlag** | Schwert | Voll aufgeladener Cleave = Sprung zum Punkt unter dem Fadenkreuz (max. 6 m, kleiner Hüpfer) mit Schockwelle bei der Landung (Radius 4 m, 40 Schaden × Karte Cleave Damage) |
  | **Piercing Thrust** | Schwert | Der Stoß hält nicht mehr am ersten Gegner an, er trifft jeden auf der Bahn einmal und schiebt ihn zur Seite |
  | **Fan of Knives** | Kettenmesser | Der Schnellwurf wirft 3 Messer im Fächer (12° auseinander). Die Seiten-Messer haben keine Kette und machen 70 % Schaden |
  | **Chain Reaction** | Kettenmesser | Tötet der Kettenzug sein Ziel, hakt die Kette sofort beim nächsten Gegner ein (am nächsten am Fadenkreuz, Bogen 70°), bis 3 Mal, ohne Ausdauer |
  | **Blink Chain** (2026-12-09, dritte Runde) | Kettenmesser | Der Kettenzug ist immer sofort voll und geht beim Drücken los, der Haken fliegt 400 m/s, der Zug 140 m/s (fast ein Teleport), +8 m Reichweite. Zusammen mit der grünen Leiste: von Gegner zu Gegner durch die Arena springen |
- **HP-Leiste „tot mit einem Kettenzug“ (Fabi 2026-12-09, gebaut):** Mit dem Kettenmesser wird die HP-Leiste hellgrün statt rot, sobald ein voll aufgeladener Kettenzug den Gegner tötet (Schaden mit Karten und Rage, Segen armor eingerechnet). Seit der zweiten Runde (Fabi 2026-12-09) erscheint die grüne Leiste auch bei **unverletzten** Gegnern, sobald ein voller Zug sie tötet (vorher erst nach dem ersten Treffer). Rot und Gold bleiben für Angriffe.
- 3 Karten, Spiel pausiert. Gewichtung: mindestens 1 Werte-Karte und 1 Waffen- oder Verhaltens-Karte.
- Ursprünglicher Pool v0.1 (15 Karten; die Verhaltens-Karten kommen in M6, Frustration/Berserker-Karten passen nur ohne Rage):
  | Karte | Kategorie | Pro Stufe | Max. Stufe |
  |---|---|---|---|
  | Max-HP | Werte | +20 HP | 5 |
  | Max-Ausdauer | Werte | +20 | 5 |
  | Ausdauer-Regeneration | Werte | +1,5/s | 5 |
  | Laufgeschwindigkeit | Werte | +6 % | 5 |
  | Tap-Tempo | Werte | +10 % | 5 |
  | Sammelradius | Werte | +0,8 m | 3 |
  | Cleave-Radius | Waffe | +0,4 m | 5 |
  | Cleave-Schaden | Waffe | +15 % | 5 |
  | ~~Stoß-Abklingzeit~~ (Stoß hat seit 2026-12-02 keine Abklingzeit mehr; Ersatz offen, Vorschlag: Stoß-Ausdauerkosten −3, Entscheidung vor M6) | Waffe | ~~−0,5 s~~ | 4 |
  | **Jähzorn** | Verhalten | Frustration-Aufbau +20 % | 5 |
  | **Blutrausch** | Verhalten | Jeder Kill im Berserker verlängert ihn um 0,25 s (max. +6 s pro Berserker) | 3 |
  | **Vergeltung** | Verhalten | Erfolgreiche Parade gibt 10 Ausdauer zurück | 3 |
  | **Konterkunst** | Verhalten | Konter trifft zusätzlich alle Gegner im 2-m-Radius | 1 |
  | **Sprungschlag** (gebaut 2026-12-09, siehe Verwandlungs-Karten) | Verhalten | Voll aufgeladener Cleave wird zum Sprung zum Punkt unter dem Fadenkreuz (max. 6 m) mit Schockwelle bei der Landung (Radius 4 m, 40 Schaden) | 1 |
  | **Liebling der Massen** | Verhalten | Gunst-Aufbau +20 %, ein Treffer kostet nur ein Drittel statt der Hälfte | 3 |

### Tod und Neustart (F)
- HP = 0 → Todesbildschirm (Welle erreicht, Todesursache, neue Narbe, Hass, Knopf zur Narben-Ansicht) → Taste → neuer Run in unter 3 s.

## 4. Steuerung und Spielgefühl (Juice-Liste)

**Kamera (F): Ego-Perspektive.** Augenhöhe 2,2 m, Sichtfeld 95° (Regler 80–110°, der Spieler wählt frei). Sichtbar: Hände, Unterarme und Schwert, gezeichnet mit festem eigenem Sichtfeld, damit sie bei jedem Regler-Wert gleich im Bild sitzen. Ruhehaltung: beidhändig auf der rechten Schulter, die Spitze ragt oben rechts aus dem Bild. Fadenkreuz in Bildmitte. Kein Head-Bob (Übelkeit).
**Steuerung:** WASD laufen (relativ zur Blickrichtung) · Maus = Blick · LMB tippen/halten · RMB Stoß (halten = aufladen) · Leertaste Parade · Esc Pause/Narben-Ansicht. (Berserker hat keine Taste, er bricht automatisch aus.)
**HUD (F):** Unten links HP-Leiste (rot, am Ende der dunkelrote zurückholbare Abschnitt), darüber die Frustration-Leiste (Experiment: Rage-Leiste, HP-Leiste mit 20-%-Strich, ohne zurückholbaren Abschnitt), darunter die Ausdauer-Leiste · oben rechts Gunst-Anzeige (Lorbeerkranz, der sich füllt) · oben Mitte Welle (bis dahin: Kill-Zähler mit „+N“ für Kills auf einen Schlag, Test-Hilfe auf Fabis Wunsch) · unten am Bildrand dünne XP-Leiste · Fadenkreuz als kleiner Punkt, darum der Lade-Ring des Cleave, rechts daneben der Bogen des Stoßes (Aufladen; rot = zu wenig Ausdauer) und außen der goldene Ring des Konterfensters · Pfeile am Bildrand für Angreifer außerhalb des Sichtfelds, roter Bogen für die Richtung eines Treffers · über Gegnern eine HP-Leiste ab dem ersten Treffer (rot, weißer Streifen = gerade verursachter Schaden). **Nicht:** Kompass, Minikarte, Währung, Fähigkeiten-Leiste.

**Juice (in dieser Reihenfolge einbauen):**
1. Gegner blitzen weiß bei Treffer (0,08 s)
2. Goldenes/rotes Aufblitzen vor gegnerischen Angriffen + Bildrand-Pfeile und Richtungston für Angriffe außerhalb des Sichtfelds (golden, Pfeile und Platzhalter-Ton seit M3 drin; rot kommt mit den Magiern in M4)
3. Parade: Funken, metallischer Klang, Hitstop 0,08 s, 0,1 s Zeitlupe, Schwert federt im Bild zurück
4. Rückstoß: Tap 0,5 m, Cleave 2,5 m, Stoß 1 m, Parade 1 m. Tote Gegner kippen vom Treffer weg um (eingebaut 2026-12-02, Fabi: „sonst sehe ich nicht, ob er tot ist“)
5. Hitstop nur bei Cleave-Treffer (0,06 s), Konter, kritischem Treffer und Elite-/Boss-Kill; global max. einmal pro 0,15 s
6. Kamera-Rückstoß **sparsam**: nur kurze Dreh-Kicks (max. 1,5°), kein Positions-Wackeln (Übelkeit in Ego-Perspektive). Stärke im Menü regelbar. Anlässe: Cleave, Konter, Phalanx-Parade, Riese-Stampfer, Berserker-Ausbruch
7. Schwert und Hände sichtbar schwingen; Lade-Anzeige beim Halten (Klinge glüht und Ring am Fadenkreuz, beides schon da; Ton steigt)
8. Schwertspur beim Schlag, Staub- oder Windspur beim Stoß-Dash
9. Treffergeräusch mit zufälliger Tonhöhe ±10 %
10. Speerkämpfer: Kampfschrei beim Speer-Senken, Staubspur im Ansturm
11. Frustration ab 80 %: Leiste pulsiert, tiefes Knurren, Bildränder dunkeln ein (Vorwarnung vor dem Ausbruch)
12. Berserker-Ausbruch: Schrei, roter Bildrand, Herzschlag, Sichtfeld weitet sich kurz um 5°; zurückgeholte HP füllen den dunkelroten Abschnitt sichtbar auf
13. Publikum: Jubel bei 5+ Kills in 1 s und bei Kontern; **enttäuschtes Raunen, wenn ein Treffer die Gunst halbiert**; Jubelsturm beim Geschenk
14. Zeitlupe 0,5 s beim Kill des Riesen

## 5. Content-Pipeline / Balance-Werkzeug

- **Alle Zahlen** in `data/balance.json` (Spieler, Kamera, Ausdauer, Schwert, Parade, Angriffs-Token, Frustration, Berserker, Kill-Heal, Gunst, Geschenke, Narben, Gegner). Kein Zahlenwert im Code.
- **Wellen** in `data/waves.csv`: `welle, zeit_s, gegner_typ, anzahl, tor, intervall_s`. In Google Sheets editierbar, als CSV exportieren.
- **Upgrades** in `data/upgrades.csv`: `id, name, kategorie, waffe_tag, wert_pro_stufe, max_stufe, gewicht`. `kategorie` = `werte`/`waffe`/`verhalten`. Das Feld `waffe_tag` (`alle`/`schwert`/`schild`/`kette`) existiert ab v0.1, damit das Kettenmesser später keine Umbauten braucht. Seit 2026-12-08 bietet die Kartenwahl nur Karten mit `alle` oder der Waffe des Runs an.
- **Narben-Positionen** in `data/scars.csv`: `gegner_typ, slot (1–5), koerperstelle, position_xyz`.
- **Texte** (Todesbildschirm, Karten, Geschenke, Narben) in `data/texts.csv`: `id, en` (Spalte `de` später möglich).
- Debug-Tasten: F1 Welle überspringen · F2 Level-up auslösen · F3 Frustration voll · F4 FPS und Gegnerzahl anzeigen · F5 Narbe vom zuletzt treffenden Gegnertyp · F6 Gunst voll · F7 Speichern zurücksetzen.

## 6. Systeme in Bau-Reihenfolge

1. Arena (Graukasten) + Ego-Kamera + Maus-Blick + Fadenkreuz + Bewegung, Regler für Sichtfeld und Mausempfindlichkeit
2. Gegner-Grundgerüst: Steering, Separation (räumliches Raster), Kontaktschaden als Platzhalter
3. Performance-Test mit 100 Gegnern
4. Schwert mit sichtbaren Händen: Tap → Cleave → Stoß-Dash, Ausdauer
5. HP, Tod, Neustart
6. Gegner-Angriffe mit Vorwarnung (golden/rot), Angriffs-Token, Bildrand-Pfeile + Richtungston, Parade + Konter
7. Wellen-System aus `waves.csv`, Tore
8. Schildträger + Speerkämpfer + Hofmagier
9. XP-Kugeln, Level-up, 3-Karten-Auswahl aus `upgrades.csv` (erst Werte- und Waffen-Karten)
10. Frustration-Leiste + automatischer Berserker + Kill-Heal + Heil-Reserve
11. Gunst-Leiste + Geschenke *gebaut 2026-12-27*
12. Verhaltens-Karten (Blutrausch, Vergeltung, Konterkunst, Sprungschlag, Liebling der Massen; Jähzorn entfällt, F-013) *gebaut 2026-12-24*
13. Riese (Boss) + Riesentor + Rekruten-Nachschub
14. Narben + Hass (Speichern/Laden), Todesbildschirm, Haupt- und Pausenmenü mit Narben-Ansicht, Run-Log
15. Juice-Pass

## 7. Monetarisierung (Stub)

Premium auf Steam, einmaliger Kaufpreis, keine Mikrotransaktionen. Preis wird nach v0.2 festgelegt. In v0.1 nichts bauen.

## 8. Analytics (Stub)

Lokale Datei `user://runs.jsonl`, eine Zeile pro Run:
`{datum, run_nr, dauer_s, welle_erreicht, todesursache, toedlicher_treffer_aus_sichtfeld (ja/nein), narben_vorher{typ:anzahl}, neue_narbe, gewaehlte_upgrades[], treffer_erlitten{im_sichtfeld, ausserhalb}, paraden{erfolg,fehl}, speer_anstuerme{pariert,ausgewichen,getroffen}, berserker_ausbrueche, hp_zurueckgeholt, geschenke{wein,fleisch,trauben}, kills_pro_angriff{tap,cleave,stoss,konter,sprungschlag}}`.
Dient dem Playtest-Abgleich mit §1. Besonders wichtig für die Ego-Perspektive: Wie viele Treffer kommen von außerhalb des Sichtfelds? Keine Netzwerk-Übertragung in v0.1.

## 9. Technische Vorgaben

- Engine (F): Godot 4.x (aktuelle stabile Version), GDScript, 3D.
- Zielplattform: Windows-PC, Maus + Tastatur. Ziel 60 FPS bei 60 Gegnern (Test mit 100 als Reserve).
- **Kamera als eigenes Modul (F):** eigene Szene `CameraRig`. Alle Ziel-Logik (Stoß-Richtung, Sprungschlag, Parier-Richtung, Bildrand-Pfeile) fragt nur über eine Funktion (`get_aim_ray()`, `get_view_forward()`) ab, nie direkt die Kamera. Saubere Trennung, und Sichtfeld, Augenhöhe und Kamera-Rückstoß lassen sich an einer Stelle tunen.
- **Animations-Strategie (F):**
  - Spieler: Es gibt nur Hände, Unterarme und Schwert. Im Prototyp ohne Skelett, alle Bewegungen als Keyframes direkt im Godot-`AnimationPlayer`. Ein Ganzkörper-Modell braucht es nur für die Narben-Ansicht im Menü, und dort nur in einer stehenden Pose.
  - Gegner: In der Ego-Perspektive sind Gegner groß im Bild und ihr Ausholen ist das, was man pariert. **Hier liegt der eigentliche Animationsaufwand.** Alle menschlichen Gegnertypen teilen ein Skelett und einen Grund-Satz (Laufen, Taumeln, Treffer, Betäubt, Tod). Nur die Angriffe sind typ-spezifisch. Das goldene/rote Aufblitzen trägt die Lesbarkeit, damit die Animationen einfacher sein dürfen.
- Spieltexte auf Englisch, alle Texte aus `data/texts.csv`.
- Gegner ohne `NavigationAgent3D` (offene Arena, Steering reicht).
- Objekt-Pools für Gegner, XP-Kugeln, Geschosse und Geschenke (kein Erzeugen/Löschen im Kampf).
- Speicherstand (Narben mit Typ, Run-Nr., Welle, Datum) in `user://save.json`.
- Assets: nur Graukasten-Formen und per Code erzeugte Platzhalter.

## 10. Meilensteine mit Abnahmekriterien

| # | Inhalt | Abnahme |
|---|---|---|
| M0 | Projekt, Arena, Ego-Kamera, Maus-Blick, Fadenkreuz, Bewegung, Regler für Sichtfeld und Mausempfindlichkeit | Läuft flüssig, Blick reagiert ohne Verzögerung, man blickt sichtbar über Kopfhöhe der Gegner-Platzhalter |
| M1 | Performance-Test: 100 Kapsel-Gegner verfolgen den Spieler | ≥ 60 FPS mit F4-Anzeige, keine Gegner-Klumpen |
| M2 | Schwert mit sichtbaren Händen + Ausdauer + HP/Tod/Neustart | Jeder Angriff trifft Rekruten, keiner tötet sie allein (3 Taps oder voller Cleave + Stoß); voller Stoß hält am ersten Gegner und tötet einen Magier; tote Gegner kippen um; Ausdauer leer → Cleave und Stoß gesperrt, Tap geht immer |
| M3 | Gegner-Angriffe mit Vorwarnung, Angriffs-Token, Bildrand-Pfeile, Parade, Konter | Parade blockt mehrere gleichzeitige Treffer von vorne; Fehlparade wird spürbar bestraft; Konter tötet Rekruten mit einem Schlag; **jeder Angriff von außerhalb des Sichtfelds wird vorher per Pfeil und Ton angezeigt** |
| M4 | Wellen aus CSV, 4 Gegnertypen, Tore | 8 Wellen laufen ohne Pause durch; Magier halten Abstand; Phalanx-Ansturm mit einer Parade stoppbar; Speerkämpfer stürmt nie von hinten; **Test: in Welle 5 ohne Parade mitten in die Menge laufen und nur tappen → tot in unter 5 s**. *Gebaut 2026-12-07 (Experiment-Zweig):* Seit dem Rage-Experiment gilt der Test mit verbrauchtem Rage (tot nach ca. 2,5 s). Mit bereitem Rage überlebt man länger (Lebensraub), ist aber spätestens 5 s nach dem Rage-Ende tot (§12 #22) **Seit der vierten Runde (2026-12-09) (stärkerer Spieler, nur LMB halten): unter 8 s. Seit 2026-12-10 (kleinere Treffer, höchstens 2 pro Salve, Fabi will mehr Kontrolle): unter 10 s.** |
| M5 | XP, Level-up, Frustration + automatischer Berserker + Kill-Heal mit Heil-Reserve (Experiment: Rage-Modus ist schon gebaut, siehe §12 #14) | Level-ups ca. 10× pro Run; Test "absichtlich Schaden nehmen bis zum Ausbruch" endet **immer** mit weniger HP als vorher (gilt mit Rage nicht mehr, dort begrenzt das Abklingen). *Gebaut 2026-12-07 (Experiment-Zweig):* XP-Kugeln, Level-up, Kartenwahl mit den 6 Werte- und 2 Waffen-Karten. Aus `waves.csv` gerechnet: 13 Level-ups, wenn man alle 8 Wellen schafft und alles einsammelt, 10 bis Welle 6 (§3 Level-up) |
| M6 | Gunst + Geschenke, Verhaltens-Karten | Ein Treffer halbiert die Gunst sichtbar und hörbar; jedes Geschenk wirkt messbar; jede Verhaltens-Karte sichtbar wirksam. *Stand 2026-12-27 (Experiment-Zweig):* **alles gebaut** (Gunst als Pflicht-Leiste, Karten, Geschenk-Wurf), Fabis Test fehlt noch. Der Jubel ist noch ohne Ton (kommt mit dem Juice in M8). „Ein Treffer halbiert die Gunst“ gilt mit der Pflicht-Leiste nicht mehr |
| M7 | Riese + Riesentor + Rekruten-Nachschub, Narben + Hass gespeichert, Todesbildschirm, Haupt-/Pausenmenü mit Narben-Ansicht, Run-Log | Riese besiegbar; Heilung im Berserker auch im Boss-Kampf möglich; Narben bleiben nach Neustart des Spiels erhalten; Rekruten-Narben an den eigenen Händen sichtbar; Narben-Ansicht zeigt jede Narbe mit Infokasten; Tod vor Welle 3 gibt keine Narbe; `runs.jsonl` wird geschrieben |
| M8 | Juice-Pass, Playtest-Build (.exe) | Alle 14 Juice-Punkte drin; Build startet auf einem fremden PC |

## 11. Verifikation

- Pro Meilenstein: Abnahmekriterium selbst prüfen, Screenshot nach `docs/screenshots/`, Commit.
- Playtest nach M8: 3–5 Personen, je 3 Runs, danach 6 Fragen (übermächtig 1–5, Tod fair ja/nein, von hinten überrascht ja/nein, Übelkeit ja/nein, nervigster Moment, 4. Run freiwillig?).
- `runs.jsonl` aller Tester gegen die Tabelle in §1 auswerten.
- **Entscheidungspunkt Kamera:** Fallen "Tod war fair" oder "von hinten überrascht" durch, wird zuerst an Pfeilen, Tönen und Angriffs-Token nachgebessert. Hilft das nicht: weniger gleichzeitige Gegner und breiteres Sichtfeld. Third-Person ist wegen des Animationsaufwands keine Option.

## 12. Offene Fragen (mit Standard)

**Stand 2026-12-24: Alle Fragen hier sind entschieden oder durch den Bau erledigt** (Fabi: „Alles ok“, F-001 bis F-021 in `ENTSCHEIDUNGEN.md`). Neue Fragen kommen in `FRAGEN.md`. Die Tabellen bleiben als Begründung stehen; steht darin etwas anderes, gilt `ENTSCHEIDUNGEN.md`. Alter Einleitungstext: Entschiedene Punkte stehen in `ENTSCHEIDUNGEN.md`. Für v0.1 ist nichts mehr offen. Die folgenden Fragen betreffen die Zeit nach dem Playtest.

| # | Frage | Standard bis zur Entscheidung |
|---|---|---|
| 1 | **Entschieden 2026-12-24 (F-017).** Asset-Regel lockern: neben CC0 auch gekaufte/kostenlose Assets, deren Lizenz kommerzielle Nutzung in Godot erlaubt? | Ja, ab v0.2. Bedingungen in `docs/ASSET-PLAN.md`. `CLAUDE.md` wird erst nach Fabis Ja geändert |
| 2 | **Entschieden 2026-12-24 (F-018).** Grafikstil? **Fabi 2026-12-08:** Retro-3D gefällt ihm nicht („creepy Vibes“). Lieber Low-Budget, aber nicht retro, mit Fokus auf Effekten (Blutspritzer, Physik) und Sound statt auf Modellen, Richtung TABS oder „How they built the pyramids“. „Wir können es ja mal beides probieren“ | Stiltest mit beiden Richtungen nach dem v0.1-Playtest (`docs/ASSET-PLAN.md`). Favorit jetzt: stilisiertes Low-Poly mit viel Effekt statt Retro-3D |
| 3 | **Entschieden 2026-12-24 (F-008).** Kettenmesser: Unverwundbarkeit beim Zug? Reset-Sperre? | **Gebaut 2026-12-08 (Experiment):** keine Unverwundbarkeit, keine Sperre. Ein Kill mit dem Zug gibt die Ausdauer zurück, ein Fehlwurf kostet sie. Nach dem Playtest prüfen, ob Ketten von Kill zu Kill zu stark sind **Seit der vierten Runde (2026-12-09):** Abklingzeit 2 s, ein Kill macht den Kettenzug sofort wieder bereit, ein Fehlwurf kostet 0,5 s. |

**Neu aus Fabis Brainstorm (2026-12-02), betreffen v0.1, Entscheidung vor M4:**

| # | Frage | Standard bis zur Entscheidung |
|---|---|---|
| 4 | ~~Wo stehen die Hofmagier?~~ **Entschieden (Fabi, 2026-12-03): (a) in der Arena**, damit auch der Schwertkämpfer sie erreicht (Stoß-Dash). Keine Tribüne. Ihr Verhalten regelt jetzt #18. Alter Text: | **Wo stehen die Hofmagier?** (Fabi, 2026-12-02: „relativ weit außen, nie in der Gruppe, immer dahinter“, als Platzhalter umgesetzt: Magier weichen der Menge aus. Offen bleibt, ob sie später „aus der Tribüne“ kommen.) (a) wie bisher in der Arena: laufen, halten 10–14 m, Geschoss 15 Schaden; (b) kommen einmal rein und bleiben dann als feste „Türme“ stehen; (c) **auf der Tribüne**: Der König betrügt heimlich, das Volk sieht es nicht. Sie verstärken die Gegner (z. B. mehr Reichweite, größer) und schwächen den Spieler, werden ihm markiert angezeigt und lassen sich nur per Wurf ausschalten (einen Wurf gibt es seit 2026-12-02 nur noch beim Rundschild, #9) | (a) wie in §3 |
| 5 | **Entschieden 2026-12-24 (F-016).** **Bogenschütze** als zusätzlicher Fernkämpfer in der Arena: steht ca. 1,8–2× so weit weg wie die Magier, lädt sichtbar auf, der Pfeil trifft immer, außer man pariert rechtzeitig. Hängt an #4: Ziehen die Magier auf die Tribüne, fehlt in der Arena die Fernschaden-Quelle, die das Kiten im Kreis bestraft. Dann würde der Bogenschütze diese Rolle übernehmen. **Fabis Tendenz (M2-Test):** Bogenschützen kommen erst später im Run, wenn der König offen betrügt (Eskalation, siehe PARKPLATZ) | Kein Bogenschütze in v0.1 (Feature-Freeze) |
| 6 | **Entschieden 2026-12-24 (F-006).** **Hält die Menge den Spieler fest?** Wer eingekesselt ist, kommt nicht mehr raus und stirbt (Vorbild: späte Stages in Megabonk/Vampire Survivors), statt dass er sie beiseiteschiebt | Spieler schiebt die Menge beiseite (ENTSCHEIDUNGEN, T). Die Gegner-Angriffe stehen seit M3: **jetzt im Spiel prüfen, Entscheidung vor M4** |
| 7 | **Gegner folgen vereinzelt, Klumpen nur durchs Kiten:** Die Gegner sollen nicht als eine Traube folgen. Große Gruppen entstehen nur, wenn der Spieler sie bewusst im Kreis zusammenführt. Damit ist der Cleave (keine Ziel-Begrenzung) nur bei gutem Spiel stark. Mittel: Wellen auf alle 4 Tore verteilen, mehr Abstand zwischen den Gegnern, Angriffs-Token | Tuning beim Wellen-Bau (M4) |

**Neu aus Fabis Brainstorm nach dem M2-Test (2026-12-02, Waffen-Umbau). Nichts davon ist gebaut:**

| # | Frage | Standard bis zur Entscheidung |
|---|---|---|
| 8 | ~~Schwert ohne Wurf, dafür Stoß-Dash auf RMB~~ **Entschieden und gebaut (2026-12-02), siehe §3 und ENTSCHEIDUNGEN.** Fabi: hält am ersten Gegner an (nicht durch die Menge). Noch offen: Überschneidung mit der Karte „Sprungschlag“ (auch ein Heranspringen mit dem Schwert), Entscheidung vor M6 | – |
| 9 | **Rundschild als eigene Waffe** (ersetzt die Bumerang-Idee): LMB tippen = Schildschlag, LMB halten = Schild werfen. Es fliegt geradeaus aufs Ziel und prallt zurück zum Spieler (wie der heutige Schwertwurf, nur ohne Magie-Erklärung). Strategie: neben oder hinter sich werfen und sich so stellen, dass der Rückweg durch die Menge geht. RMB = Schildansturm: kurzer Dash, wenig Schaden, betäubt. Aufgeladen = weiter und längere Betäubung. Schild-Dash weiter als Schwert-Dash. Parade mit Schild etwas stärker | **Gebaut 2026-12-08 (Experiment, #24)** wie beschrieben, Werte in §3 „Rundschild“ |
| 10 | ~~Erledigt 2026-12-09: Es gibt kein Aufladen mehr, RMB hat eine Abklingzeit (§3 Abklingzeiten).~~ **RMB bei allen Waffen aufladbar** (beim Schwert so gebaut, siehe §3): Tippen geht immer, kostet gleich viel Ausdauer, wirkt aber schwächer (Schwert: weniger Schaden und kürzer, Schild: kürzere Betäubung, Kettenmesser: volle Reichweite, aber kein Kill = kein Reset). Später machen Karten das Tippen stark genug für Kills („Meilenstein-Gefühl“). Dazu 2 Karten für kürzere Aufladezeit (LMB und RMB) | **Gebaut 2026-12-08** für Schild und Kettenmesser (Tippen: kürzerer Ansturm und kürzere Betäubung, Kettenzug mit voller Reichweite, aber weniger Schaden) |
| 11 | **Entschieden 2026-12-24 (F-007).** **Blocken + perfekte Parade:** Leertaste halten = Blocken (man nimmt etwas Schaden), Leertaste im richtigen Moment = Parade (kein Schaden, Konterfenster). Für Spieler, die das Timing noch nicht können (Speerkämpfer!). Fabi verwirft das Zurückholen von Leben wie in „Lies of P“: Hier gibt es zu wenig Druck, man würde nur blocken und zurückschlagen. **Offen:** Was kostet Blocken (Ausdauer pro Treffer? sonst stellt man sich blockend in die Menge)? Gilt die Horden-Regel auch beim Blocken? **M3 ist mit dem Standard gebaut** (Parade nur per Timing). Blocken ließe sich ohne Umbau ergänzen (Leertaste gehalten nach dem Parierfenster). Entscheidung nach Fabis M3-Test | Parade wie in §3 (nur Timing, Fehlparade 0,4 s Erholung) |
| 12 | ~~Erledigt 2026-12-09: keine Ausdauer mehr.~~ **Erschöpfung:** In den letzten 10–20 % Ausdauer (oder bei 0) läuft der Gladiator langsamer, weil er sich erholen muss. Soll Kiten bestrafen | Nein. Erst prüfen, wenn Magier schießen und Speerkämpfer stürmen (M3/M4). Fehlt dann noch Druck, eher „erschöpft bei 0“ als eine versteckte Schwelle |
| 13 | ~~Kettenmesser schon jetzt zum Testen~~ **Entschieden (Fabi, 2026-12-02): warten**, bleibt v0.2 wie in §2 | – |

**Neu aus Fabis Nachricht nach dem M3-Test (2026-12-03). Gebaut auf dem Zweig `experiment/rage-balance`, `main` ist unverändert:**

| # | Frage | Standard bis zur Entscheidung |
|---|---|---|
| 14 | **Entschieden 2026-12-24 (F-002).** **Experiment übernehmen?** Rage-Modus statt Frustration/Berserker, frühe Balance (5 Taps), Salve oder Lücke, Konter-Stich, Test-Phasen im Pausenmenü (alles in §3 als „Experiment“ markiert). Ja = Merge in `main`, die alten Abschnitte Frustration/Berserker/Kill-Heal werden gestrichen, M5 wird angepasst | `main` bleibt beim alten Stand, bis Fabi entscheidet |
| 15 | **Entschieden 2026-12-24 (F-003).** **Lebensraub pro Treffer oder pro Kill?** Fabi war unentschieden | Pro Treffer (Begründung in §3 Rage-Modus) |
| 16 | **Entschieden 2026-12-24 (F-003).** **Ist Rage zu stark oder zu schwach?** Rechnung Early: 8 s Rage mit Taps (≈ 3 Taps/s × 8 HP) heilt bis zu ca. 60 HP, wenn man ununterbrochen trifft. Stellschrauben in balance.json unter `rage` | Startwerte wie in §3, im Playtest tunen |

**Neu aus Fabis Nachricht beim Test des Experiments (2026-12-03, zweiter Teil). Grundproblem: „Ich laufe seit 5 Minuten im Kreis“, Wegrennen und Ausdauer aufladen ist zu sicher. Rage bleibt drin.**

| # | Frage | Standard bis zur Entscheidung |
|---|---|---|
| 17 | **Entschieden 2026-12-24 (F-004).** **Gebaut als Experiment (2026-12-05), Werte wie Claudes Vorschlag, siehe §3 Gunst.** **Gunst als Pflicht-Leiste** (Fabis Richtung): eigene Leiste neben den HP. Sie **sinkt ständig**. Treffer füllen etwas, Kills mehr, Paraden auch. **Bei 0 schockt der König den Gladiator** (Implantat, siehe docs/STORY.md) → Run vorbei. Über 100 gibt es eine **Überladung bis 120**, dort steigt sie langsamer. Wer 120 erreicht, bekommt eine Belohnung (Geschenk) und springt zurück auf 100. Ersetzt den Kombo-Teil und „Treffer halbiert die Gunst“. **Vorschlag Claude (T):** Start 60, sinkt 2 pro Sekunde (aus 60 nach 30 s leer), Treffer +1, Kill +4, Parade +3, Konter-Kill +6. Erste 5 s jeder Welle sinkt nichts. Ab 25 Buhrufe und blinkende Leiste. Fernkampf-Treffer zählen genauso (Fabi: Fern und Kiten werden gleich behandelt, die Magier bestrafen das, #18) | Auf dem Zweig gebaut. Offen: Bleibt es so? Zu streng oder zu locker? |
| 18 | **Entschieden 2026-12-24 (F-005).** **Gebaut als Experiment (2026-12-05), Werte wie Claudes Vorschlag, siehe §3 „Hofmagier zaubern“.** **Magier-Regel „Nahkampf oder nicht“** (Fabi): Bekommen Gegner in der Nähe des Spielers regelmäßig Schaden (Nahkampf), wirken die Magier **Buffs auf ihre Kollegen** (Schaden, Tempo, Verteidigung). Sonst (Kiten, Fernkampf, Zeit schinden) **verfluchen sie den Spieler**: zufällige Flüche, nicht ausweichbar, z. B. Brennen (Schaden über Zeit), Verlangsamung. Schwertkämpfer haben es dadurch im Nahkampf schwerer, Fernkämpfer (Messer, Schild) müssen zuerst die Magier töten. **Vorschlag Claude:** „Nahkampf“ = der Spieler hat in den letzten 3 s einen Gegner im Umkreis von 3 m getroffen (T). Die Magier zeigen ihren Modus farbig (Buff blau, Fluch lila), damit man die Regel sieht. Ein Fluch braucht 1,5 s sichtbares Wirken (lila Kreis über dem Magier) und bricht ab, wenn der Magier stirbt. Flüche sind über ein Symbol neben der HP-Leiste zu sehen | Auf dem Zweig gebaut. Offen: Bleibt es so? Zu stark oder zu schwach? |
| 19 | **Entschieden 2026-12-24 (F-016).** **Bogenschützen** (Fabi, ergänzt #5): Pfeile sind ausweichbar, evtl. parierbar. Weniger wichtig als die Magier, kommen nach ihnen | Kein Bogenschütze in v0.1, frühestens nach den Magiern |
| 20 | ~~Aufladen = stehen bleiben~~ **Entschieden (Fabi 2026-12-08): wieder raus**, es zerstört das Spielgefühl. `sword.charge_move_factor` = 1,0. Ausgleich über den Schwierigkeits-Hebel (Gegner-Schaden pro Welle, §3 Wellen) | – |
| 21 | ~~Erledigt 2026-12-09: keine Phalanx mehr, Speerkämpfer kommen nacheinander.~~ **Phalanx ohne Parade:** Zählt nur ein Treffer (25 + Rückstoß, die anderen laufen ins Leere) oder trifft jeder Speerkämpfer einzeln (3–5 × 25 = meist tot)? | Ein Treffer zählt (M4 so gebaut). Seitlich ausweichen geht bei der breiten Front kaum, die Parade bleibt die Antwort |
| 22 | **Entschieden 2026-12-24 (F-003).** **Rage gegen „mitten in der Menge nur tappen“:** In Mid (Tap 50) heilt der Lebensraub 20 HP pro Tap. Mit frischem Rage überlebt man in Welle 5 die Menge manchmal die ganzen 8 s. Gewollt (Rage = Comeback), oder soll der Lebensraub im Gedränge schwächer sein? | Bleibt so. Der M4-Check prüft „ohne Rage tot in unter 5 s“ und „tot spätestens 5 s nach Rage-Ende“ |
| 23 | **Wie wächst der Grundschaden ohne Test-Phasen?** (M5, 2026-12-07) Die 8 Karten aus KONZEPT geben keinen Schaden auf alle Angriffe (nur Cleave-Schaden +15 %). Seit dem Experiment braucht ein Rekrut aber 5 Taps, in späten Wellen wäre das zu zäh. Möglichkeiten: (a) Phasen bleiben als „Stärke der Welle“, (b) neue Karte „Schaden“ (z. B. +25 % auf alles, 5 Stufen), (c) Gegner-HP sinkt nicht, dafür steigt der Schaden über Narben/Hass | **Entschieden (Fabi 2026-12-08):** Schaden pro Fähigkeit über eigene Karten (§3 Level-up), keine allgemeine Schadens-Karte, kein Spieler-Schaden aus den Phasen |

**Neu aus Fabis Nachricht vom 2026-12-08:**

| # | Frage | Standard bis zur Entscheidung |
|---|---|---|
| 24 | ~~**Waffenauswahl jetzt schon?**~~ **Entschieden (Fabi, 2026-12-08): „Jetzt bauen“.** Alter Text: (Fabi: „jetzt könnten wir auch mal so langsam die Waffenauswahl einführen, oder? Dass wir das Schild und das Messer einführen.“) Widerspricht §2 (Rundschild und Kettenmesser sind v0.2). Größere Änderung am Umfang | Gebaut auf dem Experiment-Zweig, siehe §3 „Waffenwahl“ |
| 25 | **Entschieden 2026-12-24 (F-016).** **Dauernder Skill-Check** (Fabi): In regelmäßigen Abständen Angriffe, denen man ausweichen (Stoß-Dash) oder die man parieren muss, mit Ton und Richtungspfeil, am Anfang noch nicht so strafend. Teilweise da (Speer-Ansturm, Magier-Kugel, Warnton und Pfeile). Möglich: eigener Fernangriff (Wurfspeer, Pfeil), der in festen Abständen aus einer Richtung kommt | Nach dem Playtest der Wellen. Bogenschützen (#19) wären der passende Gegner dafür |
| 26 | **Entschieden 2026-12-24 (F-011).** **One-Shots spät im Run?** (Fabi: „irgendwann wird man auch geoneshottet“) Gegner-Schaden in Welle 8 ist jetzt ×2,5 (Rekrut 20, Schildträger 50, Speer-Ansturm 62). Ein echter One-Shot bräuchte ca. ×12 | ×2,5 in Welle 8, im Playtest nachschärfen |
| 27 | ~~**Verwandlungs-Karten: Fähigkeiten ändern ihre Funktionsweise**~~ **Entschieden und gebaut (Fabi 2026-12-09, „kannst du eigentlich alles so umsetzen“), siehe §3 „Verwandlungs-Karten“.** Gebaut: Ricochet Shield, Bulldozer, Sprungschlag, Piercing Thrust, Fan of Knives, Chain Reaction. **Abgelehnt:** *Whirlwind* (Fabi: Wir spielen in First Person und kiten die Gegner so, dass sie vor uns stehen, eine 360°-Drehung ergibt keinen Sinn) und *Harpoon* (Fabi: Das Messer ist Einzelziel-Schaden auf Distanz, im Nahkampf sind wir schwächer, also wollen wir Gegner nicht zu uns ziehen) | Gebaut |
| 29 | **Entschieden 2026-12-24 (F-012).** **Tempo im Endgame (Fabi 2026-12-09):** Es fühlt sich noch langsam an. Bei Vampire Survivors/Megabonk wird es gegen Ende schnell, immer mehr Gegner, immer mehr passiert. In der Ego-Perspektive schwerer darzustellen. Gebaut: Lade-Karten (Laden wird zum Klicken), RMB ohne Ladezeit, stärkeres Messer. Vorschläge: mehr und schwächere Rekruten in späten Wellen (mehr Kills pro Schlag), Laufen-Karte stärker, Kill-Kombo-Zähler mit Bonus-Tempo, kürzere Erholung nach Angriffen im Rage | Nach Fabis Endgame-Playtest |
| 30 | **Entschieden 2026-12-24 (F-012).** **Masse statt Schaden? (Fabi 2026-12-09, vierte Runde: „die Gegner skalieren eigentlich nicht über ihren eigenen Damage, sondern über die Masse, oder?“)** Ja. Gebaut: max. 90 statt 60 Gegner gleichzeitig, 50 % mehr Rekruten in Welle 3–8, Gegner-Schaden nur noch bis ×1,6 statt ×2,5. Der Spieler wird über LMB ohne Abklingzeit, Karten und Ulti „OP“, die Menge hält dagegen | Im Playtest prüfen: Bildrate mit 90 Gegnern, ob es spät noch gefährlich ist |
| 31 | **Entschieden 2026-12-24 (F-014).** **Weitere Rechtsklick-Varianten (Fabi 2026-12-09, vierte Runde: „ein paar Versionen für die Rechtsklicke ausdenken“).** Gebaut: Wirbelstoß (Schwert), Bulldozer mit Betäubung am Ende (Schild). Vorschläge: **Schwert** „Blutspur“ (der Dash hinterlässt eine Spur, die 2 s Schaden macht), „Doppelstoß“ (zweiter Dash direkt danach, halbe Weite); **Schild** „Schockwelle“ (Aufprall am Ende stößt alle im Umkreis 4 m weg und betäubt), „Phalanxbrecher“ (Ansturm macht gegen Schildträger und Speerkämpfer doppelten Schaden); **Kettenmesser** „Rückzug“ (Kettenzug in die Gegenrichtung: Gegner wird zum Spieler gezogen statt umgekehrt), „Würgekette“ (Ziel bleibt 1,5 s an der Kette gefesselt) | Fabi wählt nach dem Test aus, was als Verwandlungs-Karte kommt (PARKPLATZ) |
| 28 | **Entschieden 2026-12-24 (F-016).** **Gegner-Design: Wie werden die normalen Gegner gefährlich?** (Fabi 2026-12-09) Rekruten sind keine direkte Gefahr, sondern eine, die stark zunimmt, wenn der Spieler von etwas anderem gestört wird: Speer-Treffer (Betäubung, gebaut), Magier (Verlangsamung und Sprint-Segen, gebaut), Bogenschützen (kommen später). Bewusst **kein** Slow oder Stun bei jedem Treffer: sonst Kettenreaktion, ein Treffer und alle schlagen zu, man ist sofort tot. Offen: Bogenschützen-Schuss (Slow oder Stun?) | Teilweise gebaut, Bogenschützen später |
