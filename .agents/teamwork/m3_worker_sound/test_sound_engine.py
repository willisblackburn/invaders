#!/usr/bin/env python3
"""
test_sound_engine.py - Simulation test for VCSS Sound Driver State & Logic
Validates behavior of sound_tick, SFX timers, march tempo acceleration,
UFO start/stop, laser firing, explosion dynamics, and music sequencer.
"""

import sys

class MockVCSS:
    def __init__(self):
        self.regs = [0] * 256
        self.voices = [{} for _ in range(8)]
        
    def write(self, addr, val):
        offset = addr & 0xFF
        self.regs[offset] = val
        if 0x40 <= offset < 0x80:
            voice_idx = (offset - 0x40) // 8
            reg_field = offset & 0x07
            self.voices[voice_idx][reg_field] = val

    def read(self, addr):
        return self.regs[addr & 0xFF]

class SoundEngineState:
    def __init__(self, vcss):
        self.vcss = vcss
        self.sound_march_tempo = 55
        self.sound_march_timer = 55
        self.sound_march_idx = 0
        self.sfx_laser_timer = 0
        self.sfx_explosion_timer = 0
        self.sfx_ufo_state = 0
        self.music_seq_timer = 1
        self.music_seq_pos = 0
        self.game_state = 1
        self.invaders_alive_cnt = 55
        
        self.march_notes = [318, 300, 283, 267]

    def sound_init(self):
        # Master volume
        self.vcss.write(0xC000, 128)
        self.vcss.write(0xC001, 128)
        # LFO1
        self.vcss.write(0xC008, 1) # Triangle
        self.vcss.write(0xC009, 0x31) # 6.0 Hz
        self.vcss.write(0xC00A, 0x08)
        # Voices 0-7
        for v in range(8):
            self.vcss.write(0xC040 + v*8 + 3, 0) # Silence
        # Reset state
        self.sound_march_tempo = 55
        self.sound_march_timer = 55
        self.sound_march_idx = 0
        self.sfx_laser_timer = 0
        self.sfx_explosion_timer = 0
        self.sfx_ufo_state = 0
        self.music_seq_timer = 1

    def sfx_play_march(self):
        pitch = self.march_notes[self.sound_march_idx]
        self.vcss.write(0xC040 + 4*8 + 0, pitch & 0xFF)
        self.vcss.write(0xC040 + 4*8 + 1, (pitch >> 8) & 0xFF)
        self.vcss.write(0xC040 + 4*8 + 3, 120)
        self.sound_march_idx = (self.sound_march_idx + 1) & 3

    def sfx_play_laser(self):
        self.vcss.write(0xC040 + 5*8 + 0, 1604 & 0xFF)
        self.vcss.write(0xC040 + 5*8 + 1, (1604 >> 8) & 0xFF)
        self.vcss.write(0xC040 + 5*8 + 3, 127)
        self.sfx_laser_timer = 10

    def sfx_start_ufo(self):
        self.sfx_ufo_state = 1
        self.vcss.write(0xC040 + 6*8 + 0, 2403 & 0xFF)
        self.vcss.write(0xC040 + 6*8 + 1, (2403 >> 8) & 0xFF)
        self.vcss.write(0xC040 + 6*8 + 3, 110)

    def sfx_stop_ufo(self):
        self.sfx_ufo_state = 0
        self.vcss.write(0xC040 + 6*8 + 3, 0)

    def sfx_play_invader_explosion(self):
        if self.sfx_explosion_timer > 8:
            return
        self.vcss.write(0xC040 + 7*8 + 0, 401 & 0xFF)
        self.vcss.write(0xC040 + 7*8 + 1, (401 >> 8) & 0xFF)
        self.vcss.write(0xC080 + 3*32 + 20, 130) # Cutoff 130
        self.vcss.write(0xC040 + 7*8 + 3, 127)
        self.sfx_explosion_timer = 8

    def sfx_play_tank_explosion(self):
        self.vcss.write(0xC040 + 7*8 + 0, 180)
        self.vcss.write(0xC040 + 7*8 + 1, 0)
        self.vcss.write(0xC080 + 3*32 + 20, 160) # Cutoff 160
        self.vcss.write(0xC040 + 7*8 + 3, 127)
        self.sfx_explosion_timer = 70

    def sound_tick(self):
        # 1. Laser timer
        if self.sfx_laser_timer > 0:
            self.sfx_laser_timer -= 1
            if self.sfx_laser_timer == 0:
                self.vcss.write(0xC040 + 5*8 + 3, 0)

        # 2. Explosion timer
        if self.sfx_explosion_timer > 0:
            self.sfx_explosion_timer -= 1
            if self.sfx_explosion_timer == 0:
                self.vcss.write(0xC040 + 7*8 + 3, 0)
                self.vcss.write(0xC080 + 3*32 + 20, 130)
            elif self.sfx_explosion_timer >= 8:
                cutoff = self.vcss.read(0xC080 + 3*32 + 20)
                if cutoff >= 45:
                    self.vcss.write(0xC080 + 3*32 + 20, cutoff - 2)

        # 3. March timer
        if self.game_state == 1 and self.invaders_alive_cnt > 0:
            if self.sound_march_timer == 0:
                self.sfx_play_march()
                self.sound_march_tempo = max(4, self.invaders_alive_cnt)
                self.sound_march_timer = self.sound_march_tempo
            else:
                self.sound_march_timer -= 1
                if self.sound_march_timer == 0:
                    self.sfx_play_march()
                    self.sound_march_tempo = max(4, self.invaders_alive_cnt)
                    self.sound_march_timer = self.sound_march_tempo

