; ==============================================================================
; src/explosions.s - 4-Sprite (16x16) Particle-Burst Engine (UFO & Player Tank)
; ==============================================================================
; Animates 4 hardware 16x16 sprites simultaneously by combining 8.8 fixed-point
; ballistic trajectories + gravity with 4-frame sub-sprite fragment dispersion.
; ==============================================================================

.export explosions_init, explosions_spawn_ufo, explosions_spawn_tank, explosions_update

EXP_SLOT_COUNT      = 4
EXP_TYPE_NONE       = 0
EXP_TYPE_UFO        = 1
EXP_TYPE_TANK       = 2

EXP_MAX_X           = 304               ; 320 - 16px sprite width
EXP_UFO_GRAVITY     = 8                 ; +8/256 px/frame^2 downward drift
EXP_TANK_GRAVITY    = 15                ; +15/256 px/frame^2 ballistic arc

; ------------------------------------------------------------------------------
; Preset Tables: UFO 4-Sprite Shockwave & Outward/Downward Shrapnel
; ------------------------------------------------------------------------------
ufo_init_dx:
        .byte   $FE, $FF, $01, $02      ; -2, -1, +1, +2 px
ufo_init_dy:
        .byte   $00, $01, $FF, $00      ;  0, +1, -1,  0 px
ufo_init_vx_lo:
        .byte   $FE, $FF, $00, $01      ; -1.375, -0.5625, +0.625, +1.4375
ufo_init_vx_sub:
        .byte   $A0, $70, $A0, $70
ufo_init_vy_lo:
        .byte   $FF, $00, $00, $FF      ; -0.125, +0.25, +0.156, -0.0625
ufo_init_vy_sub:
        .byte   $E0, $40, $28, $F0
ufo_init_timer:
        .byte   44, 48, 46, 42

; ------------------------------------------------------------------------------
; Preset Tables: Player Tank 4-Sprite Upward Hull Fountain
; ------------------------------------------------------------------------------
tank_init_dx:
        .byte   $FE, $FF, $01, $02      ; -2, -1, +1, +2 px
tank_init_dy:
        .byte   $00, $FF, $FF, $00      ;  0, -1, -1,  0 px
tank_init_vx_lo:
        .byte   $FE, $FF, $00, $01      ; -1.125, -0.4375, +0.50, +1.1875
tank_init_vx_sub:
        .byte   $E0, $90, $80, $30
tank_init_vy_lo:
        .byte   $FE, $FE, $FE, $FE      ; -1.25, -1.875, -1.75, -1.3125
tank_init_vy_sub:
        .byte   $C0, $20, $40, $B0
tank_init_timer:
        .byte   56, 62, 60, 54

; ==============================================================================
; explosions_init - Clear all active explosion particles and hide burst sprites
; ==============================================================================
explosions_init:
        stz     exp_active
        ldx     #(EXP_SLOT_COUNT - 1)
@clear_loop:
        stz     exp_timer, x
        lda     #$FF
        sta     exp_frame, x
        dex
        bpl     @clear_loop
        jsr     update_explosion_sprites
        rts

; ==============================================================================
; explosions_spawn_ufo - Spawn 4-sprite UFO explosion centered near (ufo_x, ufo_y)
; ==============================================================================
explosions_spawn_ufo:
        lda     #EXP_TYPE_UFO
        sta     exp_active

        ; Clamp spawn anchor X into [0, 304] so off-edge hits burst inward cleanly
        lda     ufo_x
        sta     tmp1
        lda     ufo_x+1
        sta     tmp1+1
        bpl     @check_ufo_right
        stz     tmp1
        stz     tmp1+1
        bra     @anchor_ready
@check_ufo_right:
        beq     @anchor_ready
        cmp     #>EXP_MAX_X
        bcc     @anchor_ready
        bne     @clamp_ufo_right
        lda     tmp1
        cmp     #<(EXP_MAX_X + 1)
        bcc     @anchor_ready
@clamp_ufo_right:
        lda     #<EXP_MAX_X
        sta     tmp1
        lda     #>EXP_MAX_X
        sta     tmp1+1

@anchor_ready:
        ldx     #0
