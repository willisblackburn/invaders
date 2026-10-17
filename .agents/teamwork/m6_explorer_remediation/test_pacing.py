#!/usr/bin/env python3
import os
import sys
import time
import socket
import subprocess
import glob

SIMULATOR_BIN = "/Users/wboyce/git/vc83computer/simulator/build/vc83_sim"
SD_IMAGE = "/Users/wboyce/git/invaders/build/sd.img"
SCREENSHOT_DIR = "/Users/wboyce/git/invaders/.agents/teamwork/m6_explorer_remediation/screenshots"
AUTOMATION_PORT = 8386
HOST = "127.0.0.1"

for f in glob.glob(f"{SCREENSHOT_DIR}/*"):
    os.remove(f)

cmd = [
    SIMULATOR_BIN,
    "--sd", SD_IMAGE,
    "--automation", str(AUTOMATION_PORT),
    "--screenshot-dir", SCREENSHOT_DIR,
    "--no-audio"
]

sim_proc = subprocess.Popen(cmd, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
sock = None

def trigger_one_snapshot(screenshot_dir):
    # Use .snapshot file ONLY (no SIGUSR1)
    with open(os.path.join(screenshot_dir, ".snapshot"), "w") as f:
        f.write("1\n")

def wait_for_new_bmp(screenshot_dir, prev_files, timeout=4.0):
    start = time.time()
    while time.time() - start < timeout:
        current = set(glob.glob(f"{screenshot_dir}/frame_*.bmp"))
        new_files = current - prev_files
        if new_files:
            return sorted(list(new_files))[-1]
        time.sleep(0.05)
    return None

try:
    for _ in range(40):
        try:
            sock = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
            sock.settimeout(2.0)
            sock.connect((HOST, AUTOMATION_PORT))
            break
        except (ConnectionRefusedError, socket.timeout):
            time.sleep(0.1)

    def send_cmd(c):
        sock.sendall((c.strip() + "\n").encode())
        resp = b""
        while not resp.endswith(b"\n"):
            chunk = sock.recv(256)
            if not chunk: break
            resp += chunk
        return resp.decode().strip()

    print("Ping:", send_cmd("ping"))
    time.sleep(2.0)

    # Type command with 0.12s delay
    cmd_str = 'EXEC "D:INVADERS.PRG"'
    print(f"Typing: {cmd_str}")
    for ch in cmd_str:
        send_cmd(f"keypress '{ch}'")
        time.sleep(0.12)
    send_cmd("keypress return")

    print("Waiting 3.0s for game loader to execute...")
    time.sleep(3.0)

    known_files = set(glob.glob(f"{SCREENSHOT_DIR}/frame_*.bmp"))
    trigger_one_snapshot(SCREENSHOT_DIR)
    title_bmp = wait_for_new_bmp(SCREENSHOT_DIR, known_files, timeout=4.0)
    print(f"Title screen snapshot: {title_bmp}")

    # Press SPACE to start game
    print("Sending SPACE...")
    send_cmd("keypress space")
    time.sleep(0.5)

    # Move LEFT and RIGHT
    print("Moving tank...")
    send_cmd("keydown left")
    time.sleep(0.2)
    send_cmd("keyup left")

    send_cmd("keydown right")
    time.sleep(0.2)
    send_cmd("keyup right")

    # Fire SPACE
    print("Firing missile...")
    send_cmd("keypress space")
    time.sleep(0.5)

    # Wait for gameplay frame
    time.sleep(0.5)

    known_files = set(glob.glob(f"{SCREENSHOT_DIR}/frame_*.bmp"))
    trigger_one_snapshot(SCREENSHOT_DIR)
    gameplay_bmp = wait_for_new_bmp(SCREENSHOT_DIR, known_files, timeout=4.0)
    print(f"Gameplay snapshot: {gameplay_bmp}")

finally:
    if sock: sock.close()
    if sim_proc:
        sim_proc.terminate()
        try: sim_proc.wait(timeout=2.0)
        except subprocess.TimeoutExpired:
            sim_proc.kill()
            sim_proc.wait()
