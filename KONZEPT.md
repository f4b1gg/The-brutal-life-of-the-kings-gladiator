# Konzept: The Brutal Life of the King's Gladiator v0.1

> Nordstern (Gesamtvision): `docs/VISION.md` · Kritik und Begründungen: `docs/REVIEW_2026-12-01.md`
> (F) = festgelegt · (T) = Startwert, wird im Playtest getunt · (S) = Vorschlag von Claude, gilt bis Fabi entscheidet (siehe §12)
>
> **Feature-Freeze v0.1 (S):** Ab hier keine neuen Systeme mehr in v0.1. Neue Ideen → `PARKPLATZ.md`, Prüfung nach dem Playtest.

## 1. Ziel und Hypothese (inkl. Erfolgskriterien für den Playtest)

**Hypothese:** Ein übermächtiger Gladiator zerlegt mit einem Zweihandschwert Horden in einer einzigen Arena. Er pariert und kontert, statt auszuweichen. Das Spiel belohnt zwei entgegengesetzte Wege:
- **Leiden:** Erlittene Treffer füllen seinen **Hass**. Ist die Leiste voll, bricht automatisch der Berserker aus, und durch Kills holt er sich einen Teil seines Lebens zurück.
- **Perfektion:** Paraden, Konter und saubere Kills ohne Treffer begeistern das **Publikum**, das ihm Essen und Trinken als Buffs zuwirft.

Das macht über mehrere Runs à ~10 Minuten Spaß, und jeder Tod fühlt sich durch die wachsende **Frustration** über den König wie Fortschritt an.

v0.1 ist ein **Graukasten-Prototyp** (Grundformen, keine Grafik). Er beantwortet nur: Macht der Kern-Kampf Spaß?

**Erfolgskriterien (3–5 Tester, je 3 Runs):**
| Kriterium | Ziel |
|---|---|
| Startet freiwillig einen 4. Run | ≥ 3 von 5 |
| Mittlere Run-Dauer | 8–14 min |
| "Ich habe mich übermächtig gefühlt" (1–5) | Ø ≥ 4 |
| "Mein Tod war fair" (ja/nein) | ≥ 70 % ja |
| Jeder Angriff (Tap, Cleave, Wurf, Konter) wird genutzt | jeder ≥ 10 % aller Kills |
| Erfolgreiche Paraden | Median ≥ 1 pro Minute |
| Berserker ausgelöst | Median ≥ 3 pro Run |
| Publikums-Geschenk erhalten | bei ≥ 3 von 5 Testern mind. 1× pro Run (selten, aber erreichbar) |
| Bildrate bei 150 Gegnern | ≥ 60 FPS auf Mittelklasse-PC |

## 2. Nicht in v0.1 (ausdrücklich NICHT bauen)

- Kettenmesser (zweite Waffe) und Waffenwahl beim Run-Start → v0.2
- Eigene Sprungtaste (die Schockwelle kommt über das Upgrade "Sprungschlag", siehe §3)
- Zwischensequenzen, Story-Texte, Berater; der König als Figur in der Loge → v0.2
- Bosse 2–5 und deren Tore (nur Boss "Der Riese")
- Arena-Veränderung pro Akt, Wetter
- Publikum als 3D-Modell (in v0.1 nur Geräusche, Gunst-Leiste und geworfene Geschenke)
- **Heilung außerhalb des Berserkers** (F: der Berserker ist die einzige Heilquelle)
- Echte Grafik, Animationen, Musik (nur Platzhalter-Sounds)
- Gore, Zerstückelung, Ragdolls
- Gamepad, Steam-Anbindung, Achievements, Einstellungsmenü (außer Lautstärke)
- Seltenheitsstufe "Schwüre" im Upgrade-Pool
- Online-Analytics

## 3. Kernschleife und Regeln (mit Zahlen)

**Schleife:** Run starten → Wellen aus Toren überleben (Parade, Konter, Fähigkeiten) → Treffer füllen Hass → Berserker bricht aus und holt Leben zurück · Perfektes Spiel füllt Gunst → Publikum wirft Buffs → XP-Kugeln → Level-up mit 3 Karten → Riese besiegen oder sterben → Frustration steigt → neuer Run.

