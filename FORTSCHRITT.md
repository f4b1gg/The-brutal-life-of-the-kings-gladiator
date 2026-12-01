# Fortschritt
## Aktueller Stand (2026-12-01)
- Aktueller Meilenstein: **M0 gebaut**, automatischer Check bestanden (34/34). Fabis Gefühlstest steht noch aus.
- Was läuft: Godot-Projekt (Godot 4.7.2) in `C:\ClaudeGames\Kings Gladiator`. Graukasten-Arena (Oval 60 × 40 m, 5 m hohe Mauer, 4 Tore + Riesentor, 4 Säulen). Ego-Kamera auf 2,2 m, Maus-Blick ohne Verzögerung, Fadenkreuz. Laufen mit WASD (6 m/s, rückwärts 4,8 m/s). Pausenmenü (Esc) mit Reglern für Sichtfeld (80–110°) und Mausempfindlichkeit, die Werte bleiben nach Neustart gespeichert. 165 FPS auf Fabis PC (RTX 5070, Bildrate durch VSync auf den Monitor begrenzt). Stehende Gegner-Attrappen in Gegnergröße (nur für M0).
- Was fehlt / bekannte Fehler: Keine bekannten Fehler. Wie sich Maus und Laufen anfühlen, kann nur Fabi beurteilen. Die Attrappen (`scripts/arena/dummy_crowd.gd`, `m0_dummies` in balance.json) fliegen in M1 raus. In M1 prüfen, ob die Standard-Physik 100 Gegner schafft, sonst auf das eingebaute Jolt umstellen (vorher fragen). Offen für später: Asset-Regel lockern, Grafikstil (Stiltest), Kettenmesser-Details.
- Nächster Schritt: Fabi spielt M0 an (siehe Testanleitung). Danach M1: Performance-Test mit 100 Kapsel-Gegnern, die den Spieler verfolgen, mit FPS-Anzeige auf F4.

## Testanleitung (für Fabi)
1. Godot starten: `Downloads\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64.exe`. Beim ersten Mal **Importieren** klicken und `C:\ClaudeGames\Kings Gladiator\project.godot` auswählen.
2. Im Editor **F5** drücken (oder oben rechts auf das Play-Dreieck). Das Spiel startet, die Maus steuert jetzt den Blick.
3. Prüfen:
   - Maus bewegen: Der Blick folgt sofort, ohne Nachziehen oder Ruckeln.
   - WASD: Laufen in Blickrichtung. Rückwärts (S) ist spürbar langsamer.
   - Man blickt über die Köpfe der braunen Attrappen auf die blauen „Magier“ dahinter.
   - Gegen die Mauer oder eine Säule laufen: Man bleibt stehen.
   - **Esc**: Pausenmenü. Sichtfeld- und Mausregler ausprobieren, mit Esc oder „Resume“ zurück.
   - Alt+Tab aus dem Spiel: Beim Zurückkommen ist es pausiert.
4. Fragen an dich: Fühlt sich die Maus gut an (Standard 1.00)? Ist 95° Sichtfeld angenehm? Wird dir beim Umsehen schwindelig?
5. Automatischer Check (optional, im Projektordner): `Godot_v4.7.2-stable_win64_console.exe --headless --path . res://tests/m0_check.tscn` muss mit `M0-CHECK: BESTANDEN` enden.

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
