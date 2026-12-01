# Konzept: The Brutal Life of the King's Gladiator v0.1

> Nordstern (Gesamtvision): `docs/VISION.md` · Kritik und Begründungen: `docs/REVIEW_2026-12-01.md`
> (F) = festgelegt · (T) = Startwert, wird im Playtest getunt · (S) = Standard aus dem Review, gilt bis Fabi entscheidet (siehe §12)

## 1. Ziel und Hypothese (inkl. Erfolgskriterien für den Playtest)

**Hypothese:** Ein übermächtiger Gladiator, der mit einem Zweihandschwert Horden in einer einzigen Arena zerlegt und im Berserker durch Kills heilt, macht über mehrere Runs à ~10 Minuten Spaß. Der Tod fühlt sich durch das Frustration-Level wie Fortschritt an, nicht wie Verlust.

v0.1 ist ein **Graukasten-Prototyp** (Grundformen, keine Grafik). Er beantwortet nur: Macht der Kern-Kampf Spaß?

**Erfolgskriterien (3–5 Tester, je 3 Runs):**
| Kriterium | Ziel |
|---|---|
| Startet freiwillig einen 4. Run | ≥ 3 von 5 |
| Mittlere Run-Dauer | 8–14 min |
| "Ich habe mich übermächtig gefühlt" (1–5) | Ø ≥ 4 |
| "Mein Tod war fair" (ja/nein) | ≥ 70 % ja |
| Jeder Angriff (Tap, Cleave, Wurf) wird genutzt | jeder ≥ 15 % aller Eingaben |
| Bildrate bei 150 Gegnern | ≥ 60 FPS auf Mittelklasse-PC |

## 2. Nicht in v0.1 (ausdrücklich NICHT bauen)

- Kettenmesser (zweite Waffe) → v0.2
- Waffenwahl beim Run-Start (es gibt nur das Schwert)
- Zwischensequenzen, Story-Texte, Berater; der König als Figur in der Loge → v0.2
- Bosse 2–5 und deren Tore (nur Boss "Der Riese")
- Arena-Veränderung pro Akt, Wetter, Publikum als Modell
- Echte Grafik, Animationen, Musik (nur Platzhalter-Sounds)
- Gore, Zerstückelung, Ragdolls
- Gamepad, Steam-Anbindung, Achievements, Einstellungsmenü (außer Lautstärke)
- Seltenheitsstufe "Schwüre" im Upgrade-Pool
- Online-Analytics

## 3. Kernschleife und Regeln (mit Zahlen)

**Schleife:** Run starten → Wellen aus Toren überleben → XP-Kugeln sammeln → Level-up mit 3 Karten → Riese besiegen oder sterben → Frustration steigt → neuer Run.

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
| Ausdauer (S) | 100 max, +5/s passiv, +4 pro Tap-Treffer |
| Dash (S) | 6 m in 0,2 s, Cooldown 2 s, 0,15 s unverwundbar |

### Zweihandschwert (F Bewegungsset, T Zahlen)
| Aktion | Eingabe | Werte |
|---|---|---|
| Tap-Schlag | LMB kurz | 12 Schaden, Einzelziel, 1,8 m Reichweite, 0,45 s pro Schlag, kostet nichts, **baut Ausdauer auf** |
| Aufgeladener Cleave | LMB halten | Mindestens 0,6 s halten, voll nach 1,2 s. 30 → 60 Schaden, Radius 3,0 → 4,5 m, 150° Bogen vorne, 25 Ausdauer |
| Wurf | RMB | Fliegt zum Cursor (max. 12 m, 0,25 s Flug), 40 Schaden beim Einschlag, steckt 0,8 s, dann Rückzug in 0,3 s mit 15 Schaden an allem auf der Linie. 15 Ausdauer, Cooldown 4 s |
| Ohne Schwert (S) | LMB während Wurf | Faustschlag, 6 Schaden |