### Arena (F)
- Ovale, geschlossene Fläche, ca. 60 × 40 m, flacher Boden, 2–4 Säulen als Hindernisse (T).
- 4 normale Tore an den Rändern + 1 großes Riesentor.
- Kein Pathfinding: Gegner laufen per Steering + Separation direkt zum Spieler.

### Spieler (T)
| Wert | Start |
|---|---|
| HP | 100 |
| Laufgeschwindigkeit | 6,0 m/s |
| Größe | 1,3× Gegnergröße |

### Ausdauer (F Regel, T Zahlen)
- Max. 100, regeneriert nur passiv mit 8/s.
- **Tap-Schlag und Parade kosten nie Ausdauer.** Alle anderen Fähigkeiten kosten Ausdauer. Rhythmus: Fähigkeiten nutzen, bis die Ausdauer leer ist → Tap- und Parade-Phase, während sie sich auffüllt.

### Zweihandschwert (F Bewegungsset, T Zahlen)
| Aktion | Eingabe | Werte |
|---|---|---|
| Tap-Schlag | LMB kurz | 12 Schaden, Einzelziel, 1,8 m Reichweite, 0,45 s pro Schlag, **kostenlos** |
| Aufgeladener Cleave | LMB halten | Mindestens 0,6 s halten, voll nach 1,2 s. 30 → 60 Schaden, Radius 3,0 → 4,5 m, 150° Bogen vorne, 30 Ausdauer |
| Wurf | RMB | Fliegt zum Cursor (max. 12 m, 0,25 s Flug), 40 Schaden beim Einschlag, steckt 0,8 s, dann Rückzug in 0,3 s mit 15 Schaden an allem auf der Linie. 20 Ausdauer, Cooldown 4 s |
| Ohne Schwert | LMB während Wurf | Faustschlag, 6 Schaden |

### Parade und Konter (F Regeln, T Zahlen)
- **Leertaste.** Parierfenster 0,25 s, gilt für den 180°-Bogen in Blickrichtung.
- **Horden-Regel (F):** Im Fenster werden **alle** Nahkampftreffer von vorne pariert, nicht nur einer.
- Fehlparade (nichts getroffen): 0,4 s Erholung, kein Angriff möglich, 50 % Laufgeschwindigkeit. Kein Cooldown, keine Ausdauer.
- Erfolg: Angreifer 1,0 s betäubt und 1 m zurückgestoßen, Hitstop 0,08 s, **Hass +5 %** (F), Konterfenster 0,8 s.
- **Konterschlag:** LMB im Konterfenster = 48 Schaden (4× Tap) auf das nächste betäubte Ziel vorne. Ignoriert den Schild des Schildträgers.
- **Lesbarkeit:** Parierbare Angriffe (alle Waffenschläge) blitzen 0,3 s vorher **golden**. Nicht parierbar und **rot** markiert: Magier-Geschosse, Stampfer und Steinwurf des Riesen.

### Hass (Leiste im Run) und Berserker (F Regeln, T Zahlen)
- Leiste 0–100 %, startet jeden Run bei 0.
- Füllt sich durch **erlittene Treffer**: +1,5 % pro 1 % Max-HP verloren (voll nach 67 % Max-HP Schaden, über Heilungen hinweg summiert).
- Füllt sich durch **erfolgreiche Paraden**: +5 % pro Parade (F).
- **Bei 100 % bricht der Berserker automatisch aus** (F). Fällt das auf ein Level-up, startet er direkt nach der Kartenwahl. Während des Berserkers füllt sich die Leiste nicht.
- Berserker: 6 s, +25 % Schaden, +25 % Angriffstempo, +15 % Laufgeschwindigkeit, Ausdauer beim Start voll, roter Bildrand.

