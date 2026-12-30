# Ziele
Ein Ziel pro Chat, danach Commit und neuer Chat. Grenze: 300.000 Tokens, ab 220.000 nichts Großes mehr anfangen, ab 250.000 Abschluss.
Größe in Punkten (1 Punkt ≈ 10.000 Tokens): Start 9, je geänderte Code-Datei 1, je 100 neue Zeilen Code 2, je Testrunde im Spiel 3, Technik nachlesen 3, je 2 Suchen im Asset-Store 1 (höchstens 6 Suchen), Doku und Commit 1. Ziel: 10 bis 20 Punkte, über 25 teilen.
Status: offen, in Arbeit, wartet auf Test, fertig. Freigegebene Ziele stehen als eine Zeile unter „Erledigt“.
Braucht = Ziele, die vorher fertig sein müssen. Fragen = Antworten des Nutzers, die vor dem Bauen nötig sind (FRAGEN.md).

Grundlage: Fabis Test vom 2026-12-30 auf `experiment/vollgas` (Stand `90e03b6`), Plan von Fabi freigegeben („Plan alles ok“). Regeln dazu in KONZEPT.md §3 „Nach dem vierten Playtest“.

## Z-001 | offen | Risiko: mittel | Zwischenstand abschließen: Checks reparieren
- Ergebnis: Alle automatischen Checks laufen wieder auf dem Stand nach dem vierten Umbau (Taste R, neue Ultis, Geister, Fusionen, Werte wachsen beim Level-up von selbst), damit die folgenden Ziele sich darauf verlassen können.
- Größe: etwa 18 Punkte
- Fertig, wenn:
  - [ ] `m2`, `m5` und `weapons` laden wieder und prüfen die neuen Ultis und das Wachstum statt der alten Werte-Karten
  - [ ] `m6 teil1`, `kit`, `endless` und `storm teil1` bestehen
  - [ ] Gravity Well geprüft: Der Landeplatz zieht im Test wirklich an (Befund aus FORTSCHRITT: 6,0 m statt 6,2 m), Ursache behoben oder Test korrigiert und begründet
  - [ ] Ein kurzer neuer Check prüft Taste R (je Waffe einmal), Geister und eine Fusion
  - [ ] Alle Checks zusammen bestanden, Zahl der Prüfungen in FORTSCHRITT.md
- Nicht Teil davon: Balance ändern, neue Inhalte
- Braucht: keins
- Fragen: keine
- Nutzer testet: nichts Neues, nur dass das Spiel wie in seinem letzten Test startet

## Z-002 | offen | Risiko: mittel | Balance-Notbremse: Untergrenzen und zähere Elite-Gegner
- Ergebnis: Rechtsklick lässt sich nicht mehr spammen, keine Abklingzeit fällt durch Karten oder automatisches Wachstum auf 0. Elite-Gegner und Bosse halten mit der Zeit mehr aus, Rekruten bleiben zerbrechlich (Masse = Gefühl, Elite = Gefahr).
- Größe: etwa 19 Punkte
- Fertig, wenn:
  - [ ] Nach 25 Level-ups (F2) ist der Rechtsklick jeder Waffe (Stoß, Schildansturm, Hammersprung) frühestens nach 2,0 s wieder bereit (Untergrenze in balance.json)
  - [ ] Keine andere Abklingzeit (Tornado, Ulti, Rage, Taste R, lila Fähigkeiten) sinkt unter 50 % ihres Startwerts, egal wie viele Karten oder Level-ups
  - [ ] Schildträger, Speerkämpfer, Champion und Riese bekommen pro Welle bzw. Endlos-Stufe mehr Leben (Faktoren in balance.json), Rekruten nicht
  - [ ] Bot-Tabelle (`tools/bot_table.py`) vorher und nachher in FORTSCHRITT.md
- Nicht Teil davon: Endlos-Steigerung über Stärke (Z-008), größere Arena (Z-007)
- Braucht: Z-001
- Fragen: F-022, F-024
- Nutzer testet: Rechtsklick-Spam geht nicht mehr. Fühlen sich Schildträger, Speerkämpfer und Champions spät im Run gefährlicher an, während Rekruten weiter schnell fallen?

