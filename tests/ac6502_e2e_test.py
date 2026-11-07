#!/usr/bin/env python3
"""
tests/ac6502_e2e_test.py - Automated End-to-End Test Runner for AC6502 Space Invaders
Launches the AC6502 emulator (6502-EMULATOR) in headless mode with PICOVDP and
Invaders.crt, drives execution via the JSON-RPC debug server, and verifies:
  1. Boot into Title Screen (game_state == 0), PICOVDP Full mode (320x240),
     Layer 0 starfield, Layer 1 HUD & Title text, and 12-bit RGB palette.
  2. Start Gameplay via Joystick 1 Fire (game_state == 1).
  3. 61 Hardware Sprites (16x16 4bpp) active in VRAM ($2000): Player Tank,
     UFO, Missiles, and all 55 Invaders.
  4. 24 Dynamic Bunker Shield 4bpp tiles populated in Layer 1 VRAM ($9000..$92FF).
  5. Player Tank movement, Player Missile firing, and Invader formation marching.
  6. Captures Title and Gameplay PNG screenshots in build/screenshots/.
"""

import base64
import json
import os
import subprocess
import sys
import time
import urllib.request
import urllib.error

PROJECT_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
EMULATOR_BIN = os.environ.get("AC6502_EMU", os.path.abspath(os.path.join(PROJECT_ROOT, "..", "6502-EMULATOR", "bin", "6502")))
CART_PATH = os.path.join(PROJECT_ROOT, "build", "ac6502", "Invaders.crt")
SCREENSHOT_DIR = os.path.join(PROJECT_ROOT, "build", "ac6502", "screenshots")
DEBUG_PORT = 6598
HOST = "127.0.0.1"


def log(msg):
    print(f"[ac6502_e2e_test] {msg}", flush=True)


class RpcClient:
    def __init__(self, host, port):
        self.url = f"http://{host}:{port}/rpc"
        self.next_id = 1
        # Verify server is reachable
        self.call("session.info")

    def call(self, method, params=None):
        req_id = self.next_id
        self.next_id += 1
        payload = {"jsonrpc": "2.0", "id": req_id, "method": method}
        if params is not None:
            payload["params"] = params
        req = urllib.request.Request(
            self.url,
            data=json.dumps(payload).encode("utf-8"),
            headers={"Content-Type": "application/json"},
            method="POST",
        )
        with urllib.request.urlopen(req, timeout=10.0) as f:
            resp = json.loads(f.read().decode("utf-8"))
        if "error" in resp:
            raise RuntimeError(f"RPC error in {method}: {resp['error']}")
        return resp["result"]

    def read_mem(self, space, address, length):
        res = self.call("mem.read", {"space": space, "address": address, "length": length})
        return base64.b64decode(res["data"])

    def save_png(self, filepath):
        res = self.call("screen.png")
        png_bytes = base64.b64decode(res["data"])
        os.makedirs(os.path.dirname(filepath), exist_ok=True)
        with open(filepath, "wb") as f:
            f.write(png_bytes)
        return len(png_bytes)

    def close(self):
        pass