### Kill-Heal (F)
- **Der Berserker ist die einzige Heilquelle im Spiel.** Heilung pro Kill = Heilfaktor × Max-HP des getöteten Gegners.
- Heilfaktor je Angriff (T): Tap 40 % · Konter 60 % · Wurf 40 % · Cleave 15 % pro Gegner. Einzelziel heilt mehr pro Kill, Fläche weniger.
- **Heil-Reserve (Anti-Exploit):** Im Berserker kann man höchstens 50 % (T) des Schadens zurückholen, der seit dem letzten Berserker erlitten wurde. Anzeige: dunkelroter, "zurückholbarer" Abschnitt in der HP-Leiste (Vorbild: Rally-System aus Bloodborne). → Absichtlich Schaden zu nehmen ist immer ein Netto-Verlust.
- Keine Begrenzung auf eine Anzahl Ziele: Die Heil-Reserve deckelt die Gesamtheilung, die Ausdauerkosten deckeln das Cleave-Tempo.

### Gunst des Publikums (F Idee, S Umsetzung, T Zahlen)
Belohnung für perfektes Spiel, Gegenstück zum Hass.
- Leiste 0–100, startet jeden Run bei 0.
- Füllt sich (T): erfolgreiche Parade +5 · Konter-Kill +5 · Wurf-Kill an einem Magier +5 · Mehrfach-Kill (≥ 5 Kills innerhalb 1 s) +8 · jeder andere Kill +0,5.
- **Jeder erlittene Treffer halbiert die Gunst** (S). Das Publikum will eine saubere Vorstellung.
- Bei 100: Jubelsturm, ein Geschenk fliegt im Bogen in die Arena (landet 3–5 m vom Spieler, liegt 8 s, Aufheben durch Drüberlaufen), Gunst springt auf 0.
- **Geschenke (F: nur Buffs, keine Heilung), je 12 s (T), zufällig (S):**
  | Geschenk | Wirkung |
  |---|---|
  | Weinschlauch | Ausdauer-Regeneration ×2 |
  | Fleischkeule | +30 % Schaden |
  | Trauben | Parierfenster +50 % (0,25 → 0,375 s) |

### Frustration (Meta über den Tod hinaus, gespeichert) (F Anforderung, T Formel)
- Anforderung (F): Etwas wird über den Tod hinaus übernommen und macht den nächsten Run etwas leichter, darf aber nicht zu stark werden.
- 0–100, bleibt über Runs gespeichert.
- Gewinn pro Run (T): `max(0, geschaffte Wellen − 2) + 3 × besiegte Bosse`. Frühes Sterben bringt nichts → Suizid-Farmen lohnt nicht.
- Wirkung, linear von 0 bis 100 (T):
  | | Frustration 0 | Frustration 100 |
  |---|---|---|
  | Hass-Aufbau | +0 % | +30 % |
  | Berserker-Dauer | 6 s | 8 s |
  | Heil-Reserve | 50 % | 65 % |

### Gegner (T)
| Typ | HP | Tempo | Schaden | Parierbar? | Verhalten |
|---|---|---|---|---|---|
| Rekrut (Futter) | 20 | 3,5 m/s | 8 pro Schlag, 1 s | ja | Läuft direkt auf Spieler zu |
| Schildträger | 80 | 2,5 m/s | 20 pro Schlag, 1,5 s | ja | Halber Rückstoß, Frontschild halbiert Tap-Schaden |
| Hofmagier (Caster) | 30 | 3,0 m/s | 15 pro Geschoss | nein | Hält 10–14 m Abstand, Geschoss alle 3 s, 8 m/s, gut sichtbar |
| **Der Riese** (Boss) | 1500 | 2,0 m/s | 30–50 | nur Schwung | Stampfer (Kreis 4 m, 1,2 s Vorwarnung, rot), Schwung (Bogen 180°, 0,9 s, golden), Steinwurf (Zielkreis, 1,5 s, rot) |

XP-Kugeln: Rekrut 1, Schildträger 4, Magier 3, Riese 0 (Sieg beendet den Run).