## Z-003 | offen | Risiko: niedrig | Tornado aufladen (Halten = mehr)
- Ergebnis: F halten lädt den Tornado auf. Je länger, desto größer der Radius, voll geladen zieht er Gegner aus der ganzen Arena. Loslassen löst aus.
- Größe: etwa 18 Punkte
- Fertig, wenn:
  - [ ] Antippen von F gibt den bisherigen Tornado (11 m), volle Ladung (Startwert 2,0 s) zieht Gegner aus der ganzen Arena
  - [ ] Beim Aufladen ist man langsamer (Startwert 50 %), ein Ring am Boden zeigt den aktuellen Radius, ein Ton steigt mit
  - [ ] Wird man beim Aufladen betäubt, verfällt die Ladung, die Abklingzeit startet nicht
  - [ ] Die Tornado-Karten wirken weiter (Radius, Abklingzeit, Easy Prey)
- Nicht Teil davon: Rechtsklick-Aufladen (Z-004)
- Braucht: Z-002
- Fragen: keine
- Nutzer testet: Lohnt sich das volle Aufladen trotz Verwundbarkeit? Ist der volle Tornado zu stark?

## Z-004 | offen | Risiko: mittel | Hammersprung aufladen (Halten = mehr)
- Ergebnis: Beim Hammer lädt Rechtsklick halten den Sprung auf. Kurz halten = flacher, kurzer Sprung mit mehr Schaden beim Aufschlag. Lang halten = hoher, weiter Sprung. Loslassen springt zum Fadenkreuz. Weniger Zeit in der Luft.
- Größe: etwa 18 Punkte
- Fertig, wenn:
  - [ ] Kurzes Halten (unter Startwert 0,3 s) = kurzer Sprung bis etwa 5 m mit dem höchsten Aufschlag-Schaden, volles Halten (Startwert 1,2 s) = bis zur größten Weite mit weniger Schaden
  - [ ] Ein Kreis am Boden zeigt beim Halten die Landestelle am Fadenkreuz und wächst mit der Ladung
  - [ ] Längste Zeit in der Luft höchstens 0,8 s (Startwert), Noch-einmal-Klicken bricht weiter sofort ab
  - [ ] Schwert-Stoß und Schildansturm bleiben ein einfacher Klick, die 2-s-Untergrenze aus Z-002 gilt für alle
- Nicht Teil davon: Aufladen für Schwert und Schild
- Braucht: Z-002
- Fragen: F-023
- Nutzer testet: Fühlt sich kurzer Smash gegen langen Sprung unterschiedlich und nützlich an?

## Z-005 | offen | Risiko: mittel | Boss-Hinrichtung mit E
- Ergebnis: Ist die Haltung des Riesen gebrochen, muss man hinlaufen und E drücken. Kurze Kamerafahrt, der Spieler ist unverwundbar und setzt einen großen Schlag. Normale Treffer auf den gebrochenen Boss machen nur normalen Schaden.
- Größe: etwa 16 Punkte
- Fertig, wenn:
  - [ ] Linksklick auf den gebrochenen Riesen löst keinen Gnadenstoß mehr aus, nur normalen Schaden
  - [ ] Nur in Reichweite (Startwert 4 m) eines gebrochenen Bosses erscheint „E: Execute“, und E löst dann die Hinrichtung statt Rage aus
  - [ ] Hinrichtung: Kamerafahrt (Startwert 1,5 s), Spieler unverwundbar, ein Schlag mit großem Schaden (Startwert 25 % der Boss-Leben), danach steht der Boss wieder auf und die Haltung füllt sich neu
  - [ ] Bricht die Haltung und niemand richtet hin, erholt sich der Boss nach der bisherigen Zeit von selbst
- Nicht Teil davon: neuer Boss (Z-009)
- Braucht: Z-001
- Fragen: F-027
- Nutzer testet: Fühlt sich die Hinrichtung wie ein Moment an? Ist die Kamerafahrt zu lang oder zu kurz?

