#!/usr/bin/env python3
"""
tests/sim_e2e_test.py - Automated End-to-End Test Runner for VC83 Invaders
Controls vc83_sim via TCP automation socket (port 8384) and verifies execution
and screenshot frame capture.
"""

import os
import sys
import time
import socket
import struct
import signal
import subprocess
import glob

PROJECT_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
SIMULATOR_BIN = "vc83_sim"
SD_IMAGE = os.path.join(PROJECT_ROOT, "build", "vc83", "invaders.img")
SCREENSHOT_DIR = os.path.join(PROJECT_ROOT, "build", "vc83", "screenshots")
AUTOMATION_PORT = 8384
HOST = "127.0.0.1"

def log(msg):
    print(f"[sim_e2e_test] {msg}", flush=True)

def verify_bmp(filepath, mode="gameplay", expected_w=848, expected_h=480, min_colors=12, min_active_pixels=15000):
    if not os.path.exists(filepath):
        log(f"ERROR: BMP file does not exist: {filepath}")
        return False
    size = os.path.getsize(filepath)
    expected_size = 54 + (expected_w * expected_h * 3)
    if size != expected_size:
        log(f"ERROR: Unexpected BMP file size: {size} bytes (expected {expected_size})")
        return False

    with open(filepath, "rb") as f:
        header = f.read(54)
        if header[:2] != b"BM":
            log(f"ERROR: Invalid BMP magic: {header[:2]}")
            return False
        width, height = struct.unpack_from("<ii", header, 18)
        bpp = struct.unpack_from("<H", header, 28)[0]
        if width != expected_w or abs(height) != expected_h or bpp != 24:
            log(f"ERROR: Bad BMP format: {width}x{abs(height)} @ {bpp}bpp (expected {expected_w}x{expected_h}@24bpp)")
            return False
        pixel_data = f.read()

    row_stride = expected_w * 3  # 2544 bytes, evenly divisible by 4
    colors = set()
    active_non_black = 0
    margin_non_black = 0
    band_pixels = {"HUD": 0, "Invaders": 0, "Shields": 0, "Tank": 0}
    row2_non_black = 0
    esc_prompt_non_black = 0
    hiscore_residue_non_black = 0
    title_hdr_non_black = 0
    hiscore_table_non_black = 0
    credit_non_black = 0
    level_banner_top_non_black = 0
    tank_x_cols = set()

    # BMP pixel rows are bottom-up: file row 0 corresponds to screen Y = 479
    for y in range(expected_h):
        row_offset = (expected_h - 1 - y) * row_stride
        is_active_y = (40 <= y < 440)
        is_margin_y = (y < 40 or y >= 440)

        for x in range(expected_w):
            idx = row_offset + x * 3
            b = pixel_data[idx]
            g = pixel_data[idx + 1]
            r = pixel_data[idx + 2]
            color = (r, g, b)
            colors.add(color)

            if color != (0, 0, 0):
                if is_margin_y:
                    margin_non_black += 1
                elif 104 <= x < 744 and is_active_y:
                    active_non_black += 1
                    if 40 <= y <= 80:
                        band_pixels["HUD"] += 1
                    elif 100 <= y <= 300:
                        band_pixels["Invaders"] += 1
                    elif 328 <= y <= 390:
                        band_pixels["Shields"] += 1
                    elif 395 <= y <= 425:
                        band_pixels["Tank"] += 1
                        if 408 <= y < 424:
                            tank_x_cols.add(x)

                    # Screen integrity checks
                    if 72 <= y < 88:
                        row2_non_black += 1
                    if 88 <= y < 104 and 280 <= x < 568:
                        title_hdr_non_black += 1
                    if 120 <= y < 312 and 440 <= x < 712:
                        hiscore_table_non_black += 1
                    if 376 <= y < 392 and 244 <= x < 584:
                        esc_prompt_non_black += 1
                    if 152 <= y < 312 and 624 <= x < 712:
                        hiscore_residue_non_black += 1
                    if 424 <= y < 440 and 552 <= x < 696:
                        credit_non_black += 1
                    if 232 <= y < 240 and 360 <= x < 472:
                        level_banner_top_non_black += 1

    # 1. Palette color diversity check
    if len(colors) < min_colors:
        log(f"ERROR: Insufficient color diversity: {len(colors)} unique colors (minimum {min_colors}). "
            f"Likely unbooted OS or blank display.")
        return False

    # 2. Margin check (OS banner detection)
    if margin_non_black > 50:
        log(f"ERROR: Detected {margin_non_black} non-black pixels in display margins (Y<40 or Y>=440). "
            f"Indicates unbooted BASIC prompt.")
        return False

    # 3. Active playfield fill check
    if active_non_black < min_active_pixels:
        log(f"ERROR: Active area has only {active_non_black} non-black pixels (minimum {min_active_pixels})")
        return False

    # 4. Credit counter must never appear on any screen
    if credit_non_black >= 30:
        log(f"ERROR: Unexpected credit counter pixels on Row 24 right: {credit_non_black} px (expected < 30)")
        return False

    tank_centroid_x = 0.0
    curr_seg = []
    for x in sorted(tank_x_cols):
        if not curr_seg or x == curr_seg[-1] + 1:
            curr_seg.append(x)
        else:
            if len(curr_seg) >= 20:
                tank_centroid_x = (curr_seg[0] + curr_seg[-1]) / 2.0
                break
            curr_seg = [x]
    if tank_centroid_x == 0.0 and len(curr_seg) >= 20:
        tank_centroid_x = (curr_seg[0] + curr_seg[-1]) / 2.0

    # 5. Mode-specific integrity and band checks
    if mode == "title":
        if row2_non_black > 200:
            log(f"ERROR: Corrupt ASCII countdown detected on Title Screen Row 2: {row2_non_black} px (expected < 100 starfield pixels)")
            return False
        if title_hdr_non_black < 300:
            log(f"ERROR: Title header '* VC83 INVADERS *' missing: {title_hdr_non_black} px (expected >= 300)")
            return False
        if hiscore_table_non_black < 3000:
            log(f"ERROR: High score table missing: {hiscore_table_non_black} px (expected >= 3000)")
            return False
    elif mode in ("level_intro", "gameplay"):
        if band_pixels["Shields"] < 3000:
            log(f"ERROR: Shields band has only {band_pixels['Shields']} pixels (expected >= 3000 bunker pixels)")
            return False
        if band_pixels["Invaders"] < 5000:
            log(f"ERROR: Invaders band has only {band_pixels['Invaders']} pixels (expected >= 5000 invader pixels)")
            return False
        if band_pixels["Tank"] < 150 or tank_centroid_x == 0.0:
            log(f"ERROR: Tank sprite missing in band ({band_pixels['Tank']} pixels, cx={tank_centroid_x})")
            return False
        if esc_prompt_non_black > 300:
            log(f"ERROR: Title Screen text not cleared during gameplay: Row 21 ('ESC TO EXIT TO BASIC') has {esc_prompt_non_black} px (expected < 100 starfield pixels)")
            return False
        if hiscore_residue_non_black > 400:
            log(f"ERROR: Title Screen high score table residue detected during gameplay: {hiscore_residue_non_black} px (expected < 200 starfield pixels)")
            return False
        if row2_non_black > 200:
            log(f"ERROR: Corrupt Row 2 residue detected during gameplay: {row2_non_black} px (expected < 100 starfield pixels)")
            return False

        if mode == "level_intro":
            if level_banner_top_non_black < 80:
                log(f"ERROR: Centered 'LEVEL 1' banner missing on Row 12 during intro: {level_banner_top_non_black} px (expected >= 80)")
                return False
            if not (416.0 <= tank_centroid_x <= 432.0):
                log(f"ERROR: Tank moved during pre-level intro: centroid X={tank_centroid_x:.1f} (expected centered ~424)")
                return False
        else:
            if level_banner_top_non_black >= 30:
                log(f"ERROR: 'LEVEL 1' banner was not cleared after intro: {level_banner_top_non_black} px (expected < 30)")
                return False
            if tank_centroid_x > 405.0:
                log(f"ERROR: Tank did not move left during active gameplay: centroid X={tank_centroid_x:.1f} (expected <= 405)")
                return False

    log(f"Verified BMP ({mode}) {filepath}: {width}x{abs(height)}, {len(colors)} colors, {active_non_black} active px, "
        f"Shields: {band_pixels['Shields']} px, Invaders: {band_pixels['Invaders']} px, HUD: {band_pixels['HUD']} px, "
        f"Tank: {band_pixels['Tank']} px (cx={tank_centroid_x:.1f}), BannerTop: {level_banner_top_non_black} px, Credit: {credit_non_black} px")
    return True