@spawn_ufo_loop:
        stz     exp_x_sub, x
        stz     exp_y_sub, x

        ; X = clamped_ufo_x + sign_extend(ufo_init_dx[x])
        ldy     #0
        lda     ufo_init_dx, x
        bpl     :+
        ldy     #$FF
:       clc
        adc     tmp1
        sta     exp_x_lo, x
        tya
        adc     tmp1+1
        sta     exp_x_hi, x

        ; Y = ufo_y + sign_extend(ufo_init_dy[x])
        ldy     #0
        lda     ufo_init_dy, x
        bpl     :+
        ldy     #$FF
:       clc
        adc     ufo_y
        sta     exp_y_lo, x
        tya
        adc     ufo_y+1
        sta     exp_y_hi, x

        lda     ufo_init_vx_lo, x
        sta     exp_vx_lo, x
        lda     ufo_init_vx_sub, x
        sta     exp_vx_sub, x
        lda     ufo_init_vy_lo, x
        sta     exp_vy_lo, x
        lda     ufo_init_vy_sub, x
        sta     exp_vy_sub, x

        ; Clip immediately if initial offset pushed X outside [0, 304]
        lda     exp_x_hi, x
        bmi     @clip_ufo_init
        beq     @ufo_slot_ok
        cmp     #>EXP_MAX_X
        bne     @clip_ufo_init
        lda     exp_x_lo, x
        cmp     #<(EXP_MAX_X + 1)
        bcc     @ufo_slot_ok
@clip_ufo_init:
        stz     exp_timer, x
        lda     #$FF
        sta     exp_frame, x
        bra     @next_ufo_slot

@ufo_slot_ok:
        lda     ufo_init_timer, x
        sta     exp_timer, x
        stz     exp_frame, x            ; Start on Frame 0 (core shockwave)

@next_ufo_slot:
        inx
        cpx     #EXP_SLOT_COUNT
        bne     @spawn_ufo_loop

        jsr     update_explosion_sprites
        rts

; ==============================================================================
; explosions_spawn_tank - Spawn 4-sprite Tank burst at (player_x, player_y)
; ==============================================================================
explosions_spawn_tank:
        lda     #EXP_TYPE_TANK
        sta     exp_active

        ldx     #0
@spawn_tank_loop:
        stz     exp_x_sub, x
        stz     exp_y_sub, x

        ; X = player_x + sign_extend(tank_init_dx[x])
        ldy     #0
        lda     tank_init_dx, x
        bpl     :+
        ldy     #$FF
:       clc
        adc     player_x
        sta     exp_x_lo, x
        tya
        adc     player_x+1
        sta     exp_x_hi, x

        ; Y = player_y + sign_extend(tank_init_dy[x])
        ldy     #0
        lda     tank_init_dy, x
        bpl     :+
        ldy     #$FF
:       clc
        adc     player_y
        sta     exp_y_lo, x
        tya
        adc     player_y+1
        sta     exp_y_hi, x

        lda     tank_init_vx_lo, x
        sta     exp_vx_lo, x
        lda     tank_init_vx_sub, x
        sta     exp_vx_sub, x
        lda     tank_init_vy_lo, x
        sta     exp_vy_lo, x
        lda     tank_init_vy_sub, x
        sta     exp_vy_sub, x

        lda     tank_init_timer, x
        sta     exp_timer, x
        stz     exp_frame, x            ; Start on Frame 0 (hull rupture flash)

        inx
        cpx     #EXP_SLOT_COUNT
        bne     @spawn_tank_loop

        jsr     update_explosion_sprites
        rts

; ==============================================================================
; explosions_update - Advance active particle burst physics & animation frames
; ==============================================================================
explosions_update:
        lda     exp_active
        bne     :+
        rts
:
        ldx     #0
@slot_loop:
        lda     exp_timer, x
        bne     :+
        jmp     @next_slot
:
        dec     exp_timer, x
        bne     @step_physics

        ; Timer reached 0: hide this particle
        lda     #$FF
        sta     exp_frame, x
        jmp     @next_slot

@step_physics:
        ; 1. Advance 16.8 X position by signed 8.8 vx
        ldy     #0
        lda     exp_vx_lo, x
        bpl     :+
        ldy     #$FF
