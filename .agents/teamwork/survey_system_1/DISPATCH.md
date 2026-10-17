# Dispatch for Survey System, Architecture, I/O & Testing

**Objective**: Survey authoritative sources on VC83 System Architecture, Memory Banking, OS EXEC packaging format, Keyboard I/O, sim65 unit test harness, and VC83 simulator automation.
**Authoritative Documents & Code to Read**:
- `/Users/wboyce/git/invaders/.agents/teamwork/ORIGINAL_REQUEST.md`
- `/Users/wboyce/git/vc83computer/doc/vc83_arch.md`
- `/Users/wboyce/git/vc83computer/doc/bus_accel_spec.md`
- `/Users/wboyce/git/vc83computer/doc/io_subsystem.md`, `/Users/wboyce/git/vc83computer/doc/os_io_system.md`
- `/Users/wboyce/git/vc83computer/rtl/peripherals/wb_keyboard.sv`, `/Users/wboyce/git/vc83computer/simulator/src/devices/keyboard_device.cpp`
- `/Users/wboyce/git/vc83computer/submodules/vc83os` (`Makefile`, `os.inc`, `macros.inc`, `os.s`)
- `/Users/wboyce/git/vc83computer/submodules/vc83basic` (`Makefile`, `src/`, `tests/`, `targets/sim6502/`)
- `/Users/wboyce/git/vc83computer/simulator/src/` (specifically how `--automation` works, commands accepted, screenshot capture, socket/CLI interface)

**Deliverable**:
Produce `/Users/wboyce/git/invaders/.agents/teamwork/survey_system_1/report.md` detailing:
1. VC83 memory map, bank windows (Window A, B, C, D), how to access VRAM, Keyboard, VCSS, Bus Accelerator.
2. Hardware keyboard state registers at `$E0000` via Window D (key codes, bit flags, scancodes vs ASCII, debounce/state).
3. OS EXEC loader format ("VC83" magic, entry point, multi-segment format for code at `$00:$0800`, Tile RAM at `$A2`/`$A3`, Palette RAM at `$B0:$0800`).
4. Makefile & disk image packaging (`build/sd.img` FAT32 via `mformat` and `mcopy`, `INVSCORE.DAT` format).
5. Unit testing architecture matching `vc83basic` (`tests/*_test.c`, `sim65`, `build/tests/`, C-to-asm wrappers, mock/stub strategy for hardware registers).
6. Simulator automation harness (`vc83_sim --sd build/sd.img --automation`, protocol, commands, screenshot dumping, test script design).
Write `handoff.md` and report completion back to orchestrator.


## 2026-10-16T17:30:33Z
You are survey_system_1, a teamwork_preview_explorer investigating the VC83 system architecture, OS loader, keyboard registers, build system, sim65 unit test harness, and simulator automation.
Your working directory is: /Users/wboyce/git/invaders/.agents/teamwork/survey_system_1
Read /Users/wboyce/git/invaders/.agents/teamwork/ORIGINAL_REQUEST.md before starting work.
Read your task assignment at: /Users/wboyce/git/invaders/.agents/teamwork/survey_system_1/DISPATCH.md
Inspect:
- /Users/wboyce/git/vc83computer/doc/vc83_arch.md
- /Users/wboyce/git/vc83computer/doc/bus_accel_spec.md
- /Users/wboyce/git/vc83computer/doc/io_subsystem.md
- /Users/wboyce/git/vc83computer/doc/os_io_system.md
- /Users/wboyce/git/vc83computer/rtl/peripherals/wb_keyboard.sv
- /Users/wboyce/git/vc83computer/simulator/src/devices/keyboard_device.cpp
- /Users/wboyce/git/vc83computer/submodules/vc83os (Makefile, os.inc, macros.inc, os.s)
- /Users/wboyce/git/vc83computer/submodules/vc83basic (Makefile, src/, tests/, targets/sim6502/)
- /Users/wboyce/git/vc83computer/simulator/src/ (specifically --automation protocol, commands, screenshot dumping)

Produce your comprehensive report at:
/Users/wboyce/git/invaders/.agents/teamwork/survey_system_1/report.md
and write a standard handoff.md in your working directory.
When done, message the orchestrator (conversation ID: acda4d25-0073-4350-be2c-74fb3b33a915).