## Z-006 | offen | Risiko: niedrig | Karten-System klar: Aktiv, Passiv, Verwandlung
- Ergebnis: In der Kartenwahl, in der Fähigkeiten-Liste und unter „Your Build“ sieht man sofort, ob eine Karte eine **aktive Fähigkeit** (eigene Taste, Abklingzeit), ein **Passiv** (wirkt von selbst) oder eine **Verwandlung** (ändert eine vorhandene Taste) ist. Jede Fähigkeit hat ein eigenes Bild.
- Größe: etwa 20 Punkte
- Fertig, wenn:
  - [ ] Drei klar verschiedene Karten-Formen: Aktiv = eckiger Rahmen mit Tastensymbol und Abklingzeit, Passiv = runder Rahmen mit „PASSIVE“, Verwandlung = lila Rahmen mit dem Symbol der Taste, die sie ändert
  - [ ] Jede Fähigkeit hat ein eigenes Bild (per Code gezeichnet in `skill_icons.gd`), keine zwei gleich
  - [ ] Jede Karte nennt in einer Zeile, was man tun muss („Press R“, „On kill“, „Changes RMB“) und die wichtigste Zahl
  - [ ] Fähigkeiten-Liste unten rechts und „Your Build“ benutzen dieselben Formen
- Nicht Teil davon: neue Karten, Balance
- Braucht: Z-001
- Fragen: keine
- Nutzer testet: Erkennst du ohne Lesen, was aktiv und was passiv ist?

## Z-007 | offen | Risiko: hoch | Größere Arena mit mehr Toren
- Ergebnis: Die Arena ist doppelt so lang und breit (120 × 80 m statt 60 × 40) und hat 8 Tore. Neue Gegner kommen bevorzugt aus den Toren in Spielernähe, damit trotz der größeren Fläche ständig etwas los ist.
- Größe: etwa 20 Punkte
- Fertig, wenn:
  - [ ] Arena 120 × 80 m (Werte in `balance.json` unter `arena`), 8 Tore, Riesentor bleibt, Säulen verteilt, Publikum, Loge und Tageszeit passen zur neuen Größe
  - [ ] Die 2 Tore, die dem Spieler am nächsten sind, bekommen 60 % der neuen Gegner (Startwert)
  - [ ] Wellen, Riese, Endlos-Modus und Geschenke funktionieren in der neuen Größe (Wege, Landepunkte, Sichtweite)
  - [ ] Alle bisherigen Checks bestehen (Abstände angepasst und begründet)
- Nicht Teil davon: Leistungs-Umbau und Gegner-Obergrenze (Z-008)
- Braucht: Z-002
- Fragen: F-025
- Nutzer testet: Ist die Arena groß genug für hohe Sprünge und schnelle Bewegung? Ist trotzdem ständig etwas los?

## Z-008 | offen | Risiko: hoch | Leistung, Obergrenze nach Bildrate, Endlos-Steigerung über Stärke
- Ergebnis: Der Endlos-Modus ruckelt nicht mehr. Die Gegner-Obergrenze richtet sich nach der Bildrate. Ist sie erreicht, wird der Endlos-Modus über Stärke immer krasser statt über noch mehr Gegner.
- Größe: etwa 22 Punkte
- Fertig, wenn:
  - [ ] Leistung gemessen (`tests/crowd_perf.tscn`, Bot im Endlos-Modus) und die teuersten Stellen verbessert, Vorher/Nachher in FORTSCHRITT.md
  - [ ] Die Gegner-Obergrenze sinkt automatisch, wenn die Bildrate länger als 2 s unter 60 fällt, und steigt wieder, wenn Luft ist (Grenzen in balance.json)
  - [ ] Ist die Obergrenze erreicht, steigen pro Endlos-Stufe Leben und Schaden der Elite-Gegner weiter, und ihr Anteil am Nachschub wächst
  - [ ] Bot „gut“ im Endlos-Modus bis Minute 6 auf Fabis PC: Bildrate nie länger als 1 s unter 60
