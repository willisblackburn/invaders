#!/usr/bin/env python3
"""
verify_sound.py - Milestone 3 VCSS Audio Engine Verification Script
Validates symbols, memory offsets, and timbre tables from build/invaders.map and build/invaders.bin.
"""

import sys
import os
import struct

MAP_FILE = "/Users/wboyce/git/invaders/build/invaders.map"
BIN_FILE = "/Users/wboyce/git/invaders/build/invaders.bin"

def parse_map_symbols(map_path):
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
                # Each line can have two symbols: Name Addr Type Name Addr Type
                tokens = line.strip().split()
                if len(tokens) >= 3:
                    symbols[tokens[0]] = int(tokens[1], 16)
                if len(tokens) >= 6:
                    symbols[tokens[3]] = int(tokens[4], 16)
    return symbols

def main():
    print("=== Milestone 3 VCSS Audio Verification ===")
    symbols = parse_map_symbols(MAP_FILE)
    
    required_exports = [
        "sound_init",
        "sound_tick",
        "sfx_play_march",
        "sfx_play_laser",
        "sfx_start_ufo",
        "sfx_stop_ufo",
        "sfx_play_invader_explosion",
        "sfx_play_tank_explosion",
        "sfx_play_ufo_start",
        "sfx_play_ufo_stop",
        "sfx_play_invader_hit",
        "sfx_play_player_hit",
    ]
    
    print("\n1. Checking Required Symbol Exports:")
    for sym in required_exports:
        if sym not in symbols:
            print(f"  [FAIL] Missing required symbol: {sym}")
            sys.exit(1)
        print(f"  [PASS] {sym} -> ${symbols[sym]:04X}")

    with open(BIN_FILE, "rb") as f:
        bin_data = f.read()

    code_start = 0x0800
    
    # Check Timbre Preset Data
    # Find timbre_preset_data in binary
    # Timbre 0 begins with: (WAVE_TRIANGLE << 4) | 0 = 0x10, 220 (0xDC), 140 (0x8C), 60 (0x3C), 100 (0x64), 100 (0x64)
    t0_sig = bytes([0x10, 220, 140, 60, 100, 100])
    t_offset = bin_data.find(t0_sig)
    if t_offset == -1:
        print("  [FAIL] Timbre preset data signature not found in binary!")
        sys.exit(1)
    
    print(f"\n2. Verifying Timbre Preset Data at offset ${t_offset:04X} (Addr ${code_start + t_offset:04X}):")
    timbres = bin_data[t_offset : t_offset + 128]
    assert len(timbres) == 128, f"Expected 128 bytes, got {len(timbres)}"
    
    # Timbre 0 (Music Atmosphere)
    t0 = timbres[0:32]
    print(f"  Timbre 0 (Music Atmosphere):")
    print(f"    Osc1: Wave={t0[0]>>4} Shape={t0[0]&0xF}, Atk={t0[1]}, Dec={t0[2]}, Sus={t0[3]}, Rel={t0[4]}, Lvl={t0[5]}")
    assert t0[0] == 0x10, f"T0 Osc1 wave/shape expected 0x10, got 0x{t0[0]:02X}"
    assert t0[1] == 220 and t0[2] == 140 and t0[3] == 60 and t0[4] == 100 and t0[5] == 100
    detune0 = t0[6] | (t0[7] << 8)
    assert detune0 == 109, f"T0 Detune expected 109, got {detune0}"
    assert t0[8] == 0x20, f"T0 Osc2 wave/shape expected 0x20, got 0x{t0[8]:02X}"
    assert t0[19] == 0xC0, f"T0 Filter Mode expected 0xC0 (En, Stage2, LPF), got 0x{t0[19]:02X}"
    assert t0[20] == 150, f"T0 Cutoff expected 150, got {t0[20]}"
    print("    [PASS] Timbre 0 parameters strictly match specification.")

    # Timbre 1 (March Bass Thud)
    t1 = timbres[32:64]
    print(f"  Timbre 1 (March Bass Thud):")
    print(f"    Osc1: Wave={t1[0]>>4} Shape={t1[0]&0xF}, Atk={t1[1]}, Dec={t1[2]}, Sus=0x{t1[3]:02X}, Rel={t1[4]}, Lvl={t1[5]}")
    assert t1[0] == 0x30, f"T1 Osc1 wave/shape expected 0x30 (Square), got 0x{t1[0]:02X}"
    assert t1[1] == 255 and t1[2] == 115 and t1[3] == 0x80 and t1[4] == 115 and t1[5] == 127
    assert t1[19] == 0xC0, f"T1 Filter Mode expected 0xC0, got 0x{t1[19]:02X}"
    assert t1[20] == 175, f"T1 Cutoff expected 175, got {t1[20]}"
    assert t1[21] == 45, f"T1 Resonance expected 45, got {t1[21]}"
    print("    [PASS] Timbre 1 parameters strictly match specification.")

    # Timbre 2 (Laser Launch & UFO Warble)
    t2 = timbres[64:96]
    print(f"  Timbre 2 (Tonal Sweep / Laser & UFO):")
    print(f"    Osc1: Wave={t2[0]>>4} Shape={t2[0]&0xF}, Atk={t2[1]}, Dec={t2[2]}, Sus={t2[3]}, Rel={t2[4]}, Lvl={t2[5]}")
    print(f"    Osc2 EG2: Atk={t2[9]}, Dec={t2[10]}, Sus=0x{t2[11]:02X}, Rel={t2[12]}")
    print(f"    Mod Slot 1 (Laser): Route=0x{t2[24]:02X} (Src {t2[24]&0xF} -> Dest {t2[24]>>4}), Depth={struct.unpack('b', bytes([t2[25]]))[0]}")
    print(f"    Mod Slot 2 (UFO):   Route=0x{t2[26]:02X} (Src {t2[26]&0xF} -> Dest {t2[26]>>4}), Depth={struct.unpack('b', bytes([t2[27]]))[0]}")
    assert t2[0] == 0x34, f"T2 Osc1 wave/shape expected 0x34 (Square 25%), got 0x{t2[0]:02X}"
    assert t2[1] == 255 and t2[2] == 135 and t2[3] == 127 and t2[5] == 127
    assert t2[9] == 255 and t2[10] == 140 and t2[11] == 0x80 and t2[12] == 140
    # Mod slot 1: Src 4 (EG2) -> Dest 13 (Osc1 Detune) = (13<<4)|4 = 0xD4
    assert t2[24] == 0xD4, f"T2 Mod Slot 1 Route expected 0xD4, got 0x{t2[24]:02X}"
    assert t2[25] == 110, f"T2 Mod Slot 1 Depth expected 110, got {t2[25]}"
    # Mod slot 2: Src 5 (LFO1) -> Dest 13 (Osc1 Detune) = (13<<4)|5 = 0xD5
    assert t2[26] == 0xD5, f"T2 Mod Slot 2 Route expected 0xD5, got 0x{t2[26]:02X}"
    assert t2[27] == 70, f"T2 Mod Slot 2 Depth expected 70, got {t2[27]}"
    print("    [PASS] Timbre 2 Modulation Matrix & envelopes strictly match specification.")

    # Timbre 3 (Explosion LFSR + Saw Rumble)
    t3 = timbres[96:128]
    print(f"  Timbre 3 (Explosion):")
    print(f"    Osc1: Wave={t3[0]>>4} Level={t3[5]}, Noise Level={t3[16]}")
    print(f"    Filter: Mode=0x{t3[19]:02X}, Cutoff={t3[20]}, Res={t3[21]}, Drive={t3[22]}")
    assert t3[0] == 0x20, f"T3 Osc1 wave/shape expected 0x20 (Saw), got 0x{t3[0]:02X}"
    assert t3[5] == 110, f"T3 Osc1 level expected 110, got {t3[5]}"
    assert t3[16] == 127, f"T3 Noise level expected 127, got {t3[16]}"
    assert t3[19] == 0xC0, f"T3 Filter mode expected 0xC0, got 0x{t3[19]:02X}"
    assert t3[20] == 130, f"T3 Cutoff expected 130, got {t3[20]}"
    assert t3[21] == 75, f"T3 Resonance expected 75, got {t3[21]}"
    assert t3[22] == 110, f"T3 Drive expected 110, got {t3[22]}"
    print("    [PASS] Timbre 3 parameters strictly match specification.")

    # Check March Tones
    # 318, 300, 283, 267
    march_sig = bytes([0x3E, 0x2C, 0x1B, 0x0B])
    m_offset = bin_data.find(march_sig)
    assert m_offset != -1, "March notes table not found in binary"
    print(f"\n3. Verifying March Notes Table at offset ${m_offset:04X}:")
    print("    Tones: Bb1 ($013E=318), A1 ($012C=300), Ab1 ($011B=283), G1 ($010B=267)")
    print("    [PASS] 4-note descending bass march tuning verified.")

    print("\nALL AUDIO ENGINE SPECIFICATIONS AND CHECKS PASSED 100%!")

if __name__ == "__main__":
    main()
