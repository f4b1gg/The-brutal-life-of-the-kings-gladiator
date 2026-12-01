# Asset-Plan (ab v0.2, nach dem Graukasten-Playtest)

> v0.1 bleibt Graukasten. Vor dem Playtest **nichts kaufen**: Der Playtest kann Gegnertypen, Kamera-Details oder Umfang noch ändern.

## 1. Lehre aus dem Garten-Spiel

Ein einzelnes Handmodell sah schlecht aus. Das lag meist nicht am Modell, sondern daran, was drumherum gefehlt hat:
- Die Arme waren nicht für die Ego-Perspektive gerigged und animiert. Mit Code verschobene starre Modelle wirken wie Puppen.
- Es gab keine eigene Render-Ebene für die Arme: Sie haben dasselbe Sichtfeld und dieselbe Kollision wie die Welt, verzerren am Bildrand und stecken in Wänden.
- Licht und Material passten nicht zum Rest, und der Stil war gemischt (ein realistisches Modell neben einfachen Formen).

**Arbeitsteilung:** Claude Code baut keine Kunst. Es baut sie ein: Render-Ebene, Animations-Zustände, Hitstop, und vor allem die **prozeduralen Schichten**, die Ego-Waffen gut wirken lassen (Nachschwingen beim Umsehen, Trägheit beim Laufen, Rückstoß bei Treffern). Die Grund-Animationen selbst müssen aus einem Pack kommen oder in Blender gemacht werden.

## 2. Erst den Stil entscheiden, dann kaufen

Die KI-Bilder sind fotorealistisch. Dieses Niveau braucht in der Ego-Perspektive Motion-Capture-Animationen, realistische Gesichter und Stoffsimulation, also ein Studio-Budget. Allein ist das nicht erreichbar, und halb-realistische Menschen aus der Nähe wirken schnell gruselig.

| Stil | Vorteile | Nachteile |
|---|---|---|
| **Retro-3D** (PS1-Optik, wenige Polygone, grobe pixelige Texturen) | Verzeiht einfache Animationen, wirkt dreckig und brutal, Stil ist leicht einheitlich zu halten, starke Nische auf Steam bei Ego-Spielen, Texturen sogar selbst machbar | Nicht jedermanns Geschmack |
| **Stilisiert Low-Poly** (glatte Flächen, Packs mit einheitlichem Stil) | Viele zusammenpassende Packs, gemeinsame Skelette, billig | Wirkt schnell freundlich; Härte muss über Licht, Blut und Ton kommen |
| **Realistisch** (wie die KI-Bilder) | Größte Wucht auf Screenshots | Teuerster Weg, Animationen aus der Nähe gnadenlos sichtbar, Stilbrüche zwischen Packs fallen sofort auf |

**Favorit: Retro-3D.** Endgültig entschieden wird per **Stiltest**:
- 1 Gegner, die Ego-Arme mit Schwert und ein Stück Arenawand in 2 Stilen.
- Je ein Graukasten-Raum mit Licht, Screenshot und 30 Sekunden Kampf.
- Danach erst Packs im großen Stil kaufen.

## 3. Woher die Assets kommen

| Bereich | Weg |
|---|---|
| Arena, Gebäude, Säulen, Tore | Modular-Pack im gewählten Stil. Texturen für Stein/Sand: CC0 von Poly Haven oder ambientCG |
| Gegner | **Ein** Pack mit modularen Menschen auf einem gemeinsamen humanoiden Skelett. Rekrut, Schildträger, Speerkämpfer, Magier = gleiche Basis, andere Kleidung/Waffen |
| Gegner-Animationen | Eine Animations-Bibliothek, in Godot per Humanoid-Retargeting (`BoneMap`) auf alle Gegner gelegt. Kandidaten: Quaternius (CC0, Umfang prüfen) oder Mixamo (kostenlos, kommerziell nutzbar, aber **nicht CC0** → braucht die gelockerte Asset-Regel) |
| Ego-Arme + Schwert | Eigenes Pack für Ego-Arme mit Nahkampf-Animationen, oder einfache Arme in Blender mit wenigen Keyframes. Darauf die prozeduralen Schichten aus Abschnitt 1 |
| Riese | Selbe Gegner-Basis, stark hochskaliert und mit eigenen Angriffs-Animationen |
| Blut, Funken, Staub | Partikel per Code in Godot, keine Assets nötig |

## 4. Sounds

- **Format:** Kurze Effekte als **WAV**, Musik und Hintergrund-Schleifen (Publikum) als **OGG**. MP3 geht in Godot auch, aber OGG läuft in Schleifen sauberer, und WAV spielt kurze Effekte ohne Verzögerung.
- **Quellen:**
  - Sonniss GDC Game Audio Bundle: jährlich kostenlos, lizenzfrei für Spiele (Lizenz trotzdem prüfen).
  - Kenney (CC0).
  - freesound.org nur Dateien mit CC0 oder CC-BY. CC-BY heißt Namensnennung im Abspann. **Nie CC-BY-NC**, das verbietet kommerzielle Nutzung.
- **Wichtigste Sounds:** Schwerttreffer (mehrere Varianten, für die Wucht), Parade-Klang (metallisch), Publikum (Jubel, Raunen, Jubelsturm), Speerkämpfer-Schrei, Berserker-Schrei.
- Pro Ereignis 3–5 Varianten + zufällige Tonhöhe (steht schon im Juice-Plan).

## 5. Lizenz-Regeln (Vorschlag, gilt nach Fabis Ja, dann auch in `CLAUDE.md`)

- Erlaubt: CC0, per Code erzeugt, oder gekaufte/kostenlose Assets, deren Lizenz **kommerzielle Nutzung in Godot** erlaubt.
- Bei Shop-Packs prüfen, ob die Lizenz an eine bestimmte Engine gebunden ist.
- Verboten: CC-BY-NC, "nur privat", unklare Herkunft, Assets aus Spielen gerippt.
- Jedes Asset mit Quelle und Lizenz in `ENTSCHEIDUNGEN.md` → "Assets und Herkunft". Lizenztexte nach `docs/lizenzen/`.
- KI-generierte Assets: in der Tabelle kennzeichnen **und** im Steam-Fragebogen offenlegen (Steam verlangt die Angabe). Für animierte Figuren sind KI-3D-Modelle derzeit meist zu unsauber, für Requisiten eher brauchbar.
