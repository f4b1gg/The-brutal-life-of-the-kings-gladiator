# Vision (Original-Konzept von Fabi, 2026-12-01, unverändert)

> Dies ist das Gesamt-Konzept als Nordstern. Gebaut wird nur, was in `KONZEPT.md` für die aktuelle Version steht.
> Kritische Analyse und Änderungsvorschläge: `docs/REVIEW_2026-12-01.md`.

---

Concept Summary: The Brutal Life of the King's Gladiator

1. Core Premise & Tone

* Role & Power Fantasy: The player is not an underdog rising up – they are an overpowered arena boss/champion fighting waves of smaller enemies, elite/minibosses, and king-aligned support units inside a single Colosseum arena.
* Story & Motivation: The King wants the gladiator dead (either because the gladiator is too strong and threatens the throne, or saw/heard/did something he shouldn't have). Between waves, short cuts show the King reacting, conspiring with advisors, and sending the next wave.
* Pacing & Scope: One enclosed Colosseum arena (eliminates complex multi-level map building and justifies why the player can't leave). Target playtime around ~3 hours (staying safely above Steam's 2-hour refund window through escalating waves, bosses, and pattern learning – no artificial animation delays; wave transitions should be fast).
* Violence & Rating: High-impact / gritty tone (Half Sword inspiration), though punchy animations, hitstop, knockback, and feedback matter more than excessive gore. Keep Steam store content questionnaire / regional age-rating sensitivities in mind.

2. Progression, Timeloop & "Frustration Level"

* Run Structure (Horde / Roguelite): Inspired by Vampire Survivors / Megabonk style escalation and mid-run 3-choice upgrades, but finite (clear endgame goal against the King / breaking out, rather than pure endless scaling – endless replayability can come from replaying).
* Death & Timeloop: Dying resets the current run (and allows picking a new starting weapon), while the Timeloop lets the player use learned wave/boss patterns.
* Meta-Progression – Frustration Level (0–100): Increases across deaths/runs. Lore: growing anger/hatred toward the King. Mechanically buffs the active Berserker Mode (duration, attack speed, cooldown reduction). At Frustration 100, Berserker can effectively be chained/spammed continuously as soon as it ends. (Keep Frustration progression meta-focused rather than a mid-run stat upgrade.)

3. Player Character & Combat Mechanics

* Character Model & Camera/Targeting: Gladiator is ~0.5m–1m taller than standard enemies to maintain clear line-of-sight over mobs and easily aim at backline casters/ranged helpers without awkward jumping/camera angles.
* Mana System: Abilities cost Mana to prevent mindless spamming and reward resource management & upgrades; running out of Mana falls back to basic attacks.
* Berserker Mode + Kill Heal: Active ability that increases aggression/speed/visual rage. Healing is tied to kills during Berserker Mode (e.g., `+1 HP` per kill, tuned carefully – especially for AoE/cleave – so skilled play rewards aggression without trivializing the run).
* Enemy Archetypes & Boss Gates:
   * Standard gates spawn regular waves (early waves ease in; later waves add pressure and require kiting in circles).
   * ~5 Distinct Boss Gates (plus regular gates between them) visually telegraph incoming bosses via gate size/design (e.g., giant gate = huge/giant boss; tiny gate = small, hyper-agile, high-damage boss).
   * Backline Casters / King's Helpers: Ranged/support units (mages/debuffers/buffers) that stay back and force target prioritization/kiting.

4. Starting Weapons (Picked at Run Start; Two-Handed Theme)
Weapons have distinct strengths/weaknesses rather than being identical reskins:

Two-Handed Sword (Cleave / Wave & Ranged Throw-Pull)

* Hold / Grip: Held two-handed for heavy swings; thrown one-handed (backhand grip) on right-click.
* LMB (Tap): Quick single-target strike, low damage – good for finishing low-HP single targets, inefficient vs. crowds.
* LMB (Hold): Charged Cleave (AoE in front) – strong for groups, costs mana, scales AoE radius/damage.
* RMB: Throws sword to target position (e.g., to pick off a backline mage), short cooldown/wait to retrieve, then pulls back with light pierce damage (~10% HP per hit on standard enemies so pull-pierce isn't a free nuke).

Chain-Knife / Kusarigama-style Blade (Mobility, Single-Target / Pickoff & Chain)

* Hold / Grip: Chain in left hand, knife in right hand; on throw, knife launches forward, chain trails straight, and gladiator grips chain end to launch/pull himself with momentum to the target.
* LMB (Tap): High attack speed, lower per-hit damage (~2 hits for small enemies) – requires careful spacing/kiting in dense packs.
* LMB (Hold): Charged ranged throw for high single-target damage (e.g., softening mages from range).
* RMB: Hooks/pulls onto targeted enemy; killing with RMB refunds Mana and resets RMB cooldown (enabling multi-kill chains on weakened/mage targets). Chain range visually lengthens ("lasso"/unrolling feel) as range upgrades are taken.

5. Mid-Run Upgrade Pool (~18 Ideas for 3-Card Level-Up Choices)

* Resources & Stats: Max Mana, Mana Regeneration, Max HP, Movement Speed, LMB Attack Speed.
* Range, Mechanics & Weapon Tuning: Charged Attack / Cleave Radius & Damage, Specific Ability Mana Cost Reduction (e.g., RMB or Charge), RMB Cooldown / Reset Buffer, Throw/Pull Speed, Chain/Throw Range.
* Combat & Synergies: Crit / Weakspot Chance, Knockback, Debuff Resistance / Shorter Debuffs, Bonus Damage vs. Casters/Mages, Berserker Kill Sparks/Shockwave (light extra flair without breaking heal balance), Low-HP Adrenaline, Finisher Damage vs. Wounded Targets, Pickup Radius.
* Tip for implementation: Weight the 3-card roll slightly so players consistently get a mix of stat, weapon/skill, and synergy options.