### Berserker (F Mechanik, T Zahlen)
- Taste Q. Dauer 8 s, Cooldown 40 s (zählt ab Ende).
- +25 % Angriffstempo, +15 % Laufgeschwindigkeit, roter Bildrand.
- Kill-Heal (S): 1,5 % Max-HP pro Kill, Deckel 6 % Max-HP pro Sekunde. Riese-Treffer heilen nicht.

### Frustration-Level (Meta, gespeichert) (F Idee, S Formel)
- 0–100, bleibt über Runs gespeichert, wirkt nur auf den Berserker (F).
- Gewinn pro Run (S): `max(1, round(0,5 × geschaffte Wellen + 3 × besiegte Bosse))`. Kein Gewinn durch bloßes Sterben → Suizid-Farmen lohnt nicht.
- Wirkung, linear von 0 bis 100 (S):
  | | F = 0 | F = 100 |
  |---|---|---|
  | Dauer | 8 s | 14 s |
  | Cooldown | 40 s | 12 s |
  | Angriffstempo-Bonus | +25 % | +50 % |
  | Kill verlängert aktiven Berserker | – | +0,3 s pro Kill ab F ≥ 60, max. +10 s |

### Gegner (T)
| Typ | HP | Tempo | Schaden | Verhalten |
|---|---|---|---|---|
| Rekrut (Futter) | 20 | 3,5 m/s | 8 pro Schlag, 1 s | Läuft direkt auf Spieler zu |
| Schildträger (Elite-light) | 80 | 2,5 m/s | 20 pro Schlag, 1,5 s | Halber Rückstoß, Frontschild halbiert Tap-Schaden |
| Hofmagier (Caster) | 30 | 3,0 m/s | 15 pro Geschoss | Hält 10–14 m Abstand, Geschoss alle 3 s, 8 m/s langsam und sichtbar |
| **Der Riese** (Boss) | 1500 | 2,0 m/s | 30–50 | 3 Angriffe mit Bodenmarkierung: Stampfer (Kreis 4 m, 1,2 s Vorwarnung), Schwung (Bogen 180°, 0,9 s), Steinwurf (Ziel-Kreis, 1,5 s) |

XP-Kugeln: Rekrut 1, Schildträger 4, Magier 3, Riese 0 (Sieg beendet den Run).

### Wellen (T)
- 8 Wellen à ca. 60–75 s, dann öffnet sich das Riesentor. Ziel-Run-Dauer ca. 10–12 min.
- Nächste Welle startet, sobald ≤ 10 % der aktuellen Welle leben **oder** der Wellen-Timer abläuft. Keine Pausen.
- Wellen sind **fest geskriptet** (gleiche Zusammensetzung pro Run), damit Muster lernbar sind. Zufall nur bei den Upgrade-Karten.
- Maximal 150 Gegner gleichzeitig (T).

### Level-up (T)
- XP für Level L: `5 + 4 × (L − 1)`. Ziel: ca. 10–12 Level-ups pro Run.
- 3 Karten, Spiel pausiert. Gewichtung: mindestens 1 Werte-Karte und 1 Waffen-Karte.
- Pool v0.1 (10 Karten, jede mehrfach wählbar bis Stufe 5):
  | Karte | Kategorie | Pro Stufe |
  |---|---|---|
  | Max-HP | Werte | +20 HP |
  | Max-Ausdauer | Werte | +20 |
  | Ausdauer-Regeneration | Werte | +1,5/s |
  | Laufgeschwindigkeit | Werte | +6 % |
  | Tap-Tempo | Werte | +10 % |
  | Cleave-Radius | Waffe | +0,4 m |
  | Cleave-Schaden | Waffe | +15 % |
  | Wurf-Cooldown | Waffe | −0,5 s |
  | Bonus gegen Magier | Synergie | +25 % Schaden |
  | Sammelradius | Synergie | +0,8 m |

### Tod und Neustart (F)
- HP = 0 → Kurzbildschirm (Welle erreicht, Frustration-Gewinn, Ursache) → Taste → neuer Run in unter 3 s.

## 4. Steuerung und Spielgefühl (Juice-Liste)

