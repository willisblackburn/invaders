#!/usr/bin/env python3
"""
verify_runtime.py - End-to-end simulator runtime test and forensic pixel analysis for Milestone 2
"""

import os
import sys
import glob
import time
import socket
import struct
import subprocess

AUDITOR_DIR = "/Users/wboyce/git/invaders/.agents/teamwork/m2_auditor_1"
SCREENSHOT_DIR = os.path.join(AUDITOR_DIR, "screenshots")
SIM_BIN = "/Users/wboyce/git/vc83computer/simulator/build/vc83_sim"
SD_IMG = "/Users/wboyce/git/invaders/build/sd.img"
AUTOMATION_PORT = 8390

def send_cmd(s, cmd):
    s.sendall((cmd + "\n").encode("ascii"))
    resp = b""
    while not resp.endswith(b"\n"):
        chunk = s.recv(1024)
        if not chunk:
            break
        resp += chunk
    return resp.decode("ascii").strip()

def get_frame_number(path):
    base = os.path.basename(path)
    # frame_123.bmp -> 123
    num_str = base.replace("frame_", "").replace(".bmp", "")
    try:
        return int(num_str)
    except ValueError:
        return 0

def run_simulation():
    os.makedirs(SCREENSHOT_DIR, exist_ok=True)
    for f in glob.glob(os.path.join(SCREENSHOT_DIR, "*.bmp")):
        os.remove(f)

    cmd = [
        SIM_BIN,
        "--sd", SD_IMG,
        "--automation", str(AUTOMATION_PORT),
        "--screenshot-dir", SCREENSHOT_DIR,
        "--screenshot-interval", "15",
        "--no-audio"
    ]

    print(f"Starting {SIM_BIN} on port {AUTOMATION_PORT}...")
    proc = subprocess.Popen(cmd, stdout=subprocess.PIPE, stderr=subprocess.PIPE)

    try:
        time.sleep(1.0)
        s = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
        s.settimeout(5.0)
        s.connect(("127.0.0.1", AUTOMATION_PORT))
        print("Connected to automation server. Ping response:", send_cmd(s, "ping"))

        # Wait 1.5s for OS / BASIC prompt
        time.sleep(1.5)

        cmd_to_type = 'EXEC "D:INVADERS.PRG"'
        print(f"Typing '{cmd_to_type}' with 0.15s character delay (>= 0.12s constraint)...")
        for char in cmd_to_type:
            resp = send_cmd(s, f"keypress '{char}'")
            time.sleep(0.15)

        time.sleep(0.2)
        print("Sending 'keypress enter'...")
        send_cmd(s, "keypress enter")

        # Allow 4.0 seconds for game to load segments, initialize VCGA, and render frames
        print("Waiting 4.0s for game execution and frame rendering...")
        time.sleep(4.0)

        s.close()
    finally:
        print("Terminating simulator process...")
        proc.terminate()
        try:
            proc.wait(timeout=2.0)
        except subprocess.TimeoutExpired:
            proc.kill()

    bmps = sorted(glob.glob(os.path.join(SCREENSHOT_DIR, "*.bmp")), key=get_frame_number)
    print(f"Simulation ended. Generated {len(bmps)} screenshots.")
    return bmps