- Nicht Teil davon: neue Gegnertypen
- Braucht: Z-007
- Fragen: keine
- Nutzer testet: Ruckelt es nach 4 Minuten noch? Wird es mit der Zeit spürbar härter?

## Z-009 | offen | Risiko: hoch | Fernkampf-Boss „Hofzauberer“ und zwei Akte
- Ergebnis: Neuer Boss, der aus der Ferne rote Skillshots wirft, denen man ausweichen muss. Er hat zu viel Leben für One-Shots. Der Run hat zwei Akte: Welle 1–4 → Riese, Welle 5–8 → Hofzauberer als Endboss. Im Endlos-Modus kommen beide abwechselnd.
- Größe: etwa 24 Punkte (darf beim Bauen geteilt werden: Teil 1 Boss mit F-Taste zum Testen, Teil 2 Einbau in Run und Endlos-Modus)
- Fertig, wenn:
  - [ ] Mindestens 3 Skillshot-Muster mit roter Bodenmarkierung und Vorwarnung (Startwert 0,8–1,2 s), z. B. Linie, Regen aus Kreisen, Ring, der sich ausbreitet. Alle nicht parierbar
  - [ ] Er hält Abstand und versetzt sich weg, wenn man zu nahe kommt (Startwert höchstens alle 6 s)
  - [ ] Haltungs-Leiste: füllt sich durch Treffer in seiner Erschöpfung nach großen Zaubern, gebrochen → Hinrichtung mit E wie in Z-005
  - [ ] Kein einzelner Angriff des Spielers nimmt ihm mehr als 10 % Leben (außer der Hinrichtung)
  - [ ] Run: Riese nach Welle 4, Hofzauberer nach Welle 8 = Sieg. Endlos-Modus: Bosse abwechselnd
- Nicht Teil davon: Boss 3 und 4, der König
- Braucht: Z-005, Z-007
- Fragen: F-026
- Nutzer testet: Sind die Skillshots fair zu sehen und auszuweichen? Fühlt sich der Run mit zwei Bossen mehr nach einem Ziel an?

## Z-010 | offen | Risiko: mittel | Third-Person-Test-Kamera
- Ergebnis: Mit Taste V und im Menü lässt sich auf eine Kamera hinter dem Gladiator umschalten. Die Spielerfigur kommt aus demselben Figuren-Baukasten wie die Gegner (`Figures`), die Waffe sitzt in der Hand. Ego-Perspektive bleibt Standard. Nur zum Vergleichen, nicht fertig animiert.
- Größe: etwa 22 Punkte
- Fertig, wenn:
  - [ ] V und eine Einstellung im Menü wechseln zwischen Ego und Third-Person, die Wahl wird gespeichert
  - [ ] In Third-Person sieht man den Gladiator (1,3× Gegnergröße) mit Laufbewegung, Waffe in der Hand und sichtbaren Schlägen
  - [ ] Zielen, Wurf, Sprung und Bildrand-Pfeile funktionieren in beiden Ansichten (alles über `CameraRig.get_aim_ray()`)
  - [ ] Die Kamera geht nicht durch Wände und Säulen
- Nicht Teil davon: fertige Animationen, Blender-Modelle
- Braucht: Z-004, Z-007
- Fragen: F-028
- Nutzer testet: Sieht das Spiel in Third-Person besser aus? Was fehlt, damit es sich gut anfühlt?

# Später
- Blender-Stiltest: ein Rekrut, Hände und Schwert als Blender-Modelle im Vergleich zum Code-Look (F-018), erst wenn Kamera (Z-010) und Spielspaß entschieden sind, damit keine Modelle umsonst entstehen
- Boss 3 und 4 (einer pro Tageszeit, F-021) auf dem Weg zum König
- Endlos-Modus mit Rangliste (höchste Stufe, Kills)
- Schwert-Stoß und Schildansturm ebenfalls aufladbar, falls sich das beim Hammer bewährt

# Erledigt
- 