**Kamera (S):** Erhöhte 3/4-Draufsicht, ca. 55° Neigung, 18 m Abstand, Mausrad-Zoom 14–24 m, folgt weich.
**Steuerung:** WASD laufen · Maus = Blickrichtung und Zielpunkt am Boden · LMB tippen/halten · RMB Wurf · Q Berserker · Leertaste Dash · Esc Pause.

**Juice (in dieser Reihenfolge einbauen):**
1. Gegner blitzen weiß bei Treffer (0,08 s)
2. Rückstoß: Tap 0,5 m, Cleave 2,5 m, Rückzug-Wurf 1 m
3. Hitstop nur bei Cleave-Treffer (0,06 s), kritischem Treffer und Elite-/Boss-Kill; global max. einmal pro 0,15 s
4. Bildschirmwackeln nach "Trauma"-Modell (Cleave, Riese-Stampfer, Berserker-Start)
5. Lade-Anzeige am Schwert beim Halten (wächst, Ton steigt)
6. Schwertspur beim Schlag, Wurflinie beim Rückzug
7. Treffergeräusch mit zufälliger Tonhöhe ±10 %
8. Publikum als Geräuschkulisse: Jubel bei 5+ Kills in 1 s
9. Berserker: roter Bildrand, tieferer Ton, Herzschlag
10. Zeitlupe 0,5 s beim Kill des Riesen

## 5. Content-Pipeline / Balance-Werkzeug

- **Alle Zahlen** in `data/balance.json` (Spieler, Schwert, Berserker, Frustration, Gegner). Kein Zahlenwert im Code.
- **Wellen** in `data/waves.csv`: `welle, zeit_s, gegner_typ, anzahl, tor, intervall_s`. In Google Sheets editierbar, als CSV exportieren.
- **Upgrades** in `data/upgrades.csv`: `id, name, kategorie, waffe_tag, wert_pro_stufe, max_stufe, gewicht`. Das Feld `waffe_tag` (`alle`/`schwert`/`kette`) existiert ab v0.1, damit das Kettenmesser später keine Umbauten braucht.
- Debug-Taste F1: Welle überspringen · F2: Level-up auslösen · F3: Frustration +10 · F4: FPS und Gegnerzahl anzeigen.

## 6. Systeme in Bau-Reihenfolge

1. Arena (Graukasten) + Kamera + Spielerbewegung + Maus-Bodenziel
2. Gegner-Grundgerüst: Steering, Separation (räumliches Raster), Kontaktschaden
3. Performance-Test mit 200 Gegnern
4. Schwert: Tap → Cleave → Wurf/Rückzug, Ausdauer
5. HP, Tod, Neustart
6. Wellen-System aus `waves.csv`, Tore
7. Schildträger + Hofmagier
8. XP-Kugeln, Level-up, 3-Karten-Auswahl aus `upgrades.csv`
9. Berserker + Kill-Heal
10. Dash
11. Riese (Boss) + Riesentor
12. Frustration (Speichern/Laden) + Run-Log
13. Juice-Pass

## 7. Monetarisierung (Stub)

Premium auf Steam, einmaliger Kaufpreis, keine Mikrotransaktionen. Preis wird nach v0.2 festgelegt. In v0.1 nichts bauen.

## 8. Analytics (Stub)

Lokale Datei `user://runs.jsonl`, eine Zeile pro Run:
`{datum, run_nr, dauer_s, welle_erreicht, todesursache, frustration_vorher, frustration_gewinn, gewaehlte_upgrades[], berserker_aktivierungen, kills_pro_angriff{tap,cleave,wurf}}`.
Dient dem Playtest-Abgleich mit §1. Keine Netzwerk-Übertragung in v0.1.

## 9. Technische Vorgaben

