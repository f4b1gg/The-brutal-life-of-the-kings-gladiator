# Arbeitsregeln für The Brutal Life of the King's Gladiator
Lesereihenfolge: KONZEPT.md → ENTSCHEIDUNGEN.md → FORTSCHRITT.md
(F) = festgelegt, nicht nachfragen. (T) = Startwert, wird im Playtest getunt.
- Nur bauen, was in KONZEPT.md für die aktuelle Version steht. Neue Ideen → PARKPLATZ.md.
- Zahlen an einer Stelle (Konfigurationsdatei), nicht verstreut im Code.
- Keine neuen Plugins/Pakete ohne Rückfrage.
- Assets nur CC0 oder per Code erzeugt; Herkunft in ENTSCHEIDUNGEN.md, KI-Assets extra kennzeichnen.
- Roblox: keine Toolbox-Modelle mit Skripten.
- Erklärungen auf Anfängerniveau. Bei Fehlern erklären, warum der Ansatz nicht funktioniert hat.
- Größere Änderungen am Umfang vorher mit Fabi absprechen.
- Nach jedem Meilenstein: Commit, Screenshot nach docs/screenshots/, FORTSCHRITT.md aktualisieren.

## Projektspezifisch
- (S) in KONZEPT.md = Standard aus dem Review; gilt, bis Fabi die offene Frage in KONZEPT.md §12 entscheidet. Danach in ENTSCHEIDUNGEN.md eintragen und (S) durch (F) ersetzen.
- Gesamtvision: docs/VISION.md (nicht bauen, nur Orientierung). Begründungen: docs/REVIEW_2026-12-01.md.
- Code-Aufbau: alle Zahlen in `data/balance.json` (Zugriff `Balance.get_float("pfad.zum.wert")`), Texte in `data/texts.csv` (`Texts.t("id")`), Einstellungen über `Settings`. Ziel-Logik nur über `CameraRig.get_aim_ray()` / `get_view_forward()`.
- Gegner: `scripts/enemies/enemy_manager.gd` bewegt alle Gegner zentral (keine Physik-Körper, Objekt-Pool). Treffer laufen über `find_...()` und `hit()`. Indizes ändern sich, wenn Gegner sterben; über mehrere Takte die feste id merken. Der M1-Gegnerstrom (`endless_spawner.gd`) ist ein Platzhalter bis zum Wellen-System in M4. Gegner-Angriffe (M3): `_update_attacks()` im EnemyManager (Token, Ausholen, goldenes Aufblitzen, Zuschlagen, Betäubung). Ob ein Schlag pariert wird, fragt der Manager per `try_parry()` beim Schwert (verbunden mit `set_combat()` in `main.gd`). „Im Sichtfeld?“ nur über `CameraRig.is_in_view()`.
- Spieler-Kampf: `scripts/player/sword.gd` (Eingaben und Zustände), Haltungen als Keyframes in `scenes/player/viewmodel.tscn` (auf die Zeiten aus balance.json gestreckt), Stoß-Dash: Eingabe und Treffer in `sword.gd`, die Bewegung in `player.gd` (`start_dash`/`stop_dash`). Haltungen prüfen mit dem Werkzeug `tests/viewmodel_poses.tscn` (mit Fenster, fotografiert jede Haltung). Hände und Schwert sind über `camera.viewmodel_fov` vom Sichtfeld-Regler entkoppelt. Anzeigen am Fadenkreuz: `scripts/ui/combat_indicator.gd`. Gegner-HP-Leisten: Shader `shaders/enemy_health_bar.gdshader`, Werte pro Gegner im EnemyManager. Tote Gegner kippen im EnemyManager um (`_dying`), erst danach geht ihr Modell zurück in den Pool. Kill-Zähler: `scripts/ui/kill_counter.gd`. Parade, Fehlparade und Konter: `sword.gd` (Leertaste = Aktion `parry`), die Fehlparade bremst den Spieler über `get_move_factor()`. Pfeile am Bildrand und Treffer-Bogen: `scripts/ui/threat_indicator.gd`, Warnton: `scripts/audio/attack_warning_sounds.gd` (Ton per Code erzeugt).
- Experiment-Zweig `experiment/rage-balance` (Stand 2026-12-03, `main` = M3): Test-Spielphasen über `Settings.phase` (Werte nur über `Settings.phase_float()`/`phase_int()`, Zahlen in `balance.json` unter `phases`, Knöpfe im Pausenmenü, Phasenwechsel startet den Run neu). Spieler-Schaden läuft im Schwert über `_damage()`. Rage: `scripts/player/rage.gd` (Knoten unter Player), das Schwert fragt `attack_speed()`/`charge_factor()` und meldet Treffer per `on_damage_dealt()` (Lebensraub, Grundlage `EnemyManager.last_damage_dealt`). Schrei: `EnemyManager.roar()`. Salve oder Lücke: `_fit_strike_time()` im EnemyManager. Konter-Stich: Animation „counter“, `Sword.is_invulnerable()` fragt der Manager beim Zuschlagen. Anzeigen: `status_bars.gd` (Rage-Leiste), `rage_vignette.gd` + `shaders/rage_vignette.gdshader`. Aufladen im Stand: `Sword.is_charge_rooted()` / `get_move_factor()`. Check: `tests/rage_check.tscn`.
- Automatischer Check pro Meilenstein: `tests/mX_check.tscn`, gemeinsame Hilfen in `tests/check_base.gd`. Alte Checks bei jedem Meilenstein mitlaufen lassen. Checks laufen mit den Standard-Einstellungen (`Settings.use_defaults()`), nicht mit Fabis gespeicherten. Im Projektordner mit der Konsolen-Version von Godot starten: `--headless --path . res://tests/m0_check.tscn` (nur Logik) oder ohne `--headless` (mit Fenster: Bildrate und Screenshots nach docs/screenshots/).
- Git-Abgleich mit GitHub:
  - Zu Beginn jeder Session `git pull`, damit Änderungen aus anderen Sessions ankommen.
  - Nach jedem Meilenstein und am Session-Ende: Commit **und** Push.
  - Zu Hause wird auf dem Standard-Branch gearbeitet (Empfehlung: auf GitHub in `main` umbenennen). Cloud-Sessions vom Handy arbeiten auf eigenen `claude/...`-Branches. Die werden zu Hause per Merge übernommen, wenn Fabi das sagt.

## Session-Routine (aus dem Spielprojekt-Starter, damit sie auch ohne Skill gilt)
- **Session-Start:** `git pull` → CLAUDE.md → KONZEPT.md → ENTSCHEIDUNGEN.md → FORTSCHRITT.md lesen → Stand in höchstens 3 Zeilen zusammenfassen und den nächsten Schritt vorschlagen.
- **Session-Ende:** FORTSCHRITT.md aktualisieren (Datum, Stand, nächster Schritt, Testanleitung) → neue Entscheidungen in ENTSCHEIDUNGEN.md, neue Ideen in PARKPLATZ.md → Commit mit kurzer Beschreibung → Push.
- **Brainstorm-Dateien (BRAINSTORM_<Datum>.md):** Mit (F) markierte Punkte übernehmen. Unmarkierte Punkte in PARKPLATZ.md oder als offene Frage in KONZEPT.md. Widersprüche zu KONZEPT.md nicht selbst entscheiden, Fabi kurz fragen.
