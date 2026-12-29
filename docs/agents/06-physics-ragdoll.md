# Sub-agent 06 — Physics (ragdoll feel, the core risk)

**Type:** coding agent with filesystem. **Depends on:** `docs/CONTRACT.md` section `ragdoll.gd`, `PLAN.md` section 4, `NVConfig.PHYSICS`.
**Owns only:** `src/ragdoll.gd`. Never edit other files.

**Mission:** deliver `class_name NVRagdoll extends Node2D`: the floppy stuntman. Six physics bodies, soft joints, launch, settle, rest, live re-skin, procedural neon drawing. This module decides whether the game is fun. Time-boxed tuning.

**Deliverables**
- Every method/signal in the contract: `body_impact`, `build(skin)`, `set_physics(cfg)`, `place(pos, facing)`, `launch(velocity)`, `freeze_at_rest()`, `get_center()`, `get_velocity()`, `is_live()`, `add_pull_power(v)`, `clear_pull()`, `set_live_physics(live)`, `flash(color, time)`, `set_skin(skin)`, `_physics_process`, `_draw`.
- Bodies: torso CapsuleShape2D (r 14, h 44), head CircleShape2D (r 15), arms and legs capsules (r 9-11, len 30-36). All in collision layer 2, mask 1. `contact_monitor = true`, `max_contacts_reported = 4`. `continuous_cd` OFF. `physics_material_override` per `cfg` (bounce, friction).
- Joints: `PinJoint2D` shoulders/hips, soft neck (damped spring or pin with softness); tune `bias`, `softness`, spring stiffness/damping so limbs flop and never explode. Add joint `disable_collision = true`.
- Contact reporting: watch `body_entered` on each body (or `_integrate_forces`), emit `body_impact(body, speed, pos, is_head, kind)` only while live and speed >= 90, with `kind = other.get_meta("kind", "wall")`; de-duplicate the same body within ~0.08 s.
- Freeze model: `place()` freezes all bodies at rest pose and zeroes velocity. `launch()` unfreezes and applies the velocity to all bodies (plus small per-limb spread and head spin for flop). `freeze_at_rest()` freezes in place. `is_live()` is true only between launch and freeze.
- Drawing in `_draw()`: read each body's global position and draw capsules/circles in local space: cyan body from skin `body`, white core line, two eye dots on head rotated to head angle, scarf polyline trailing opposite torso velocity driven by skin `scarf`, accent color on hands/feet. Squash/stretch on launch (brief scale), stretch while fast, small landing squash. `flash(color, time)` tints white/colored briefly. Add `flip` facing. No textures, no shaders.
- Pull visual: `add_pull_power(v)` draws/stretches the doll slightly toward the pull vector; `clear_pull()` resets.
- Performance: no allocations per physics frame (reuse transform vars), 6 bodies, 5 joints max.

**Rules:** read `docs/CONTRACT.md`, `PLAN.md` section 4, `AGENTS.md`. GDScript 4.3, tabs, no TODOs, no print spam in final code.
**Suggested tuning harness (not shipped):** a headless or windowed test scene that drops the ragdoll from a launch at max speed into walls/floor and logs settle time and max speed; run 100 launches, confirm no NaN, no escape beyond bounds, settle in 0.5-2.5 s.

**Verify:** headless import clean; harness runs 100 launches with no errors/NaN; a manual windowed look if a display exists (if not, say so).

**Done criteria:** contract API complete, 100-launch harness clean and stable, contact signal fires, drawing code compiles.

**Report:** tuning values chosen, harness numbers (settle time, max penetration/none), what lead must call at launch/settle, any risk.