def main():
    if not os.path.exists(EMULATOR_BIN):
        log(f"ERROR: AC6502 emulator not found at {EMULATOR_BIN}")
        return 1

    if not os.path.exists(CART_PATH):
        log(f"ERROR: Cartridge image not found at {CART_PATH}. Run 'make ac6502' first.")
        return 1

    cart_size = os.path.getsize(CART_PATH)
    if cart_size != 32768:
        log(f"ERROR: Expected 32768-byte cartridge image, got {cart_size} bytes")
        return 1

    cmd = [
        EMULATOR_BIN,
        "run",
        "--headless",
        "--console", "video",
        "--vdp", "picovdp",
        "--cart", os.path.abspath(CART_PATH),
        "--debug",
        "--debug-port", str(DEBUG_PORT),
        "--pause",
        "--quiet",
    ]

    log(f"Spawning AC6502 emulator: {' '.join(cmd)}")
    proc = subprocess.Popen(cmd, stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    rpc = None

    try:
        for _ in range(50):
            try:
                rpc = RpcClient(HOST, DEBUG_PORT)
                break
            except (urllib.error.URLError, ConnectionRefusedError, OSError):
                time.sleep(0.1)

        if rpc is None:
            log("ERROR: Timed out connecting to 6502-EMULATOR debug port")
            return 1

        info = rpc.call("session.info")
        log(f"Connected to {info.get('host')} v{info.get('version')} (vdp={info.get('vdp')}, cart={info.get('cartridge')})")
        assert info.get("vdp") == "picovdp", f"Expected picovdp, got {info.get('vdp')}"
        assert info.get("cartridge") is True, "Cartridge not mounted"

        # 1. Run 600,000 cycles (0.6s @ 1 MHz) to complete boot and reach Title Screen loop
        log("Running 600,000 cycles to boot cartridge into Title Screen...")
        rpc.call("exec.runCycles", {"cycles": 600_000})

        vinfo = rpc.call("video.info")
        vregs = rpc.call("video.registers")["registers"]
        log(f"PICOVDP mode={vinfo['mode']}, displayEnabled={vinfo['displayEnabled']}, paletteBase=${vinfo['paletteBase']:04X}")

        assert vinfo["mode"]["vmode"] == 4, f"Expected Full mode (4), got {vinfo['mode']}"
        assert vinfo["mode"]["geometry"] == "full", f"Expected full geometry, got {vinfo['mode']}"
        assert vinfo["displayEnabled"] is True, "Expected display enabled"
        assert vinfo["paletteBase"] == 0xFC00, f"Expected paletteBase $FC00, got ${vinfo['paletteBase']:04X}"
        assert (vregs[1] & 0x42) == 0x42, f"Expected MODE1=$42 (DISP+16x16 sprites), got ${vregs[1]:02X}"
        assert vregs[0x15] == 0x3E, f"Expected L0CTRL=$3E, got ${vregs[0x15]:02X}"
        assert vregs[0x1D] == 0x12, f"Expected L1CTRL=$12, got ${vregs[0x1D]:02X}"
        assert vregs[0x23] == 0x21, f"Expected SPRCTRL=$21 (4bpp enabled), got ${vregs[0x23]:02X}"
        assert vregs[0x24] == 32, f"Expected SPRLIMIT=32, got {vregs[0x24]}"

        # Verify game_state == 0 (Title Screen)
        zp_data = rpc.read_mem("cpu", 0x0080, 0x30)
        game_state = zp_data[0x8C - 0x80]
        assert game_state == 0, f"Expected game_state=0 on Title Screen, got {game_state}"

        # Verify Layer 1 Name Table ($1000..$14AF) contains expected Title strings
        l1_name = rpc.read_mem("vram", 0x1000, 1200)
        for expected_str in [
            b"SCORE<1>",
            b"HI-SCORE",
            b"* SPACE INVADERS *",
            b"*SCORE ADVANCES*",
            b"PRESS SPACE TO PLAY",
            b"CREDIT 00",
        ]:
            assert expected_str in l1_name, f"Missing {expected_str!r} in Layer 1 Name Table"
        log("Verified Title Screen strings in PICOVDP Layer 1 Name Table ($1000).")

        title_png = os.path.join(SCREENSHOT_DIR, "ac6502_title.png")
        png_len = rpc.save_png(title_png)
        log(f"Saved Title Screen PNG: {title_png} ({png_len} bytes)")

        # 2. Press Keyboard SPACE briefly to start gameplay
        log("Pressing Keyboard SPACE to start gameplay...")
        rpc.call("input.key", {"code": "Space", "down": True})
        rpc.call("exec.runCycles", {"cycles": 40_000})
        rpc.call("input.key", {"code": "Space", "down": False})
        rpc.call("exec.runCycles", {"cycles": 200_000})

        zp_data = rpc.read_mem("cpu", 0x0080, 0x40)
        game_state = zp_data[0x8C - 0x80]
        alive_cnt = zp_data[0xA4 - 0x80]
        player_x = zp_data[0x97 - 0x80] | (zp_data[0x98 - 0x80] << 8)
        log(f"Gameplay state: game_state={game_state}, invaders_alive_cnt={alive_cnt}, player_x={player_x}")
        assert game_state == 1, f"Expected game_state=1 (Gameplay), got {game_state}"
        assert alive_cnt == 55, f"Expected 55 living invaders, got {alive_cnt}"

        vregs = rpc.call("video.registers")["registers"]
        assert vregs[0x22] == 61, f"Expected SPRCOUNT=61 during gameplay, got {vregs[0x22]}"

        # 3. Verify Hardware Sprite Attribute Table ($2000..$20F3)
        sat = rpc.read_mem("vram", 0x2000, 61 * 4)
        tank_y, tank_x, tank_pat, tank_attr = sat[0], sat[1], sat[2], sat[3]
        log(f"Tank Sprite Slot 0: X={tank_x | ((tank_attr & 0x80) << 1)}, Y={tank_y}, Pat={tank_pat}, Attr=${tank_attr:02X}")
        assert tank_y == 184 + 16, f"Expected Tank Y=200, got {tank_y}"
        assert tank_pat == 36, f"Expected Tank pattern 36, got {tank_pat}"
        assert (tank_attr & 0x0F) == 3, f"Expected Tank sub-palette 3, got {tank_attr & 0x0F}"

        invader_positions_before = []
        for idx in range(55):
            off = (6 + idx) * 4
            sy, sx, spat, sattr = sat[off], sat[off + 1], sat[off + 2], sat[off + 3]
            full_x = sx | ((sattr & 0x80) << 1)
            invader_positions_before.append((full_x, sy, spat))
            assert 40 <= sy <= 140, f"Invader {idx} Y out of range: {sy}"
            assert spat in (0, 4, 8, 12, 16, 20), f"Invader {idx} unexpected pattern: {spat}"
            assert (sattr & 0x0F) == 2, f"Invader {idx} unexpected sub-palette: {sattr & 0x0F}"
        log("Verified all 55 Invader 16x16 hardware sprites in PICOVDP SAT ($2018..$20F3).")

        # 4. Verify 24 Dynamic Bunker Shield 4bpp Tiles in Layer 1 Pattern Table ($9000..$92FF)
        shield_tiles = rpc.read_mem("vram", 0x9000, 24 * 32)
        non_zero_shield_bytes = sum(1 for b in shield_tiles if b != 0)
        log(f"Shield 4bpp tiles ($9000..$92FF): {non_zero_shield_bytes}/768 non-zero bytes")
        assert non_zero_shield_bytes >= 400, f"Expected >= 400 non-zero shield pattern bytes, got {non_zero_shield_bytes}"

        # 5. Hold Keyboard ArrowRight (single keydown, no repeat events) + tap Space to fire
        log("Holding Keyboard ArrowRight + pressing Space to fire...")
        rpc.call("input.key", {"code": "ArrowRight", "down": True})
        rpc.call("input.key", {"code": "Space", "down": True})
        rpc.call("exec.runCycles", {"cycles": 50_000})
        rpc.call("input.key", {"code": "Space", "down": False})
        rpc.call("exec.runCycles", {"cycles": 350_000})
        rpc.call("input.key", {"code": "ArrowRight", "down": False})
        rpc.call("exec.runCycles", {"cycles": 400_000})

        zp_after = rpc.read_mem("cpu", 0x0080, 0x40)
        player_x_after = zp_after[0x97 - 0x80] | (zp_after[0x98 - 0x80] << 8)
        sat_after = rpc.read_mem("vram", 0x2000, 61 * 4)
        invader_positions_after = [
            (sat_after[(6 + i) * 4 + 1] | ((sat_after[(6 + i) * 4 + 3] & 0x80) << 1), sat_after[(6 + i) * 4])
            for i in range(55)
        ]

        log(f"Tank X moved via held ArrowRight: {player_x} -> {player_x_after} (+{player_x_after - player_x}px)")
        assert player_x_after - player_x >= 36, f"Expected continuous movement >= 36px from held ArrowRight, got +{player_x_after - player_x}px"

        moved_invaders = sum(
            1 for i in range(55)
            if invader_positions_after[i][0] != invader_positions_before[i][0]
            or invader_positions_after[i][1] != invader_positions_before[i][1]
        )
        log(f"Invaders stepped during gameplay: {moved_invaders}/55 sprites updated position")
        assert moved_invaders > 0, "Expected invaders to step during 800,000 cycles"

        gameplay_png = os.path.join(SCREENSHOT_DIR, "ac6502_gameplay.png")
        png_len = rpc.save_png(gameplay_png)
        log(f"Saved Gameplay Screen PNG: {gameplay_png} ({png_len} bytes)")

        rpc.call("session.shutdown")
        log("=== AC6502 End-to-End Cartridge & PICOVDP Hardware Sprite Test PASSED ===")
        return 0

    finally:
        if rpc is not None:
            rpc.close()
        if proc.poll() is None:
            proc.terminate()
            try:
                proc.wait(timeout=2.0)
            except subprocess.TimeoutExpired:
                proc.kill()
                proc.wait()


if __name__ == "__main__":
    sys.exit(main())
