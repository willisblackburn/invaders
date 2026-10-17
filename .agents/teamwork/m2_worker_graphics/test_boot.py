#!/usr/bin/env python3
import subprocess
import socket
import time
import os
import glob

WORK_DIR = "/Users/wboyce/git/invaders/.agents/teamwork/m2_worker_graphics"
SCREENSHOT_DIR = os.path.join(WORK_DIR, "screenshots")
os.makedirs(SCREENSHOT_DIR, exist_ok=True)
for f in glob.glob(os.path.join(SCREENSHOT_DIR, "*.bmp")):
    os.remove(f)

sim_cmd = [
    "/Users/wboyce/git/vc83computer/simulator/build/vc83_sim",
    "--sd", "/Users/wboyce/git/invaders/build/sd.img",
    "--automation", "8384",
    "--screenshot-dir", SCREENSHOT_DIR,
    "--screenshot-interval", "30",
    "--no-audio"
]

print("Launching simulator...")
proc = subprocess.Popen(sim_cmd, stdout=subprocess.PIPE, stderr=subprocess.PIPE)

def send_cmd(s, cmd):
    s.sendall((cmd + "\n").encode("ascii"))
    resp = b""
    while not resp.endswith(b"\n"):
        chunk = s.recv(1024)
        if not chunk:
            break
        resp += chunk
    return resp.decode("ascii").strip()

try:
    time.sleep(1.0)
    s = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
    s.connect(("127.0.0.1", 8384))
    print("Connected to automation server. Ping:", send_cmd(s, "ping"))

    # Wait for OS / BASIC prompt
    time.sleep(1.5)

    cmd_to_type = 'EXEC "D:INVADERS.PRG"'
    print(f"Typing: {cmd_to_type}")
    for char in cmd_to_type:
        res = send_cmd(s, f"keypress '{char}'")
        time.sleep(0.05)
    time.sleep(0.1)
    send_cmd(s, "keypress enter")
    print("Sent enter. Waiting for game execution...")

    # Wait 3 seconds to let game run
    time.sleep(3.0)
    s.close()
finally:
    proc.terminate()
    try:
        proc.wait(timeout=2.0)
    except subprocess.TimeoutExpired:
        proc.kill()

print("Simulator terminated.")
bmps = sorted(glob.glob(os.path.join(SCREENSHOT_DIR, "*.bmp")))
print(f"Captured {len(bmps)} screenshots:")
for b in bmps:
    print(f"  {b} ({os.path.getsize(b)} bytes)")
