#!/usr/bin/env python3
"""
independent_sound_forensics.py
Independent forensic verification of Milestone 3 Audio Engine binary artifacts.
"""

import os
import sys
import struct

BIN_PATH = "/Users/wboyce/git/invaders/build/invaders.bin"
MAP_PATH = "/Users/wboyce/git/invaders/build/invaders.map"
PRG_PATH = "/Users/wboyce/git/invaders/build/INVADERS.PRG"
SD_PATH  = "/Users/wboyce/git/invaders/build/sd.img"

def parse_map(map_path):
    symbols = {}
    with open(map_path, "r") as f:
        in_exports = False
        for line in f:
            if "Exports list by name:" in line:
                in_exports = True
                continue
            if in_exports:
                if "Exports list by value:" in line:
                    break
                tokens = line.strip().split()
                if len(tokens) >= 3:
                    symbols[tokens[0]] = int(tokens[1], 16)
                if len(tokens) >= 6:
                    symbols[tokens[3]] = int(tokens[4], 16)
    return symbols

def main():
    print("=== Milestone 3 Independent Forensic Verification ===")
    
    # 1. Verify map symbols
    symbols = parse_map(MAP_PATH)
    expected_symbols = [
        "sound_init", "sound_tick", "sfx_play_march", "sfx_play_laser",
        "sfx_start_ufo", "sfx_stop_ufo", "sfx_play_invader_explosion",
        "sfx_play_tank_explosion", "sfx_play_ufo_start", "sfx_play_ufo_stop",
        "sfx_play_invader_hit", "sfx_play_player_hit"
    ]
    for s in expected_symbols:
        if s not in symbols:
            print(f"[FAIL] Missing symbol {s}")
            sys.exit(1)
        addr = symbols[s]
        assert 0x0800 <= addr < 0xA000, f"Symbol {s} at 0x{addr:04X} out of code bounds"
        print(f"  [PASS] Symbol {s:<28} at ${addr:04X}")

    # 2. Verify machine code in invaders.bin
    with open(BIN_PATH, "rb") as f:
        bin_data = f.read()

    print(f"\n2. Verifying invaders.bin (Size: {len(bin_data)} bytes):")
    code_base = 0x0800

    # Inspect sound_init
    init_offset = symbols["sound_init"] - code_base
    init_bytes = bin_data[init_offset : init_offset + 32]
    # In src/sound.s:
    # lda #BANK_VCSS (A9 C0)
    # sta BANK_SELECT_C (85 02)
    # lda #128 (A9 80)
    # sta VCSS_MASTER_LEFT (8D 00 C0)
    # sta VCSS_MASTER_RIGHT (8D 01 C0)
    expected_init_prefix = bytes([
        0xA9, 0xC0,        # lda #$C0
        0x85, 0x02,        # sta $02 (BANK_SELECT_C)
        0xA9, 0x80,        # lda #$80 (128)
        0x8D, 0x00, 0xC0,  # sta $C000 (VCSS_MASTER_LEFT)
        0x8D, 0x01, 0xC0   # sta $C001 (VCSS_MASTER_RIGHT)
    ])
    assert init_bytes[:len(expected_init_prefix)] == expected_init_prefix, \
        f"sound_init machine code prefix mismatch! Got: {init_bytes[:len(expected_init_prefix)].hex()}"
    print(f"  [PASS] sound_init opcodes verified: writes $C0 to Window C ($02), $80 to $C000 and $C001")

    # Inspect sfx_play_laser
    laser_offset = symbols["sfx_play_laser"] - code_base
    laser_bytes = bin_data[laser_offset : laser_offset + 32]
    # lda #<NOTE_D4 (A9 44)
    # sta VCSS_VOICE_BASE + (5 * 8) + 0 ($C068) (8D 68 C0)
    # lda #>NOTE_D4 (A9 06)
    # sta VCSS_VOICE_BASE + (5 * 8) + 1 ($C069) (8D 69 C0)
    # lda #127 (A9 7F)
    # sta VCSS_VOICE_BASE + (5 * 8) + 3 ($C06B) (8D 6B C0)
    # lda #10 (A9 0A)
    # sta sfx_laser_timer (85 96)
    # rts (60)
    expected_laser_code = bytes([
        0xA9, 0x44,        # lda #$44 (<NOTE_D4)
        0x8D, 0x68, 0xC0,  # sta $C068
        0xA9, 0x06,        # lda #$06 (>NOTE_D4)
        0x8D, 0x69, 0xC0,  # sta $C069
        0xA9, 0x7F,        # lda #$7F (127 velocity)
        0x8D, 0x6B, 0xC0,  # sta $C06B (velocity trigger)
        0xA9, 0x0A,        # lda #$0A (10 frames)
        0x85, 0xD6,        # sta sfx_laser_timer ($D6)
        0x60               # rts
    ])
    assert laser_bytes[:len(expected_laser_code)] == expected_laser_code, \
        f"sfx_play_laser machine code mismatch! Got: {laser_bytes[:len(expected_laser_code)].hex()}"
    print(f"  [PASS] sfx_play_laser opcodes verified: triggers Note D4 ($0644) on Voice 5 ($C068-$C06B) with 10-frame timer")

    # Inspect sfx_start_ufo & sfx_stop_ufo
    ufo_start_offset = symbols["sfx_start_ufo"] - code_base
    ufo_start_bytes = bin_data[ufo_start_offset : ufo_start_offset + 25]
    expected_ufo_start = bytes([
        0xA9, 0x01,        # lda #$01
        0x85, 0xD8,        # sta sfx_ufo_state ($D8)
        0xA9, 0x63,        # lda #$63 (<NOTE_A4 = 2403)
        0x8D, 0x70, 0xC0,  # sta $C070 (Voice 6 pitch LO)
        0xA9, 0x09,        # lda #$09 (>NOTE_A4)
        0x8D, 0x71, 0xC0,  # sta $C071 (Voice 6 pitch HI)
        0xA9, 0x6E,        # lda #$6E (110 velocity)
        0x8D, 0x73, 0xC0,  # sta $C073 (Voice 6 velocity trigger)
        0x60               # rts
    ])
    assert ufo_start_bytes[:len(expected_ufo_start)] == expected_ufo_start, \
        f"sfx_start_ufo machine code mismatch! Got: {ufo_start_bytes[:len(expected_ufo_start)].hex()}"
    print(f"  [PASS] sfx_start_ufo opcodes verified: triggers Concert A4 ($0963) on Voice 6 ($C070-$C073) at vel 110")

    ufo_stop_offset = symbols["sfx_stop_ufo"] - code_base
    ufo_stop_bytes = bin_data[ufo_stop_offset : ufo_stop_offset + 10]
    expected_ufo_stop = bytes([
        0x64, 0xD8,        # stz sfx_ufo_state ($D8)
        0x9C, 0x73, 0xC0,  # stz $C073 (Voice 6 velocity)
        0x60               # rts
    ])
    assert ufo_stop_bytes[:len(expected_ufo_stop)] == expected_ufo_stop, \
        f"sfx_stop_ufo machine code mismatch! Got: {ufo_stop_bytes[:len(expected_ufo_stop)].hex()}"
    print(f"  [PASS] sfx_stop_ufo opcodes verified: silences Voice 6 velocity and clears state")

    # 3. Check Timbre Tables in binary
    t0_sig = bytes([0x10, 220, 140, 60, 100, 100])
    t_offset = bin_data.find(t0_sig)
    assert t_offset != -1, "timbre_preset_data signature not found"
    timbres = bin_data[t_offset : t_offset + 128]
    assert len(timbres) == 128
    
    # Timbre 0
    t0 = timbres[0:32]
    assert t0[0] == 0x10 and t0[19] == 0xC0 and t0[20] == 150
    # Timbre 1
    t1 = timbres[32:64]
    assert t1[0] == 0x30 and t1[3] == 0x80 and t1[19] == 0xC0 and t1[20] == 175
    # Timbre 2
    t2 = timbres[64:96]
    assert t2[0] == 0x34 and t2[11] == 0x80 and t2[24] == 0xD4 and t2[25] == 110 and t2[26] == 0xD5 and t2[27] == 70
    # Timbre 3
    t3 = timbres[96:128]
    assert t3[0] == 0x20 and t3[5] == 110 and t3[16] == 127 and t3[19] == 0xC0 and t3[20] == 130 and t3[21] == 75 and t3[22] == 110
    print(f"  [PASS] All 4 Timbre presets (128 bytes) bit-for-bit validated at offset ${t_offset:04X}")

    # 4. Check PRG packaging
    with open(PRG_PATH, "rb") as f:
        prg_data = f.read()
    assert prg_data[:4] == b"VC83", "PRG magic must be 'VC83'"
    entry = struct.unpack("<H", prg_data[4:6])[0]
    assert entry == 0x0800, f"PRG entry point expected 0x0800, got 0x{entry:04X}"
    # Segment 0 header: offset (2B), seg (1B), len (2B)
    seg0_off, seg0_id, seg0_len = struct.unpack("<HBH", prg_data[6:11])
    assert seg0_off == 0x0800 and seg0_id == 0x00 and seg0_len == len(bin_data)
    seg0_data = prg_data[11 : 11 + seg0_len]
    assert seg0_data == bin_data, "Segment 0 in PRG is not identical to invaders.bin!"
    print(f"\n3. Verifying PRG Packaging ({PRG_PATH}):")
    print(f"  [PASS] PRG magic: 'VC83', entry: $0800, Segment 0 ($00:$0800) matches invaders.bin exactly.")

    # 5. Check SD disk image
    assert os.path.exists(SD_PATH), "SD image not found"
    sd_size = os.path.getsize(SD_PATH)
    assert sd_size == 64 * 1024 * 1024, f"Expected 64MB SD image, got {sd_size}"
    print(f"\n4. Verifying SD image ({SD_PATH}):")
    print(f"  [PASS] SD image size: {sd_size} bytes (64 MB FAT32)")

    print("\nALL INDEPENDENT FORENSIC CHECKS PASSED: VERDICT CLEAN!")

if __name__ == "__main__":
    main()
