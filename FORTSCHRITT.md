# Fortschritt
## Aktueller Stand (2026-12-02)
- Aktueller Meilenstein: **M2 fertig, nach Fabis zweitem und drittem Test angepasst.** Automatische Checks bestanden (M0, M1, M2).
- Was läuft: Godot-Projekt (Godot 4.7.2) in `C:\ClaudeGames\Kings Gladiator`. Graukasten-Arena, Ego-Kamera auf 2,2 m, Laufen mit WASD, Pausenmenü mit Reglern. Endloser Gegnerstrom aus den 4 Toren (bis 100, Rekruten 70 HP + bis zu 8 Magier 50 HP, die hinter der Menge bleiben), F4-Anzeige. Zweihandschwert auf der rechten Schulter: LMB kurz = Tap (24, mit der Schneide), LMB halten = Cleave (Lade-Ring am Fadenkreuz), **RMB = Stoß-Dash** (halten = aufladen, Bogen rechts am Fadenkreuz). HP-Leisten über getroffenen Gegnern. Tote Gegner kippen um. Kill-Zähler oben. HP- und Ausdauer-Leiste, Tod → Todesbildschirm → beliebige Taste → neuer Run.
- **Neu nach Fabis drittem Test:**
  - **Wurf raus, Stoß-Dash rein:** RMB halten zieht das Schwert zurück (voll nach 0,8 s), Loslassen = Stich, man fliegt 2,5 m (getippt) bis 7 m (voll) nach vorne. Hält am ersten Gegner an und trifft nur ihn (20 bis 55 Schaden, voll tötet er einen Magier). 20 Ausdauer, 3 s Abklingzeit.
  - RMB während eines Schlags wird gemerkt (Kombo Cleave → Stoß).
  - **Tote Gegner kippen um**, liegen kurz und sinken in den Boden.
  - **Kill-Zähler** oben in der Mitte, mit „+N“ für Kills auf einen Schlag.
  - Rekruten treffen schon nach 0,5 s statt nach 1 s.
  - **Tap trifft mit der Schneide** statt mit der flachen Seite.
- Was fehlt / bekannte Fehler: **Platzhalter bis M3:** Rekruten in Nahkampf-Reichweite treffen ohne Vorwarnung (8 Schaden pro Sekunde, höchstens 4 gleichzeitig). Magier schießen noch nicht. Noch kein Treffer-Feedback (Aufblitzen, Hitstop, Sounds), das ist Juice in M8.
- **Offene Entscheidungen:** KONZEPT §12 **#11 Blocken + Parade (vor M3!)**, außerdem #4–#7, #9 (Rundschild), #12 (Erschöpfung) und die Überschneidung Stoß/„Sprungschlag“ (#8).
- Nächster Schritt: Fabi testet Stoß, Umkippen und Kill-Zähler und entscheidet #11. Danach M3: Gegner-Angriffe mit Vorwarnung, Angriffs-Token, Bildrand-Pfeile, Parade (und ggf. Blocken) und Konter.

## Testanleitung (für Fabi)
1. Im Projektordner die Änderungen holen (auf `main`): `git fetch origin`, dann `git merge origin/claude/sleepy-bohr-yne4vu`.
2. Godot starten: `Downloads\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64.exe`, Projekt öffnen, **F5**.
3. Prüfen:
   - **RMB tippen:** kurzer Satz nach vorne (2,5 m). **RMB halten:** Schwert zieht sich zurück, der Bogen rechts am Fadenkreuz füllt sich und blinkt bei voll. Loslassen: weiter Satz (7 m). Steht ein Gegner im Weg, hältst du vor ihm an und triffst nur ihn.
   - **Voller Stoß auf einen Magier** tötet ihn. Ein Rekrut überlebt mit einem kleinen Rest.
   - **Kombo:** LMB halten (voller Cleave), noch im Schwung RMB drücken und halten: Der Stoß wird danach aufgeladen.
   - **Gegner sterben:** Sie kippen vom Schlag weg um und versinken. Oben steht „Kills N“, daneben kurz „+N“ für die Kills eines Schlags.
   - **Tap:** Die Klinge trifft mit der Schneide, nicht mehr flach.
   - Rekruten treffen dich jetzt schneller, wenn du in ihnen stehst.
4. Automatische Checks (optional, im Projektordner): `Godot_v4.7.2-stable_win64_console.exe --headless --path . res://tests/m0_check.tscn`, dasselbe mit `m1_check.tscn` und `m2_check.tscn`. Alle müssen mit `BESTANDEN` enden.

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
- 2026-12-02: Fabis Feedback zu M2: Tap fühlt sich wuchtig an. **M2 überarbeitet:** Schwert beidhändig auf der rechten Schulter (neue Haltungen für alle Animationen), festes Sichtfeld für Hände und Schwert (Spieler wählt 80–110° frei), Lade-Ring und Wurf-Abklingzeit am Fadenkreuz, Wurf ohne Reichweitengrenze (flog vorher bei Zielen über den Horizont schräg auf 12 m in den Boden), HP-Leisten über getroffenen Gegnern mit weißem Schadens-Streifen. M2-Check um 25 Prüfungen erweitert, alle bestanden. Brainstorm (Eskalation des Königs, Balance-Kombos) in PARKPLATZ und KONZEPT §12 #5
- 2026-12-02: Fabis zweiter M2-Test: Rechtsklick-„Bug“ untersucht (kein Programmierfehler, siehe ENTSCHEIDUNGEN). **Gegner nicht mehr mit einem Treffer tot** (Rekrut 70 HP, Magier 50 HP, Tap 24), Magier weichen der Menge aus, HP-Leisten größer. M1- und M2-Check erweitert (Magier nicht in der Menge, zweiter Treffer auf der HP-Leiste, Kombos). Großer Waffen-Brainstorm (Schwert-Stoß, Rundschild, aufladbarer RMB, Blocken, Erschöpfung, Kettenmesser) als offene Fragen in KONZEPT §12 #8–#13 und im PARKPLATZ, nichts davon gebaut
- 2026-12-02: Fabis dritter M2-Test: **Wurf durch Stoß-Dash ersetzt** (hält am ersten Gegner, Einzelziel, aufladbar), Faust entfernt, RMB wird während Schlägen gemerkt. Tote Gegner kippen um, Kill-Zähler mit „+N“, erster Kontakttreffer nach 0,5 s, Tap trifft mit der Schneide (gemessen 0,74 → 0,27). Kettenmesser wartet (Fabi). M2-Check umgebaut (Stoß, Umkippen, Kill-Zähler, Schneide, Kombo), Screenshots in docs/screenshots/
