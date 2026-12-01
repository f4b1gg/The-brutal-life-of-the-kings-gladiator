# Fortschritt
## Aktueller Stand (2026-12-02)
- Aktueller Meilenstein: **M2 gebaut**, automatische Checks bestanden (M0, M1, M2). M1 hat Fabi angespielt („läuft smooth, Durchlaufen durch die Menge ist witzig“). Fabis Test von M2 steht noch aus.
- Was läuft: Godot-Projekt (Godot 4.7.2) in `C:\ClaudeGames\Kings Gladiator`. Graukasten-Arena, Ego-Kamera auf 2,2 m, Laufen mit WASD, Pausenmenü mit Reglern. Endloser Gegnerstrom aus den 4 Toren (bis 100, Rekruten + bis zu 8 Magier), F4-Anzeige. **Neu in M2:** Zweihandschwert mit sichtbaren Händen und Unterarmen. LMB kurz = Tap (12 Schaden, kostenlos), LMB halten = Cleave (ab 0,6 s, voll nach 1,2 s, 30→60 Schaden, 3→4,5 m, Klinge glüht beim Aufladen, 30 Ausdauer), RMB = Wurf zum Fadenkreuz (40 Schaden, Rückweg 15, 20 Ausdauer, 4 s Abklingzeit), LMB ohne Schwert = Faustschlag. Gegner werden zurückgestoßen und sterben (Rekrut 20 HP, Magier 30 HP). HP- und Ausdauer-Leiste unten links. Tod → Todesbildschirm → beliebige Taste → neuer Run in unter 0,1 s.
- Was fehlt / bekannte Fehler: Keine bekannten Fehler. **Platzhalter bis M3:** Rekruten in Nahkampf-Reichweite treffen ohne Vorwarnung (8 Schaden pro Sekunde, höchstens 4 gleichzeitig). Echte Angriffe mit goldener Vorwarnung, Parade und Konter kommen in M3. Magier schießen noch nicht. Noch kein Treffer-Feedback (weißes Aufblitzen, Hitstop, Sounds), das ist Juice in M8. Offene Fragen aus Fabis Brainstorm (Magier auf der Tribüne?, Bogenschützen?, hält die Menge den Spieler fest?, Gegner vereinzelt folgen lassen) stehen in KONZEPT §12 #4–7 und müssen vor M4 entschieden werden. Sichtfeld-Standard (95°) noch nicht endgültig.
- Nächster Schritt: Fabi spielt M2 an (siehe Testanleitung). Danach M3: Gegner-Angriffe mit Vorwarnung (golden/rot), Angriffs-Token, Bildrand-Pfeile mit Richtungston, Parade und Konter.

## Testanleitung (für Fabi)
1. Godot starten: `Downloads\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64.exe`. Beim ersten Mal **Importieren** klicken und `C:\ClaudeGames\Kings Gladiator\project.godot` auswählen.
2. Im Editor **F5** drücken (oder oben rechts auf das Play-Dreieck). Das Spiel startet, die Maus steuert jetzt den Blick.
3. Prüfen:
   - Maus bewegen: Der Blick folgt sofort, ohne Nachziehen oder Ruckeln.
   - WASD: Laufen in Blickrichtung. Rückwärts (S) ist spürbar langsamer.
   - Gegner strömen aus den 4 Toren (braun = Rekruten, blau = Magier) und verfolgen dich. **Rekruten, die dich berühren, machen jetzt Schaden** (Platzhalter bis M3).
   - **LMB kurz klicken**: Tap-Schlag. Ein Rekrut stirbt nach 2 Taps und fliegt dabei ein Stück zurück. Schnell klicken geht, Klicks während eines Schlags werden gemerkt.
   - **LMB halten**: Das Schwert geht hoch und die Klinge glüht, sobald der Cleave bereit ist (ab 0,6 s). Loslassen = Rundumschlag nach vorne. Je länger gehalten (bis 1,2 s), desto weiter und stärker. Kostet 30 Ausdauer (gelbe Leiste).
   - **Ausdauer leer**: Halten glüht nicht mehr, Loslassen macht nur einen Tap. Der Wurf geht dann auch nicht.
   - **RMB**: Wurf dorthin, wo das Fadenkreuz hinzeigt (max. 12 m). Du kannst über die Köpfe der Menge auf die Magier dahinter werfen. Während das Schwert steckt, schlägt LMB mit der Faust. Nach ca. 1,4 s fliegt das Schwert zurück und trifft alles auf dem Weg.
   - Stirbst du: roter Bildschirm „You died“, beliebige Taste → sofort neuer Run.
   - **F4**: Bildrate, Gegnerzahl und Rechenzeit. **Esc**: Pausenmenü mit Sichtfeld- und Mausregler.
4. Fragen an dich: Fühlt sich der Tap wuchtig genug an, obwohl es noch kein Aufblitzen und keinen Sound gibt? Ist 1,2 s für den vollen Cleave zu lang? Stört das Schwert irgendwo im Bild?
5. Automatische Checks (optional, im Projektordner): `Godot_v4.7.2-stable_win64_console.exe --headless --path . res://tests/m0_check.tscn`, dasselbe mit `m1_check.tscn` und `m2_check.tscn`. Alle müssen mit `BESTANDEN` enden.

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
- 2026-12-02: Fabis Feedback zu M1: läuft smooth, Durchlaufen durch die Menge macht Spaß. Brainstorm (Magier auf der Tribüne, Bogenschützen, Menge hält fest?, vereinzelt folgen, 4 Bosse pro Tageszeit, Schwierigkeitskurve) in KONZEPT §12 #4–7 und PARKPLATZ eingetragen, nichts davon gebaut
- 2026-12-02: **M2 gebaut**: Schwert mit Händen und Keyframe-Animationen (Tap, Aufladen, Cleave, Wurf, Faust, Fangen), Ausdauer, HP, Treffer mit Rückstoß, Kontaktschaden als Platzhalter, Todesbildschirm und Neustart. Check `tests/m2_check.tscn` bestanden. Nach den Screenshots korrigiert: Ruhehaltung verdeckte die Bildmitte, beim Aufladen war die Klinge unsichtbar, die HP-Leiste zeigte beim Tod noch „voll“
