# Sub-agent 02 — Audio (synthesized SFX + music)

**Type:** coding agent with filesystem. **Depends on:** `docs/CONTRACT.md` section `sfx.gd`.
**Owns only:** `src/sfx.gd`. Never edit other files.

**Mission:** deliver `class_name NVGameAudio extends Node` with synthesized 16-bit mono `AudioStreamWAV` sounds and a short dark synth music loop. No audio files.

**Deliverables**
- `src/sfx.gd` with `play(sound, pitch=1.0, volume_db=0.0)`, `set_music_playing`, `set_music_intensity(0..1)`, `set_muted`, `is_muted`.
- Pool of ~14 `AudioStreamPlayer`s, round-robin, ~28 ms throttle per sound name, unknown names ignored, muted = no play and music stopped.
- All 24 sounds: `launch` (slingshot twang, saw/pitch drop), `pull` (short tick), `bounce_soft` (soft thud), `bounce_hard` (big rubbery BONK), `saw` (buzzy grind), `spike` (metallic clang), `cannon` (boom), `crusher` (heavy slam), `laser` (zap hum), `fan` (airy whoosh), `spring` (boing), `coin` (bright two-tone), `gem` (sparkling arp), `portal` (rising shimmer), `style_up` (rising blip, pitch can be raised by caller), `card_pick`, `card_hover`, `click`, `wipeout` (descending slide), `win` (short fanfare arp), `new_best`, `achievement`, `pity` (low double blip), `helmet` (plastic pop).
- Music: 8 s loop, 11025 Hz mono is fine, bass drone + slow arp, peak <= 0.55, `loop_mode = LOOP_FORWARD`; generation under 150 ms; player volume about -14 dB; intensity changes pitch scale slightly.

**Rules**
- Read `AGENTS.md` sections 1, 5 and `docs/CONTRACT.md` first. GDScript 4.3, tabs, no assets, no TODOs.
- Keep peaks safe: normalizer/clamp, no clipping. No errors when the audio driver is dummy/headless.
- If an `AudioServer` call misbehaves in headless, still create players and streams without errors.

**Verify:** headless import + `--quit-after 30` no errors; a headless script instantiates `NVGameAudio`, adds it to the tree, calls every sound name + music on/off + mute toggle, prints generation time.

**Done criteria:** all 24 sounds + music built; headless run has zero errors; startup synth time < 150 ms reported.

**Report:** file written, sound list confirmation, synth timings, check output.
