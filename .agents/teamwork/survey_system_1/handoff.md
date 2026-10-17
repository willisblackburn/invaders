# Handoff Report: Survey System Architecture, OS Loader, Keyboard, Build & Test Harness

**Agent**: `survey_system_1`  
**Working Directory**: `/Users/wboyce/git/invaders/.agents/teamwork/survey_system_1`  
**Date**: 2026-10-16  

---

## 1. Observation

1. **Memory Map & Banking Expansion**:
   - In `/Users/wboyce/git/vc83computer/rtl/wb_address_expander.sv:118-129`, address expansion for CPU accesses maps:
     - `'hA`: `(bank_select[0] << 12) | wbm_adr_i[11:0]` (Window A at `$A000`–`$AFFF`)
     - `'hB`: `(bank_select[1] << 12) | wbm_adr_i[11:0]` (Window B at `$B000`–`$BFFF`)
     - `'hC`: `(bank_select[2] << 12) | wbm_adr_i[11:0]` (Window C at `$C000`–`$CFFF`)
     - `'hD`: `(bank_select[3] << 12) | wbm_adr_i[11:0]` (Window D at `$D000`–`$DFFF`)
     - `'hE` / `'hF`: mapped to physical OS ROM at `$FE000`–`$FFFFF` (writes disabled for CPU).
   - In `/Users/wboyce/git/vc83computer/simulator/src/main.cpp:188-212`, the physical 20-bit bus address map is:
     - `0x00000`–`0x0FFFF`: System RAM (64KB)
     - `0x80000`–`0x8FFFF`: Video RAM (64KB)
     - `0xA0000`–`0xA3FFF`: Tile RAM (16KB, 4 banks)
     - `0xB0000`–`0xB07FF`: VCGA Control (2KB)
     - `0xB0800`–`0xB0FFF`: Palette RAM (2KB)
     - `0xC0000`–`0xC07FF`: VCSS Synthesizer (2KB)
     - `0xC0800`–`0xC0FFF`: Wave RAM (2KB)
     - `0xE0000`–`0xE0FFF`: Bank E Peripherals (Slot 0 Keyboard at `$E0000`–`$E00FF`)
     - `0xFE000`–`0xFFFFF`: OS ROM (8KB)
   - In `/Users/wboyce/git/vc83computer/submodules/vc83os/os.inc:12-39` and `doc/bus_accelerator.md:31-55`, Bus Accelerator registers reside permanently at Zero Page `$04`–`$1F` (`DST_DATA`=$04, `DST_DATA_INC`=$05, `DST_ADDR`=$06..$08, `SRC_DATA`=$0C, `SRC_DATA_INC`=$0D, `SRC_ADDR`=$0E..$10, `DST_MASK`=$14, `COPY_SRC_DST`=$15, `MODE`=$16, `MUL_A`=$18..$19, `MUL_B`=$1A..$1B, `MUL_C`/`MUL_RESULT`=$1C..$1F, `MUL_TO_DST`=$1F).

2. **Keyboard State Registers**:
   - In `/Users/wboyce/git/vc83computer/simulator/src/devices/keyboard_device.cpp:341-386` and `/Users/wboyce/git/vc83computer/rtl/io_keyboard_block.sv:835-853`, Slot 0 registers mapped via Window D (`BANK_SELECT_D = $E0`) are:
     - `$D080` (or `$D010`): FIFO Level (bit 7 = overflow, bits 6:0 = count)
     - `$D081` (or `$D011`): FIFO Data (pops ASCII or raw key event)
     - `$D082` (or `$D012`): FIFO Bucky
     - `$D083` (or `$D013`): Instantaneous Modifiers (bit 0=Caps, bit 1=LShift, bit 2=RShift, bit 3=Ctrl, bit 4=Alt)
     - `$D084` (or `$D014`): Options (bit 0 = raw_mode)
     - `$D085` (or `$D015`): Status (bit 1 = irq, bit 2 = rst_req)
     - `$D086`–`$D08F` (or `$D016`–`$D01F`): 80-bit live key states (`key_states[0..9]`).
   - Key matrix codes (`keyboard_device.cpp:77-150`):
     - Left Arrow = 48 -> `$D08C` bit 0 (`48 % 8 = 0`)
     - Right Arrow = 50 -> `$D08C` bit 2 (`50 % 8 = 2`)
     - Space = 45 -> `$D08B` bit 5 (`45 % 8 = 5`)
     - Left Shift = 31 -> `$D089` bit 7 (`31 % 8 = 7`) & `INST_BUCKY` bit 1
     - ESC = 1 -> `$D086` bit 1 (`1 % 8 = 1`)

3. **OS EXEC Loader**:
   - In `/Users/wboyce/git/vc83computer/submodules/vc83os/os.s:1321-1403`, `exec` opens channel 7 with `OPEN_READ = 0`, validates 4-byte magic `"VC83"` (`$56, $43, $38, $33`), reads 2-byte start address into `dst_ptr`, and loops reading 5-byte segment headers:
     `io_ptr` (2 bytes, little-endian offset), `io_seg` (1 byte, segment), `io_len` (2 bytes, little-endian length), followed by `io_len` bytes of data via `read`.
   - On `ERR_EOF`, closes channel 7, zeroes `BANK_SELECT_A/B/C/D`, clears decimal mode (`cld`), sets stack pointer (`ldx #$FF; txs`), and executes `jmp (dst_ptr)`.

4. **Makefile & Disk Packaging**:
   - In `/Users/wboyce/git/vc83computer/submodules/vc83os/Makefile:55-65`, disk image creation uses:
     `mformat -C -F -R 32 -T 131072 -i build/sd.img ::`
     `mcopy -o -i build/sd.img <source> ::<TARGET>`
   - `INVSCORE.DAT` is a fixed 50-byte file (10 entries × 5 bytes: 3 ASCII initials + 16-bit little-endian score).