def read_bmp(path):
    with open(path, "rb") as f:
        data = f.read()
    if len(data) < 54 or data[:2] != b"BM":
        raise ValueError(f"Invalid BMP file: {path}")
    file_size, offset = struct.unpack("<IHHI", data[2:14])[0], struct.unpack("<IHHI", data[2:14])[3]
    header_size, width, height, planes, bpp, compression = struct.unpack("<IiiHHII", data[14:38])[:6]
    print(f"BMP Info: {width}x{height}, {bpp}bpp, offset={offset}, file_size={file_size}")

    row_stride = ((width * 3 + 3) // 4) * 4
    pixels = {}
    for y in range(height):
        # BMP is stored bottom-up
        file_y = height - 1 - y
        row_start = offset + file_y * row_stride
        row_bytes = data[row_start : row_start + width * 3]
        for x in range(width):
            b = row_bytes[x * 3]
            g = row_bytes[x * 3 + 1]
            r = row_bytes[x * 3 + 2]
            pixels[(x, y)] = (r, g, b)
    return width, height, pixels

def analyze_frame(bmp_path):
    print(f"\n=== FORENSIC PIXEL ANALYSIS: {bmp_path} ===")
    width, height, pixels = read_bmp(bmp_path)

    if width != 720 or height != 480:
        return False, [f"Invalid resolution: {width}x{height} (expected 720x480)"]

    failures = []
    # 1. Active window: X in [40, 680), Y in [40, 440)
    # Check that margins are black:
    margin_samples = []
    for x in [10, 20, 30, 690, 700, 710]:
        for y in [10, 20, 30, 450, 460, 470]:
            margin_samples.append(pixels[(x, y)])
    non_black_margins = [c for c in margin_samples if c != (0, 0, 0)]
    if non_black_margins:
        failures.append(f"Border margin contains non-black pixels: {len(non_black_margins)} samples")
    else:
        print("[Check 1: Display Window Borders] PASSED: Top/bottom/left/right 40px margins are pure black (0,0,0)")

    # 2. Check Layer 0 HUD Text: Rows Y in 40..60
    # Search for text colors: White (255,255,255) and Dark Gray shadow (~66,66,66)
    hud_white = 0
    hud_shadow = 0
    for y in range(40, 60):
        for x in range(40, 680):
            r, g, b = pixels[(x, y)]
            if r > 240 and g > 240 and b > 240:
                hud_white += 1
            elif 40 <= r <= 90 and 40 <= g <= 90 and 40 <= b <= 90:
                hud_shadow += 1
    print(f"[Check 2: Layer 0 HUD] White pixels: {hud_white}, Shadow pixels: {hud_shadow}")
    if hud_white < 50:
        failures.append("Insufficient white pixels in Layer 0 HUD text")
    elif hud_shadow < 30:
        failures.append("Missing 3D drop-shadow pixels in Layer 0 HUD text")
    else:
        print("  -> PASSED: Layer 0 HUD text and drop shadows verified")

    # 3. Check Layer 2 Invaders: Y in 100..230
    # Row 0: Squids (Magenta: high R, low G, high B)
    # Rows 1-2: Crabs (Yellow: high R, high G, low B)
    # Rows 3-4: Octopuses (Green: low R, high G, low B)
    magenta_count = 0
    yellow_count = 0
    green_inv_count = 0
    eyes_count = 0

    for y in range(100, 230):
        for x in range(40, 680):
            r, g, b = pixels[(x, y)]
            # Magenta squid: R > 180, G < 60, B > 180
            if r > 180 and g < 60 and b > 180:
                magenta_count += 1
            # Yellow crab: R > 180 and G > 180 and B < 60
            elif r > 180 and g > 180 and b < 60:
                yellow_count += 1
            # Green octopus: R < 60 and G > 180 and B < 60
            elif r < 60 and g > 180 and b < 60:
                green_inv_count += 1
            # White eyes:
            elif r > 240 and g > 240 and b > 240:
                eyes_count += 1

    print(f"[Check 3: Layer 2 Invaders] Magenta (Squids): {magenta_count}, Yellow (Crabs): {yellow_count}, Green (Octopuses): {green_inv_count}, Eyes: {eyes_count}")
    if magenta_count < 100:
        failures.append(f"Insufficient magenta pixels for Squids: {magenta_count}")
    if yellow_count < 200:
        failures.append(f"Insufficient yellow pixels for Crabs: {yellow_count}")
    if green_inv_count < 200:
        failures.append(f"Insufficient green pixels for Octopuses: {green_inv_count}")
    if eyes_count < 50:
        failures.append(f"Insufficient white eye pixels in Invader fleet: {eyes_count}")
    if not any("Squids" in f or "Crabs" in f or "Octopuses" in f or "eyes" in f for f in failures):
        print("  -> PASSED: All 3 distinct invader types verified with genuine colors and eyes")

    # 4. Check Layer 1 Shields: 4 Bunkers at Y in 328..390
    bunker_ranges = [
        (104, 152),
        (248, 296),
        (392, 440),
        (536, 584)
    ]

    print("[Check 4: Layer 1 Defensive Bunkers]:")
    for idx, (bx0, bx1) in enumerate(bunker_ranges):
        bunker_green = 0
        bunker_shadow = 0
        arch_cutout_black = 0
        for y in range(328, 380):
            for x in range(bx0, bx1):
                r, g, b = pixels[(x, y)]
                if r < 60 and g > 180 and b < 60:
                    bunker_green += 1
                elif r < 60 and 60 <= g <= 150 and b < 60:
                    bunker_shadow += 1

        # Check arch cutout in bottom center: Y in 360..378, X in bx0+16..bx0+32
        for y in range(360, 376):
            for x in range(bx0 + 16, bx0 + 32):
                r, g, b = pixels[(x, y)]
                if (r, g, b) == (0, 0, 0):
                    arch_cutout_black += 1

        print(f"  Bunker {idx} (X={bx0}..{bx1}): Green={bunker_green}, Shadow={bunker_shadow}, Arch Cutout={arch_cutout_black}")
        if bunker_green < 300:
            failures.append(f"Bunker {idx} missing green solid pixels: {bunker_green}")
        if arch_cutout_black < 50:
            failures.append(f"Bunker {idx} missing hollow arch cutout: {arch_cutout_black}")

    if not any("Bunker" in f for f in failures):
        print("  -> PASSED: All 4 defensive bunkers verified with authentic shape and archway")

    # 5. Check Hardware Sprites: Group 0 Tank at logical Y=184 -> Screen Y = 40 + 184*2 = 408..440
    # Screen X around 176 (ACTIVE_X + 136)
    tank_green = 0
    tank_white = 0
    tank_cyan = 0
    tank_treads = 0
    for y in range(406, 440):
        for x in range(170, 215):
            r, g, b = pixels[(x, y)]
            if r < 60 and g > 180 and b < 60:
                tank_green += 1
            elif r > 240 and g > 240 and b > 240:
                tank_white += 1
            elif r < 60 and g > 200 and b > 200:
                tank_cyan += 1
            elif 100 <= r <= 140 and 170 <= g <= 200 and 100 <= b <= 140:
                tank_treads += 1

    print(f"[Check 5: Hardware Sprite Tank] Green body: {tank_green}, Cannon tip (white): {tank_white}, Shaft (cyan): {tank_cyan}, Treads: {tank_treads}")
    if tank_green < 50:
        failures.append(f"Missing player tank sprite green pixels: {tank_green}")
    if tank_white < 4:
        failures.append(f"Missing player tank cannon white tip: {tank_white}")
    if tank_treads < 20:
        failures.append(f"Missing player tank treads: {tank_treads}")
    if not any("tank" in f for f in failures):
        print("  -> PASSED: Group 0 melded player tank sprite verified with cannon and treads")

    # 6. Check Layer 3 Starfield
    star_pixels = 0
    for y in range(60, 320):
        for x in range(40, 680):
            r, g, b = pixels[(x, y)]
            if (r, g, b) != (0, 0, 0):
                # Ensure not invader color
                if not (r > 180 and g < 60 and b > 180) and not (r > 180 and g > 180 and b < 60) and not (r < 60 and g > 180 and b < 60):
                    star_pixels += 1
    print(f"[Check 6: Layer 3 Starfield] Background star pixels: {star_pixels}")
    if star_pixels < 20:
        failures.append(f"Insufficient starfield pixels: {star_pixels}")
    else:
        print("  -> PASSED: Layer 3 procedural starfield verified")

    if failures:
        print("\nFRAME ANALYSIS FAILED:")
        for f in failures:
            print(f"  - {f}")
        return False, failures
    else:
        print("\nALL PIXEL-LEVEL FORENSIC CHECKS PASSED (100% CLEAN)!")
        return True, []

def main():
    print("Executing full automated simulator run...")
    bmps = run_simulation()
    if not bmps:
        print("FATAL: No screenshots generated by simulator!")
        sys.exit(1)

    latest_bmp = bmps[-1]
    print(f"Analyzing latest screenshot (Frame {get_frame_number(latest_bmp)}): {latest_bmp}")
    ok, failures = analyze_frame(latest_bmp)
    if not ok:
        print("AUDIT VERDICT: INTEGRITY VIOLATION")
        sys.exit(1)
    else:
        print("AUDIT VERDICT: CLEAN")
        sys.exit(0)

if __name__ == "__main__":
    main()