:       clc
        lda     exp_x_sub, x
        adc     exp_vx_sub, x
        sta     exp_x_sub, x
        lda     exp_x_lo, x
        adc     exp_vx_lo, x
        sta     exp_x_lo, x
        tya
        adc     exp_x_hi, x
        sta     exp_x_hi, x

        ; 2. Advance 16.8 Y position by signed 8.8 vy
        ldy     #0
        lda     exp_vy_lo, x
        bpl     :+
        ldy     #$FF
:       clc
        lda     exp_y_sub, x
        adc     exp_vy_sub, x
        sta     exp_y_sub, x
        lda     exp_y_lo, x
        adc     exp_vy_lo, x
        sta     exp_y_lo, x
        tya
        adc     exp_y_hi, x
        sta     exp_y_hi, x

        ; 3. Apply downward gravity to vy
        lda     exp_active
        cmp     #EXP_TYPE_TANK
        beq     @tank_grav
        lda     #EXP_UFO_GRAVITY
        bra     @add_grav
@tank_grav:
        lda     #EXP_TANK_GRAVITY
@add_grav:
        clc
        adc     exp_vy_sub, x
        sta     exp_vy_sub, x
        bcc     :+
        inc     exp_vy_lo, x
:
        ; 4. Horizontal bounds check: terminate immediately if X < 0 or X > 304
        lda     exp_x_hi, x
        bmi     @kill_particle
        beq     @check_y_bounds
        cmp     #>EXP_MAX_X
        bne     @kill_particle
        lda     exp_x_lo, x
        cmp     #<(EXP_MAX_X + 1)
        bcs     @kill_particle

@check_y_bounds:
        ; 5. Vertical bounds check (and ground clamp at Y = 184 for Tank)
        lda     exp_y_hi, x
        bmi     @kill_particle
        bne     @y_overflow

        lda     exp_active
        cmp     #EXP_TYPE_TANK
        beq     @check_tank_ground

        ; UFO particle: terminate if Y > 184
        lda     exp_y_lo, x
        cmp     #(TANK_LOGICAL_Y + 1)
        bcs     @kill_particle
        bra     @select_frame

@y_overflow:
        lda     exp_active
        cmp     #EXP_TYPE_TANK
        bne     @kill_particle
        bra     @clamp_ground

@check_tank_ground:
        lda     exp_y_lo, x
        cmp     #TANK_LOGICAL_Y
        bcc     @select_frame
@clamp_ground:
        lda     #TANK_LOGICAL_Y
        sta     exp_y_lo, x
        stz     exp_y_hi, x
        stz     exp_y_sub, x
        stz     exp_vy_lo, x
        stz     exp_vy_sub, x
        bra     @select_frame

@kill_particle:
        stz     exp_timer, x
        lda     #$FF
        sta     exp_frame, x
        bra     @next_slot

@select_frame:
        ; 6. Select 16x16 frame (0..3) from remaining timer
        lda     exp_active
        cmp     #EXP_TYPE_TANK
        beq     @tank_frames

        ; UFO thresholds (timers 42..48): >=36->0, >=24->1, >=12->2, else->3
        lda     exp_timer, x
        cmp     #36
        bcs     @set_f0
        cmp     #24
        bcs     @set_f1
        cmp     #12
        bcs     @set_f2
        lda     #3
        bra     @store_frame

@tank_frames:
        ; Tank thresholds (timers 54..62): >=46->0, >=30->1, >=14->2, else->3
        lda     exp_timer, x
        cmp     #46
        bcs     @set_f0
        cmp     #30
        bcs     @set_f1
        cmp     #14
        bcs     @set_f2
        lda     #3
        bra     @store_frame

@set_f0:
        lda     #0
        bra     @store_frame
@set_f1:
        lda     #1
        bra     @store_frame
@set_f2:
        lda     #2
@store_frame:
        sta     exp_frame, x

@next_slot:
        inx
        cpx     #EXP_SLOT_COUNT
        beq     :+
        jmp     @slot_loop
:
        ; Clear exp_active if all 4 particle timers have expired
        lda     exp_timer + 0
        ora     exp_timer + 1
        ora     exp_timer + 2
        ora     exp_timer + 3
        bne     @sync_sprites
        stz     exp_active

@sync_sprites:
        jsr     update_explosion_sprites
        rts