### Wellen (T)
- 8 Wellen à ca. 60–75 s, dann öffnet sich das Riesentor. Ziel-Run-Dauer ca. 10–12 min.
- Nächste Welle startet, sobald ≤ 10 % der aktuellen Welle leben **oder** der Wellen-Timer abläuft. Keine Pausen.
- **Während des Riesen-Kampfs** kommt alle 3 s ein Rekrut aus einem normalen Tor (S). Sonst gäbe es im Berserker gegen den Boss nichts zu töten und damit keine Heilung.
- Wellen sind **fest geskriptet** (gleiche Zusammensetzung pro Run), damit Muster lernbar sind. Zufall nur bei Upgrade-Karten und Geschenken.
- Maximal 150 Gegner gleichzeitig (T).

### Level-up (T)
- XP für Level L: `5 + 4 × (L − 1)`. Ziel: ca. 10–12 Level-ups pro Run.
- 3 Karten, Spiel pausiert. Gewichtung: mindestens 1 Werte-Karte und 1 Waffen- oder Verhaltens-Karte.
- Pool v0.1 (15 Karten):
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
  | Wurf-Cooldown | Waffe | −0,5 s | 4 |
  | **Jähzorn** | Verhalten | Hass-Aufbau +20 % | 5 |
  | **Blutrausch** | Verhalten | Jeder Kill im Berserker verlängert ihn um 0,25 s (max. +6 s pro Berserker) | 3 |
  | **Vergeltung** | Verhalten | Erfolgreiche Parade gibt 10 Ausdauer zurück | 3 |
  | **Konterkunst** | Verhalten | Konter trifft zusätzlich alle Gegner im 2-m-Radius | 1 |
  | **Sprungschlag** | Verhalten | Voll aufgeladener Cleave wird zum Sprung zum Cursor (max. 6 m) mit Schockwelle bei der Landung (Radius 4 m, 40 Schaden) | 1 |
  | **Liebling der Massen** | Verhalten | Gunst-Aufbau +20 %, ein Treffer kostet nur ein Drittel statt der Hälfte | 3 |

### Tod und Neustart (F)
- HP = 0 → Kurzbildschirm (Welle erreicht, Todesursache, Frustration-Gewinn) → Taste → neuer Run in unter 3 s.

## 4. Steuerung und Spielgefühl (Juice-Liste)

**Kamera (F):** Erhöhte Schrägsicht, ca. 50° Neigung (T), man blickt seitlich von oben auf die Köpfe der Gegner. Feste Ausrichtung, dreht sich nicht mit der Maus. 18 m Abstand, Mausrad-Zoom 14–24 m, folgt weich.
**Steuerung:** WASD laufen · Maus = Blickrichtung und Zielpunkt am Boden · LMB tippen/halten · RMB Wurf · Leertaste Parade · Esc Pause. (Berserker hat keine Taste, er bricht automatisch aus.)

**Juice (in dieser Reihenfolge einbauen):**
1. Gegner blitzen weiß bei Treffer (0,08 s)
2. Goldenes/rotes Aufblitzen vor gegnerischen Angriffen (Lesbarkeit der Parade)
3. Parade: Funken, metallischer Klang, Hitstop 0,08 s, 0,1 s Zeitlupe
4. Rückstoß: Tap 0,5 m, Cleave 2,5 m, Rückzug-Wurf 1 m, Parade 1 m
5. Hitstop nur bei Cleave-Treffer (0,06 s), Konter, kritischem Treffer und Elite-/Boss-Kill; global max. einmal pro 0,15 s
6. Bildschirmwackeln nach "Trauma"-Modell (Cleave, Konter, Riese-Stampfer, Berserker-Ausbruch)
7. Lade-Anzeige am Schwert beim Halten (wächst, Ton steigt)
8. Schwertspur beim Schlag, Wurflinie beim Rückzug
9. Treffergeräusch mit zufälliger Tonhöhe ±10 %
10. Hass ab 80 %: Leiste pulsiert, tiefes Knurren, Bildränder dunkeln ein (Vorwarnung vor dem Ausbruch)
11. Berserker-Ausbruch: Schrei, Druckwelle (nur optisch), roter Bildrand, Herzschlag; zurückgeholte HP füllen den dunkelroten Abschnitt sichtbar auf
12. Publikum: Jubel bei 5+ Kills in 1 s und bei Kontern; **enttäuschtes Raunen, wenn ein Treffer die Gunst halbiert**; Jubelsturm beim Geschenk
13. Zeitlupe 0,5 s beim Kill des Riesen

