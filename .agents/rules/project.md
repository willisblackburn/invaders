---
trigger: always_on
---

# VC83 Invaders

## About the project

VC83 Invaders is an arcade game written in 65C02 assembly language (`ca65`/`ld65`).

The codebase is structured with a platform-independent core game engine (`src/*.s`) and platform-specific Hardware Abstraction Layers (HAL):
- **VC83 (`src/vc83/`, `build/vc83/INVADERS.PRG`)**: Uses 4-layer VCGA graphics (Layer 0 HUD tilemap, Layer 1 2bpp destructible shields, Layer 2 4bpp bus-accelerated invader fleet, Layer 3 twinkling starfield, plus hardware melded sprites) and 8-voice VCSS sound synthesis.
- **AC6502 (`src/ac6502/`, `build/ac6502/Invaders.crt`)**: 16K ROM cartridge targeting the AC6502 computer.