5. **Unit Testing Architecture (`sim65`)**:
   - In `/Users/wboyce/git/vc83computer/submodules/vc83basic/Makefile:150-167`, C tests (`tests/*_test.c`) link with C wrappers (`tests/c_wrappers.s`) and test runner harness (`tests/basic_tests.s`), targeting `sim6502` (`sim6502.cfg`), and run under `sim65`.

6. **Simulator Automation Protocol**:
   - In `/Users/wboyce/git/vc83computer/simulator/src/devices/automation_server.cpp:300-382`, server listens on TCP port 8384. Commands accepted: `ping`, `keypress <key>`, `keydown <key>`, `keyup <key>`, `sd_insert <path>`, `sd_eject`.
   - In `/Users/wboyce/git/vc83computer/simulator/src/devices/vcga/vcga_device.cpp:214-288`, screenshots are saved as uncompressed Windows BMPs (`<dir>/frame_<count>.bmp`) triggered by:
     (1) `touch <dir>/.snapshot`, (2) `kill -USR1 <pid>`, or (3) `--screenshot-interval <N>`.

---

## 2. Logic Chain

1. **Memory Banking & Direct Access**:
   - Because `BANK_SELECT_A` points Window A (`$A000`–`$AFFF`) to physical VRAM ($80000–$8FFFF), keeping Window A mapped to the Layer 1 shields VRAM allows the CPU to directly read 2bpp bunker pixels for missile collision checks and immediately write zeros to erode craters without copying through intermediate buffers.
   - Because Bus Accelerator registers are mapped directly into Zero Page `$04`–`$1F` and access any 20-bit bus address through `DST_ADDR` and `SRC_ADDR`, the invader blitter can stream colorful 4bpp sprite bitmap frames from offscreen RAM to Layer 2 VRAM without modifying the CPU bank selection windows.

2. **Keyboard Zero-Latency Polling**:
   - Because `KEY_STATES[0..9]` at `$D086`–`$D08F` exposes the continuous unlatched state of all 80 matrix keys, checking bit 0 of `$D08C` (Left Arrow), bit 2 of `$D08C` (Right Arrow), and bit 5 of `$D08B` (Space) in Window D allows multi-key detection and zero-overhead responsiveness during gameplay.

3. **Multi-Segment Binary Packaging**:
   - Because `os.s` loads arbitrary segments into any physical bus address `(io_seg << 12) | io_ptr` before jumping to the start address, packaging `INVADERS.PRG` with:
     - Segment 0: Code at `$00:$0800`
     - Segment 1: Font/HUD tiles at `$A2:$0000`
     - Segment 2: Invader/Sprite tiles at `$A3:$0000`
     - Segment 3: Custom palettes at `$B0:$0800`
     ensures that the OS loader completely populates game code, VRAM tile banks, and palette RAM in a single `EXEC "D:INVADERS.PRG"` invocation with zero runtime loading code.

4. **Deterministic Unit Testing**:
   - Because `sim65` simulates the 65C02 CPU without FPGA peripherals, decoupling core game logic (invader stepping, collision detection, score calculation, high score sorting, sound sequencer) from hardware access via clean memory stubs allows 100% automated regression testing via `make test` under `sim65`.

5. **Deterministic End-to-End Testing**:
   - Because `vc83_sim` provides both TCP keystroke injection (`--automation`) and file-triggered screenshot dumping (`.snapshot`), end-to-end integration tests can programmatically boot the machine, launch `INVADERS.PRG`, simulate gameplay, and verify correct rendering by inspecting captured BMP screenshots.

---

## 3. Caveats

- In `wb_io_port.sv`, keyboard registers are mapped in the extension window at `$80`–`$8F`, while in `keyboard_device.cpp` and `keyboard_driver.s`, an alias at `$10`–`$1F` is also supported. For maximum hardware and simulator compatibility, code can use the official extension addresses (`$D080`–`$D08F`).
- In `EXEC`, any I/O error during segment loading triggers `jmp reset` (warm boot). Segments must be accurately sized in their headers.

---

## 4. Conclusion

The VC83 system architecture, OS loader, keyboard registers, build system, unit test framework, and simulator automation are fully understood, documented, and verified against authoritative RTL, OS source, and simulator C++ code. The resulting survey report `/Users/wboyce/git/invaders/.agents/teamwork/survey_system_1/report.md` provides complete implementation specifications for all downstream development agents.

---

## 5. Verification Method

To verify the findings independently:
1. Inspect the generated report:
   ```bash
   cat /Users/wboyce/git/invaders/.agents/teamwork/survey_system_1/report.md
   ```
2. Inspect the authoritative files cited in the report:
   - OS EXEC loader: `/Users/wboyce/git/vc83computer/submodules/vc83os/os.s:1321-1403`
   - Memory banking expander: `/Users/wboyce/git/vc83computer/rtl/wb_address_expander.sv:118-129`
   - Keyboard registers & keymap: `/Users/wboyce/git/vc83computer/simulator/src/devices/keyboard_device.cpp:77-150, 341-386`
   - Automation server commands: `/Users/wboyce/git/vc83computer/simulator/src/devices/automation_server.cpp:300-382`
   - Screenshot trigger mechanism: `/Users/wboyce/git/vc83computer/simulator/src/devices/vcga/vcga_device.cpp:214-288`
3. Test sim65 execution in `vc83basic`:
   ```bash
   make -C /Users/wboyce/git/vc83computer/submodules/vc83basic test
   ```
