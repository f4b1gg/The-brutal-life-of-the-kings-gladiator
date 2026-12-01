# Entscheidungen
| Datum | Entscheidung | Begründung | Verworfene Alternativen |
|---|---|---|---|
| 2026-12-01 | Eine einzige geschlossene Kolosseum-Arena | Fabi (Vision). Story begründet, warum man nicht raus kann; kein Level-Design; offene Fläche erlaubt Gegner ohne Pathfinding | Mehrere Karten / Etagen |
| 2026-12-01 | Endliches Roguelite mit Ziel "König besiegen / ausbrechen" | Fabi (Vision). Klarer Abschluss statt endloser Skalierung | Endlos-Modus als Kern |
| 2026-12-01 | ~~Frustration-Level ist reine Meta-Progression und wirkt nur auf den Berserker~~ (überholt, siehe unten) | Fabi (Vision) | Frustration als Upgrade im Run |
| 2026-12-01 | Zwei Startwaffen mit echten Stärken/Schwächen (Zweihandschwert, Kettenmesser) | Fabi (Vision) | Optisch verschiedene, aber gleiche Waffen |
| 2026-12-01 | Boss-Tore zeigen den Boss über Größe/Form an | Fabi (Vision). Diegetisch, keine UI nötig, billig | Text-/UI-Warnung |
| 2026-12-01 | v0.1 = Graukasten-Prototyp nur mit Schwert, 3 Gegnertypen, 1 Boss | Kern-Kampf zuerst beweisen, bevor Animationen und 2. Waffe Geld/Zeit kosten | Vertikaler Schnitt mit beiden Waffen und Grafik |
| 2026-12-01 | "Half Sword" nur als Referenz für Ton/Härte, kein physikbasierter Kampf | Physik-Ragdoll-Kampf ist mit 150+ Gegnern technisch und spielerisch unvereinbar | Aktive Ragdolls für alle Gegner |
| 2026-12-01 | Engine: Godot 4.x | Fabi | – |
| 2026-12-01 | ~~Kamera: erhöhte Schrägsicht, Blick seitlich von oben auf die Köpfe der Gegner~~ (überholt, siehe unten) | Fabi; Rundumsicht für Kiten und Zielen auf Caster | Schulterkamera, Körpergröße als Sichtlinien-Lösung |
| 2026-12-01 | Parade + Konter statt Dash | Fabi: Jeder Gegner trägt eine Waffe, ein Champion weicht nicht aus, Konter belohnt Timing mit hohem Schaden | Dash/Ausweichrolle |
| 2026-12-01 | Ausdauer statt Mana: Tap kostet nie etwas, alle Fähigkeiten kosten Ausdauer, nur passive Regeneration | Fabi: klarer Rhythmus aus Fähigkeits-Phase und Tap-Phase | Mana; Builder/Spender (Tap lädt Ausdauer auf) |
| 2026-12-01 | Kill-Heal = Heilfaktor × Max-HP des getöteten Gegners; Einzelziel-Angriffe heilen mehr pro Kill als Flächenangriffe | Fabi: Starke Gegner heilen mehr, Waffen unterscheiden sich auch in der Heilung | +1 HP fest; % der Spieler-Max-HP mit Sekunden-Deckel |
| 2026-12-01 | Frustration = Leiste im Run, füllt sich durch erlittenen Schaden, voll → Berserker (heißt nach kurzem Umweg wieder **Frustration**, siehe unten) | Fabi: Berserker wird zur Comeback-Mechanik, Builds um den Berserker werden möglich | Berserker mit festem Cooldown; Frustration nur als Meta-Wert pro Tod |
| 2026-12-01 | Anforderung: Absichtlich Schaden nehmen darf sich nie lohnen (kein Vollheilen per Berserker) | Fabi | – |
| 2026-12-01 | Anforderung: Ein Wert wird über den Tod hinaus übernommen, macht es etwas leichter, aber nicht zu stark | Fabi | Komplett ohne Meta-Progression |
| 2026-12-01 | Upgrade "Frustration-Aufbau" (Jähzorn) für Berserker-Builds | Fabi | – |
| 2026-12-01 | ~~Kamera fest ausgerichtet, dreht nicht mit dem Spieler~~ (überholt, siehe unten) | Fabi bestätigt; Rundumsicht beim Kiten | Mitdrehende Kamera |
| 2026-12-01 | Parade pariert im Fenster alle Nahkampftreffer von vorne (Horden-Regel) | Fabi bestätigt; Einzel-Parade ist gegen 30 Angreifer wertlos | Parade gegen genau einen Angriff |
| 2026-12-01 | Parade kostet keine Ausdauer, Strafe für Fehlparade ist 0,4 s Erholung | Fabi bestätigt; sonst in der Tap-Phase wehrlos | Parade kostet Ausdauer |
| 2026-12-01 | Keine Ziel-Begrenzung für Kill-Heal; stattdessen Heil-Reserve (max. 50 % des erlittenen Schadens zurückholbar) | Fabi bestätigt; erfüllt die Anti-Exploit-Anforderung mit einer Regel | Max. 10 Ziele pro Schlag |
| 2026-12-01 | Hass-Leiste füllt sich durch Treffer und Paraden (+5 % pro Parade) | Fabi; auch Spieler, die kaum getroffen werden, erreichen den Berserker | Nur durch Treffer |
| 2026-12-01 | Berserker bricht bei 100 % Hass automatisch aus | Fabi: Wut ist unfreiwillig. Auslöser ist ein Treffer/eine Parade, also sind Gegner in der Nähe; kein Horten | Manuell per Q |
| 2026-12-01 | Berserker: +Schaden, +Angriffstempo, +Laufgeschwindigkeit, Ausdauer voll, Heilung durch Kills | Fabi | – |
| 2026-12-01 | Der Berserker ist die einzige Heilquelle im Spiel | Fabi: mehr Heilquellen wären zu viel | Publikum wirft Heilung |
| 2026-12-01 | Gunst des Publikums = Belohnung für perfektes Spiel; Geschenke sind Essen/Trinken mit Buffs, keine Heilung | Fabi: Gegenstück zum Hass (Leiden → Berserker, Perfektion → Publikum) | Publikum wirft Heilung und Buffs |
| 2026-12-01 | Schockwelle über Upgrade "Sprungschlag" statt eigener Sprungtaste | Fabi bestätigt; flacher Boden, Sprunghöhe aus Schrägsicht schlecht lesbar, keine zweite Abwehr-Aktion | Eigene Sprungtaste |
| 2026-12-01 | Berserker füllt beim Ausbruch die Ausdauer auf | Fabi bestätigt | – |
| 2026-12-01 | Namen endgültig: **Frustration** = Leiste im Run (Berserker), **Hass** = Meta über den Tod hinaus | Fabi: passt besser (Treffer frustrieren, Tode nähren den Hass auf den König) | Hass = Leiste im Run, Frustration = Meta |
| 2026-12-01 | Neuer Gegner: Speerkämpfer, stürmt mit gesenktem Speer los und zwingt zum Parieren | Fabi; nutzt nur bestehende Systeme (Parade, Horden-Regel) | – |
| 2026-12-01 | Normale Gegner sind gefährlich: Wer unbedacht in die Menge rennt, stirbt in unter 5 s | Fabi | Schwache Füll-Gegner |
| 2026-12-01 | Todesbildschirm mit Hass-Text ("Your hatred for the King grows.") | Fabi | Kein Text |
| 2026-12-01 | Verworfen: Hass 100 % löst bei 20 % HP eine zweite Phase aus | Fabi: nur jeder x-te Run wäre besonders. Zusätzlich: wäre eine zweite Comeback-Mechanik neben dem Berserker | – |
| 2026-12-01 | Bestätigt: Narben als Hass-Mechanik (−4 % Schaden pro Narbe vom Gegnertyp), Heil-Reserve 70 %, Gefahr über Schaden statt HP, Treffer halbiert Gunst, Rekruten-Nachschub im Riesenkampf, Geschenke zufällig, Spieltexte Englisch, Feature-Freeze | Fabi | Narben erhöhen die Heil-Reserve |
| 2026-12-01 | **Kamera: Ego-Perspektive**, Augenhöhe 2,2 m (über den Köpfen der Gegner), sichtbar sind nur Hände und Schwert | Fabi: wuchtigster Nahkampf; die ursprüngliche Größen-Idee (über die Menge blicken) ist hier genau richtig | Schulterkamera (Claude-Empfehlung), Schrägsicht von oben |
| 2026-12-01 | Max. 60 Gegner gleichzeitig | Folge der Ego-Perspektive: mehr ist ohne Rundumsicht nicht lesbar | 150 |
| 2026-12-01 | Pflicht: Bildrand-Pfeile + Richtungston für Angriffe außerhalb des Sichtfelds | Ohne sie sterben Spieler an Treffern, die sie nie sehen konnten | – |
| 2026-12-01 | Narben-Ansicht im Haupt- und Pausenmenü (ganzer Körper, drehbar, Infokasten pro Narbe) | Fabi: im Spiel sieht man nur die Hände | – |
| 2026-12-01 | Tuning-Regel: Ist die Heilung zu schwach im Verhältnis zum Gegnerschaden, wird die Heilung gebufft, nicht die Gegner generft | Fabi: Gegner sollen gefährlich bleiben | Gegnerschaden senken |
| 2026-12-01 | Ego-Perspektive nach Bildvergleich bestätigt | Fabi: gewünschtes Spielgefühl, härtere und wuchtigere Angriffe | Third-Person, Draufsicht (Pixel-Art) |
| 2026-12-01 | Third-Person verworfen | Fabi: Ganzkörper-Animationen für den Spieler (Laufen in alle Richtungen, alle Angriffe, Übergänge) sind zu teuer. Zusätzlich verdeckt der Körper die Bildmitte, wo der Kampf stattfindet | Schulterkamera |
| 2026-12-01 | Draufsicht (Pixel-Art) verworfen | Ego-Gefühl gewünscht; Parade auf Timing liest sich von oben schlecht; Pixel-Art braucht jede Animation in 8 Richtungen von Hand; Genre voller Vampire-Survivors-Ähnlicher | Schrägsicht 3D, Pixel-Art |
| 2026-12-01 | Bestätigt: max. 4 gleichzeitige Nahkampf-Angreifer (Angriffe von hinten 0,3 s langsamer), Speerkämpfer stürmt nur aus dem Sichtfeld, Rückwärtslaufen 80 %, Narben-Körperstellen, HUD, Kamera-Modul, Animations-Strategie, Größe über Gegner-Verhalten spürbar machen | Fabi | – |
| 2026-12-01 | Bestätigt: Wellen fest geskriptet; in v0.1 kein Boss-Taumeln nach Paraden; Ziel im fertigen Spiel 20–25 min pro Run, ca. 3 h bis zum ersten Sieg | Fabi | Zufällige Wellen |
| 2026-12-01 | **Konzept v0.1 abgeschlossen**, nächster Schritt M0 | Alle offenen v0.1-Fragen entschieden | – |
| 2026-12-01 | Tag und Nacht kommen beide im Spiel vor; der genaue Ablauf (Verlauf pro Run oder Zyklus) wird später festgelegt | Fabi: Abwechslung in der einen Arena, Veränderung über die Zeit | Nur Tag; nur Nacht |
| 2026-12-01 | Story-Entwurf in docs/STORY.md: Gefühle des Königs im Tagesverlauf, Finale mit gespielter Verzweiflung und gefangenem Wurf (Fabi); Details noch offen | Fabi | – |
| 2026-12-01 | Titel bleibt "The Brutal Life of the King's Gladiator" | Fabi; "Destiny" kollidiert mit der Destiny-Reihe und klingt heldenhaft statt todgeweiht | "The Destiny of the King's Gladiator" |
| 2026-12-01 | Story: Der Gladiator ist anfangs der Champion des Königs, der König jubelt ihm zu; dass er ihn tot sehen will, zeigt sich erst im Lauf des Tages | Fabi; gibt dem Titel Bedeutung | König will ihn von Anfang an offen tot sehen |
| 2026-12-01 | Projektordner `C:\ClaudeGames\Kings Gladiator`; Standard-Branch auf GitHub heißt `main` | Fabi | `claude/...`-Branch als Standard |
| 2026-12-01 | Der Sichtfeld-Wert ist der **waagerechte** Winkel (Kamera „Keep Width“) | KONZEPT vergleicht 95° mit dem 180°-Parierbogen, das ist waagerecht gemeint. Bleibt auf breiten Monitoren gleich | Godot-Standard (senkrechter Winkel) |
| 2026-12-01 | Physik-Interpolation an; die Kamera folgt in jedem Bild der geglätteten Spielerposition und dreht sich direkt bei der Maus-Eingabe | Flüssiges Bild auf Monitoren über 60 Hz (Fabi: 165 Hz), trotzdem keine Maus-Verzögerung | Spieler im Bild-Takt bewegen; höherer Physik-Takt |
| 2026-12-01 | Tasten nach Position auf der Tastatur belegt (physische Taste), nicht nach Buchstabe | Gleiche Lage auf QWERTZ und QWERTY | Belegung nach Buchstabe |
| 2026-12-01 | Arena-Aufteilung (T): Riesentor im Norden gegenüber dem Start, normale Tore Ost, West, Südost, Südwest; 4 Säulen bei (±11, ±6) m; Mauer 5 m hoch | Riesentor ist vom Start aus sofort sichtbar. Alle Werte in `data/balance.json` | – |
| 2026-12-01 | Spieler-Einstellungen (Sichtfeld, Maus) in `user://settings.cfg`, Startwerte und Grenzen in `data/balance.json` | Einstellungen bleiben nach Neustart erhalten | – |
| 2026-12-01 | Pro Meilenstein ein automatischer Check unter `tests/` (M0: `tests/m0_check.tscn`) | Abnahmekriterien messbar prüfen, bevor Fabi testet | Nur Handtest |
| 2026-12-01 | M1 als endloser Gegnerstrom aus den 4 normalen Toren: Rekruten + bis zu 8 Magier, die schon 10–14 m Abstand halten (ohne zu schießen). Wird in M4 durch die Wellen aus `waves.csv` ersetzt | Fabi: Gegner sollen auf ihn zulaufen, Magier dahinter stehen. Testet die Sicht über die Menge gleich mit | Gegner ohne Tore nur in der Arena verteilt |
| 2026-12-01 | Gegner ohne Physik-Körper: Bewegung, Abstand und Kollision mit Spieler, Säulen und Mauer berechnet der Gegner-Manager selbst (räumliches Raster) | 100 Gegner in ca. 1–2 ms pro Takt | Ein CharacterBody3D pro Gegner |
| 2026-12-01 | Rekruten, die hinter einem anderen stehen, drängeln nicht, sondern weichen seitlich aus und kreisen um die Menge | Sonst quetscht sich die Menge bis zu 27 cm ineinander (im Check gemessen). Passt zu KONZEPT §3: "die anderen kreisen und drängen nach" | Härteres Auseinanderschieben (mehr Rechenzeit) |
| 2026-12-01 | Vorläufig (T): Der Spieler schiebt Gegner beiseite, die Menge hält ihn nicht fest | Platzhalter. Ob die Menge den Spieler einkesseln kann, klären wir mit den Gegner-Angriffen (M3/M4) | – |
| 2026-12-02 | Tap löst beim **Loslassen** von LMB aus. Wer 0,6 s oder länger hält, macht einen Cleave. Ein Klick während eines Schlags wird gemerkt und danach ausgeführt | Nur so lassen sich Tippen und Halten auf derselben Taste unterscheiden. Gemerkte Klicks gehen beim schnellen Klicken nicht verloren | Tap sofort beim Drücken (dann wäre Halten nicht vom Tap zu trennen) |
| 2026-12-02 | Wurf trifft den ersten Gegner unter dem Fadenkreuz, sonst den Boden. Ins Leere (z. B. in den Himmel) landet er 12 m geradeaus auf dem Boden. Der Hinflug macht keinen Schaden, nur Einschlag (40, Radius 0,8 m) und Rückweg (15) | KONZEPT §3. Dank 2,2 m Augenhöhe kann man über Köpfe hinweg werfen (im Check geprüft) | Zielsuchendes Schwert |
| 2026-12-02 | Rückstoß auf dem Rückweg des Wurfs (1 m) schiebt Gegner seitlich von der Flugbahn weg, nicht zum Spieler hin | Zum Spieler ziehen wäre die geparkte Karte „Magnetklinge“ | Zug in Flugrichtung |
| 2026-12-02 | Platzhalter bis M3: Rekruten in Nahkampf-Reichweite treffen ohne Vorwarnung (8 Schaden pro Sekunde), höchstens 4 gleichzeitig | Ohne Schadensquelle lassen sich HP, Tod und Neustart nicht testen. Die 4 nehmen die Angriffs-Token aus M3 vorweg | Kein Schaden bis M3 |
| 2026-12-02 | Schwert ruht rechts unten, Klinge schräg nach oben. Die Bildmitte bleibt frei | Der erste Entwurf verdeckte die Bildmitte, wo die Gegner stehen | Klinge quer durchs Bild |
| 2026-12-02 | Beim Aufladen glüht die Klinge, sobald der Cleave möglich ist (ab 0,6 s und genug Ausdauer), und wird heller, je voller er ist | Ohne Rückmeldung weiß man nicht, wann man loslassen soll. Vorgezogener Teil von Juice-Punkt 7 | Ladebalken im HUD (KONZEPT §4: keine Fähigkeiten-Leiste) |
| 2026-12-02 | Unterarme werden per Code von einem festen Schulterpunkt unterhalb des Bildes bis zu den Händen gezogen | Sieht in jeder Animationshaltung richtig aus, ganz ohne Skelett | Unterarme fest an den Händen |

## Assets und Herkunft
| Asset | Quelle | Lizenz | KI-generiert? |
|---|---|---|---|
| Graukasten-Formen (Boden, Mauer, Tore, Säulen, Gegner-Attrappen), Sand-Rauschen | per Code erzeugt (`scripts/util/greybox.gd`, `scripts/arena/`) | – | nein |
| Hände, Unterarme, Schwert, geworfenes Schwert und deren Animationen | aus Godot-Grundformen gebaut (`scenes/player/viewmodel.tscn`, `thrown_sword.tscn`) | – | nein |