## 5. Content-Pipeline / Balance-Werkzeug

- **Alle Zahlen** in `data/balance.json` (Spieler, Ausdauer, Schwert, Parade, Hass, Berserker, Kill-Heal, Gunst, Geschenke, Frustration, Gegner). Kein Zahlenwert im Code.
- **Wellen** in `data/waves.csv`: `welle, zeit_s, gegner_typ, anzahl, tor, intervall_s`. In Google Sheets editierbar, als CSV exportieren.
- **Upgrades** in `data/upgrades.csv`: `id, name, kategorie, waffe_tag, wert_pro_stufe, max_stufe, gewicht`. `kategorie` = `werte`/`waffe`/`verhalten`. Das Feld `waffe_tag` (`alle`/`schwert`/`kette`) existiert ab v0.1, damit das Kettenmesser später keine Umbauten braucht.
- Debug-Tasten: F1 Welle überspringen · F2 Level-up auslösen · F3 Hass voll · F4 FPS und Gegnerzahl anzeigen · F5 Frustration +10 · F6 Gunst voll.

## 6. Systeme in Bau-Reihenfolge

1. Arena (Graukasten) + Kamera + Spielerbewegung + Maus-Bodenziel
2. Gegner-Grundgerüst: Steering, Separation (räumliches Raster), Kontaktschaden
3. Performance-Test mit 200 Gegnern
4. Schwert: Tap → Cleave → Wurf/Rückzug, Ausdauer
5. HP, Tod, Neustart
6. Gegner-Angriffe mit Vorwarnung (golden/rot) + Parade + Konter
7. Wellen-System aus `waves.csv`, Tore
8. Schildträger + Hofmagier
9. XP-Kugeln, Level-up, 3-Karten-Auswahl aus `upgrades.csv` (erst Werte- und Waffen-Karten)
10. Hass-Leiste + automatischer Berserker + Kill-Heal + Heil-Reserve
11. Gunst-Leiste + Geschenke
12. Verhaltens-Karten (Jähzorn, Blutrausch, Vergeltung, Konterkunst, Sprungschlag, Liebling der Massen)
13. Riese (Boss) + Riesentor + Rekruten-Nachschub
14. Frustration (Speichern/Laden) + Run-Log
15. Juice-Pass

## 7. Monetarisierung (Stub)

Premium auf Steam, einmaliger Kaufpreis, keine Mikrotransaktionen. Preis wird nach v0.2 festgelegt. In v0.1 nichts bauen.

## 8. Analytics (Stub)

Lokale Datei `user://runs.jsonl`, eine Zeile pro Run:
`{datum, run_nr, dauer_s, welle_erreicht, todesursache, frustration_vorher, frustration_gewinn, gewaehlte_upgrades[], treffer_erlitten, paraden{erfolg,fehl}, berserker_ausbrueche, hp_zurueckgeholt, geschenke{wein,fleisch,trauben}, kills_pro_angriff{tap,cleave,wurf,konter,sprungschlag}}`.
Dient dem Playtest-Abgleich mit §1. Keine Netzwerk-Übertragung in v0.1.

## 9. Technische Vorgaben

- Engine (F): Godot 4.x (aktuelle stabile Version), GDScript, 3D.
- Zielplattform: Windows-PC, Maus + Tastatur. Ziel 60 FPS bei 150 Gegnern.
- Gegner ohne `NavigationAgent3D` (offene Arena, Steering reicht). Bei Performance-Problemen: Gegner-Optik über `MultiMeshInstance3D`.
- Objekt-Pools für Gegner, XP-Kugeln, Geschosse und Geschenke (kein Erzeugen/Löschen im Kampf).
- Speicherstand (Frustration) in `user://save.json`.
- Assets: nur Graukasten-Formen und per Code erzeugte Platzhalter.

