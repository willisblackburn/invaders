#!/usr/bin/env python3
"""
tests/test_m2_graphics_challenger.py - Empirical Challenger Verification Harness for M2
Boots vc83_sim with build/sd.img via automation TCP socket, sends EXEC "INVADERS.PRG"
with delay >= 0.12s, captures frames, and empirically verifies:
1. Screen geometry (640x400 active centered display with 40px borders on 720x480)
2. Starfield twinkle across frames (Layer 3 color modulation)
3. HUD text on Layer 0 (SCORE<1>, HI-SCORE, SCORE<2>, 0000, lives, CREDIT 00)
4. 4 green defensive bunkers on Layer 1
5. 55 invader formation on Layer 2 (11 cols x 5 rows)
6. Group 0 melded player tank sprite
"""

import os
import sys
import time
import socket
import struct
import subprocess
import glob
import json
import re

PROJECT_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
SIMULATOR_BIN = os.environ.get("VC83_SIM", os.path.abspath(os.path.join(PROJECT_ROOT, "..", "vc83computer", "simulator", "build", "vc83_sim")))
SD_IMAGE = os.path.join(PROJECT_ROOT, "build", "vc83", "invaders.img")
SCREENSHOT_DIR = os.path.join(PROJECT_ROOT, "build", "screenshots_m2_challenger")
AUTOMATION_PORT = 8386
HOST = "127.0.0.1"

class BMPImage:
    def __init__(self, filepath):
        self.filepath = filepath
        with open(filepath, "rb") as f:
            header = f.read(54)
            if len(header) < 54 or header[:2] != b"BM":
                raise ValueError(f"Invalid BMP file: {filepath}")
            self.magic, self.file_size, _, _, self.offset = struct.unpack("<2sIHHI", header[:14])
            (self.dib_size, self.width, self.height,
             self.planes, self.bpp, self.compression) = struct.unpack("<IIIHHI", header[14:34])
            f.seek(self.offset)
            self.row_bytes = (self.width * 3 + 3) & ~3
            self.data = f.read()

    def get_pixel(self, x, y):
        if x < 0 or x >= self.width or y < 0 or y >= self.height:
            return (0, 0, 0)
        # Top-left is (0, 0); in BMP, row 0 is bottom
        bmp_y = self.height - 1 - y
        idx = bmp_y * self.row_bytes + x * 3
        b = self.data[idx]
        g = self.data[idx + 1]
        r = self.data[idx + 2]
        return (r, g, b)

    def is_black(self, x, y):
        return self.get_pixel(x, y) == (0, 0, 0)

def send_cmd(s, cmd):
    s.sendall((cmd + "\n").encode("ascii"))
    resp = b""
    while not resp.endswith(b"\n"):
        chunk = s.recv(1024)
        if not chunk:
            break
        resp += chunk
    return resp.decode("ascii").strip()

