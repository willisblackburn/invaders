#!/usr/bin/env python3
"""
tests/test_m5_challenger.py - Empirical Adversarial Verification Harness for Milestone 5
Focus:
1. Title Screen & Attract Mode Rendering:
   - HUD headers, Title "* VC83 INVADERS *"
   - Score Advances Table (UFO, Squid, Crab, Octo)
   - Top 10 High Score Table (WBB 10,000, AAA 9,000, ..., III 1,000)
   - Blinking prompt "PRESS SPACE TO PLAY"
   - Prompts "ESC TO EXIT TO BASIC" and "CREDIT 00"
2. State Transition: Title -> Active Gameplay via SPACE
   - Check whether Layer 0 Title screen text (Rows 4..23) is properly cleared or left as visual artifact
3. State Transition: Active Gameplay -> Title via ESC
   - Check whether pressing ESC during gameplay cleanly returns to Title Screen
4. State Transition: Title -> BASIC via ESC
   - Check whether pressing ESC on Title Screen reloads BASIC via API_EXEC "A:START.PRG"
"""

import os
import sys
import time
import socket
import struct
import subprocess
import glob

PROJECT_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
SIMULATOR_BIN = os.environ.get("VC83_SIM", os.path.abspath(os.path.join(PROJECT_ROOT, "..", "vc83computer", "simulator", "build", "vc83_sim")))
SD_IMAGE = os.path.join(PROJECT_ROOT, "build", "vc83", "invaders.img")
SCREENSHOT_DIR = os.path.join(PROJECT_ROOT, "build", "screenshots_m5_challenger")
AUTOMATION_PORT = 8388
HOST = "127.0.0.1"

