"""Lässt den Bot (tests/bot_runs.tscn) viele Runs gleichzeitig spielen und zeigt eine Tabelle.

Aufruf im Projektordner:
  python tools/bot_table.py                        alle Waffen, alle Könner, je 3 Runs
  python tools/bot_table.py schwert normal,gut 6   nur Schwert, zwei Könner, je 6 Runs
  python tools/bot_table.py alle normal 4 9        ab Welle 9 = nur der Riese (1-8 = ab dieser Welle)
  python tools/bot_table.py alle gut 4 endlos      Endlos-Modus (Zeit und Kills zählen)
"""
import json, os, statistics, subprocess, sys, tempfile, time
from concurrent.futures import ThreadPoolExecutor

GODOT = r"C:\ClaudeGames\Godot_v4.7.2-stable_win64_console.exe"
PARALLEL = int(os.environ.get("BOT_PARALLEL", "13"))
TIMEOUT = int(os.environ.get("BOT_TIMEOUT", "150"))


def play(job):
    weapon, skill, seed, wave = job
    command = [GODOT, "--headless", "--fixed-fps", "60", "--path", ".", "res://tests/bot_runs.tscn", "--", weapon, skill, str(seed), "1"]
    if wave:
        command.append(str(wave))
    with tempfile.TemporaryFile() as log:
        game = subprocess.Popen(command, stdout=log, stderr=subprocess.STDOUT)
        end = time.monotonic() + TIMEOUT
        while game.poll() is None:
            time.sleep(0.5)
            log.seek(0)
            broken = b'Failed to load script' in log.read()  # Schreibfehler im Code: Godot bliebe ewig stehen
            log.seek(0, 2)
            if broken or time.monotonic() > end:
                game.kill()
                game.wait()
                log.seek(0)
                text = log.read().decode("utf-8", "replace").splitlines()
                return job, None, [l for l in text if "SCRIPT ERROR" in l][:2] if broken else ["Zeit abgelaufen"] + [l for l in text if " da, " in l][-1:]
        log.seek(0)
        out = log.read().decode("utf-8", "replace")
    errors = [l for l in out.splitlines() if "ERROR" in l]
    for line in out.splitlines():
        if line.startswith("BOT "):
            return job, json.loads(line[4:]), errors
    return job, None, errors or out.splitlines()[-3:]


def middle(values):
    return statistics.median(values) if values else 0


def main():
    args = sys.argv[1:]
    weapons = ["schwert", "schild", "hammer"] if not args or args[0] == "alle" else args[0].split(",")
    skills = args[1].split(",") if len(args) > 1 else ["neu", "normal", "gut"]
    runs = int(args[2]) if len(args) > 2 else 3
    wave = args[3] if len(args) > 3 else ""
    jobs = [(w, s, 100 + n, wave) for w in weapons for s in skills for n in range(runs)]
    with ThreadPoolExecutor(PARALLEL) as pool:
        results = list(pool.map(play, jobs))
    raw = os.environ.get("BOT_RAW")
    if raw:
        with open(raw, "w", encoding="utf-8") as f:
            for _, r, _ in results:
                f.write(json.dumps(r) + "\n")
    print(f"{'Waffe':8}{'Könner':8}{'Wellen erreicht':22}{'Zeit':>6}{'Siege':>7}{'Kills':>7}{'Level':>6}{'Schaden/min':>12}{'Paraden':>8}{'Rage':>5}{'Ulti':>5}{'Torn.':>5}{'Gesch.':>7}  Tod durch")
    for w in weapons:
        for s in skills:
            rs = [r for j, r, _ in results if j[0] == w and j[1] == s and r]
            if not rs:
                print(f"{w:8}{s:8}kein Ergebnis")
                continue
            if rs[0].get("mode") == "endless":
                print(f"{w:8}{s:8}" + "  ".join(f"{r['time']}s/{r['kills']}K/{r['peak']}max/Lv{r['level']}" for r in rs) + "  " + " ".join(r["cause"] for r in rs))
                continue
            reached = " ".join("R" if r["boss_time"] >= 0 else str(r["wave"]) for r in rs)
            minutes = [max(0.1, r["time"] / 60) for r in rs]
            print(f"{w:8}{s:8}{reached:22}{middle([r['time'] for r in rs]):6.0f}{sum(r['won'] for r in rs):5}/{len(rs)}"
                  f"{middle([r['kills'] for r in rs]):7.0f}{middle([r['level'] for r in rs]):6.0f}"
                  f"{middle([r['damage_taken'] / m for r, m in zip(rs, minutes)]):12.0f}{middle([r['parries'] for r in rs]):8.0f}"
                  f"{middle([r['rages'] for r in rs]):5.0f}{middle([r.get('ults', 0) for r in rs]):5.0f}{middle([r.get('tornados', 0) for r in rs]):5.0f}{middle([r['gifts'] for r in rs]):7.0f}  " + " ".join(r["cause"] for r in rs))
    good = [r for _, r, _ in results if r]
    print("\nDauer pro Welle (Sekunden, Mitte aller Runs) / Leben beim Start / Gegner übrig / Level")
    for n in [str(i) for i in range(1, 9)] + ["riese"]:
        spans, hp, alive, level = [], [], [], []
        for r in good:
            for k, x in enumerate(r["waves"]):
                if x["w"] == n:
                    hp.append(x["hp"]); alive.append(x["alive"]); level.append(x["lv"])
                    if k + 1 < len(r["waves"]):
                        spans.append(r["waves"][k + 1]["t"] - x["t"])
        if hp:
            print(f"  {n:6} {middle(spans):5.0f} s   HP {middle(hp):4.0f}   übrig {middle(alive):3.0f}   Level {middle(level):3.0f}   ({len(hp)} Runs)")
    boss = [r for r in good if r["boss_time"] >= 0]
    if boss:
        print("Riese: Dauer", [r["boss_time"] for r in boss], "Restleben", [r["boss_left"] for r in boss])
    total = {}
    for r in good:
        for k, v in r["damage_by_type"].items():
            total[k] = total.get(k, 0) + v
    print("Schaden nach Gegner:", {k: f"{100 * v / sum(total.values()):.0f}%" for k, v in sorted(total.items(), key=lambda x: -x[1])} if total else "-")
    for job, r, errors in results:
        if r is None or errors:
            print("!", job, errors[:2])


if __name__ == "__main__":
    main()