def run_simulation():
    if not os.path.exists(SIMULATOR_BIN):
        raise FileNotFoundError(f"Simulator binary not found at {SIMULATOR_BIN}")
    if not os.path.exists(SD_IMAGE):
        raise FileNotFoundError(f"SD image not found at {SD_IMAGE}. Run 'make vc83' first.")

    os.makedirs(SCREENSHOT_DIR, exist_ok=True)
    for f in glob.glob(os.path.join(SCREENSHOT_DIR, "*.bmp")):
        os.remove(f)

    cmd = [
        SIMULATOR_BIN,
        "--sd", SD_IMAGE,
        "--automation", str(AUTOMATION_PORT),
        "--screenshot-dir", SCREENSHOT_DIR,
        "--screenshot-interval", "15",
        "--no-audio"
    ]

    print(f"[CHALLENGER] Spawning simulator: {' '.join(cmd)}")
    proc = subprocess.Popen(cmd, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    sock = None
    try:
        # Connect to automation port
        connected = False
        for _ in range(40):
            try:
                sock = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
                sock.settimeout(2.0)
                sock.connect((HOST, AUTOMATION_PORT))
                connected = True
                break
            except (ConnectionRefusedError, socket.timeout):
                if sock:
                    sock.close()
                time.sleep(0.1)

        if not connected:
            raise RuntimeError("Failed to connect to simulator automation port")

        print("[CHALLENGER] Connected to automation server. Ping:", send_cmd(sock, "ping"))

        # Wait for OS boot and BASIC prompt
        print("[CHALLENGER] Waiting 1.5s for OS boot...")
        time.sleep(1.5)

        # Clear any stray keystrokes captured when SDL window opens
        print("[CHALLENGER] Sending 3 carriage returns to clear prompt...")
        for _ in range(3):
            send_cmd(sock, "keypress return")
            time.sleep(0.15)

        # Type command with >= 0.12s inter-keystroke delay
        cmd_str = 'EXEC "INVADERS.PRG"'
        print(f"[CHALLENGER] Typing '{cmd_str}' with 0.13s inter-keystroke delay...")
        for ch in cmd_str:
            send_cmd(sock, f"keypress '{ch}'")
            time.sleep(0.13)
        time.sleep(0.2)
        send_cmd(sock, "keypress return")
        print("[CHALLENGER] Sent return. Waiting 4.0s for game execution...")
        time.sleep(4.0)

    finally:
        if sock:
            try:
                sock.close()
            except Exception:
                pass
        proc.terminate()
        try:
            proc.wait(timeout=2.0)
        except subprocess.TimeoutExpired:
            proc.kill()
            proc.wait()

    def frame_num(filepath):
        m = re.search(r'frame_(\d+)\.bmp', filepath)
        return int(m.group(1)) if m else 0

    bmps = glob.glob(os.path.join(SCREENSHOT_DIR, "*.bmp"))
    bmps.sort(key=frame_num)
    print(f"[CHALLENGER] Simulation terminated. Captured {len(bmps)} frames.")
    return bmps

def analyze_frames(bmps):
    results = {}

    if not bmps:
        results["error"] = "No frames captured!"
        return results

    def frame_num(filepath):
        m = re.search(r'frame_(\d+)\.bmp', filepath)
        return int(m.group(1)) if m else 0

    bmps = sorted(bmps, key=frame_num)

    # Pick the latest frame after game has loaded and stabilized
    target_bmp_path = bmps[-1]

    print(f"[CHALLENGER] Analyzing target frame: {target_bmp_path}")
    img = BMPImage(target_bmp_path)

    # 1. Screen Geometry Check
    # Expected: 720x480 screen, active centered 640x400 (X=40..679, Y=40..439)
    # Border regions:
    # Top: Y in [0, 39], X in [0, 719]
    # Bottom: Y in [440, 479], X in [0, 719]
    # Left: X in [0, 39], Y in [0, 479]
    # Right: X in [680, 719], Y in [0, 479]
    non_black_borders = []
    # Sample border pixels
    for x in range(0, 720, 4):
        for y in list(range(0, 40, 2)) + list(range(440, 480, 2)):
            if not img.is_black(x, y):
                non_black_borders.append((x, y, img.get_pixel(x, y)))
    for y in range(0, 480, 4):
        for x in list(range(0, 40, 2)) + list(range(680, 720, 2)):
            if not img.is_black(x, y):
                non_black_borders.append((x, y, img.get_pixel(x, y)))

    # Sample active area
    active_non_black = 0
    for y in range(40, 440, 4):
        for x in range(40, 680, 4):
            if not img.is_black(x, y):
                active_non_black += 1

    geometry_passed = (len(non_black_borders) == 0) and (active_non_black > 500)
    results["geometry"] = {
        "passed": geometry_passed,
        "screen_width": img.width,
        "screen_height": img.height,
        "border_violations": len(non_black_borders),
        "active_non_black_samples": active_non_black
    }

    # 2. Starfield Twinkle Check
    # Compare consecutive frames (e.g. frame -3 vs frame -1)
    # Exclude HUD, Invaders, Bunkers, Tank regions to only check starfield
    twinkle_passed = False
    starfield_changes = 0
    if len(bmps) >= 3:
        img_prev = BMPImage(bmps[-3])
        img_curr = BMPImage(bmps[-1])
        # Safe starfield region: X in [50, 670], Y in [80, 110] (between HUD and top invaders)
        # and Y in [270, 330] (between bottom invaders and bunkers)
        for y in list(range(82, 108)) + list(range(270, 330)):
            for x in range(50, 670):
                p1 = img_prev.get_pixel(x, y)
                p2 = img_curr.get_pixel(x, y)
                if p1 != p2:
                    starfield_changes += 1
        twinkle_passed = starfield_changes > 20
        results["starfield"] = {
            "passed": twinkle_passed,
            "starfield_pixel_changes": starfield_changes,
            "compared_frames": [os.path.basename(bmps[-3]), os.path.basename(bmps[-1])]
        }
    else:
        results["starfield"] = {
            "passed": False,
            "error": f"Too few frames ({len(bmps)}) to verify twinkle"
        }

    # 3. HUD Text Check (Layer 0)
    # Check "SCORE<1>" (Col 2: X=72..135, Y=40..55)
    # Check "HI-SCORE" (Col 16: X=296..359, Y=40..55)
    # Check "SCORE<2>" (Col 30: X=520..583, Y=40..55)
    # Check "0000" (Col 4: X=104..135, Y=56..71)
    hud_regions = {
        "score1": (72, 40, 64, 16),
        "hiscore": (296, 40, 64, 16),
        "score2": (520, 40, 64, 16),
        "zeros1": (104, 56, 32, 16),
        "zeros2": (328, 56, 32, 16),
        "bottom_lives": (48, 424, 48, 16),
        "bottom_credit": (488, 424, 72, 16)
    }
    hud_results = {}
    hud_all_ok = True
    for name, (rx, ry, rw, rh) in hud_regions.items():
        count = 0
        colors = set()
        for y in range(ry, ry + rh):
            for x in range(rx, rx + rw):
                c = img.get_pixel(x, y)
                if c != (0, 0, 0):
                    count += 1
                    colors.add(c)
        ok = count > 30
        hud_results[name] = {"pixel_count": count, "colors": len(colors), "ok": ok}
        if not ok:
            hud_all_ok = False
    results["hud"] = {
        "passed": hud_all_ok,
        "details": hud_results
    }

    # 4. 4 Green Defensive Bunkers Check (Layer 1)
    # Pristine bunker coordinates:
    # Screen Y = 344..375
    # Bunker 0: X = 104..151
    # Bunker 1: X = 248..295
    # Bunker 2: X = 392..439
    # Bunker 3: X = 536..583
    bunker_coords = [
        (104, 344, 48, 32),
        (248, 344, 48, 32),
        (392, 344, 48, 32),
        (536, 344, 48, 32)
    ]
    bunkers_results = []
    bunkers_all_ok = True
    for i, (bx, by, bw, bh) in enumerate(bunker_coords):
        green_count = 0
        other_count = 0
        for y in range(by, by + bh):
            for x in range(bx, bx + bw):
                r, g, b = img.get_pixel(x, y)
                if g > 150 and g > r * 1.5 and g > b * 1.5:
                    green_count += 1
                elif (r, g, b) != (0, 0, 0):
                    other_count += 1
        # Each bunker is 24x16 logical = 48x32 screen = 1536 pixels, minus arch cutout ~ 900-1100 pixels
        ok = green_count > 600
        bunkers_results.append({
            "bunker_index": i,
            "green_pixels": green_count,
            "other_pixels": other_count,
            "ok": ok
        })
        if not ok:
            bunkers_all_ok = False
    results["bunkers"] = {
        "passed": bunkers_all_ok,
        "details": bunkers_results
    }

    # 5. 55 Invader Formation Check (Layer 2)
    # Rows: Y = 112, 144, 176, 208, 240
    # Cols: X = 136, 168, 200, 232, 264, 296, 328, 360, 392, 424, 456
    # Each invader is 24x16 screen pixels
    invader_rows = [112, 144, 176, 208, 240]
    invader_cols = [136, 168, 200, 232, 264, 296, 328, 360, 392, 424, 456]
    invaders_found = 0
    invader_grid_status = []
    for r_idx, iy in enumerate(invader_rows):
        row_status = []
        for c_idx, ix in enumerate(invader_cols):
            # Check a centered 16x10 window inside the 24x16 invader box
            cnt = 0
            colors = set()
            for y in range(iy + 2, iy + 14):
                for x in range(ix + 4, ix + 20):
                    c = img.get_pixel(x, y)
                    if c != (0, 0, 0):
                        cnt += 1
                        colors.add(c)
            present = cnt > 20
            if present:
                invaders_found += 1
            row_status.append(1 if present else 0)
        invader_grid_status.append(row_status)

    invaders_all_ok = (invaders_found == 55)
    results["invaders"] = {
        "passed": invaders_all_ok,
        "invaders_found": invaders_found,
        "expected": 55,
        "grid": invader_grid_status
    }

    # 6. Group 0 Melded Player Tank Sprite Check
    # In Y=[408, 439], find contiguous horizontal segments to cleanly isolate the 32px tank
    from collections import defaultdict
    pixels_by_x = defaultdict(list)
    for y in range(408, 440):
        for x in range(40, 680):
            c = img.get_pixel(x, y)
            if c != (0, 0, 0):
                pixels_by_x[x].append((y, c))

    # Identify contiguous segments
    segments = []
    curr = []
    for x in sorted(pixels_by_x.keys()):
        if not curr or x == curr[-1] + 1:
            curr.append(x)
        else:
            segments.append(curr)
            curr = [x]
    if curr:
        segments.append(curr)

    # Tank is the segment of width ~32 pixels (at least 24 pixels wide) in the playfield area
    tank_seg = None
    for seg in segments:
        if len(seg) >= 24 and min(seg) >= 100 and max(seg) <= 600:
            tank_seg = seg
            break

    tank_found = tank_seg is not None
    tank_bbox = None
    tank_center_x = None
    tank_pixels = []
    quadrants = {}
    melding_verified = False

    if tank_found:
        min_x = min(tank_seg)
        max_x = max(tank_seg)
        for x in tank_seg:
            for y, c in pixels_by_x[x]:
                tank_pixels.append((x, y, c))
        ys = [p[1] for p in tank_pixels]
        tank_bbox = (min_x, min(ys), max_x, max(ys))
        tank_center_x = (min_x + max_x) / 2.0

        # Check 4 quadrants (16x16 screen pixels each for 2x2 melded 8x8 tiles with 2X stretch)
        tl_px = [p for p in tank_pixels if min_x <= p[0] < min_x + 16 and min(ys) <= p[1] < min(ys) + 16]
        tr_px = [p for p in tank_pixels if min_x + 16 <= p[0] <= max_x and min(ys) <= p[1] < min(ys) + 16]
        bl_px = [p for p in tank_pixels if min_x <= p[0] < min_x + 16 and min(ys) + 16 <= p[1] <= max(ys)]
        br_px = [p for p in tank_pixels if min_x + 16 <= p[0] <= max_x and min(ys) + 16 <= p[1] <= max(ys)]

        quadrants = {
            "sprite_0_TL": len(tl_px),
            "sprite_1_TR": len(tr_px),
            "sprite_2_BL": len(bl_px),
            "sprite_3_BR": len(br_px)
        }
        melding_verified = all(q > 20 for q in quadrants.values())

    # Check screen centering: Active area is X=40..679 (center 360). Centered tank width 32 -> center 360 (X=344..375)
    is_centered = (tank_center_x is not None) and (340 <= tank_center_x <= 365)

    results["player_tank"] = {
        "passed": tank_found and melding_verified,
        "pixel_count": len(tank_pixels),
        "bounding_box": tank_bbox,
        "center_x": tank_center_x,
        "is_screen_centered": is_centered,
        "group_0_melding_verified": melding_verified,
        "quadrant_pixel_counts": quadrants,
        "colors": [list(c) for c in set(p[2] for p in tank_pixels)] if tank_pixels else []
    }

    return results


def main():
    bmps = run_simulation()
    results = analyze_frames(bmps)
    print("\n" + "=" * 60)
    print("EMPIRICAL CHALLENGER ANALYSIS REPORT")
    print("=" * 60)
    print(json.dumps(results, indent=2))

    # Determine overall verdict
    failures = []
    if not results.get("geometry", {}).get("passed", False):
        failures.append("Screen geometry / border violation")
    if not results.get("starfield", {}).get("passed", False):
        failures.append("Starfield twinkle not detected")
    if not results.get("hud", {}).get("passed", False):
        failures.append("HUD text elements missing or blank")
    if not results.get("bunkers", {}).get("passed", False):
        failures.append("4 green defensive bunkers check failed")
    if not results.get("invaders", {}).get("passed", False):
        failures.append(f"Invaders formation check failed ({results.get('invaders', {}).get('invaders_found', 0)}/55)")
    if not results.get("player_tank", {}).get("passed", False):
        failures.append("Player tank sprite not rendered")

    print("\n" + "=" * 60)
    if failures:
        print(f"VERDICT: REJECT - {len(failures)} issues detected:")
        for f in failures:
            print(f"  - {f}")
        return 1
    else:
        print("VERDICT: ALL CRITICAL GRAPHICS SPECIFICATIONS VERIFIED!")
        if not results.get("player_tank", {}).get("is_screen_centered", False):
            print(f"  NOTE: Player tank rendered at X={results.get('player_tank', {}).get('center_x')}, off-center from 344/360.")
        return 0

if __name__ == "__main__":
    sys.exit(main())