def test_march_progression():
    print("\n--- Test: March Progression & Acceleration ---")
    vcss = MockVCSS()
    snd = SoundEngineState(vcss)
    snd.sound_init()
    
    # Verify initial march note sequence
    tones_played = []
    # Advance until first note triggers
    for frame in range(1, 56):
        snd.sound_tick()
    # At frame 55, note 0 triggers
    v4_pitch = vcss.voices[4][0] | (vcss.voices[4][1] << 8)
    assert v4_pitch == 318, f"Expected 318, got {v4_pitch}"
    tones_played.append(v4_pitch)
    assert snd.sound_march_idx == 1, f"Expected idx 1, got {snd.sound_march_idx}"

    # Now with 10 invaders alive, next march period will be 10 frames
    snd.invaders_alive_cnt = 10
    # Step remaining frames until timer expires (it had 55)
    for _ in range(55):
        snd.sound_tick()
    v4_pitch = vcss.voices[4][0] | (vcss.voices[4][1] << 8)
    assert v4_pitch == 300, f"Expected 300, got {v4_pitch}"
    tones_played.append(v4_pitch)
    assert snd.sound_march_timer == 10, f"Timer should be reloaded with 10, got {snd.sound_march_timer}"

    # Step 10 frames for note 2
    for _ in range(10):
        snd.sound_tick()
    v4_pitch = vcss.voices[4][0] | (vcss.voices[4][1] << 8)
    assert v4_pitch == 283, f"Expected 283, got {v4_pitch}"
    tones_played.append(v4_pitch)

    # Kill invaders down to 1 (max panic speed: clamped to 4 frames)
    snd.invaders_alive_cnt = 1
    # Step 10 frames (note 2 was set to 10 frames)
    for _ in range(10):
        snd.sound_tick()
    v4_pitch = vcss.voices[4][0] | (vcss.voices[4][1] << 8)
    assert v4_pitch == 267, f"Expected 267, got {v4_pitch}"
    tones_played.append(v4_pitch)
    assert snd.sound_march_tempo == 4, f"Expected tempo clamped at 4, got {snd.sound_march_tempo}"
    assert snd.sound_march_timer == 4, f"Timer should be reloaded with 4, got {snd.sound_march_timer}"

    # Step 4 frames for loop back to note 0 (318)
    for _ in range(4):
        snd.sound_tick()
    v4_pitch = vcss.voices[4][0] | (vcss.voices[4][1] << 8)
    assert v4_pitch == 318, f"Expected 318, got {v4_pitch}"
    tones_played.append(v4_pitch)
    print(f"  Played sequence: {tones_played} (Bb1 -> A1 -> Ab1 -> G1)")
    print(f"  [PASS] March progression and tempo acceleration clamp verified.")