## 10. Meilensteine mit Abnahmekriterien

| # | Inhalt | Abnahme |
|---|---|---|
| M0 | Projekt, Arena, Kamera, Bewegung, Maus-Bodenziel | Spieler läuft flüssig, Blick folgt der Maus, Zoom funktioniert |
| M1 | Performance-Test: 200 Kapsel-Gegner verfolgen den Spieler | ≥ 60 FPS mit F4-Anzeige, keine Gegner-Klumpen |
| M2 | Schwert komplett + Ausdauer + HP/Tod/Neustart | Jeder Angriff tötet Rekruten; Ausdauer leer → Cleave und Wurf gesperrt, Tap geht immer |
| M3 | Gegner-Angriffe mit Vorwarnung, Parade, Konter | Parade blockt mehrere gleichzeitige Treffer von vorne; Fehlparade wird spürbar bestraft; Konter tötet Rekruten mit einem Schlag |
| M4 | Wellen aus CSV, 3 Gegnertypen, Tore | 8 Wellen laufen ohne Pause durch; Magier halten Abstand |
| M5 | XP, Level-up, Hass + automatischer Berserker + Kill-Heal mit Heil-Reserve | Level-ups ca. 10× pro Run; Test "absichtlich Schaden nehmen bis zum Ausbruch" endet **immer** mit weniger HP als vorher |
| M6 | Gunst + Geschenke, Verhaltens-Karten | Ein Treffer halbiert die Gunst sichtbar und hörbar; jedes Geschenk wirkt messbar; jede Verhaltens-Karte sichtbar wirksam |
| M7 | Riese + Riesentor + Rekruten-Nachschub, Frustration gespeichert, Run-Log | Riese besiegbar; Heilung im Berserker auch im Boss-Kampf möglich; Frustration bleibt nach Neustart des Spiels erhalten; `runs.jsonl` wird geschrieben |
| M8 | Juice-Pass, Playtest-Build (.exe) | Alle 13 Juice-Punkte drin; Build startet auf einem fremden PC |

## 11. Verifikation

- Pro Meilenstein: Abnahmekriterium selbst prüfen, Screenshot nach `docs/screenshots/`, Commit.
- Playtest nach M8: 3–5 Personen, je 3 Runs, danach 5 Fragen (übermächtig 1–5, Tod fair ja/nein, Lieblingsangriff, nervigster Moment, 4. Run freiwillig?).
- `runs.jsonl` aller Tester gegen die Tabelle in §1 auswerten.

## 12. Offene Fragen (mit Standard)

Entschiedene Punkte stehen in `ENTSCHEIDUNGEN.md`.

| # | Frage | Standard bis zur Entscheidung |
|---|---|---|
| 1 | Namen: Hass = Leiste im Run, Frustration = Meta über den Tod hinaus? | Ja (so hat Fabi es zuletzt benutzt, passt zur Original-Vision) |
| 2 | Was macht ein Treffer mit der Gunst: halbieren oder auf 0? | Halbieren. Auf 0 wäre in Horden zu streng, das Geschenk käme fast nie |
| 3 | Rekruten-Nachschub im Riesen-Kampf, damit der Berserker dort heilen kann? | Ja, 1 Rekrut alle 3 s |
| 4 | Geschenk zufällig oder passend zum Spielstil (viele Paraden → Trauben)? | Zufällig in v0.1, passend → Parkplatz |
| 5 | Feature-Freeze für v0.1 ab jetzt? | Ja |
| 6 | Bosse und Parade: Taumeln nach mehreren Paraden in Folge? | In v0.1 nein |
| 7 | Ziel-Run-Länge im fertigen Spiel? | 20–25 min, 3 h = Zeit bis zum ersten Sieg |
| 8 | Wellen fest geskriptet oder zufällig? | Fest, Zufall nur bei Upgrades und Geschenken |
| 9 | Animationen: nur CC0 oder Ausnahme für Mixamo? | Erst nach v0.1 relevant |
| 10 | Kettenmesser: Unverwundbarkeit beim Zug? Reset-Sperre? | Erst v0.2 |