- Engine (S): Godot 4.x (aktuelle stabile Version), GDScript, 3D.
- Zielplattform: Windows-PC, Maus + Tastatur. Ziel 60 FPS bei 150 Gegnern.
- Gegner ohne `NavigationAgent3D` (offene Arena, Steering reicht). Bei Performance-Problemen: Gegner-Optik über `MultiMeshInstance3D`.
- Objekt-Pools für Gegner, XP-Kugeln und Geschosse (kein Erzeugen/Löschen im Kampf).
- Speicherstand (Frustration) in `user://save.json`.
- Assets: nur Graukasten-Formen und per Code erzeugte Platzhalter.

## 10. Meilensteine mit Abnahmekriterien

| # | Inhalt | Abnahme |
|---|---|---|
| M0 | Projekt, Arena, Kamera, Bewegung, Maus-Bodenziel | Spieler läuft flüssig, Blick folgt der Maus, Zoom funktioniert |
| M1 | Performance-Test: 200 Kapsel-Gegner verfolgen den Spieler | ≥ 60 FPS mit F4-Anzeige, keine Gegner-Klumpen |
| M2 | Schwert komplett + Ausdauer + HP/Tod/Neustart | Jeder Angriff tötet Rekruten; Ausdauer leer → Cleave gesperrt, Tap baut auf |
| M3 | Wellen aus CSV, 3 Gegnertypen, Tore | 8 Wellen laufen ohne Pause durch; Magier halten Abstand |
| M4 | XP, Level-up, 10 Karten, Berserker + Kill-Heal, Dash | Level-ups erscheinen ca. 10× pro Run; Heil-Deckel greift messbar |
| M5 | Riese + Riesentor, Frustration gespeichert, Run-Log | Riese besiegbar; Frustration bleibt nach Neustart des Spiels erhalten; `runs.jsonl` wird geschrieben |
| M6 | Juice-Pass, Playtest-Build (.exe) | Alle 10 Juice-Punkte drin; Build startet auf einem fremden PC |

## 11. Verifikation

- Pro Meilenstein: Abnahmekriterium selbst prüfen, Screenshot nach `docs/screenshots/`, Commit.
- Playtest nach M6: 3–5 Personen, je 3 Runs, danach 5 Fragen (übermächtig 1–5, Tod fair ja/nein, Lieblingsangriff, nervigster Moment, 4. Run freiwillig?).
- `runs.jsonl` aller Tester gegen die Tabelle in §1 auswerten.

## 12. Offene Fragen (mit Standard)

Begründungen jeweils in `docs/REVIEW_2026-12-01.md`.

| # | Frage | Standard bis zur Entscheidung |
|---|---|---|
| 1 | Engine? | Godot 4.x |
| 2 | Kamera: 3/4-Draufsicht oder Schulterkamera? | 3/4-Draufsicht, Maus auf Boden (Review 1) |
| 3 | Dash als Ausweich-Aktion? | Ja, 2 s Cooldown (Review 7) |
| 4 | Ressource: "Mana" nur Zeit-Regeneration oder "Ausdauer" mit Aufbau durch Tap? | Ausdauer, Builder/Spender (Review 5) |
| 5 | Kill-Heal: +1 HP fest oder % mit Sekunden-Deckel? | 1,5 % pro Kill, Deckel 6 %/s (Review 4) |
| 6 | Frustration-Gewinn: pro Tod oder pro Fortschritt? | Pro Fortschritt (Review 3a) |
| 7 | Frustration 100: Cooldown 0 oder Verkettung durch Kills? | Verkettung durch Kills (Review 3b) |
| 8 | Was passiert bei LMB, während das Schwert geworfen ist? | Faustschlag, 6 Schaden |
| 9 | Ziel-Run-Länge im fertigen Spiel? | 20–25 min, 3 h = Zeit bis zum ersten Sieg (Review 9) |
| 10 | Wellen fest geskriptet oder zufällig? | Fest, Zufall nur bei Upgrades |
| 11 | Animationen: nur CC0 oder Ausnahme für Mixamo? | Erst nach v0.1 relevant (Review 12) |
| 12 | Kettenmesser: Unverwundbarkeit beim Zug? Reset-Sperre? | Erst v0.2 (Review 6) |