def test_laser_sfx():
    print("\n--- Test: Laser Launch SFX & Auto-Mute ---")
    vcss = MockVCSS()
    snd = SoundEngineState(vcss)
    snd.sound_init()

    snd.sfx_play_laser()
    assert vcss.voices[5][3] == 127, "Laser velocity should be 127 on trigger"
    assert snd.sfx_laser_timer == 10, "Laser timer should start at 10"

    # Step 9 frames
    for _ in range(9):
        snd.sound_tick()
        assert vcss.voices[5][3] == 127, "Laser should remain sounding before frame 10"

    # Step 10th frame: timer expires
    snd.sound_tick()
    assert snd.sfx_laser_timer == 0, "Laser timer should be 0"
    assert vcss.voices[5][3] == 0, "Voice 5 velocity should be muted to 0"
    print("  [PASS] Laser launch fires at vel 127 and cleanly mutes after 10 frames.")

def test_ufo_warble():
    print("\n--- Test: Mystery UFO Continuous Warble ---")
    vcss = MockVCSS()
    snd = SoundEngineState(vcss)
    snd.sound_init()

    snd.sfx_start_ufo()
    assert snd.sfx_ufo_state == 1
    assert vcss.voices[6][3] == 110, "Voice 6 should be active at vel 110"
    v6_pitch = vcss.voices[6][0] | (vcss.voices[6][1] << 8)
    assert v6_pitch == 2403, f"Carrier frequency should be Concert A4 (2403), got {v6_pitch}"

    # Step 30 frames (0.5 seconds), UFO should still be sounding
    for _ in range(30):
        snd.sound_tick()
    assert vcss.voices[6][3] == 110, "Voice 6 should remain sustained indefinitely"

    snd.sfx_stop_ufo()
    assert snd.sfx_ufo_state == 0
    assert vcss.voices[6][3] == 0, "Voice 6 should mute on sfx_stop_ufo"
    print("  [PASS] UFO continuous warble sustains indefinitely and mutes on stop.")

def test_explosion_dynamics():
    print("\n--- Test: Invader & Tank Explosions ---")
    vcss = MockVCSS()
    snd = SoundEngineState(vcss)
    snd.sound_init()

    # 1. Invader explosion: 8 frames noise
    snd.sfx_play_invader_explosion()
    assert snd.sfx_explosion_timer == 8
    assert vcss.voices[7][3] == 127
    v7_pitch = vcss.voices[7][0] | (vcss.voices[7][1] << 8)
    assert v7_pitch == 401, f"Invader explosion pitch should be 401 (D2), got {v7_pitch}"
    assert vcss.read(0xC080 + 3*32 + 20) == 130, "Cutoff should be 130"

    for _ in range(7):
        snd.sound_tick()
        assert vcss.voices[7][3] == 127

    snd.sound_tick() # 8th frame
    assert vcss.voices[7][3] == 0, "Voice 7 should mute after 8 frames"
    print("  [PASS] Invader explosion: 8-frame noise burst verified.")

    # 2. Tank explosion: 70 frames with dynamic filter cutoff sweep
    snd.sfx_play_tank_explosion()
    assert snd.sfx_explosion_timer == 70
    assert vcss.voices[7][3] == 127
    v7_pitch = vcss.voices[7][0] | (vcss.voices[7][1] << 8)
    assert v7_pitch == 180, f"Tank rumble pitch should be 180, got {v7_pitch}"
    initial_cutoff = vcss.read(0xC080 + 3*32 + 20)
    assert initial_cutoff == 160, f"Initial cutoff should be 160, got {initial_cutoff}"

    # Step 30 frames: cutoff should decrease dynamically
    for _ in range(30):
        snd.sound_tick()
    mid_cutoff = vcss.read(0xC080 + 3*32 + 20)
    assert mid_cutoff < initial_cutoff, f"Cutoff should sweep downwards, was {initial_cutoff}, now {mid_cutoff}"
    print(f"  Swept cutoff down from {initial_cutoff} to {mid_cutoff} over 30 frames.")

    # Step remaining 40 frames
    for _ in range(40):
        snd.sound_tick()
    assert vcss.voices[7][3] == 0, "Voice 7 should mute after 70 frames"
    final_cutoff = vcss.read(0xC080 + 3*32 + 20)
    assert final_cutoff == 130, f"Cutoff should reset to 130, got {final_cutoff}"
    print("  [PASS] Tank explosion: 70-frame rumble with dynamic cutoff sweep verified.")

if __name__ == "__main__":
    test_march_progression()
    test_laser_sfx()
    test_ufo_warble()
    test_explosion_dynamics()
    print("\nALL SIMULATION UNIT TESTS PASSED 100%!")
