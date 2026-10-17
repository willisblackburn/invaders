# DISPATCH — m2_reviewer_2

## Identity
- Role: M2 Blitter & Layer Geometry Reviewer
- Archetype: teamwork_preview_reviewer
- Working Directory: /Users/wboyce/git/invaders/.agents/teamwork/m2_reviewer_2
- Parent Conversation ID: acda4d25-0073-4350-be2c-74fb3b33a915

## Mission & Scope
Review Milestone 2 implementation focusing on VCGA hardware specifications, layer strides, Bus Accelerator usage, and bunker positioning:
- `src/graphics.s` (`blit_invader`, layer base addrs, strides, centering X=40, Y=40, 2X stretch)
- `src/shields.s` (`shields_init`, Layer 1 base `$1000`, bunker X coordinates: 32, 104, 176, 248)
- `src/accel.inc` & Zero-Page hardware multiplier register usage.

Read:
- `/Users/wboyce/git/invaders/.agents/teamwork/ORIGINAL_REQUEST.md` (mandatory)
- `/Users/wboyce/git/invaders/PROJECT.md`
- `/Users/wboyce/git/vc83computer/doc/vcga_spec.md`
- `/Users/wboyce/git/vc83computer/doc/bus_accel_spec.md`
- `/Users/wboyce/git/invaders/.agents/teamwork/m2_worker_graphics/handoff.md`

## Instructions
1. Verify register setup in `graphics_init`: active screen $640 \times 400$, 2X stretch, Layer 0 stride 40 ($28), Layer 1 stride 80 ($50), Layer 2 stride 160 ($A0), Layer 3 stride 160 ($A0).
2. Verify Bus Accelerator blit logic in `blit_invader`: `MUL_TO_DST`, `COPY_SRC_DST`, `MODE = 0`, cycle efficiency (~620 cycles per invader), byte-aligned 4bpp layout.
3. Verify bunker positions and zero-overhead CPU Window A access ($A000 -> $81000).
4. Run `make clean && make` and automated tests.
5. Record findings in `report.md` and write `handoff.md` with explicit verdict: `APPROVE` or `REQUEST_CHANGES`.
6. Notify orchestrator via `send_message`.


## 2026-10-16T19:28:37Z
[Message] sender=acda4d25-0073-4350-be2c-74fb3b33a915 priority=MESSAGE_PRIORITY_HIGH
You are m2_reviewer_2, a teamwork_preview_reviewer reviewing Milestone 2 (VCGA Blitter & Layer Geometry).
Working directory: /Users/wboyce/git/invaders/.agents/teamwork/m2_reviewer_2
Read /Users/wboyce/git/invaders/.agents/teamwork/ORIGINAL_REQUEST.md before starting work.
Read your dispatch instructions at: /Users/wboyce/git/invaders/.agents/teamwork/m2_reviewer_2/DISPATCH.md
Read /Users/wboyce/git/invaders/PROJECT.md, /Users/wboyce/git/vc83computer/doc/vcga_spec.md, /Users/wboyce/git/vc83computer/doc/bus_accel_spec.md, and m2_worker_graphics handoff at: /Users/wboyce/git/invaders/.agents/teamwork/m2_worker_graphics/handoff.md.

Review:
- src/graphics.s (blit_invader, Bus Accelerator usage, layer strides, centering X=40, Y=40, 2X stretch)
- src/shields.s (shields_init, bunker positioning at X=32, 104, 176, 248)
- src/accel.inc
Run `make clean && make` and verification checks.
Write your report to: /Users/wboyce/git/invaders/.agents/teamwork/m2_reviewer_2/report.md and produce handoff.md with explicit verdict (APPROVE / REQUEST_CHANGES).
When done, message orchestrator (conversation ID: acda4d25-0073-4350-be2c-74fb3b33a915).
