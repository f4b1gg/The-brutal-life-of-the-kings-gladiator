# Fortschritt
## Aktueller Stand (2026-12-01)
- Aktueller Meilenstein: **M1 gebaut**, automatische Checks bestanden (M0 34/34, M1 komplett). M0 hat Fabi angespielt („passt soweit“). Fabis Test von M1 steht noch aus.
- Was läuft: Godot-Projekt (Godot 4.7.2) in `C:\ClaudeGames\Kings Gladiator`. Graukasten-Arena (Oval 60 × 40 m, 5 m hohe Mauer, 4 Tore + Riesentor, 4 Säulen). Ego-Kamera auf 2,2 m, Maus-Blick ohne Verzögerung, Fadenkreuz. Laufen mit WASD (6 m/s, rückwärts 4,8 m/s). Pausenmenü (Esc) mit Reglern für Sichtfeld (80–110°) und Mausempfindlichkeit. **Neu in M1:** endloser Gegnerstrom aus den 4 normalen Toren bis 100 Gegner (Rekruten + bis zu 8 Magier). Rekruten umzingeln den Spieler, ohne zu verklumpen, Magier halten 10–14 m Abstand (schießen noch nicht). F4 zeigt Bildrate, Gegnerzahl und Rechenzeit. Messwerte mit 100 Gegnern: ca. 240 FPS (RTX 5070, VSync), Gegner-Logik ca. 1–2 ms pro Takt.
- Was fehlt / bekannte Fehler: Keine bekannten Fehler. Noch ohne Angriffe: Gegner machen keinen Schaden, der Spieler hat kein Schwert (kommt in M2/M3). Vorläufig schiebt der Spieler die Menge einfach beiseite. Ob die Menge ihn festhalten soll, klären wir mit den Gegner-Angriffen in M3/M4. Sichtfeld-Standard (95°) ist noch nicht endgültig, siehe Fragen unten. Offen für später: Asset-Regel lockern, Grafikstil (Stiltest), Kettenmesser-Details. Neue Ideen von Fabi (aufladbarer Sprung, aufgeladener Wurf, Miniboss nach jeder Welle) liegen im PARKPLATZ und warten auf seine Entscheidung.
- Nächster Schritt: Fabi spielt M1 an (siehe Testanleitung). Danach M2: Schwert mit sichtbaren Händen (Tap, Cleave, Wurf), Ausdauer, HP, Tod und Neustart.

## Testanleitung (für Fabi)
1. Godot starten: `Downloads\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64.exe`. Beim ersten Mal **Importieren** klicken und `C:\ClaudeGames\Kings Gladiator\project.godot` auswählen.
2. Im Editor **F5** drücken (oder oben rechts auf das Play-Dreieck). Das Spiel startet, die Maus steuert jetzt den Blick.
3. Prüfen:
   - Maus bewegen: Der Blick folgt sofort, ohne Nachziehen oder Ruckeln.
   - WASD: Laufen in Blickrichtung. Rückwärts (S) ist spürbar langsamer.
   - Gegner strömen aus den 4 Toren (braun = Rekruten, blau = Magier). Rekruten laufen auf dich zu und umzingeln dich, Magier bleiben in 10–14 m Abstand stehen.
   - Wenn die Rekruten dicht vor dir stehen, blickst du über ihre Köpfe auf die Magier dahinter.
   - Wegrennen: Die Rekruten holen dich ein, die Magier halten Abstand.
   - **F4**: Anzeige oben links mit Bildrate, Gegnerzahl und Rechenzeit. Die Bildrate sollte mit 100 Gegnern deutlich über 60 liegen.
   - Gegen die Mauer oder eine Säule laufen: Man bleibt stehen.
   - **Esc**: Pausenmenü. Sichtfeld- und Mausregler ausprobieren, mit Esc oder „Resume“ zurück.
   - Alt+Tab aus dem Spiel: Beim Zurückkommen ist es pausiert.
4. Fragen an dich: Sichtfeld mitten in der Menge mal mit 90°, 95° und 105° ausprobieren: Wo siehst du genug von der Seite, und wo wirken die Gegner noch wuchtig? Kreist die Menge zu unruhig um dich herum?
5. Automatische Checks (optional, im Projektordner): `Godot_v4.7.2-stable_win64_console.exe --headless --path . res://tests/m0_check.tscn` und dasselbe mit `m1_check.tscn`. Beide müssen mit `BESTANDEN` enden.

## Verlauf
- 2026-12-01: Projekt eingerichtet (CLAUDE.md, KONZEPT.md, ENTSCHEIDUNGEN.md, FORTSCHRITT.md, PARKPLATZ.md, docs/VISION.md, docs/REVIEW_2026-12-01.md)
- 2026-12-01: Kernentscheidungen eingearbeitet (Parade/Konter, Ausdauer, Kill-Heal, Frustration-Leiste, Hass, Verhaltens-Karten); v0.1 jetzt 8 Meilensteine (M0–M7)
- 2026-12-01: Berserker automatisch, Gunst des Publikums ergänzt, Namen getauscht (Hass = Leiste im Run, Frustration = Meta); v0.1 jetzt M0–M8
- 2026-12-01: Namen zurück (Frustration = Leiste im Run, Hass = Meta), Speerkämpfer ergänzt, Narben als Hass-Mechanik vorgeschlagen, Heil-Reserve 70 %
- 2026-12-01: Kamera auf Ego-Perspektive umgestellt (max. 60 Gegner, Angriffs-Token, Bildrand-Warnungen), Narben-Ansicht im Menü, Tuning-Regel Heilung vor Gegner-Nerf, Bild-Prompts
- 2026-12-01: Bild-Prompts detailliert (Cleave, Parade, Narben-Ansicht), HUD festgelegt, Debug-Kamera F8 für Ego-/Schulter-Vergleich in M0
- 2026-12-01: Ego-Perspektive nach Bildvergleich bestätigt, Third-Person und Draufsicht verworfen, Animations-Strategie ergänzt, Debug-Kamera F8 wieder entfernt
- 2026-12-01: Konzept v0.1 abgeschlossen; Asset-Plan (Stil, Quellen, Sounds, Lizenzen) angelegt; Endlos-Modus nach Balatro-Vorbild im Parkplatz
- 2026-12-01: Repo nach `C:\ClaudeGames\Kings Gladiator` geklont, Standard-Branch auf GitHub in `main` umbenannt, Git-Name und noreply-Adresse eingerichtet
- 2026-12-01: **M0 gebaut**: Godot-Projekt, Arena, Ego-Kamera, Maus-Blick, Fadenkreuz, Bewegung, Pausenmenü mit Reglern. Automatischer Check `tests/m0_check.tscn` 34/34 bestanden, Screenshots in docs/screenshots/
- 2026-12-01: Fabis Feedback zu M0: passt. Neue Ideen in den PARKPLATZ (aufladbarer Sprung, aufgeladener Wurf, Miniboss nach jeder Welle, weitere Helfer-Gegner)
- 2026-12-01: **M1 gebaut**: Gegner-Manager (Pool, Verfolgen, Abstand, räumliches Raster), endloser Strom aus den Toren mit Rekruten und Magiern, F4-Anzeige. Check `tests/m1_check.tscn` bestanden: 100 Gegner, keine Klumpen (max. 1 cm Überlappung), ca. 240 FPS. Fehler im Check gefunden und behoben: Die Menge hat sich bis zu 27 cm zusammengequetscht, weil die hinteren Reihen gedrängelt haben
