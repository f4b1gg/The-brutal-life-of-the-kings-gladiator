# Fortschritt
## Aktueller Stand (2026-12-02)
- Aktueller Meilenstein: **M3 fertig** (Gegner-Angriffe mit Vorwarnung, Angriffs-Token, Bildrand-Pfeile, Parade, Konter). Automatische Checks bestanden (M0, M1, M2, M3), 165 FPS mit 100 Gegnern. Wartet auf Fabis Test.
- Was läuft: Godot-Projekt (Godot 4.7.2) in `C:\ClaudeGames\Kings Gladiator`. Graukasten-Arena, Ego-Kamera auf 2,2 m, Laufen mit WASD, Pausenmenü mit Reglern. Endloser Gegnerstrom aus den 4 Toren (bis 100, Rekruten 70 HP + bis zu 8 Magier 50 HP hinter der Menge), F4-Anzeige. Zweihandschwert: LMB kurz = Tap, LMB halten = Cleave, RMB = Stoß-Dash (**ohne Abklingzeit**, nur Ausdauer), **Leertaste = Parade**. HP-Leisten über getroffenen Gegnern, tote Gegner kippen um, Kill-Zähler. Tod → Todesbildschirm → neuer Run.
- **Neu in M3:**
  - **Rekruten greifen richtig an:** Sie heben ihr Schwert (0,5 s), blitzen die letzten 0,3 s golden auf und schlagen dann zu (8 Schaden). Höchstens 4 greifen gleichzeitig an, die anderen warten, bis sie dran sind. Wer zurückweicht oder sie per Cleave wegstößt, lässt sie ins Leere schlagen.
  - **Parade (Leertaste):** 0,25 s Fenster, gilt für alles vor dir (180°, also auch etwas außerhalb des Bildes). Mehrere Schläge gleichzeitig werden alle pariert. Die Angreifer sind 1 s betäubt (lehnen sich zurück) und fliegen 1 m weg, das Spiel friert ganz kurz ein.
  - **Konter:** Nach der Parade läuft ein goldener Ring ums Fadenkreuz ab (0,8 s). LMB in dieser Zeit = Konter, tötet einen Rekruten mit einem Schlag.
  - **Fehlparade:** Leertaste ohne Treffer = 0,4 s kein Angriff und halbes Lauftempo.
  - **Warnungen:** Holt ein Gegner außerhalb des Sichtfelds aus, holt er 0,3 s länger aus, am Bildrand erscheint ein goldener Pfeil in seine Richtung und ein Warnton kommt von dort. Nach einem Treffer zeigt ein roter Bogen am Bildrand, woher er kam.
  - **Stoß ohne Abklingzeit** (Fabi): nur noch Ausdauer, 2–3 Stöße hintereinander gehen.
- Was fehlt / bekannte Fehler: Magier schießen noch nicht (kommt mit den Gegnertypen in M4, dann auch rote Warnungen). Funken, Klang und Zeitlupe bei der Parade sind Juice (M8). Frustration +5 % pro Parade kommt mit der Frustration-Leiste in M5.
- **Offene Entscheidungen:** KONZEPT §12 **#11 Blocken** (nach deinem M3-Test), **#6 Hält die Menge fest?** und #4, #5, #7 (vor M4), #12 Erschöpfung, Ersatz für die Karte „Stoß-Abklingzeit“ (vor M6), Überschneidung Stoß/„Sprungschlag“ (#8).
- Nächster Schritt: Fabi testet M3 und entscheidet #11 und #6. Danach M4 (Wellen aus CSV, 4 Gegnertypen, Tore), dafür vorher #4, #5, #7 klären.

## Testanleitung (für Fabi)
1. **Godot neu laden:** Die Leertaste ist eine neue Eingabe in `project.godot`. Damit der geöffnete Editor sie nicht beim nächsten Speichern überschreibt: im Editor oben **Projekt → Aktuelles Projekt neu laden** (englisch: Project → Reload Current Project). Oder Godot schließen und neu öffnen.
2. **F5** drücken.
3. Prüfen:
   - **Stehen bleiben, Rekruten kommen lassen:** Sie heben das Schwert und blitzen kurz golden auf, dann trifft es. Nie mehr als 4 auf einmal.
   - **Parieren:** Leertaste drücken, wenn sie golden aufblitzen. Kein Schaden, die Angreifer kippen nach hinten und taumeln weg. Mehrere von vorne auf einmal: eine Parade reicht.
   - **Kontern:** Direkt danach erscheint ein goldener Ring ums Fadenkreuz. Jetzt LMB: Der Rekrut stirbt mit einem Schlag.
   - **Fehlparade:** Leertaste ohne Angriff: kurz langsam, kein Schlag möglich.
   - **Von hinten:** Den Rekruten den Rücken zudrehen. Am Bildrand erscheint ein goldener Pfeil zum Angreifer, dazu ein Piepton aus seiner Richtung. Nach einem Treffer zeigt ein roter Bogen, woher er kam.
   - **Ausweichen:** Beim goldenen Aufblitzen zurückweichen oder per Cleave wegstoßen: Der Schlag geht ins Leere.
   - **Stoß:** RMB 2–3 Mal hintereinander geht jetzt (keine Abklingzeit), bis die Ausdauer leer ist.
4. Automatische Checks (optional, im Projektordner): `Godot_v4.7.2-stable_win64_console.exe --headless --path . res://tests/m0_check.tscn`, dasselbe mit `m1_check.tscn`, `m2_check.tscn` und `m3_check.tscn`. Alle müssen mit `BESTANDEN` enden.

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
- 2026-12-02: Neuen Stand der Cloud-Session (Zweig `claude/sleepy-bohr-yne4vu`) in `main` übernommen. Fabi: **keine Abklingzeiten**, alles hängt an der Ausdauer → Stoß-Abklingzeit entfernt
- 2026-12-02: **M3 gebaut**: echte Gegner-Angriffe (Ausholen mit Schwert, goldenes Aufblitzen, Angriffs-Token, Schlag ins Leere bei Abstand), Parade auf der Leertaste (Horden-Regel, Betäubung, Hitstop), Konter mit Ring am Fadenkreuz, Fehlparade, Bildrand-Pfeile, Warnton, Treffer-Bogen. Platzhalter-Kontaktschaden entfernt. Check `tests/m3_check.tscn` (40 Prüfungen) bestanden, M0–M2 weiter bestanden, Screenshots in docs/screenshots/