class BMPFrame:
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
            self.row_stride = ((self.width * (self.bpp // 8) + 3) // 4) * 4
            self.data = f.read()

    def get_pixel(self, x, y):
        if x < 0 or x >= self.width or y < 0 or y >= self.height:
            return (0, 0, 0)
        # In BMP, row 0 is bottom
        bmp_y = self.height - 1 - y
        idx = bmp_y * self.row_stride + x * 3
        b = self.data[idx]
        g = self.data[idx + 1]
        r = self.data[idx + 2]
        return (r, g, b)

    def is_non_black(self, x, y):
        return self.get_pixel(x, y) != (0, 0, 0)

    def count_active_pixels_in_rect(self, x0, y0, x1, y1):
        count = 0
        for y in range(y0, y1):
            for x in range(x0, x1):
                if self.is_non_black(x, y):
                    count += 1
        return count

def send_cmd(sock, cmd):
    sock.sendall((cmd.strip() + "\n").encode("ascii"))
    resp = b""
    while not resp.endswith(b"\n"):
        chunk = sock.recv(1024)
        if not chunk:
            break
        resp += chunk
    return resp.decode("ascii").strip()

def wait_for_new_frame(sock, screenshot_dir, known_files, timeout=6.0):
    start = time.time()
    trigger_file = os.path.join(screenshot_dir, ".snapshot")
    with open(trigger_file, "w") as f:
        f.write("1\n")

    while time.time() - start < timeout:
        current_files = set(glob.glob(os.path.join(screenshot_dir, "frame_*.bmp")))
        new_files = current_files - known_files
        if new_files:
            latest = sorted(list(new_files))[-1]
            for _ in range(50):
                if os.path.exists(latest) and os.path.getsize(latest) >= 54 + (720 * 480 * 3):
                    return latest
                time.sleep(0.02)
        time.sleep(0.05)
    return None

def run_m5_adversarial_suite():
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
        "--no-audio"
    ]

    print(f"[M5_CHALLENGER] Spawning simulator: {' '.join(cmd)}")
    proc = subprocess.Popen(cmd, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    sock = None

    results = {
        "title_screen_rendered": False,
        "score_table_verified": False,
        "blinking_prompt_verified": False,
        "gameplay_started": False,
        "title_screen_cleared_properly": False,
        "esc_gameplay_to_title": False,
        "esc_title_to_basic": False,
        "observations": []
    }

    try:
        # 1. Connect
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
            raise RuntimeError("Failed to connect to simulator automation port 8388")

        print("[M5_CHALLENGER] Connected to simulator. Testing ping...")
        resp = send_cmd(sock, "ping")
        assert resp == "pong", f"Expected pong, got {resp}"

        # 2. Boot OS & Launch Game
        print("[M5_CHALLENGER] Waiting 1.5s for OS boot...")
        time.sleep(1.5)
        print("[M5_CHALLENGER] Clearing prompt with 3 carriage returns...")
        for _ in range(3):
            send_cmd(sock, "keypress return")
            time.sleep(0.15)
        print("[M5_CHALLENGER] Sending EXEC \"INVADERS.PRG\"...")
        for ch in 'EXEC "INVADERS.PRG"':
            send_cmd(sock, f"keypress '{ch}'")
            time.sleep(0.12)
        send_cmd(sock, "keypress return")

        print("[M5_CHALLENGER] Waiting 3.5s for game loader to initialize Title Screen...")
        time.sleep(3.5)

        known_files = set(glob.glob(os.path.join(SCREENSHOT_DIR, "frame_*.bmp")))

        # 3. Capture Title Screen Frame 1
        frame1_path = wait_for_new_frame(sock, SCREENSHOT_DIR, known_files)
        assert frame1_path, "Failed to capture initial Title Screen frame"
        known_files.add(frame1_path)
        frame1 = BMPFrame(frame1_path)
        print(f"[M5_CHALLENGER] Captured Title Screen Frame 1: {frame1_path}")

        # Check Active Area Coordinates:
        # Logical width 320, height 200 -> Centered active display X=40..680, Y=40..440
        # Title header "* VC83 INVADERS *" at Row 3 (Col 11..28):
        # Y = 40 + (3 * 8 * 2) = 88 to 40 + (4 * 8 * 2) = 104
        # X = 40 + (11 * 8 * 2) = 216 to 40 + (29 * 8 * 2) = 504
        title_header_px = frame1.count_active_pixels_in_rect(216, 88, 504, 104)
        print(f"[M5_CHALLENGER] Title header '* VC83 INVADERS *' active pixels: {title_header_px}")
        assert title_header_px > 300, f"Title header pixels {title_header_px} <= 300"
        results["title_screen_rendered"] = True

        # Check Score Advances Table (Cols 2..17, Rows 5..10):
        # X = 40 + (2 * 16) = 72 to 40 + (18 * 16) = 328
        # Y = 40 + (5 * 16) = 120 to 40 + (11 * 16) = 216
        score_adv_px = frame1.count_active_pixels_in_rect(72, 120, 328, 216)
        print(f"[M5_CHALLENGER] Score advances table active pixels: {score_adv_px}")
        assert score_adv_px > 1000, f"Score advances pixels {score_adv_px} <= 1000"

        # Check Top 10 High Score Table (Cols 21..37, Rows 5..16):
        # X = 40 + (21 * 16) = 376 to 40 + (38 * 16) = 648
        # Y = 40 + (5 * 16) = 120 to 40 + (17 * 16) = 312
        hiscore_table_px = frame1.count_active_pixels_in_rect(376, 120, 648, 312)
        print(f"[M5_CHALLENGER] High score table area active pixels: {hiscore_table_px}")
        assert hiscore_table_px > 3000, f"High score table pixels {hiscore_table_px} <= 3000"
        results["score_table_verified"] = True

        # Check Row 19 "PRESS SPACE TO PLAY" (Cols 10..29):
        # X = 40 + (10 * 16) = 200 to 40 + (29 * 16) = 504
        # Y = 40 + (19 * 16) = 344 to 40 + (20 * 16) = 360
        prompt_px1 = frame1.count_active_pixels_in_rect(200, 344, 504, 360)
        print(f"[M5_CHALLENGER] Prompt 'PRESS SPACE TO PLAY' in Frame 1: {prompt_px1} pixels")

        # Wait ~0.6s (~36 frames at 60Hz) to check blinking toggle
        print("[M5_CHALLENGER] Waiting 0.6s to observe prompt blink toggle...")
        time.sleep(0.6)
        frame2_path = wait_for_new_frame(sock, SCREENSHOT_DIR, known_files)
        assert frame2_path, "Failed to capture Title Screen Frame 2"
        known_files.add(frame2_path)
        frame2 = BMPFrame(frame2_path)
        prompt_px2 = frame2.count_active_pixels_in_rect(200, 344, 504, 360)
        print(f"[M5_CHALLENGER] Prompt 'PRESS SPACE TO PLAY' in Frame 2: {prompt_px2} pixels")

        if (prompt_px1 > 1000 and prompt_px2 < 500) or (prompt_px1 < 500 and prompt_px2 > 1000) or abs(prompt_px1 - prompt_px2) > 1000:
            print("[M5_CHALLENGER] Blinking prompt verified! Pixels toggled between visible and blank.")
            results["blinking_prompt_verified"] = True
        else:
            print("[M5_CHALLENGER] Warning: Prompt did not toggle as expected. Capturing a 3rd frame...")
            time.sleep(0.6)
            frame3_path = wait_for_new_frame(sock, SCREENSHOT_DIR, known_files)
            if frame3_path:
                known_files.add(frame3_path)
                frame3 = BMPFrame(frame3_path)
                prompt_px3 = frame3.count_active_pixels_in_rect(200, 344, 504, 360)
                print(f"[M5_CHALLENGER] Prompt 'PRESS SPACE TO PLAY' in Frame 3: {prompt_px3} pixels")
                if abs(prompt_px3 - prompt_px2) > 1000 or abs(prompt_px3 - prompt_px1) > 1000:
                    results["blinking_prompt_verified"] = True

        # 4. Press SPACE to transition to Gameplay
        print("[M5_CHALLENGER] Sending SPACE keydown/keyup to enter active gameplay...")
        send_cmd(sock, "keydown space")
        time.sleep(0.2)
        send_cmd(sock, "keyup space")
        time.sleep(1.0)

        gameplay_frame_path = wait_for_new_frame(sock, SCREENSHOT_DIR, known_files)
        assert gameplay_frame_path, "Failed to capture active Gameplay frame"
        known_files.add(gameplay_frame_path)
        gp_frame = BMPFrame(gameplay_frame_path)
        print(f"[M5_CHALLENGER] Captured Gameplay frame: {gameplay_frame_path}")

        # Check if gameplay started (invaders on screen at Y=100..300, shields at Y=328..390)
        invaders_px = gp_frame.count_active_pixels_in_rect(40, 100, 680, 300)
        shields_px = gp_frame.count_active_pixels_in_rect(40, 328, 680, 390)
        print(f"[M5_CHALLENGER] Gameplay active pixels - Invaders: {invaders_px}, Shields: {shields_px}")
        if invaders_px > 5000 and shields_px > 3000:
            results["gameplay_started"] = True

        # 5. EMPIRICAL CRITICAL CHECK: Did clear_l0_rows properly erase Layer 0 Title Screen text?
        # Check Title header "* VC83 INVADERS *" (Row 3, X=216..504, Y=88..104)
        # Check ESC prompt "ESC TO EXIT TO BASIC" (Row 21, X=180..520, Y=376..392)
        # Check High Score right margin outside invader playfield (Cols 30..37, X=520..648, Y=152..312)
        gp_header_px = gp_frame.count_active_pixels_in_rect(216, 88, 504, 104)
        gp_esc_px = gp_frame.count_active_pixels_in_rect(180, 376, 520, 392)
        gp_hiscore_right_px = gp_frame.count_active_pixels_in_rect(520, 152, 648, 312)
        print(f"[M5_CHALLENGER] *** RESIDUE CHECK DURING ACTIVE GAMEPLAY ***")
        print(f"  Row 3 ('* VC83 INVADERS *') pixel count: {gp_header_px} (expected <= 50 starfield px)")
        print(f"  Row 21 ('ESC TO EXIT TO BASIC') pixel count: {gp_esc_px} (expected <= 100 starfield px)")
        print(f"  Rows 7..16 (Top 10 High Score Table Right Margin) pixel count: {gp_hiscore_right_px} (expected <= 100 starfield px)")

        if gp_header_px > 100 or gp_esc_px > 200 or gp_hiscore_right_px > 200:
            print(f"[M5_CHALLENGER] BUG CONFIRMED: Title screen text was NOT cleared upon game start!")
            print(f"  gp_header_px = {gp_header_px} (expected <= 100)")
            print(f"  gp_esc_px = {gp_esc_px} (expected <= 200)")
            print(f"  gp_hiscore_right_px = {gp_hiscore_right_px} (expected <= 200)")
            results["title_screen_cleared_properly"] = False
            results["observations"].append(
                f"FAILURE: clear_l0_rows in src/title.s failed to clear Title Screen text: "
                f"header px = {gp_header_px}, esc prompt px = {gp_esc_px}, hiscore right px = {gp_hiscore_right_px}"
            )
        else:
            print("[M5_CHALLENGER] Title screen text verified completely cleared on Layer 0!")
            results["title_screen_cleared_properly"] = True

        # 6. Test ESC during gameplay -> should return to Title Screen
        print("[M5_CHALLENGER] Sending ESC keydown/keyup during active gameplay...")
        send_cmd(sock, "keydown esc")
        time.sleep(0.2)
        send_cmd(sock, "keyup esc")
        time.sleep(1.0)
        title_returned_path = wait_for_new_frame(sock, SCREENSHOT_DIR, known_files)
        if title_returned_path:
            known_files.add(title_returned_path)
            t_frame = BMPFrame(title_returned_path)
            # Verify Title header "* VC83 INVADERS *" is present
            ret_hdr_px = t_frame.count_active_pixels_in_rect(216, 88, 504, 104)
            print(f"[M5_CHALLENGER] Title header active pixels after ESC from game: {ret_hdr_px}")
            if ret_hdr_px > 300:
                results["esc_gameplay_to_title"] = True
                print("[M5_CHALLENGER] Cleanly returned to Title Screen via ESC during gameplay!")

        # 7. Test ESC on Title Screen -> should reload BASIC via API_EXEC
        print("[M5_CHALLENGER] Sending ESC keydown/keyup on Title Screen to reload BASIC...")
        send_cmd(sock, "keydown esc")
        time.sleep(0.2)
        send_cmd(sock, "keyup esc")
        time.sleep(2.0)
        basic_frame_path = wait_for_new_frame(sock, SCREENSHOT_DIR, known_files)
        if basic_frame_path:
            known_files.add(basic_frame_path)
            b_frame = BMPFrame(basic_frame_path)
            # Check for OS banner / BASIC prompt in margins or top
            # On 720x480 screen, BASIC uses full 80x30 / standard text mode, so margin Y<40 has pixels
            margin_px = b_frame.count_active_pixels_in_rect(0, 0, 720, 40)
            print(f"[M5_CHALLENGER] Top margin (Y<40) active pixels after ESC on Title: {margin_px}")
            if margin_px > 100:
                results["esc_title_to_basic"] = True
                print("[M5_CHALLENGER] Cleanly reloaded BASIC via API_EXEC upon pressing ESC on Title Screen!")

    finally:
        if sock:
            sock.close()
        proc.terminate()
        try:
            proc.wait(timeout=2.0)
        except subprocess.TimeoutExpired:
            proc.kill()

    print("\n============================================================")
    print("M5 EMPIRICAL CHALLENGER VERDICT")
    print("============================================================")
    for k, v in results.items():
        if k != "observations":
            print(f"  {k}: {'PASS' if v else 'FAIL'}")
    if results["observations"]:
        print("Findings:")
        for obs in results["observations"]:
            print(f"  - {obs}")

    return results

if __name__ == "__main__":
    res = run_m5_adversarial_suite()
    failed = [k for k, v in res.items() if k != "observations" and not v]
    if failed:
        print(f"FATAL: Failed checks: {', '.join(failed)}")
        sys.exit(2)
    sys.exit(0)
