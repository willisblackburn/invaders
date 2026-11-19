# Spec Delta

## ADDED Requirements

### Requirement: Player missile timbre preserves pre-migration audible decay and noise balance
Timbre 2 (`SFX_MISSILE_SHOT`, `$C0C0`) SHALL configure its `UF4.2` `EG1` and `EG2` decay and release rates and `EG2` noise routing so the player missile launch sound maintains an audible ~150–250 ms noisy filter-sweep body rather than collapsing into a ~50 ms double-attenuated transient.

#### Scenario: Player missile envelopes use logarithmic half-life matched to original blast
- **WHEN** Timbre 2 (`SFX_MISSILE_SHOT`) is loaded into VCSS Timbre RAM (`$C0C0..$C0DF`)
- **THEN** `OSC1_DECAY` (`+2`) and `OSC1_RELEASE` (`+4`) are configured in `14..16` (and `OSC2_DECAY` (`+10`) / `OSC2_RELEASE` (`+12`) in `15..17`) with auto-release enabled (`$80`) and sustain `0`, placing the `-6 dB` half-life in the ~150–250 ms range while remaining valid 6-bit `UF4.2` rates

#### Scenario: Player missile noise is not double-choked ahead of oscillator body
- **WHEN** Timbre 2 (`SFX_MISSILE_SHOT`) triggers on Voice 5
- **THEN** `T_EG2_DEST_MASK` (`+23`) is `0` so the LFSR noise component decays with the `EG1` VCA at the same rate as the oscillators instead of dropping at double dB/sec while `EG2` continues sweeping filter cutoff (`+125`), drive (`+14`), and resonance (`+95`)