def trigger_snapshot(screenshot_dir):
    """Triggers screenshot capture via single .snapshot trigger file."""
    trigger_file = os.path.join(screenshot_dir, ".snapshot")
    with open(trigger_file, "w") as f:
        f.write("1\n")

def wait_for_new_screenshot(screenshot_dir, known_files, timeout=5.0):
    start = time.time()
    while time.time() - start < timeout:
        current_files = set(glob.glob(os.path.join(screenshot_dir, "frame_*.bmp")))
        new_files = current_files - known_files
        if new_files:
            latest = sorted(list(new_files))[-1]
            # Wait for file write to complete
            for _ in range(50):
                if os.path.exists(latest) and os.path.getsize(latest) == 54 + (848 * 480 * 3):
                    return latest
                time.sleep(0.02)
        time.sleep(0.05)
    return None

def main():
    if not os.path.exists(SD_IMAGE):
        log(f"ERROR: SD image not found at {SD_IMAGE}. Run 'make vc83' first.")
        sys.exit(1)

    os.makedirs(SCREENSHOT_DIR, exist_ok=True)
    # Clear old screenshots
    for old_bmp in glob.glob(os.path.join(SCREENSHOT_DIR, "*.bmp")):
        os.remove(old_bmp)

    cmd = [
        SIMULATOR_BIN,
        "--sd", SD_IMAGE,
        "--automation", str(AUTOMATION_PORT),
        "--screenshot-dir", SCREENSHOT_DIR,
        "--no-audio"
    ]

    log(f"Spawning simulator: {' '.join(cmd)}")
    sim_proc = subprocess.Popen(
        cmd,
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL
    )

    sock = None
    try:
        # Wait for automation server to become available
        connected = False
        for attempt in range(40):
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
            log("ERROR: Timed out waiting to connect to automation port 8384")
            sys.exit(1)

        log("Connected to simulator automation server.")

        def send_cmd(command):
            log(f"SEND -> {command.strip()}")
            sock.sendall((command.strip() + "\n").encode())
            resp = b""
            while not resp.endswith(b"\n"):
                chunk = sock.recv(256)
                if not chunk:
                    break
                resp += chunk
            log(f"RECV <- {resp.decode().strip()}")
            return resp.decode().strip()

        # 1. Health-check
        resp = send_cmd("ping")
        if resp != "pong":
            log(f"ERROR: Expected pong, got {resp}")
            sys.exit(1)

        # 2. Wait for OS boot and BASIC prompt
        log("Waiting 1.5s for OS and BASIC to initialize...")
        time.sleep(1.5)

        # Clear any stray keystrokes captured when SDL window opens
        log("Clearing prompt with 3 carriage returns...")
        for _ in range(3):
            send_cmd("keypress return")
            time.sleep(0.15)

        # 3. Type EXEC "INVADERS.PRG"
        log("Typing: EXEC \"INVADERS.PRG\"")
        command_str = 'EXEC "INVADERS.PRG"'
        for ch in command_str:
            send_cmd(f"keypress '{ch}'")
            time.sleep(0.12)
        send_cmd("keypress return")

        # 4. Wait for OS loader to stream binary and start game Title Screen
        log("Waiting 3.0s for game loader to execute...")
        time.sleep(3.0)

        # 5. Capture Title Screen snapshot
        log("Capturing Title Screen snapshot...")
        known_files = set(glob.glob(os.path.join(SCREENSHOT_DIR, "frame_*.bmp")))
        trigger_snapshot(SCREENSHOT_DIR)
        title_bmp = wait_for_new_screenshot(SCREENSHOT_DIR, known_files, timeout=5.0)
        if not title_bmp or not verify_bmp(title_bmp, mode="title"):
            log("FATAL: Title Screen snapshot failed or timed out.")
            sys.exit(1)
        log(f"Captured Title Screen: {title_bmp}")

        # 6. Start game (Press SPACE) and verify 1500 ms "LEVEL 1" intro banner & frozen controls
        log("Sending SPACE to start game...")
        send_cmd("keydown space")
        time.sleep(0.12)
        send_cmd("keyup space")

        log("Pressing LEFT during 1.5s pre-level intro (tank must remain centered)...")
        send_cmd("keydown left")
        time.sleep(0.15)
        send_cmd("keyup left")

        log("Capturing Pre-Level 'LEVEL 1' Intro snapshot...")
        known_files = set(glob.glob(os.path.join(SCREENSHOT_DIR, "frame_*.bmp")))
        trigger_snapshot(SCREENSHOT_DIR)
        intro_bmp = wait_for_new_screenshot(SCREENSHOT_DIR, known_files, timeout=5.0)
        if not intro_bmp or not verify_bmp(intro_bmp, mode="level_intro"):
            log("FATAL: Pre-level 'LEVEL 1' intro snapshot failed or timed out.")
            sys.exit(1)
        log(f"Captured Pre-Level Intro Screen: {intro_bmp}")

        # 7. Wait for remaining 1.5s pre-level intro countdown to expire
        log("Waiting 1.6s for 90-frame pre-level intro timer to expire...")
        time.sleep(1.6)

        # 8. Move Player Tank Left and Fire Player Missile in active gameplay
        log("Moving player tank LEFT during active gameplay...")
        send_cmd("keydown left")
        time.sleep(0.35)
        send_cmd("keyup left")

        log("Firing player missile (SPACE)...")
        send_cmd("keydown space")
        time.sleep(0.1)
        send_cmd("keyup space")
        time.sleep(0.3)

        # 9. Let game run for 0.4s for invader animation steps
        time.sleep(0.4)

        # 10. Capture Gameplay snapshot
        log("Capturing Active Gameplay snapshot...")
        known_files = set(glob.glob(os.path.join(SCREENSHOT_DIR, "frame_*.bmp")))
        trigger_snapshot(SCREENSHOT_DIR)
        gameplay_bmp = wait_for_new_screenshot(SCREENSHOT_DIR, known_files, timeout=5.0)
        if not gameplay_bmp or not verify_bmp(gameplay_bmp, mode="gameplay"):
            log("FATAL: Gameplay snapshot verification failed or timed out.")
            sys.exit(1)
        if gameplay_bmp in (title_bmp, intro_bmp):
            log("FATAL: Gameplay snapshot is identical to an earlier snapshot file.")
            sys.exit(1)
        log(f"Captured Gameplay Screen: {gameplay_bmp}")

        # 11. Press ESC to return to Title Screen
        log("Pressing ESC to return to Title Screen...")
        send_cmd("keydown esc")
        time.sleep(0.2)
        send_cmd("keyup esc")
        time.sleep(0.3)

        log("Automation commands completed successfully.")

    finally:
        if sock:
            try:
                sock.close()
            except Exception:
                pass
        if sim_proc:
            log("Terminating simulator process...")
            sim_proc.terminate()
            try:
                sim_proc.wait(timeout=2.0)
            except subprocess.TimeoutExpired:
                sim_proc.kill()
                sim_proc.wait()

    log("=== End-to-End Simulator Automation Test PASSED ===")
    return 0

if __name__ == "__main__":
    sys.exit(main())
