; PINBALL GATOR - ZX Spectrum 128K
; Conversao de "Pinball: Revenge of the 'Gator" (Game Boy, HAL Laboratory 1989)
; Fisica replicada do original Game Boy (HAL Laboratory, 1989)
; Posicoes e velocidades em ponto fixo 8.8, como no GB.
; Coordenadas no "espaco da mascara": mx = x_mesa + 8, my = y_mesa + 8

        DEVICE ZXSPECTRUM128
        INCLUDE "bank1.inc"
        ORG $8000

GRAVITY     EQU $000B
VMAX        EQU $04FF           ; velocidade maxima (~5 px/frame)
STEPMAX     EQU $0400           ; deslocamento maximo por frame (4 px)
MASKW       EQU 32
DRAINY      EQU 200             ; abaixo disto a bola perdeu-se (camara de baixo)
CAMBOT      EQU 96              ; linha da mesa no topo do ecra, camara de baixo
LANEY       EQU 8+228-CAMBOT    ; bola no lancador (y=228 na mesa)

start:
        di
        ld sp,$7FF0
        ld iy,$5C3A
        xor a
        out ($FE),a             ; borda preta
        ld bc,$1FFD             ; +2A/+3: ROM 3 (48 BASIC) - carregado do +3 BASIC podia
        ld a,4                  ; ficar a ROM 1, cuja interrupcao usa $5B00 (as nossas
        out (c),a               ; variaveis): rebentava no bonus 3. Num 128K este porto
        xor a                   ; cai no $7FFD: repor ja banco 0 + ROM 48K (a detecao
        call page_bank          ; do 128K compara com o banco 0)
        call boot2              ; 128K? carregar os bancos; 48K: aviso; depois esperar tecla
        xor a
        out ($FE),a
        ; limpar o ecra e desenhar o painel (colunas 21-31) + atributos
        ld hl,$4000             ; (ate $5B5B: tambem as variaveis no buffer da
        ld de,$4001             ; impressora, que comecam a zero; BANKM fica)
        ld bc,$5B5B-$4000
        ld (hl),0
        ldir
        ld hl,$5800
        ld b,24
.at:    push bc
        ld b,21
.a1:    ld (hl),$78             ; mesa: papel branco brilhante, tinta preta
        inc hl
        djnz .a1
        ld b,11
.a2:    ld (hl),$4F             ; painel: papel azul, tinta branca, brilho
        inc hl
        djnz .a2
        pop bc
        djnz .at
        ld a,7                  ; o desenho do painel esta no banco 7 (so e usado aqui)
        call page_bank
        ld de,panel
        ld b,0
.pl:    push bc
        ld c,168
        call scraddr
        ex de,hl
        ld bc,11
        ldir
        ex de,hl
        pop bc
        inc b
        ld a,b
        cp 192
        jr nz,.pl
        xor a
        call page_bank
        im 1
        ei
        ld a,$FF
        ld (fl_pose),a
        ld (fl_pose+1),a
        ld a,CAMBOT
        call set_cam
        call flippers_update
        call spawn
        xor a                   ; (mensagem vazia)
        call show_msg           ; "PRIMA ESPACO"
        ld a,4
        call play_song          ; musica do titulo
        ld a,1
        ld (hichg),a
        ld (ballchg),a

mainloop:
frame_halt:
        halt
        ; --- parte grafica, logo apos a interrupcao (antes do feixe chegar a mesa)
        call erase_ball
        ld a,(game_mode)
        cp 4
        jr nz,.n4g
        call flush_gfx          ; zona do topo: flippers, luzes e a flor acesa
        ld a,(fl_drew)
        or a
        call z,lanes_flush
        call top_fx             ; peixes, crocodilo do buraco, criatura e voadores
        call cen_gfx            ; saver central
        jp .ga
.n4g:   cp 2
        jr nz,.nu
        call flush_gfx          ; zona de cima: flippers e blocos
        ld a,(ub_qn)            ; blocos pendentes?
        push af
        call upblk_flush
        pop af
        ld b,a
        ld a,(fl_drew)
        or b
        call z,cg_flush         ; boca da cabeca central (so num frame sem mais nada)
        ld a,(fl_drew)
        or a
        call z,up_lanes         ; luzes dos corredores e os 3 jacarezinhos da zona de cima
        call cen_gfx            ; saver central
        jr .gd
.nu:    or a
        jr nz,.gb
        call flush_gfx          ; flippers e mola pendentes
        call cen_gfx            ; savers centrais da mesa (desenho so sem flipper)
        ld a,(fl_drew)          ; se ja desenhou um flipper, rolos, cabecas e letreiro esperam
        or a
        jr nz,.gd
        ld a,(hs_show)          ; com o TOP 5 no ecra os desenhos da mesa esperam
        or a
        call z,decor_flush      ; um elemento decorativo por frame, a vez
        jr .gd
.gb:    cp 5
        jr nz,.g3
        call flush_gfx          ; bonus 3: flippers e estrelas
        ld a,(fl_drew)
        or a
        call z,b3_flush
        jr .ga
.g3:    cp 3
        jr nz,.g1
        call flush_gfx          ; bonus 2: flippers, ovos (um por frame, se nao
        call b2_babies          ; houve flipper) e os bebes a voar
        jr .ga
.g1:    call gator_needs        ; bonus: crocodilo, flippers e ovos
        jr z,.g2
        call gator_erase
        ld a,(gy)
        cp 102
        jr c,.ge
        call flush_gfx          ; crocodilo ao pe dos flippers: os ovos esperam
        jr .gg                  ; (os dois no mesmo frame passavam do tempo)
.ge:    call egg_flush
.gg:    call gator_draw
        jr .gd
.g2:    call flush_gfx
.ga:    ld a,(fl_drew)          ; fisgas dos bonus (se nao houve flipper neste frame)
        or a
        call z,anim_flush
.gd:    call draw_ball          ; posicao calculada no frame anterior
        call sound_frame
        call border_tick
        call pause_check        ; H = pausa
        ; --- logica: o GB corre a 59,73 Hz e o Spectrum a 50 Hz. Para o jogo ter
        ; a mesma velocidade, a logica corre 6 vezes a cada 5 frames (1,2x):
        ; uma vez sempre e outra quando o acumulador transborda (+51/256 = 0,2).
        call logic_step
        ld a,(hz_acc)
        add a,51
        ld (hz_acc),a
        call c,logic_step
        jp mainloop

hz_acc: db 0

banner_show:                    ; A = numero do bonus
        ld (bn_num),a
        ld a,1
        ld (bn_on),a
        xor a
        ld (bn_t),a
        ld a,1
        call page_bank
        ld a,(bn_num)
        call bn_sign
        xor a
        call bn_birds
        jp page_home
banner_tick:                    ; (logica) asas a bater; ao fim tira o letreiro
        ld a,(bn_on)
        or a
        ret z
        ld hl,bn_t
        inc (hl)
        ld a,(hl)
        cp 110
        jr nc,.end
        and 7
        ret nz
        ld a,1
        call page_bank
        ld a,(bn_t)
        rrca
        rrca
        rrca
        and 1
        call bn_birds
        jp page_home
.end:   xor a
        ld (bn_on),a
        ld (gs_drawn),a         ; (o crocodilo do bonus 1 volta a ser desenhado)
        jp set_cam
bn_on:  db 0
bn_t:   db 0
bn_num: db 0

; ---- PAUSA: H para e retoma (o jogo fica parado aqui, em silencio)
pause_check:                    ; H = pausa, Y = sair do jogo e voltar ao menu
        ld a,(gstate)
        cp GS_PLAY
        ret nz                  ; so durante o jogo
        call key_y
        jr nz,quit_game
        call h_edge
        ret z                   ; (H acabada de soltar)
        ld e,8                  ; silenciar o AY (volumes 0; o som volta sozinho,
.m:     ld bc,$FFFD             ; os 11 registos sao escritos em cada frame)
        out (c),e
        ld b,$BF
        xor a
        out (c),a
        inc e
        ld a,e
        cp 11
        jr nz,.m
.p:     halt                    ; em pausa ate carregar e largar H outra vez
        call key_y
        jr nz,quit_game
        call h_edge
        jr z,.p
        ret
h_edge: call key_h              ; NZ quando H acabou de ser largado
        ld hl,h_prev
        ld b,(hl)
        ld (hl),a
        cpl
        and b
        ret
key_y:  ld a,$DF                ; Y U I O P: Y = bit 4
        in a,($FE)
        cpl
        and %00010000
        ret
quit_game:
        xor a
        out ($FE),a
        ld (fz_t),a
        ld (hold_t),a
        ld (hold_act),a
        ld (game_mode),a
        ld (fl_xoff),a
        call world_switch       ; de volta a mesa principal (banco 0)
        call bwall_clear
        ld a,CAMBOT
        call set_cam
        call spawn
        xor a
        ld (hs_show),a
        call show_msg
        ld a,GS_TITLE
        ld (gstate),a
        ld a,4
        jp play_song            ; musica do titulo
key_h:  ld bc,$BFFE             ; ENTER L K J H: H = bit 4
        in a,(c)
        cpl
        and %00010000
        ret
h_prev: db 0

logic_step:
        call read_keys
        call flippers_update
        ld a,(gstate)
        cp GS_PLAY
        jr z,.play
        cp GS_OVER
        jr z,.over
        cp GS_ENTRY
        jr nz,.wait
        call hs_edit
        jp nz,.drawn
        ld hl,hs_table+3        ; RECORDE = 1.a entrada
        ld de,hiscore
        ld bc,4
        ldir
        ld a,1
        ld (hichg),a
        ld a,GS_OVER
        ld (gstate),a
        ld a,250
        ld (gtimer),a
        jp .drawn
.wait:
        ; --- menu inicial
        call menu_keys
        jp z,.drawn
        call start_game
        call ss_go
        jp .drawn
.over:  ld hl,gtimer
        dec (hl)
        jp nz,.drawn
        xor a                   ; tirar a caixa do TOP 5: redesenhar a mesa
        ld (hs_show),a
        ld a,(cam)
        call set_cam
        ld a,GS_TITLE
        ld (gstate),a
        xor a                   ; (mensagem vazia)
        call show_msg
        ld a,4
        call play_song
        jp .drawn
.play:  call banner_tick         ; letreiro dos bonus (passaros)
        call extras_tick
        call door_boost
        call fz_tick
        ld a,(game_mode)
        or a
        jr z,.pm
        cp 4
        jr z,.p4
        cp 2
        jr z,.pu
        call bonus_zones        ; os 3 bonus: fisgas e corredores
        ld a,(game_mode)
        cp 3
        jr nz,.p5
        call anim_tick
        call b2_frame
        jr .pc
.p5:    call anim_tick          ; fisgas acesas (bonus)
        ld a,(game_mode)
        cp 5
        jr nz,.p1
        call b3_frame
        jr .pc
.p1:    call gator_frame
        jr .pc
.p4:    call music_rule
        call anim_tick
        call slot_frame
        call cg_tick
        jr .pc
.pu:    call cg_tick
        call cg_logic
        call up_holes
        call up_zones
        call music_rule
        call slot_frame
        ld hl,cg_cool
        ld a,(hl)
        or a
        jr z,.pc
        dec (hl)
        jr .pc
.pm:    call music_rule
        call slot_frame
        call heads_frame
        call anim_tick
.pc:    ld a,(inlane)
        or a
        jr z,.free
        call lane_update
        jr .drawn
.free:  ld a,(hold_t)
        or a
        jr z,.phys
        dec a                   ; bola presa: so conta o tempo
        ld (hold_t),a
        jr nz,.drawn
        call hold_end           ; larga a bola ou passa a fase seguinte
        jr .drawn
.phys:  call physics
        ld a,(game_mode)
        cp 4
        jr nz,.n4
        call top_frame          ; zona do topo
        call stuck_check
        call world_check
        jp .drawn
.n4:    cp 2
        jr nz,.nz
        call stuck_check        ; zona de cima
        call world_check
        jr .drawn
.nz:    or a
        jr nz,.pb
        call wb_tick
        call spin_tick
        call sun_tick
        call score_zones
        call lane_catch         ; bola de volta ao lancador?
        call stuck_check
        call world_check
        call gate_check
        ld a,(posy+1)
        cp DRAINY
        call nc,ball_lost
        jr .drawn
.pb:    ld a,(game_mode)
        cp 3
        call z,b2_collide
        ld a,(game_mode)
        cp 5
        call z,b3_collide
        call stuck_check
        ld a,(posy+1)
        cp 8+148                ; bonus: a bola caiu entre os flippers
        call nc,bonus_exit
.drawn: call spring_update
        jp draw_panel

GS_TITLE    EQU 0
GS_PLAY     EQU 1
GS_OVER     EQU 2
GS_ENTRY    EQU 3               ; a escrever as iniciais do TOP 5

; ------------------------------------------------------------
; PARTIDA: 3 bolas, bonus de fim de bola (1000 no GB, rotina em $0872)
start_game:
        call mdoor_close        ; porta da esquerda fechada no inicio
        ld hl,game_reset1       ; novo jogo (tambem depois de sair com Y): tudo como no
        call b1call             ; arranque - topo (banco 1), memoria baixa (banco 7)
        ld a,7                  ; e zona de cima (banco 6)
        call page_bank
        call game_reset7
        ld a,6
        call page_bank
        call game_reset6
        call page_home
        xor a
        ld (heads_open),a       ; (o poder do crocodilo especial nao passa de um jogo para o outro)
        ld (bon_seen),a
        ld (fz_t),a
        call sv_all             ; sem savers
        ld (hs_show),a
        ld a,(cam)
        call set_cam            ; tirar a caixa do menu
        ld a,GS_PLAY
        ld (gstate),a
        ld a,3
        ld (balls),a
        ld hl,0
        ld (score),hl
        ld (score+2),hl
        ld a,1
        ld (scorechg),a
        ld (ballchg),a
        ld (sp_lock),a          ; esperar que largue o ESPACO antes de usar o lancador
        xor a
        ld (mus_hold),a
        ld a,$FE
        ld (cur_song),a         ; a regra da camara escolhe a musica
        xor a
        jp show_msg

ball_lost:
        ld a,(save_t)           ; salva-bola (uma vez por bola, sem TILT)
        or a
        jr z,.ns
        ld a,(save_used)
        ld hl,tilted
        or (hl)
        jr nz,.ns
        ld a,1
        ld (save_used),a
        xor a
        ld (save_t),a
        ld a,4
        ld b,60
        call border_flash       ; verde
        ld a,10
        call show_msg           ; BALL SAVED
        jr spawn
.ns:    ld a,(game_mode)        ; na mesa principal: o crocodilo come a bola
        or a
        call z,drain_anim
        xor a
        ld (save_used),a
        ld (save_t),a
        ld (tilt_w),a
        ld (tilt_m),a
        ld a,(tilted)
        ld b,a
        xor a
        ld (tilted),a
        ld a,b
        or a
        jr nz,.nb               ; com TILT nao ha bonus
        ld a,$FF
        call play_song
        ld a,100
        ld (mus_hold),a
        ld a,3                  ; (o bonus ja foi contado no ecra de pontuacao)
        call show_msg           ; BONUS
.nb:
        ld hl,balls
        dec (hl)
        ld a,1
        ld (ballchg),a
        jr z,game_over
        jr spawn
game_over:
        call hs_check           ; entra no TOP 5?
        ld hl,hs_draw
        call b1call
        ld a,(hs_pos)
        cp HS_N
        ld a,GS_ENTRY
        jr c,.st
        ld a,GS_OVER
.st:    ld (gstate),a
        ld a,250
        ld (gtimer),a
        ld a,2
        call show_msg           ; "FIM DE JOGO"
        ld a,3
        call play_song          ; musica do fim de jogo (GB: ecra de pontuacoes)
        jr spawn


; mensagem A (0 = apagar) na linha de caracteres 18 do painel
show_msg:
        push af
        ld a,3                  ; as mensagens estao no banco 3 (com a musica)
        call page_bank
        pop af
        call msg_go
        jp page_home

; ------------------------------------------------------------
; Lancar a bola no topo da mesa com velocidade aleatoria
spawn:
        call rand
        and 3
        ld (sk_tgt),a
        xor a
        ld (hold_t),a
        ld (hold_act),a
        call bonus_reset
        call slot_init
        ld a,1
        ld (inlane),a
        xor a
        ld (plunge),a
        ld (posx),a
        ld (posy),a
        ld a,8+152
        ld (posx+1),a
        ld a,LANEY
        ld (posy+1),a
        call stop_ball
        ld a,(cam)
        cp CAMBOT
        ret z
        ld a,CAMBOT
        jp set_cam

; ------------------------------------------------------------
; Lancador (GB: velocidade = $300 + $20 por frame seguro, max 27 frames)
lane_update:
        ld a,(sp_lock)
        or a
        jr z,.ok
        ld a,(key_sp)
        or a
        ret nz
        xor a
        ld (sp_lock),a
        ret
.ok:    ld a,(key_sp)
        or a
        jr z,.rel
        ld a,(plunge)
        cp 27
        jr nc,.cap
        ld hl,plg_div           ; mola mais lenta do que no GB (enche em ~1,3 s
        inc (hl)                ; em vez de 0,5 s) para se poder dosear o lancamento
        ld a,(hl)
        cp 3
        ld a,(plunge)
        jr c,.cap
        ld (hl),0
        inc a
        ld (plunge),a
.cap:   ; a bola desce com a mola: +1 px a cada 3 frames, max 3
        ld b,0
        cp 3
        jr c,.d
        inc b
        cp 6
        jr c,.d
        inc b
        cp 9
        jr c,.d
        inc b
.d:     ld a,LANEY
        add a,b
        ld (posy+1),a
        ret
.rel:   ld a,(plunge)
        or a
        ret z
        ld l,a
        ld h,0
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl               ; plunge*$20
        ld de,$0300
        add hl,de
        ex de,hl
        ld hl,0
        or a
        sbc hl,de
        ld (vely),hl
        ld a,LANEY
        ld (posy+1),a
        ld a,120
        ld (save_t),a           ; salva-bola: 8 s
        ld a,(plunge)           ; a forca decide ate onde a bola rola no canal de
        ld (lpl),a              ; cima (e em que buraco cai: SKILL SHOT)
        ld a,1
        ld (exit_arm),a
        ld a,250
        ld (skill_t),a
        xor a
        ld (inlane),a
        ld (plunge),a
        jp show_msg             ; apagar mensagem

; ------------------------------------------------------------
; Bola que volta a descer pelo canal do lancador (ou que nao chegou a sair):
; ao chegar ao embolo fica outra vez no lancador, pronta a ser lancada.
lane_catch:
        ld a,(cam)
        cp CAMBOT
        ret nz
        ld a,(posx+1)
        cp 8+146                ; canal do lancador: x >= 146
        ret c
        ld a,(posy+1)
        cp LANEY-8              ; perto do embolo (y >= 220 na mesa)
        ret c
        ld a,(vely+1)
        bit 7,a
        ret nz                  ; a subir (acabada de lancar): nao
        jp to_lane

; ------------------------------------------------------------
; Bola parada demasiado tempo? (seguranca: da um pequeno toque)
stuck_check:
        ld hl,stuckt
        dec (hl)
        ret nz
        ld (hl),100             ; (~2 s entre amostras)
        ld a,(posx+1)
        ld hl,lastx
        sub (hl)
        add a,1
        cp 3
        jr nc,.moved
        ld a,(posy+1)
        ld hl,lasty
        sub (hl)
        add a,1
        cp 3
        jr nc,.moved
        ld a,(fl_state)         ; bola segura num flipper levantado: nao mexer
        ld hl,fl_state+1        ; (no GB pode ficar ali o tempo que quiseres)
        or (hl)
        jr nz,.moved
        jp stuck_kick           ; toque para cima e para o meio (so para cima, a
.moved: ld a,(posx+1)           ; bola encostada a porta do lancador voltava ao mesmo sitio)
        ld (lastx),a
        ld a,(posy+1)
        ld (lasty),a
        ret

rand:   ld a,(seed)
        ld b,a
        ld a,r
        xor b
        rlca
        add a,$65
        ld (seed),a
        ret
seed:   db $5A

; ------------------------------------------------------------
; Um frame de fisica (equivalente a $3639 + $2C5A + $3564/$3602 do GB)
physics:
        xor a
        ld (collided),a
        ; --- gravidade + limite de velocidade
        ld hl,(vely)
        ld de,GRAVITY
        add hl,de
        call clampv
        ld (vely),hl
        ld hl,(velx)
        call clampv
        ld (velx),hl
        ; --- mover (deslocamento limitado a 4 px)
        ld hl,(vely)
        call clamps
        ld hl,(posy)
        add hl,de
        ld (posy),hl
        ld hl,(velx)
        call clamps
        ld hl,(posx)
        add hl,de
        ld (posx),hl
        ; --- colisao
        call probes
        call flipper_hit        ; flipper a subir? (trata e sai com NZ)
        ret nz
        call findrun            ; A=dir, C=comprimento; Z se nao ha colisao
        ret z
        push af
        ld a,1
        ld (collided),a
        pop af
        call pushout
        ld a,(game_mode)
        or a
        jr nz,.bon
        call sling_check
        call head_capture_check
        ret nz
        jp bounce
.bon:   xor a
        ld (kick),a
        ld a,(game_mode)        ; as fisgas dos 3 bonus tambem dao impulso (no GB:
        cp 2                    ; FFAE=$80 nas seccoes 8, 10 e 12; nao na zona de
        jr z,.ns                ; cima; no topo so a flor do meio)
        call sling_check
.ns:    ld a,(game_mode)
        cp 3
        jp z,bounce             ; bonus 2: os ovos sao tratados a parte
        cp 4
        jp z,bounce
        cp 5
        jp z,bounce             ; bonus 3: as estrelas sao tratadas a parte
        cp 2
        jr z,.up
        ld a,(curdir)
        call egg_check
        jp bounce
.up:    ld a,(curdir)
        call upper_hit
        ld a,(hold_act)
        cp 4
        ret z                   ; apanhada pela cabeca central (sem ressalto)
        jp bounce

; HL = HL limitado a [-VMAX, VMAX]
clampv: bit 7,h
        jr nz,.neg
        ld de,-VMAX-1
        push hl
        add hl,de
        pop hl
        ret nc
        ld hl,VMAX
        ret
.neg:   ld de,VMAX
        push hl
        add hl,de
        pop hl
        ret c
        ld hl,-VMAX
        ret

; DE = HL limitado a [-STEPMAX, STEPMAX]
clamps: ld d,h
        ld e,l
        bit 7,h
        jr nz,.neg
        ld a,h
        cp STEPMAX>>8
        ret c
        ld de,STEPMAX
        ret
.neg:   ld a,h
        cp -(STEPMAX>>8)&255
        ret nc
        ld de,-STEPMAX
        ret

; ------------------------------------------------------------
; Testar os 16 pontos sonda num circulo 9x9 a volta da bola.
; Resultado em hits[0..15] e copia em hits[16..31] (para dar a volta).
probes:
        di
        ld ix,probetab
        ld iy,hits
        ld b,16
.lp:    push bc
        ld a,(posx+1)
        add a,(ix+0)
        ld c,a                  ; C = x
        ld a,(posy+1)
        add a,(ix+1)
        ld l,a                  ; L = y
        ld h,0
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl               ; y*32
        ld a,c
        rrca
        rrca
        rrca
        and 31
        ld e,a
        ld d,0
        add hl,de
        ld de,(maskbase)
        add hl,de
        ld a,c
        and 7
        ld de,bittab
        add a,e
        ld e,a
        jr nc,.nc
        inc d
.nc:    ld a,(de)
        and (hl)
        jr z,.free
        ld a,1
.free:  ld (iy+0),a
        ld (iy+16),a
        inc ix
        inc ix
        inc iy
        pop bc
        djnz .lp
        ld iy,$5C3A
        ei
        ret

; ------------------------------------------------------------
; Encontrar a corrida continua mais longa de sondas a tocar.
; Saida: NZ e A=direcao (0..15), C=comprimento ; Z se nao ha colisao
findrun:
        ; procurar uma sonda livre para comecar
        ld hl,hits
        ld b,16
.f:     ld a,(hl)
        or a
        jr z,.gotfree
        inc hl
        djnz .f
        xor a                   ; todas a tocar: ignorar (como o GB)
        ret
.gotfree:
        ld a,16
        sub b                   ; A = indice s da sonda livre
        ld (rs_start),a
        xor a
        ld (bestlen),a
        ld a,(rs_start)
        ld e,a                  ; E = indice absoluto atual
        ld b,16
        ld d,0                  ; D = comprimento da corrida atual
.scan:  inc e
        ld hl,hits
        ld a,e
        add a,l
        ld l,a
        jr nc,.n2
        inc h
.n2:    ld a,(hl)
        or a
        jr z,.zero
        inc d                   ; dentro de corrida
        jr .next
.zero:  ld a,d
        or a
        jr z,.next
        ; fim de corrida: comeco = e-d, fim exclusivo = e
        ld hl,bestlen
        cp (hl)
        jr c,.reset
        jr z,.reset
        ld (hl),a               ; nova melhor
        ld a,e
        sub d
        add a,e
        srl a                   ; GB ($2D7C): meio = (inicio + fim) / 2
        and 15
        ld (bestdir),a
.reset: ld d,0
.next:  djnz .scan
        ; a ultima posicao (s+16) e livre, por isso a corrida fecha sempre
        ld a,(bestlen)
        or a
        ret z
        ld c,a
        ld a,(bestdir)
        inc c
        dec c                   ; NZ (C>=1), A=dir
        ret

; ------------------------------------------------------------
; Empurrar a bola para fora da parede (tabela $3E00 do GB)
; A=dir, C=comprimento
pushout:
        ld (curdir),a
        add a,a
        add a,a
        add a,a
        add a,a                 ; dir*16 (cabe em 8 bits: max 240)
        add a,c
        ld e,a
        ld d,0
        ld hl,pushtab
        add hl,de
        ld a,(posy+1)
        add a,(hl)
        ld (posy+1),a
        ld de,$40
        add hl,de
        ld a,(posx+1)
        add a,(hl)
        ld (posx+1),a
        ret

; ------------------------------------------------------------
; Ressalto: rodar a velocidade para o referencial da superficie,
; inverter a componente normal * 0.375, rodar de volta.
bounce:
        ld a,(curdir)
        add a,a
        ld e,a
        ld d,0
        ld hl,cossin
        add hl,de
        ld a,(hl)
        ld (cosv),a
        inc hl
        ld a,(hl)
        ld (sinv),a
        ; y' = -s*vx + c*vy
        ld de,(vely)
        ld a,(cosv)
        call smul
        push hl
        ld de,(velx)
        ld a,(sinv)
        call smul
        ex de,hl
        pop hl
        or a
        sbc hl,de               ; HL = y'
        bit 7,h
        ret nz                  ; a afastar-se: sem ressalto
        ld a,h
        or l
        ret z
        ; y' = -(y'*3/8)
        srl h
        rr l
        srl h
        rr l                    ; y'/4
        ld d,h
        ld e,l
        srl d
        rr e                    ; y'/8
        add hl,de               ; 3y'/8
        ex de,hl
        ld hl,0
        or a
        sbc hl,de               ; -3y'/8
        ld de,5                 ; ressalto minimo: y' <= -5
        push hl
        add hl,de
        pop hl
        jr nc,.ok
        ld hl,-5
.ok:    ld a,(kick)
        or a
        jr z,.nk
        ld de,(kickamt)         ; GB: FFAE=$80, FFB1 = impulso
        or a
        sbc hl,de
.nk:    ld (ny),hl
        ; x' = c*vx + s*vy
        ld de,(velx)
        ld a,(cosv)
        call smul
        push hl
        ld de,(vely)
        ld a,(sinv)
        call smul
        pop de
        add hl,de
        ld (nx),hl
        ; (continua em rotate_back)
rotate_back:
        ; vx = c*x' - s*y'
        ld de,(nx)
        ld a,(cosv)
        call smul
        push hl
        ld de,(ny)
        ld a,(sinv)
        call smul
        ex de,hl
        pop hl
        or a
        sbc hl,de
        ld (velx),hl
        ; vy = s*x' + c*y'
        ld de,(nx)
        ld a,(sinv)
        call smul
        push hl
        ld de,(ny)
        ld a,(cosv)
        call smul
        pop de
        add hl,de
        ld (vely),hl
        ret

; HL = (DE * A) / 128, com sinal (DE 16 bits, A 8 bits)
smul:   cp $7F                  ; +1 exato (cos 0 / sen 90): o GB nao perde
        jr nz,.n1               ; velocidade nos ressaltos em paredes direitas
        ex de,hl
        ret
.n1:    cp $81                  ; -1 exato
        jr nz,.n2
        xor a
        sub e
        ld l,a
        sbc a,a
        sub d
        ld h,a
        ret
.n2:    ld c,a
        ld a,d
        xor c
        ld (msign),a
        bit 7,d
        jr z,.dp
        xor a
        sub e
        ld e,a
        sbc a,a
        sub d
        ld d,a
.dp:    bit 7,c
        jr z,.cp
        xor a
        sub c
        ld c,a
.cp:    ld hl,0
        xor a
        ld b,8
.ml:    add hl,hl
        adc a,a
        sla c
        jr nc,.sk
        add hl,de
        adc a,0
.sk:    djnz .ml
        add hl,hl
        adc a,a
        ld l,h
        ld h,a                  ; HL = produto >> 7
        ld a,(msign)
        bit 7,a
        ret z
        xor a
        sub l
        ld l,a
        sbc a,a
        sub h
        ld h,a
        ret


; ------------------------------------------------------------
; FLIPPERS
; Estado 0..17 (como FFA4/FFA5 no GB): +3 por frame ao premir, -3 ao largar.
; Pose: <6 -> 0, <12 -> 1, senao 2.  Teclas: Z = esquerdo, M = direito.
read_keys:
        ld a,(ctrl)
        or a
        jr nz,.kemp
        ld bc,$FBFE             ; Q W E R T : Q = flipper esquerdo
        in a,(c)
        cpl
        and %00000001
        call delay_l
        ld (key_l),a
        ld bc,$DFFE             ; P O I U Y : P = flipper direito
        in a,(c)
        cpl
        and %00000001
        call delay_r
        ld (key_r),a
        ld bc,$FDFE             ; A S D F G : A = lancador
        in a,(c)
        cpl
        and %00000001
        ld (key_sp),a
        ld bc,$7FFE             ; ESPACO = empurrar a mesa
        in a,(c)
        cpl
        and %00000001
        jr rk_end
.kemp:  in a,($1F)              ; Kempston: 0 direita 1 esquerda 2 baixo 3 cima 4 fogo
        ld b,a
        and %00000010           ; esquerda = flipper esquerdo
        call delay_l
        ld (key_l),a
        ld a,b
        and %00010000           ; fogo = flipper direito
        call delay_r
        ld (key_r),a
        ld a,b
        and %00000100           ; baixo = lancador
        ld (key_sp),a
        ld a,b
        and %00001000           ; cima = empurrar a mesa
rk_end: ld (key_ng),a
        ld a,(tilted)           ; TILT: flippers sem efeito
        or a
        ret z
        xor a
        ld (key_l),a
        ld (key_r),a
        ret

; atraso de 2 frames, como no GB: devolve a tecla de ha 2 frames
delay_l:
        ld hl,hist_l
        jr delay
delay_r:
        ld hl,hist_r
delay:  add a,$FF               ; carry = tecla premida
        rl (hl)                 ; historico <<1 | tecla
        ld a,(hl)
        and %00000100           ; ha 2 frames
        ret

flippers_update:
        ld ix,fl_state
        ld a,(key_l)
        ld c,0                  ; lado 0
        call flip_one
        ld ix,fl_state+1
        ld a,(key_r)
        ld c,1
        jp flip_one

; IX -> estado do flipper (fl_state+lado); A = tecla (0/!=0); C = lado
flip_one:
        push af                 ; guardar o estado anterior (para o teste por sub-passos)
        ld a,(ix+0)
        ld hl,fl_prev
        ld b,0
        add hl,bc
        ld (hl),a
        pop af
        or a
        ld a,(ix+0)
        jr z,.down
        cp 17
        jr nc,.held
        add a,3
        cp 17
        jr c,.su
        ld a,17
.su:    ld (ix+0),a
        ld (ix+2),$FF           ; fl_move: a subir
        jr .pose
.held:  ld (ix+2),0
        jr .pose
.down:  or a
        jr z,.rest
        sub 3
        jr nc,.sd
        xor a
.sd:    ld (ix+0),a
        ld (ix+2),$80           ; a descer
        jr .pose
.rest:  ld (ix+2),0
.pose:  ld a,(ix+0)
        ld b,0
        cp 6
        jr c,.p
        inc b
        cp 12
        jr c,.p
        inc b
.p:     ld a,b
        cp (ix+4)               ; fl_pose
        ret z
        ld (ix+4),a
        push bc
        call flip_mask
        pop bc
        ld (ix+6),1             ; fl_pend: desenhar no inicio do proximo frame
        ret

; ------------------------------------------------------------
; FLIPPERS: 2 pares iguais (mesa y=112 e y=256), colunas 6 e 11.
; B = pose, C = lado.
mul72:  ld l,a                  ; HL = A*72 (destroi DE)
        ld h,0
        add hl,hl
        add hl,hl
        add hl,hl
        ld d,h
        ld e,l
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,de
        ret

flip_col:                       ; A = coluna (6 ou 11, +1 na zona de cima) do lado C
        ld a,c
        or a
        ld a,6
        jr z,.x
        ld a,11
.x:     push hl
        ld hl,fl_xoff
        bit 3,(hl)
        pop hl
        ret z
        inc a
        ret

posx_rel:                       ; A = x da bola menos o deslocamento dos flippers deste mundo
        push hl
        ld a,(fl_xoff)
        ld l,a
        ld a,(posx+1)
        sub l
        pop hl
        ret

; actualizar a mascara de colisao dos dois pares
flip_mask:
        ld a,c
        add a,a
        add a,c
        add a,b
        call mul72
        ld de,flipmask
        add hl,de
        push hl
        call flip_col
        ld c,a
        ld b,0
        ld hl,mask+(112+8)*MASKW
        add hl,bc
        ex de,hl
        pop hl
        push hl
        push bc
        call copymask
        pop bc
        ld a,(game_mode)        ; o par de baixo so existe na mesa principal (nos outros
        or a                    ; bancos essas linhas da mascara tem outros dados)
        jr z,.low
        pop hl
        ret
.low:   ld hl,mask+(256+8)*MASKW
        add hl,bc
        ex de,hl
        pop hl
copymask:                       ; HL origem, DE destino: 24 linhas x 3 bytes
        ld b,24
.l:     ld a,(hl)
        ld (de),a
        inc hl
        inc de
        ld a,(hl)
        ld (de),a
        inc hl
        inc de
        ld a,(hl)
        ld (de),a
        inc hl
        push hl
        ld hl,MASKW-2
        add hl,de
        ex de,hl
        pop hl
        djnz .l
        ret

; desenhar os flippers visiveis do lado C na pose B
; (bloco grafico 32x26: mesa y=110 / 254, x=40 esq / 72 dir)
flip_screen:
        ld a,b
        cp 3
        ret nc
        ld a,(cam)
        ld h,a
        ld a,110
        sub h
        ld e,a                  ; y no ecra do par de cima
        ld d,0
        call .one
        ld a,(cam)
        cp CAMBOT
        ret nz
        ld e,254-CAMBOT         ; par de baixo
        ld d,1
.one:   push bc
        ld a,(game_mode)
        cp 2
        jr z,.p2
        cp 4
.p2:    ld a,d
        jr nz,.pd
        ld a,2                  ; zona de cima: graficos do par 2
.pd:    add a,a
        add a,c
        ld h,a
        add a,a
        add a,h
        add a,b                 ; (par*2+lado)*3+pose
        push de
        ld l,a                  ; HL = A*104 (8+32+64)
        ld h,0
        add hl,hl
        add hl,hl
        add hl,hl               ; *8
        push hl
        add hl,hl
        add hl,hl               ; *32
        push hl
        add hl,hl               ; *64
        pop de
        add hl,de               ; *96
        pop de
        add hl,de               ; *104
        ld de,flipgfx
        add hl,de
        pop de
        ld a,(fl_xoff)
        ld b,a
        ld a,c
        or a
        ld a,48                 ; x no ecra (esq)
        jr z,.x
        ld a,80                 ; (dir)
.x:     add a,b
        ld c,a
        ld b,e
        ex de,hl
        call blit26
        pop bc
; o flipper tapa o topo do saver central (pontas): repor ja essas 8 linhas
cen_top:
        push bc
        push ix
        ld ix,cen_tab
        ld bc,4*256+1
.l:     ld a,(game_mode)
        cp (ix+0)
        jr nz,.n
        ld a,(cen_d)
        and c
        jr z,.n
        push bc
        push ix
        ld a,$80
        call cen_draw
        pop ix
        pop bc
.n:     ld de,10
        add ix,de
        sla c
        djnz .l
        pop ix
        pop bc
        ret

blit26:                         ; DE origem, B=y, C=x : 26 linhas x 4 bytes
        call scraddr
        ex de,hl                ; DE = ecra, HL = origem
        ld bc,26*256+255        ; B = linhas (C so absorve os LDI: 104 < 255)
.l:     ldi
        ldi
        ldi
        ldi
        ld a,e
        sub 4
        ld e,a
        inc d                   ; linha seguinte (downhl em DE)
        ld a,d
        and 7
        jr nz,.n
        ld a,e
        add a,32
        ld e,a
        jr c,.n
        ld a,d
        sub 8
        ld d,a
.n:     djnz .l
        ret

; HL -> endereco da linha de pixeis seguinte
downhl: inc h
        ld a,h
        and 7
        ret nz
        ld a,l
        add a,32
        ld l,a
        ret c
        ld a,h
        sub 8
        ld h,a
        ret


; ------------------------------------------------------------
; CAMARA: 0 (mesa 0..191), CAMMID (48..239) ou CAMBOT (96..287). Como o GB,
; que tem 3 posicoes: a do meio mostra a slot, as cabecas e os crocodilos da parede.
; Desce quando a bola passa a linha 176 do ecra, sobe quando passa a linha 16.
CAMMID      EQU 48
camcheck:
        ld a,(posy+1)
        cp 8+176
        jr c,.up
        ld a,(cam)
        cp CAMBOT
        ret nc                  ; ja esta em baixo
        ld a,(posy+1)
        sub CAMMID              ; desce 48 linhas
        ld (posy+1),a
        ld a,(cam)
        add a,CAMMID
        jr set_cam
.up:    cp 8+16
        ret nc
        ld a,(cam)
        or a
        ret z                   ; ja esta em cima
        ld a,(posy+1)
        add a,CAMMID            ; sobe 48 linhas
        ld (posy+1),a
        ld a,(cam)
        sub CAMMID
set_cam:
        ld (cam),a
        ld l,a
        ld h,0
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        ld de,mask
        add hl,de
        ld (maskbase),hl
        ld a,(cam)              ; zonas dos flippers no ecra
        ld b,a
        ld a,112+8
        sub b
        ld (zone_u),a
        ld a,$FF
        ld (zone_l),a
        ld a,b
        cp CAMBOT
        jr nz,.draw
        ld a,256+8-CAMBOT
        ld (zone_l),a
.draw:  ld a,(cam)
        ld l,a
        ld h,0
        add hl,hl
        add hl,hl
        ld d,h
        ld e,l
        add hl,hl
        add hl,hl
        add hl,de               ; cam*20
        ld de,tablegfx
        add hl,de
        ld b,0
.row:   push hl
        ld c,8
        call scraddr
        ex de,hl
        pop hl
        push bc
        ld bc,20
        ldir
        pop bc
        inc b
        ld a,b
        cp 192
        jr nz,.row
        xor a
        ld (bdrawn),a
        ld (spr_drawn),a
        ld a,7
        ld (slot_pend),a        ; os rolos sao redesenhados no proximo frame
        ld (head_pend),a        ; e as cabecas
        ld c,0
        ld a,(fl_pose)
        ld b,a
        call flip_screen
        ld c,1
        ld a,(fl_pose+1)
        ld b,a
        jp flip_screen


; ------------------------------------------------------------
; PORTA de sentido unico no topo do corredor (tile $97 <-> $9C no GB)
; Abre quando a bola chega pelo corredor, fecha quando ja entrou na mesa.
GATEADDR    EQU mask+(8+8)*MASKW+16
gate_check:
        ld a,(cam)
        or a
        jr nz,.close
        ld a,(gate_open)
        or a
        jr nz,.isopen
        ld a,(posx+1)
        cp 8+128
        ret c
        ld a,(posy+1)
        cp 8+28
        ret nc
        ld a,1
        ld (gate_open),a
        ld hl,gatemask+8        ; aberta
        jr .write
.isopen:
        ld a,(posx+1)
        cp 8+112
        ret nc
.close: ld a,(gate_open)
        or a
        ret z
        xor a
        ld (gate_open),a
        ld hl,gatemask          ; fechada
.write: ld de,GATEADDR
        ld b,8
.l:     ld a,(hl)
        ld (de),a
        inc hl
        ex de,hl
        push bc
        ld bc,MASKW
        add hl,bc
        pop bc
        ex de,hl
        djnz .l
        ret


; ------------------------------------------------------------
; PONTUACAO
; Valores medidos no GB (rotina de soma em $1148, chamada pela logica da mesa).
; Pontuacao em BCD, unidades de 10 (como no GB: $C0DF-$C0E2).
; Zonas: x0,x1 (px), y0,y1 (px/2 na mesa), pontos (BCD lo,hi em dezenas), tipo (0=choque, 1=passagem)
score_zones:
        ld a,(posx+1)
        sub 8
        ld (bx),a
        ld a,(posy+1)
        ld l,a
        ld h,0
        ld a,(cam)
        ld e,a
        ld d,0
        add hl,de
        ld de,-8
        add hl,de
        srl h
        rr l
        ld a,l
        ld (byh),a
        ld ix,zones
        ld hl,zstate
.lp:    ld a,(ix+0)
        cp $FF
        ret z
        ld a,(hl)
        or a
        jr z,.nc
        dec (hl)
.nc:    ld a,(bx)
        cp (ix+0)
        jr c,.out
        cp (ix+1)
        jr nc,.out
        ld a,(byh)
        cp (ix+2)
        jr c,.out
        cp (ix+3)
        jr nc,.out
        ld a,(ix+6)
        or a
        jr nz,.roll
        ld a,(collided)
        or a
        jr z,.next
        ld a,(hl)
        or a
        jr nz,.next
        ld (hl),20
        push hl
        push ix
        call award
        pop ix
        push ix
        call group_hit          ; (pode usar IX para outros premios)
        pop ix
        pop hl
        jr .next
.roll:  inc hl
        ld a,(hl)
        ld (hl),1
        dec hl
        or a
        jr nz,.next
        push hl
        push ix
        call award
        pop ix
        push ix
        call group_hit          ; (pode usar IX para outros premios)
        pop ix
        pop hl
        jr .next
.out:   inc hl
        ld (hl),0
        dec hl
.next:  inc hl
        inc hl
        ld de,9
        add ix,de
        jr .lp

award:  ld a,(fz_t)              ; frenesim: tudo a dobrar
        or a
        call nz,award_add
award_add:
        ld a,(score+3)
        add a,(ix+4)
        daa
        ld (score+3),a
        ld a,(score+2)
        adc a,(ix+5)
        daa
        ld (score+2),a
        ld a,(score+1)
        adc a,0
        daa
        ld (score+1),a
        ld a,(score)
        adc a,0
        daa
        ld (score),a
        ld a,1
        ld (scorechg),a
        ld a,(ix+7)
        jp play_sfx             ; (na 1.a passagem do frenesim toca duas vezes: inofensivo)

; painel: pontos (y=88), recorde (y=112), bolas (y=128)
draw_panel:
        ld a,(scorechg)
        or a
        jr z,.p2
        xor a
        ld (scorechg),a
        ld a,56
        ld (dig_y),a
        ld hl,score+1
        call draw_bcd
        call panel_color
.p2:    ld a,(hichg)
        or a
        jr z,.p3
        xor a
        ld (hichg),a
        ld a,96
        ld (dig_y),a
        ld hl,hiscore+1
        call draw_bcd
.p3:    ld a,(bonchg)
        or a
        jr z,.p4
        xor a
        ld (bonchg),a
        ld a,1
        ld (sign_dirty),a       ; o letreiro da mesa tambem muda
        ld a,168
        ld (dig_y),a
        ld c,184
        ld a,(bonus)
        rrca
        rrca
        rrca
        rrca
        and 15
        call draw_digit
        ld a,(bonus)
        and 15
        call draw_digit
        xor a
        call draw_digit
        xor a
        call draw_digit
        xor a
        call draw_digit
        ld c,232
        ld a,(mult)
        call draw_digit
.p4:    ld a,(ballchg)
        or a
        ret z
        xor a
        ld (ballchg),a
        ld a,136
        ld (dig_y),a
        ld c,208
        ld a,(balls)
        jr draw_digit

; 6 digitos BCD de (HL) + um '0' final (como o GB), colunas 22-28
draw_bcd:
        ld c,184
        ld b,3
.byte:  ld a,(hl)
        rrca
        rrca
        rrca
        rrca
        and 15
        call draw_digit
        ld a,(hl)
        and 15
        call draw_digit
        inc hl
        djnz .byte
        xor a
draw_digit:                     ; A=digito, C=x, (dig_y)=y ; C += 8
        push bc
        push hl
        add a,a
        add a,a
        add a,a
        ld e,a
        ld d,0
        ld hl,digits
        add hl,de
        ex de,hl
        ld a,(dig_y)
        ld b,a
        call scraddr
        ld b,8
.l:     ld a,(de)
        ld (hl),a
        inc de
        inc h
        djnz .l
        pop hl
        pop bc
        ld a,c
        add a,8
        ld c,a
        ret

ZC      EQU 0
ZR      EQU 1
zones:
        ; x0,x1, y0,y1 (y/2 na mesa), pontos BCD (dezenas lo,hi), tipo, efeito, grupo
        ; grupo = (n << 4) | bit : completar o grupo da +1 ao bonus (GB: $112A)
        ; --- seccao de baixo
        db 28,52,   109,126, $01,$00, ZC, 0, 0      ; fisga esq.            10
        db 88,112,  109,126, $01,$00, ZC, 0, 0      ; fisga dir.            10
        db 40,68,   97,110,  $50,$00, ZC, 2, $F2    ; flor esq.            500
        db 68,96,   97,110,  $50,$00, ZC, 2, $F3    ; flor dir.            500
        db 30,110,  75,96,   $00,$00, ZC, 2, 0      ; cabecas (GB $490C: so empurram, 0 pontos)
        db 10,32,   76,86,   $30,$00, ZC, 4, $11    ; crocodilos parede 1  300
        db 10,32,   86,94,   $30,$00, ZC, 4, $12    ;                   2
        db 10,32,   94,102,  $30,$00, ZC, 4, $14    ;                   3
        db 10,32,   102,112, $30,$00, ZC, 4, $18    ;                   4
        db 118,142, 75,89,   $00,$01, ZC, 3, $F1    ; crocodilo grande    1000 (engole)
        db 14,28,   116,128, $10,$00, ZR, 1, 0      ; corredor int. esq.   100
        db 112,126, 116,128, $10,$00, ZR, 1, 0      ; corredor int. dir.   100
        db 2,14,    108,124, $00,$00, ZR, $FF, $F6  ; corredor ext. esq.  (luz 2)
        db 128,142, 108,124, $00,$00, ZR, $FF, $F7  ; corredor ext. dir.  (luz 3)
        ; --- seccao de cima
        db 28,52,   37,54,   $01,$00, ZC, 0, 0
        db 88,112,  37,54,   $01,$00, ZC, 0, 0
        db 14,28,   44,56,   $10,$00, ZR, 1, 0
        db 112,126, 44,56,   $10,$00, ZR, 1, 0
        db 2,14,    36,54,   $00,$00, ZR, $FF, $F4  ; corredor ext. esq. de cima (luz 0)
        db 128,142, 36,54,   $00,$00, ZR, $FF, $F5  ; corredor ext. dir. de cima (luz 1)
pins_zone:
        db 10,32,   20,40,   $00,$00, ZC, $FF, $F9  ; 3 pinos da parede (300): pins_hit escolhe
                                                    ; o pino vivo que a bola toca, de qualquer lado
        db 40,56,   12,18,    $10,$00, ZR, 1, $41    ; luzes do topo (4)    100 (+400 ao acender)
        db 56,72,   12,18,    $10,$00, ZR, 1, $42    ;  (GB $4D07: acendem coracoes;
        db 72,88,   12,18,    $10,$00, ZR, 1, $44    ;   as 4 acesas: +1 bonus)
        db 88,104,  12,18,    $10,$00, ZR, 1, $48
        db 114,138, 12,21,   $50,$00, ZC, 2, $F0    ; crocodilo do topo    500 (roda a slot; caixa medida no GB)
        db 32,48,   18,24,   $00,$01, ZC, 4, 0      ; crocodilo do topo esq. 1000 (GB $43C4)
        db 58,86,   19,37,   $50,$00, ZC, 2, $F8    ; sol (bumper do meio)  500, acende 10 frames
        db $FF
zstate: ds 2*40


; ------------------------------------------------------------
; SOM (128K / AY-3-8912)
; Musica e efeitos convertidos do GB (driver em $61BA/$6392 do banco 1 do GB):
; os registos de cada canal foram simulados e traduzidos para o AY a 50 Hz.
; Os dados vivem no banco 1 de RAM (paginado em $C000 so durante a leitura).
BANKM       EQU $5B5C
page_home:
        ld a,(home_bank)
page_bank:                      ; A = banco (ROM de 48K sempre selecionada)
        or $10
        ld (BANKM),a
        push bc
        ld bc,$7FFD
        out (c),a
        pop bc
        ret

sound_init:
        xor a
        ld (has128),a
        ; 128K? escrever no banco 1 nao pode alterar o banco 0
        ld a,($C000)
        ld e,a
        ld a,1
        call page_bank
        ld a,($C000)
        ld d,a
        cpl
        ld ($C000),a
        xor a
        call page_bank
        ld a,($C000)
        cp e
        jr z,.is128
        ld a,e                  ; 48K: repor o byte
        ld ($C000),a
        ret
.is128: ld a,1
        call page_bank
        ld a,d
        ld ($C000),a
        ; dados ja presentes (snapshot)? senao, ler o bloco seguinte da fita
        ld a,(SFXSIG)
        cp 'G'
        jr nz,.load
        ld a,(SFXSIG+1)
        cp 'A'
        jr z,.ok
.load:  ld hl,banklist
.nxt:   ld a,(hl)
        cp $FF
        jr z,.ok
        call page_bank
        inc hl
        ld e,(hl)
        inc hl
        ld d,(hl)
        inc hl
        push hl
        ld ix,$C000
        ld a,$FF
        scf
        call $0556              ; LD-BYTES da ROM
        di
        pop hl
        jr nc,.fail
        jr .nxt
.ok:    xor a
        call page_bank
        ld a,1
        ld (has128),a
        ret
.fail:  xor a
        jr page_bank

; A = musica 0..6 do GB ($FF = parar)
;   0 mesa (baixo)  1 mesa (cima)  3 fim de jogo  4 titulo  2,5,6 bonus
play_song:
        ld (cur_song),a
        cp $FF
        jr nz,.go
        xor a
        ld (mus_on),a
        ld (mregs+8),a
        ld (mregs+9),a
        ld (mregs+10),a
        ret
.go:    ld b,a
        ld a,(has128)
        or a
        ret z
        ld a,3
        call page_bank
        ld a,b
        add a,a
        add a,a                 ; *4
        ld l,a
        ld h,0
        ld de,SONGTAB
        add hl,de
        ld e,(hl)
        inc hl
        ld d,(hl)
        inc hl
        ld (mus_ptr),de
        ld e,(hl)
        inc hl
        ld d,(hl)
        ld (mus_loop),de
        xor a
        ld (lz_L),a
        ld (lz_M),a
        ld hl,RING
        ld (lz_wp),hl
        ld a,1
        ld (mus_on),a
        jp page_home

; ------------------------------------------------------------
; MUSICA COMPRIMIDA (banco 3): as 7 musicas a 60 Hz (como no GB), cada frame
; = mascara dos registos que mudam + valores, comprimido em LZ:
;   0LLLLLLL = L literais ; 1MMMMMMM oo oo = copiar M+4 bytes de 'oo' bytes atras
; Janela/anel de 4 KB em $C000-$CFFF do proprio banco 3. A 50 Hz o leitor
; descodifica 1 frame e, de 5 em 5 chamadas, mais 1 (60/50 = 1,2).
lz_get:                         ; A = proximo byte descomprimido (usa HL)
        ld a,(lz_L)
        or a
        jr z,.m
        dec a
        ld (lz_L),a
        ld hl,(mus_ptr)
        ld a,(hl)
        inc hl
        ld (mus_ptr),hl
        jr .st
.m:     ld a,(lz_M)
        or a
        jr z,.tok
        dec a
        ld (lz_M),a
        ld hl,(lz_src)
        ld a,(hl)
        inc hl
        push af
        ld a,h
        and $0F
        or $C0
        ld h,a
        pop af
        ld (lz_src),hl
.st:    ld hl,(lz_wp)
        ld (hl),a
        inc hl
        push af
        ld a,h
        and $0F
        or $C0
        ld h,a
        pop af
        ld (lz_wp),hl
        ret
.tok:   ld hl,(mus_ptr)
        ld a,(hl)
        inc hl
        bit 7,a
        jr nz,.mt
        ld (lz_L),a
        ld (mus_ptr),hl
        jr lz_get
.mt:    and $7F
        add a,4
        ld (lz_M),a
        push de
        ld e,(hl)
        inc hl
        ld d,(hl)
        inc hl
        ld (mus_ptr),hl
        ld hl,(lz_wp)
        or a
        sbc hl,de
        ld a,h
        and $0F
        or $C0
        ld h,a
        ld (lz_src),hl
        pop de
        jr lz_get

mus_frame:                      ; um frame da musica -> mregs
.again: call lz_get
        ld e,a
        call lz_get
        ld d,a
        and e
        inc a
        jr nz,.go
        ld hl,(mus_loop)        ; $FFFF: fim -> repetir o ciclo
        ld (mus_ptr),hl
        xor a
        ld (lz_L),a
        ld (lz_M),a
        jr .again
.go:    ld ix,mregs
        ld b,11
.l:     srl d
        rr e
        jr nc,.s
        call lz_get
        ld (ix+0),a
.s:     inc ix
        djnz .l
        ret

; A = efeito (0..5; $FF = nenhum)
play_sfx:
        cp $FF
        ret z
        ld b,a
        ld a,(has128)
        or a
        ret z
        ld a,1
        call page_bank
        ld a,b
        add a,a
        ld l,a
        ld h,0
        ld de,SFXTAB            ; tabela de efeitos
        add hl,de
        ld e,(hl)
        inc hl
        ld d,(hl)
        ld a,(de)
        inc de
        ld (sfx_left),a
        ld (sfx_ptr),de
        jp page_home

sound_frame:
        ld a,(has128)
        or a
        ret z
        ld a,(mus_on)
        or a
        jr z,.nomus
        ld a,3
        call page_bank
        call mus_frame
        ld a,(mus_acc)
        add a,50                ; 0,195 frames extra por chamada (59,73/50 = 1,195)
        ld (mus_acc),a
        call c,mus_frame
        ld a,(fz_t)             ; GATOR FRENZY: a musica a dobrar (+1 frame)
        or a
        call nz,mus_frame
.nomus: ld a,1
        call page_bank
        ld hl,mregs
        ld de,oregs
        ld bc,11
        ldir
        ld a,(sfx_left)
        or a
        jp z,.out
        dec a
        ld (sfx_left),a
        ; frame comprimido: mascara de 12 bits + valores que mudaram -> sregs
        ld hl,(sfx_ptr)
        ld e,(hl)
        inc hl
        ld d,(hl)
        inc hl
        ld ix,sregs
        ld b,12
.sd:    srl d
        rr e
        jr nc,.ss
        ld a,(hl)
        ld (ix+0),a
        inc hl
.ss:    inc ix
        djnz .sd
        ld (sfx_ptr),hl
        ld ix,sregs             ; IX = registos do efeito
        ld a,(sregs+11)
        ld c,a                  ; canais do efeito
        bit 0,c
        jr z,.nb
        ld a,(ix+0)
        ld (oregs+0),a
        ld a,(ix+1)
        ld (oregs+1),a
        ld a,(ix+8)
        ld (oregs+8),a
        ld b,%00001001
        call mixmerge
.nb:    bit 1,c
        jr z,.nc
        ld a,(ix+2)
        ld (oregs+2),a
        ld a,(ix+3)
        ld (oregs+3),a
        ld a,(ix+9)
        ld (oregs+9),a
        ld b,%00010010
        call mixmerge
.nc:    ld a,c
        and %00001100
        jr z,.out
        ld a,(ix+4)
        ld (oregs+4),a
        ld a,(ix+5)
        ld (oregs+5),a
        ld a,(ix+6)
        ld (oregs+6),a
        ld a,(ix+10)
        ld (oregs+10),a
        ld b,%00100100
        call mixmerge
.out:   call page_home
        ; escrever os 11 registos no AY
        ld hl,oregs
        ld e,0
.w:     ld bc,$FFFD
        out (c),e
        ld a,(hl)
        ld b,$BF
        out (c),a
        inc hl
        inc e
        ld a,e
        cp 11
        jr nz,.w
        ret

mixmerge:                       ; bits B do misturador vem do efeito
        ld a,b
        cpl
        ld d,a
        ld a,(oregs+7)
        and d
        ld d,a
        ld a,(ix+7)
        and b
        or d
        ld (oregs+7),a
        ret

banklist: db 1
        dw BANK1LEN
        db 3
        dw $4000                 ; banco 3 inteiro (musica + mensagens)
        db 4
        dw $4000
        db 6
        dw $4000
        db 7
        dw $4000
        db $FF
has128: db 0
lz_L:   db 0
lz_M:   db 0
lz_src: dw RING
lz_wp:  dw RING
mus_acc: db 0
cur_song: db $FE
mus_hold: db 0
mus_on: db 0
mus_ptr: dw 0
mus_loop: dw 0
sfx_left: db 0
sfx_ptr: dw 0
mregs:  db 0,0,0,0,0,0,0,$3F,0,0,0
oregs:  ds 11
sregs:  ds 12


; no GB a musica muda com a seccao da mesa onde esta a bola
music_rule:
        ld a,(mus_hold)
        or a
        jr z,.r
        dec a
        ld (mus_hold),a
        ret
.r:     ld a,(cam)
        or a
        ld a,1                  ; camara de cima
        jr z,.c
        xor a                   ; camara de baixo
.c:     ld hl,cur_song
        cp (hl)
        ret z
        jp play_song


; ------------------------------------------------------------
; FISGAS (triangulos por cima dos flippers): dao impulso a bola.
; No GB o script da mesa poe FFAE=$80 e FFB1=$1C0 antes do ressalto:
; componente normal = -(3/8)*vn - $1C0.  So a face de dentro do triangulo
; (direcoes de contacto 5-7 na esquerda, 1-3 na direita) da impulso.
SLINGKICK   EQU $01C0
HEADKICK    EQU $0100
sling_check:
        xor a
        ld (kick),a
        ld hl,SLINGKICK
        ld (kickamt),hl
        ; y na mesa (px/2) e x na mesa
        ld a,(posx+1)
        sub 8
        ld c,a
        ld a,(posy+1)
        ld l,a
        ld h,0
        ld a,(cam)
        ld e,a
        ld d,0
        add hl,de
        ld de,-8
        add hl,de
        srl h
        rr l
        ld b,l                  ; B = y/2
        ld a,(game_mode)        ; mesas dos bonus deslocadas 8 px: voltar as coordenadas do GB
        or a
        jr z,.sx
        ld a,c
        add a,8
        ld c,a
.sx:    ld a,b
        ld (byh_c),a
        ld a,c
        ld (bx_c),a
        ; cabecas de crocodilo (GB $490C: FFAE=$80, FFB1=$100, qualquer face)
        ld a,(game_mode)        ; (so na mesa principal)
        or a
        jr z,.hd
        dec a
        jr z,.b1f
        cp 3                    ; zona do topo: flor do meio empurra (GB ~2,6 px/f)
        jp nz,.nh
        ld a,b
        cp 23
        jp c,.no
        cp 34
        jp nc,.no
        ld a,c
        cp 78
        jp c,.no
        cp 100
        jp nc,.no
        ld hl,SLINGKICK
        ld (kickamt),hl
        jp .yes
.b1f:
        ; Bonus Stage 1: meia flor da parede direita ($C30x no GB): 500, som $06,
        ; empurra a bola e fecha-se 10 frames. (C ja em coordenadas do GB)
        ld a,c                  ; (caixa medida no GB: x >= 126, y 52-73)
        cp 126
        jr c,.nh
        ld a,b
        cp 26
        jr c,.nh
        cp 37
        jr nc,.nh
        ld hl,SLINGKICK         ; (medido no GB: sai a ~2,8-3,1 px/frame)
        ld (kickamt),hl
        ld a,1
        ld (kick),a
        ld a,(anim_t+8)
        or a
        ret nz                  ; ja a contar (um ponto por toque)
        ld a,8
        ld b,10
        call anim_start
        ld ix,b1fl_prize
        jp award
.hd:
        ld a,b                  ; sol do meio (GB: empurra a ~2 px/frame)
        cp 19
        jr c,.hd2
        cp 37
        jr nc,.hd2
        ld a,c
        cp 58
        jr c,.hd2
        cp 86
        jr nc,.hd2
        ld hl,SLINGKICK
        ld (kickamt),hl
        jr .yes
.hd2:   ld a,b                  ; as 2 flores (GB: empurram a ~3 px/frame)
        cp 95
        jr c,.hd3
        cp 112
        jr nc,.hd3
        ld a,c
        cp 34
        jr c,.hd3
        cp 110
        jr nc,.hd3
        ld hl,SLINGKICK
        ld (kickamt),hl
        jp .yes
.hd3:   ld a,b
        cp 74
        jr c,.nh
        cp 88
        jr nc,.nh
        ld a,c
        cp 30
        jr c,.nh
        cp 112
        jr nc,.nh
        ld hl,HEADKICK
        ld (kickamt),hl
        jr .yes
.nh:    ld a,b
        cp 37
        jr c,.no
        cp 54
        jr c,.yok               ; par de cima (y 74-108)
        cp 109
        jr c,.no
        cp 126
        jr nc,.no               ; par de baixo (y 218-252)
.yok:   ld a,(curdir)
        ld d,a
        ld a,c
        cp 28
        jr c,.no
        cp 52
        jr c,.left
        ld a,(game_mode)        ; nos bonus a fisga direita esta mais a direita
        or a                    ; (GB: x 118-129 em vez de 102-113)
        ld a,c
        jr z,.rm
        sub 16
.rm:    cp 88
        jr c,.no
        cp 112
        jr nc,.no
        ld a,d                  ; direita: direcoes 1-3
        dec a
        cp 3
        jr nc,.no
        jr .yes
.left:  ld a,d                  ; esquerda: direcoes 5-7
        sub 5
        cp 3
        jr nc,.no
.yes:   ld a,1
        ld (kick),a
        ld a,(game_mode)
        or a
        jr z,.anm
        bit 0,a                 ; zona de cima (2) e topo (4): sem desenho
        ret z                   ; (6/7 sao as fisgas dos bonus 1, 3 e 5)
        ld a,c                  ; bonus: objetos 6/7 (C ja em coordenadas do GB)
        cp 70
        ld a,6
        jr c,.bs
        inc a
.bs:    ld b,10
        jp anim_start
.anm:
        ; animacao: lado (C<70 esquerda) e par (B/2 < 80: de cima)
        ld a,c
        cp 70
        ld a,0
        jr c,.sd
        inc a
.sd:    ld e,a
        ld a,b
        cp 80
        ld a,e
        jr nc,.sb
        add a,2                 ; par de cima: objetos 2/3
.sb:    ld b,10
        jp anim_start
.no:    ret


; ------------------------------------------------------------
; BONUS (GB: contador $C0E3 em milhares, BCD ate 99; multiplicador $C0E4 ate 9;
; ambos voltam a 1 em cada bola; no fim da bola paga contador x mult x 1000)
group_hit:
        ld a,(ix+8)
        or a
        ret z
        cp $F0
        jp z,slot_restart
        cp $F1
        jp z,gator_capture
        cp $F8
        jr nz,.nsun
        ld a,9                  ; sol: acende 10 frames (GB: tiles $6A-$6D)
        ld b,10
        jp anim_start
.nsun:  jp nc,pins_hit          ; $F9: os 3 pinos da parede (banco 0, linhas 216+)
        cp $F4
        jr c,.nl
        sub $F4
        jp lane_hit             ; corredores exteriores (luzes)
.nl:    cp $F2
        jr c,.ng
        cp $F4
        jr nc,.ng
        sub $F2-4               ; flores: objetos 4/5, 12 frames
        ld b,12
        jp anim_start
.ng:
        ld b,a
        rrca
        rrca
        rrca
        rrca
        and 15
        ld e,a
        ld d,0
        ld hl,grp_bits
        add hl,de
        ld a,e                  ; coracoes: +400 so quando acende (GB $4D07)
        cp 4
        jr nz,.nh4
        push hl
        push de
        push bc
        call skill_heart
        pop bc
        pop de
        pop hl
        ld a,b
        and 15
        and (hl)
        jr nz,.nh4
        push bc
        push de
        push hl
        ld ix,heart_p400
        call award
        pop hl
        pop de
        pop bc
.nh4:   ld a,b
        and 15
        or (hl)
        ld (hl),a
        push af
        ld a,e
        cp 1
        call z,wg_hit           ; crocodilos da parede: o especial?
        pop af
        ld hl,grp_mask
        add hl,de
        cp (hl)
        ret nz
        ld hl,grp_bits          ; grupo completo: repor e +1 bonus
        add hl,de
        ld a,e
        cp 2                    ; os pinos da parede so voltam a sair passado 1 s
        jr z,.wbd
        ld (hl),0
        jr .wbc
.wbd:   ld a,60
        ld (wb_t),a
.wbc:   ld a,e
        cp 2
        call z,mdoor_open       ; os 3 alvos da parede abrem a porta
        ld a,e
        cp 1
        call z,wg_done          ; os 4 crocodilos da parede
        ld a,e
        cp 4
        call z,hearts_done      ; os 4 coracoes: luzes dos corredores de cima
        ld a,11                 ; som do GB $1A
        call play_sfx
        ld a,1
bonus_add:                      ; A = incremento (BCD)
        ld b,a
        ld a,(bonus)
        cp $99
        ret z
        add a,b
        daa
        jr nc,.ok
        ld a,$99
.ok:    ld (bonus),a
        ld a,1
        ld (bonchg),a
        ret

mult_add:
        ld a,(mult)
        cp 9
        ret z
        inc a
        ld (mult),a
        ld a,1
        ld (bonchg),a
        ret

bonus_reset:
        ld a,1
        ld (bonus),a
        ld (mult),a
        ld (bonchg),a
        ld hl,grp_bits
        ld b,5
.c:     ld (hl),0
        inc hl
        djnz .c
        ret

; pagar o bonus: contador x multiplicador x 1000 (o GB paga 1000 x mult de cada vez)
grp_mask: db 0,$0F,$07,$01,$0F
grp_bits: db 0,0,0,0,0


; ------------------------------------------------------------
; SLOT MACHINE (as 3 caixas do topo). Copiada da rotina $4B0A do banco 1 do GB:
; - 3 rolos ($C0F0-2): simbolo 0..5 (pares = icone inteiro, impares = a meio
;   caminho entre icones), bit 7 = parado.  0 estrela, 2 peixe, 4 crocodilo a dormir
; - fase ($C368) 0..5: o rolo k avanca quando fase = 2k (1 passo a cada 6 frames)
; - temporizador ($C367): ao chegar a 0 para o rolo seguinte (novo valor $20-$2F)
; - um rolo parado num simbolo impar ainda avanca ate ao icone seguinte
; - os 3 parados em icones iguais: +10000 e premio
;     estrela: multiplicador +1, bonus +3     peixe: bonus +3
;     crocodilo: bonus volta a 1
; - acertar no crocodilo do topo direito volta a pr os rolos a rodar
SLOT_X0     EQU 56                  ; x no ecra do 1.o rolo (mesa x=48)
SLOT_Y      EQU 72                  ; y na mesa (so visivel com a camara de cima)

slot_init:                          ; nova bola: rolos parados no simbolo atual (par)
        ld hl,reels
        ld b,3
.l:     ld a,(hl)
        and %00000110
        or $80
        ld (hl),a
        inc hl
        djnz .l
        ld a,$80
        ld (slot_phase),a
        ld a,7
        ld (slot_pend),a
        ret

slot_restart:
        ld hl,reels
        res 7,(hl)
        inc hl
        res 7,(hl)
        inc hl
        res 7,(hl)
        ld hl,slot_phase
        res 7,(hl)
        call rand
        and $0F
        or $70
        ld (slot_timer),a
        ld a,8                      ; som do GB $09
        jp play_sfx

slot_frame:
        ld a,(slot_phase)
        bit 7,a
        ret nz
        ld hl,slot_timer
        dec (hl)
        call z,slot_stop_next
        ld c,0
        call slot_reel
        ld c,1
        call slot_reel
        ld c,2
        call slot_reel
        ld a,(slot_phase)
        inc a
        cp 6
        jr c,.p
        xor a
.p:     ld (slot_phase),a
        ; todos parados em icones (pares)?
        ld hl,reels
        ld b,3
.ck:    ld a,(hl)
        and $81
        cp $80
        ret nz
        inc hl
        djnz .ck
        ld hl,slot_phase
        set 7,(hl)
        ld a,(reels)
        ld hl,reels+1
        cp (hl)
        ret nz
        inc hl
        cp (hl)
        ret nz
        ; premio
        and $06
        jr z,.star
        cp $02
        jr z,.fish
        xor a                       ; crocodilo a dormir: tira todos os savers ($4B5C)
        call sv_all
        inc a                       ; e o bonus volta a 1
        ld (bonus),a
        ld (bonchg),a
        ld a,7                      ; som do GB $05
        jr .pay
.fish:  ld a,225                    ; peixe: todos os savers do jogo ~60 s ($4B73)
        call sv_all
        jr .b3
.star:  call mult_add
.b3:    ld a,3
        call bonus_add
        ld a,10                     ; som do GB $24
.pay:   push af
        ld a,6
        ld b,60
        call border_flash
        pop af
        ld ix,slot_prize
        ld (ix+7),a
        jp award                    ; +10000

sv_all:                         ; A = tempo dos centrais (0: tira todos); laterais iguais
        ld hl,cen_t
        ld (hl),a
        inc hl
        ld (hl),a
        inc hl
        ld (hl),a
        inc hl
        ld (hl),a
        or a
        jr z,.z
        ld a,$FF
.z:     ld (lane_bits),a
        xor a
        ret
slot_prize: db 0,0,0,0,$00,$10,0,0,0
skill_prize: db 0,0,0,0,$00,$25,0,10,0

; C = rolo (0..2): avancar se for a sua vez
slot_reel:
        ld a,(slot_phase)
        ld b,a
        ld a,c
        add a,a
        cp b
        ret nz
        ld hl,reels
        ld b,0
        add hl,bc
        ld d,0
        bit 7,(hl)
        jr z,.adv
        bit 0,(hl)
        ret z                       ; parado num icone
        ld d,$80
.adv:   ld a,(hl)
        and 7
        inc a
        cp 6
        jr c,.ok
        xor a
.ok:    or d
        ld (hl),a
        ld a,1                      ; desenhar este rolo no proximo frame
        inc c
.sh:    dec c
        jr z,.set
        add a,a
        jr .sh
.set:   ld hl,slot_pend
        or (hl)
        ld (hl),a
        ret

slot_stop_next:
        ld hl,reels
        ld b,3
.f:     bit 7,(hl)
        jr z,.stop
        inc hl
        djnz .f
        ret
.stop:  set 7,(hl)
        ld a,(hl)
        inc a
        and 6
        cp 4
        ld a,6                      ; som do GB $02
        jr nz,.s
        ld a,9                      ; som do GB $13
.s:     call play_sfx
        call rand
        and $0F
        or $20
        ld (slot_timer),a
        ret

; desenhar os rolos pendentes (chamado com a bola apagada, so com a camara de cima)
slot_flush:
        ld a,(cam)
        cp CAMBOT
        ret nc                  ; a slot nao se ve com a camara de baixo
        ld a,(slot_pend)        ; um rolo por chamada
        or a
        ret z
        ld c,0
        ld b,1
.r:     rrca
        jr c,.go
        inc c
        sla b
        jr .r
.go:    ld a,b
        cpl
        ld hl,slot_pend
        and (hl)
        ld (hl),a
        call slot_draw          ; todos os pendentes de uma vez (um so por chamada
        ld a,(posy+1)           ; deixava os da direita parados: so o 1.o rodava),
        cp 8+28                 ; menos com a bola no alto do ecra (o frame nao
        ret c                   ; chegava a tempo de a desenhar)
        jr slot_flush

slot_draw:                          ; C = rolo
        ld hl,reels
        ld b,0
        add hl,bc
        ld a,(hl)
        and 7
        add a,8                     ; desenhos 8-15 no espaco escondido
        push bc
        call gapimg                 ; DE = gapbuf
        pop bc
        ld a,c
        add a,a
        add a,a
        add a,a
        add a,a                     ; *16
        add a,SLOT_X0
        ld c,a
        ld a,(cam)
        ld b,a
        ld a,SLOT_Y
        sub b
        ld b,a
        call scraddr
        ld b,16
.l:     ld a,(de)
        ld (hl),a
        inc de
        inc l
        ld a,(de)
        ld (hl),a
        inc de
        dec l
        call downhl
        djnz .l
        ret

reels:      db $80,$80,$80
slot_phase: db $80
slot_timer: db 0
slot_pend:  db 0


; ------------------------------------------------------------
; CROCODILO GRANDE DA DIREITA (GB $42E1/$4317): engole a bola, segura-a
; e cospe-a para cima e para a esquerda a (-3,-3) px/frame.
; GB: bola em X=$80, Y=$13 (seccao 6); temporizador 86, larga aos 32 -> 54 frames
gator_capture:
        ld a,8+128
        ld (posx+1),a
        xor a
        ld (posx),a
        ld (posy),a
        ld a,(cam)
        ld b,a
        ld a,163+8
        sub b
        ld (posy+1),a
        ld hl,-$0300
        ld (velx),hl
        ld (vely),hl
        ld a,54
        ld (hold_t),a
        ld a,12                 ; som do GB $08 ao cuspir
        ld (hold_sfx),a
        ret


; ------------------------------------------------------------
; CABECAS DE CROCODILO (GB $208E, banco 0): cada cabeca tem um temporizador
; que desce de 2 em 2 frames; ao chegar a 0 recomeca em 50 + (0..127).
; Quadros pelos valores do temporizador (tabela $54BE):
;   150,145..70 alterna piscar/normal; 50 normal; 44 meio aberta; 38 aberta;
;   6 meio aberta; 0 normal  -> boca aberta ~64 frames + 12 de cada lado
; Com a boca (meio) aberta, a bola que lhe toca e apanhada (GB $48E6):
;   45 frames presa e +1000; depois: esquerda -> sai pelo crocodilo do canto
;   superior esquerdo; direita -> volta ao lancador; meio -> bonus
HEADY       EQU 152
head_thr:   db 150,145,140,135,130,125,120,115,110,105,100,95,90,85,80,75,70,50,44,38,6,0
head_fmap:  db 0,1,0,1,0,1,0,1,0,1,0,1,0,1,0,1,0, 1,2,3,2,1
head_x:     db 32,64,88                 ; x na mesa
head_w:     db 3,2,3                    ; largura em bytes

heads_frame:
        ld hl,head_tick
        inc (hl)
        bit 0,(hl)
        ret nz
        ld c,0
.h:     push bc
        call head_one
        pop bc
        inc c
        ld a,c
        cp 3
        jr nz,.h
        ret

head_one:                               ; C = cabeca
        ld hl,head_t
        ld b,0
        add hl,bc
        ld a,(hl)
        or a
        jr nz,.dec
        call rand
        and $7F
        add a,50
        ld (hl),a
        ret
.dec:   ld a,(heads_open)       ; GB ($20A3): com o crocodilo especial acertado as
        or a                    ; cabecas ficam de boca meio aberta (tempo $25)
        jr z,.d2
        ld a,(hl)
        cp 37
        ret z
.d2:    dec (hl)
        ld d,(hl)
        ld hl,head_thr
        ld e,0
.f:     ld a,(hl)
        cp d
        jr z,.found
        ret c
        inc hl
        inc e
        jr .f
.found: ld hl,head_fmap
        ld d,0
        add hl,de
        ld a,(hl)
        ; (cai em head_set) A = quadro, C = cabeca
head_set:
        ld hl,head_f
        ld b,0
        add hl,bc
        cp (hl)
        ret z
        ld (hl),a
        push bc
        call head_mask          ; a mascara muda ja (fase logica)
        pop bc
        ; pendente de desenho
        ld a,1
        inc c
.sh:    dec c
        jr z,.ok
        add a,a
        jr .sh
.ok:    ld hl,head_pend
        or (hl)
        ld (hl),a
        ret

; quadro (0..3) da cabeca C -> HL = indice*72
head_idx:
        ld hl,head_f
        ld b,0
        add hl,bc
        ld a,c
        add a,a
        add a,a
        add a,(hl)                      ; c*4+quadro
        jp mul72

; desenhar as cabecas pendentes (fase grafica) e atualizar a mascara
heads_flush:                            ; no maximo uma cabeca por frame
        ld a,(head_pend)
        or a
        ret z
        ld c,0
        ld b,1
.r:     rrca
        jr c,.go
        inc c
        sla b
        jr .r
.go:    ld a,b
        cpl
        ld hl,head_pend
        and (hl)
        ld (hl),a
        jr head_screen

head_prep:                              ; C = cabeca -> hw_tmp, hx_tmp, hoff_tmp
        ld b,0
        ld hl,head_w
        add hl,bc
        ld a,(hl)
        ld (hw_tmp),a
        ld hl,head_x
        add hl,bc
        ld a,(hl)
        ld (hx_tmp),a
        call head_idx                   ; HL = indice*72
        ld (hoff_tmp),hl
        ret

head_mask:                              ; C = cabeca: mascara de colisao
        call head_prep
        ld de,headmask
        call hfetch
        push hl
        ld a,(hx_tmp)
        rrca
        rrca
        rrca
        and 31
        inc a
        ld e,a
        ld d,0
        ld hl,mask+(HEADY+8)*MASKW
        add hl,de
        ex de,hl
        pop hl
        ld b,24
.ml:    push bc
        push hl
        push de
        ld a,(hw_tmp)
        ld c,a
        ld b,0
        ldir
        pop de
        ld hl,MASKW
        add hl,de
        ex de,hl
        pop hl
        ld bc,3
        add hl,bc
        pop bc
        djnz .ml
        ret

head_screen:                            ; C = cabeca: copia rapida para o ecra
        call head_prep
        ld de,headgfx
        call hfetch
        ex de,hl
        ld a,(cam)
        ld b,a
        ld a,HEADY
        sub b
        ld b,a
        ld a,(hx_tmp)
        add a,8
        ld c,a
        call scraddr
        ld a,(hw_tmp)
        cp 3
        ld b,24
        jr nz,.two
.l3:    ld a,(de)
        ld (hl),a
        inc de
        inc l
        ld a,(de)
        ld (hl),a
        inc de
        inc l
        ld a,(de)
        ld (hl),a
        inc de
        dec l
        dec l
        call downhl
        djnz .l3
        ret
.two:   ld a,(de)
        ld (hl),a
        inc de
        inc l
        ld a,(de)
        ld (hl),a
        inc de
        inc de
        dec l
        call downhl
        djnz .two
        ret

hx_tmp:     db 0
hoff_tmp:   dw 0

; captura: chamada depois de um choque; Z = nao apanhou
head_capture_check:
        ld a,(byh_c)
        cp 78
        jr c,.no
        cp 87
        jr nc,.no
        ld a,(bx_c)
        ld c,0
        cp 30
        jr c,.no
        cp 59
        jr c,.got
        inc c
        cp 61
        jr c,.no
        cp 83
        jr c,.got
        inc c
        cp 86
        jr c,.no
        cp 115
        jr nc,.no
.got:   ld hl,head_f
        ld b,0
        add hl,bc
        ld a,(hl)
        cp 2
        jr c,.no
        ; apanhada!
        ld a,c
        inc a
        ld (hold_act),a
        ld a,45
        ld (hold_t),a
        call stop_ball
        ld a,c
        cp 1
        ld a,13                         ; som do GB $0D (cabeca do meio)
        jr z,.s
        ld a,14                         ; som do GB $0F
.s:     ld ix,head_prize
        ld (ix+7),a
        call award                      ; +1000
        or 1
        ret
.no:    xor a
        ret

head_prize: db 0,0,0,0,$00,$01,0,0,0
stop_ball:                      ; bola parada
        ld hl,0
        ld (velx),hl
        ld (vely),hl
        ret

head_t:     db 60,90,120
head_f:     db 1,0,1
head_pend:  db 7
head_tick:  db 0
hw_tmp:     db 3
bx_c:       db 0
byh_c:      db 0
hold_act:   db 0

; ------------------------------------------------------------
; fim de uma captura
hold_end:
        ld a,(hold_act)
        ld b,a
        xor a
        ld (hold_act),a
        ld a,(tilted)           ; TILT: as 3 cabecas da mesa (1-3) so cospem a bola
        or a
        ld a,b
        jr z,.nt
        dec a
        cp 3
        jp c,.sv
        inc a
.nt:    or a
        jp z,.rel
        dec a
        jp z,.tl
        dec a
        jp z,.bonus
        dec a
        jp z,.right             ; 3 = cabeca direita
        dec a
        jr z,.cg                ; 4 = cabeca central
        dec a
        jr z,.b3                ; 5 = buraco do topo -> Bonus Stage 3
        dec a
        jr nz,.ex7              ; 7 = a sair de um bonus: a cabeca central so cospe
.h6:    ld hl,-928              ; 6 = buraco direito da zona de cima
        ld (velx),hl
        call rand
        rrca
        ld hl,-512
        jr nc,.v6
        ld hl,-640
.v6:    ld (vely),hl
        ld a,30
        ld (uh_cool),a
        ret
.b3:    ld a,(tilted)           ; com TILT nao se entra nos bonus: a bola sai do
        or a                    ; buraco como do buraco direito da zona de cima
        jr nz,.h6
        jp bonus3_enter
.ex7:   call cg_start           ; nunca se salta de um bonus para outro: cuspida, e a
        call .spit              ; boca fica fechada ~3 s (a bola que volta logo dos
        ld a,180                ; flippers ressalta na cabeca)
        ld (cg_cool),a
        ret
.cg:    call cg_start
        ; 4 = cabeca central da zona de cima
        ld a,(tilted)           ; (TILT: cospe a bola, o bonus fica para depois)
        or a
        jr nz,.spit
        ld a,(b2_armed)
        or a
        jr z,.spit
        xor a
        ld (b2_armed),a
        call up_reset_left      ; (banco 6) alvos e blocos da esquerda de volta
        jp bonus2_enter
.spit:  ; x=80, y=44, v=(+-160, 768)
        ld a,8+80
        ld (posx+1),a
        ld a,8+44
        ld (posy+1),a
        xor a
        ld (posx),a
        ld (posy),a
.sv:    call rand               ; (tambem a cabeca do meio da mesa com TILT)
        rrca
        ld hl,160
        jr c,.cv
        ld hl,-160
.cv:    ld (velx),hl
        ld hl,768
        ld (vely),hl
        ld a,30
        ld (cg_cool),a
        ld a,3
        jp play_sfx
.right: ; cabeca direita: volta ao lancador (GB $4980 -> $2AA2 indice 3)
        call to_lane
        ld a,15                         ; som do GB $04
        jp play_sfx
.rel:   ld a,(hold_sfx)
        jp play_sfx
.tl:    ; cabeca esquerda: a bola sai pelo crocodilo do canto superior esquerdo
        ; (GB $2AA2 indice 4: x=32, y=32, v=(576,576) ou (512,640)), 86 frames
        ld b,32
        ld hl,32
        call set_tpos
        call rand
        rrca
        ld hl,576
        ld de,576
        jr nc,.v
        ld hl,512
        ld de,640
.v:     ld (velx),hl
        ld (vely),de
        ld a,86
        ld (hold_t),a
        ld a,3                          ; som do GB $07
        ld (hold_sfx),a
        ret
.bonus: jp bonus_enter          ; (com TILT o inicio do hold_end ja cospe a bola)

; B = x na mesa, HL = y na mesa: posicionar a bola (muda de camara se preciso)
set_tpos:
        ld a,b
        add a,8
        ld (posx+1),a
        xor a
        ld (posx),a
        ld (posy),a
        push hl
        ld de,-176
        add hl,de
        ld a,0
        jr nc,.c                        ; y < 176 -> camara de cima
        ld a,CAMBOT
.c:     ld hl,cam
        cp (hl)
        call nz,set_cam
        pop hl
        ld a,(cam)
        ld e,a
        ld d,0
        or a
        sbc hl,de
        ld a,l
        add a,8
        ld (posy+1),a
        ret

to_lane:
        ld a,1
        ld (inlane),a
        xor a
        ld (plunge),a
        ld (posx),a
        ld (posy),a
        ld a,8+152
        ld (posx+1),a
        ld a,LANEY
        ld (posy+1),a
        call stop_ball
        ld a,(cam)
        cp CAMBOT
        ret z
        ld a,CAMBOT
        jp set_cam


; ------------------------------------------------------------
; BONUS STAGE 1 (seccao 8 do GB; logica $20FF, $49B7, $49E6 do banco 1)
; A mesa do bonus vive no banco 7, com o grafico e a mascara nos MESMOS
; enderecos que a mesa principal no banco 0: entrar = paginar o banco 7.
; Desenhada 8 px para a esquerda, para os flippers ficarem nas colunas da
; mesa principal (e o pivo dos flippers do GB, 51/109, passa a 43/101).
; - 3 filas x 8 ovos ($C360-2): cada ovo partido +100 e som $0C
; - um crocodilo anda por cima dos ovos ($C378 x de $1C a $84, 1 px a cada 4 frames)
; - quando os ovos debaixo dele (2 colunas, tabela $58E6) acabam nas 3 filas,
;   cai 2 px a cada 4 frames ate y=$80; 45 frames depois: +10000 e ovos novos
; - a bola entra parada a meio em baixo; 160 frames depois sobe a (+-0,75 , -4) px/f
; - quando cai: volta a mesa principal pelo crocodilo do canto superior esquerdo
GATOR_TOP   EQU $10
bonus_enter:
        ld a,1
        call bon_mark
        xor a
        ld (grp_bits+2),a       ; GB $2762: os alvos da parede recomecam
        call mdoor_close        ; GB ($2762): ao sair da mesa a porta fecha
        ld a,4
        ld b,60
        call border_flash
        ld hl,sling_b1          ; desenhos das fisgas acesas deste bonus (banco 7)
        call anim_bonus
        ld a,1
        ld (game_mode),a
        ld a,7
        ld (home_bank),a
        call page_bank
        ld a,$FF
        ld (fl_pose),a          ; reaplicar as mascaras dos flippers neste banco
        ld (fl_pose+1),a
        call eggs_reset
        xor a
        call set_cam
        call bwall_draw
        ld a,(bonus_cols)
        call play_attr
        ld a,1
        call banner_show
        ld a,2
        call play_song          ; musica do bonus (GB: 2)
        ld a,4
        call show_msg           ; "BONUS STAGE 1"
        ; bola parada em baixo a meio (GB $2AA2 indice 2: x=80 -> 72 aqui, y=144)
        ld b,72
        ld hl,140
        call set_tpos
        call rand
        rrca
        ld hl,192
        jr c,.v
        ld hl,-192
.v:     ld (velx),hl
        ld hl,-1024
        ld (vely),hl
        ld a,160
        ld (hold_t),a
        xor a
        ld (hold_act),a
        ld a,$FF
        ld (hold_sfx),a
        ret

; BONUS STAGE 2: o GB entra pela cabeca central da zona de cima ($4634) quando
; os 5 alvos e o grupo de blocos da esquerda estao completos ($45E9)
bonus2_enter:
        ld hl,sling_b2
        call anim_bonus
        ld a,3
        ld hl,b2_init
        jr bonus_b4
; BONUS STAGE 3: o GB entra pelo buraco da zona do topo ($4473 -> $27DD com $0B)
bonus3_enter:
        ld hl,sling_b3
        call anim_bonus
        ld a,5
        ld hl,b3_init
bonus_b4:                       ; A = modo, HL = preparacao (no banco 4)
        push af
        push hl
        cp 3
        ld a,2                  ; ovos -> bit 1, estrelas -> bit 2
        jr z,.bm
        ld a,4
.bm:    call bon_mark
        pop hl
        pop af
        push af
        ld a,5
        ld b,60
        call border_flash
        pop af
        ld (game_mode),a
        ld (bb_init),hl
        xor a
        ld (fl_xoff),a
        ld a,4
        ld (home_bank),a
        call page_bank
        ld a,$FF
        ld (fl_pose),a
        ld (fl_pose+1),a
        ld hl,(bb_init)
        call jphl               ; descomprimir a mesa e preparar o bonus
        xor a
        call set_cam
        call bwall_draw
        ld a,(game_mode)        ; cor: 3 -> verde+1, 5 -> verde+2
        srl a
        ld e,a
        ld d,0
        ld hl,bonus_cols
        add hl,de
        ld a,(hl)
        call play_attr
        ld a,(game_mode)        ; 3 -> 2, 5 -> 3
        srl a
        inc a
        call banner_show
        ld a,2
        call play_song          ; o GB usa a musica 2 nos bonus
        ld a,(game_mode)
        srl a
        add a,4
        call show_msg           ; "BONUS STAGE 2" / "BONUS STAGE 3"
        ld b,72
        ld hl,140
        call set_tpos
        call rand
        rrca
        ld hl,192
        jr c,.v
        ld hl,-192
.v:     ld (velx),hl
        ld hl,-1024
        ld (vely),hl
        ld a,160
        ld (hold_t),a
        xor a
        ld (hold_act),a
        ld a,$FF
        ld (hold_sfx),a
        ret
jphl:   jp (hl)
bb_init: dw 0

bonus_exit:                     ; GB: a bola cai do bonus para a seccao 2 e e cuspida pela cabeca central
        xor a
        ld (gs_drawn),a
        call show_msg
        call fz_check           ; os 3 bonus visitados: frenesim
        ld a,$FE
        ld (cur_song),a
        ld a,2
        ld (game_mode),a
        ld a,8
        ld (fl_xoff),a
        ld a,8+80
        ld (posx+1),a
        ld a,8+44
        ld (posy+1),a
        call stop_ball
        ld a,7                  ; a cabeca central cospe a bola (nao entra no bonus 2)
        ld (hold_act),a
        ld a,60
        ld (hold_t),a
        call bwall_clear        ; tirar os tijolos da coluna 0
        ld a,PLAYATTR
        call play_attr
        ld a,6
        jr world_switch

; premios usados tambem pela zona de cima (ficam na memoria baixa)
egg_prize:  db 0,0,0,0,$10,$00,0,16,0
round_prize: db 0,0,0,0,$00,$10,0,10,0
b2_armed:   db 0
game_mode:  db 0
home_bank:  db 0
eggbits:    db 0,0,0
eggdirty:   db 0,0,0
gx:         db $50
gy:         db GATOR_TOP
gdir:       db 0
gfall:      db 0
gfall_t:    db 0
gtick:      db 0
gs_drawn:   db 0
gs_pos:     dw 0


; ------------------------------------------------------------
; ZONA DE CIMA DA MESA (seccoes 2-3 do GB, por cima da mesa que ja tinhamos)
; Vive no banco 6, com o grafico e a mascara nos mesmos enderecos da mesa
; principal (como o bonus no banco 7). Linha 0 = topo da mesa; a linha 144 da
; zona de cima e a linha 0 da mesa principal. Flippers 8 px a direita (pivos 51/109).
UPSHIFT     EQU 144
go_upper:                       ; da mesa principal (camara 0) para a zona de cima
        xor a
        ld (grp_bits+2),a       ; GB $2762: os alvos da parede recomecam
        ld a,(mdoor)
        or a
        call nz,mdoor_close
        ld a,(posy+1)
        add a,UPSHIFT
        ld (posy+1),a
        ld a,2
        ld (game_mode),a
        ld a,8
        ld (fl_xoff),a
        ld a,6
        jr world_switch
go_main:                        ; da zona de cima para a mesa principal (camara 0)
        ld a,(posy+1)
        sub UPSHIFT
        ld (posy+1),a
        xor a
        ld (game_mode),a
        ld (fl_xoff),a
        ld a,(posx+1)           ; GB ($25CC): a descer pelo corredor da esquerda
        cp 8+32                 ; (x < 32) a porta abre-se e a bola sai pelo
        ld a,0                  ; crocodilo do canto superior esquerdo
        jr nc,world_switch
        call world_switch
        ld a,1
        call mdoor_set
        ld a,1
        ld (hold_act),a
        ld (hold_t),a
        xor a
        jp set_cam
world_switch:                   ; A = banco
        ld (home_bank),a
        call page_bank
        ld a,$FF
        ld (fl_pose),a          ; reaplicar as mascaras dos flippers no outro banco
        ld (fl_pose+1),a
        xor a
        ld (skill_t),a          ; (exit_boost so existe com o banco 0 ligado)
        call set_cam
        ld a,(game_mode)        ; cor da zona (fundo; desenho a preto)
        ld e,a
        ld d,0
        ld hl,mode_attr
        add hl,de
        ld a,(hl)
        jp play_attr
;              mesa  bonus1 cima   ovos  topo  estrelas
mode_attr:  db $78,  $60,   $68,   $68,  $58,  $70

; verificar se a bola muda de zona (chamado em vez de camcheck)
world_check:
        ld a,(game_mode)
        cp 4
        jr nz,.nt
        ld a,(posy+1)
        cp 8+176
        jp nc,go_up_from_top
        cp 8+148                ; a descer, fora do canal do meio, volta ja a zona de
        ret c                   ; cima (no topo os alvos e blocos de baixo nao partem)
        cp 8+168                ; canal do meio (por cima da cabeca do crocodilo):
        jr c,.d                 ; a bola cai para a boca da cabeca central da zona
        ld a,(posx+1)           ; de cima (GB)
        sub 8+76
        cp 22
        jp c,top_drain
.d:     ld a,(vely+1)           ; (so a descer: a subir acabou de entrar pela porta)
        rla
        ret c
        ld a,(posx+1)
        sub 8+70                ; canal do meio: espera pela boca (y 168)
        cp 28
        jp nc,go_up_from_top
        ret
.nt:    cp 2
        jr z,.up
        ld a,(cam)
        or a
        jp nz,camcheck
        ld a,(posx+1)           ; corredor da esquerda (porta): o topo do corredor
        cp 8+32                 ; e fechado na margem, por isso passa mais cedo
        jr nc,.wu
        ld a,(posy+1)
        cp 8+12
        jp c,go_upper
.wu:    ld a,(posy+1)
        cp 8+4
        jp c,go_upper
        jp camcheck
.up:    ld a,(posx+1)           ; corredor da esquerda: passa para a mesa antes
        cp 8+32                 ; da porta (que la em baixo esta fechada)
        jr nc,.u2
        ld a,(posy+1)
        cp 8+160
        jp nc,go_main
.u2:    ld a,(posy+1)
        cp 8+176
        jp nc,go_main
        cp 8+4
        jp c,go_top
        cp 8+12                 ; pela porta (x >= 136) passa mais cedo: o topo
        ret nc                  ; da porta e fechado na margem
        ld a,(posx+1)
        cp 8+136
        jp nc,go_top
        ret

; ---- blocos (GB $451C: +100 e som $0C por bloco)
upblk_n     EQU 42
cg_cool:    db 0
uh_xy:      dw 0


; ------------------------------------------------------------
; *** NOTA: SE FALTAR MEMORIA, ESTE LETREIRO E A PRIMEIRA COISA A RETIRAR ***
; (decisao do projeto). Para o retirar: apagar sign_flush/sign_digit/sign_dirty,
; a chamada "call sign_flush" na fase grafica e o "ld (sign_dirty),a" em draw_panel.
; O desenho estatico do letreiro na mesa (assets2.py, sign_bit) nao gasta memoria extra.
; ------------------------------------------------------------
; LETREIRO "BONUS 01000x1" da mesa (GB: digitos em sprites, $08A9)
; Celulas de 8x8 na linha y=224 da mesa: dezenas e unidades do contador
; (x=48,56) e multiplicador (x=96); algarismos brancos sobre o letreiro preto.
SIGNY       EQU 224
sign_flush:                     ; fase grafica, so na mesa principal
        ld a,(sign_dirty)
        or a
        ret z
        ld a,(game_mode)
        or a
        ret nz
        xor a
        ld (sign_dirty),a
        ld a,(bonus)
        rrca
        rrca
        rrca
        rrca
        and 15
        ld c,48
        call sign_digit
        ld a,(bonus)
        and 15
        ld c,56
        call sign_digit
        ld a,(mult)
        ld c,96
        jp sign_digit           ; (na zona alta do banco 0)

sign_dirty: db 1

; poses do jacare do buraco (topo): 9 desenhos 32x40 nas colunas escondidas da
; mascara do banco 6 (linhas 16+40k, colunas 24/28). Copia a pose A para PBUF.
pose_want:                      ; A = pose: fase = pares comidos (0-3), 8 = saiu
        ld a,(pg_feed)          ; (vazio); a comer: fase + 4 (GB $542E)
        srl a
        ld b,a
        cp 4
        ld a,8
        ret nc
        ld a,(pg_eat)
        or a
        ld a,b
        ret z
        add a,4
        ret
pose_fetch:
        ld c,a
        and 1
        add a,a
        add a,a
        add a,24+$80            ; coluna (+$80: a linha 16 comeca em $D880)
        ld e,a
        ld a,c
        and 14
        rrca                    ; k = pose/2
        ld b,a
        add a,a
        add a,a
        add a,b                 ; 5k (40 linhas x 32 = $500)
        add a,$D8
        ld d,a
        ld a,6
        call page_bank
        ex de,hl
        ld de,PBUF
        ld b,40
.l:     push bc
        ld bc,4
        ldir
        ld bc,28
        add hl,bc
        pop bc
        djnz .l
        jp page_home


; ------------------------------------------------------------
; CROCODILOS DA PAREDE (baixo): no GB sao sprites ($485B): de perfil enquanto
; nao lhes acertas, de frente depois de acertados (grupo 1 dos alvos).
; Mesa x=8, y=152+16k; desenho (com o fundo) em wallgfx: [k][estado] 16x16.
wall_drawn: db $0F          ; estado desenhado; $0F forca o desenho de todos no arranque
wd_y:       db 0



; ------------------------------------------------------------
; ALVOS DA PAREDE ESQUERDA (de cima, junto a porta): 3 pecas saidas da parede
; (tile $A0 do GB, x 16-23, y 48-71). Ao acertar ($479C) a peca recolhe (tile $7F,
; deixa de bater) e, com as 3, voltam todas ($47D0). Grupo 2 dos alvos.
wbars_drawn: db 0
wb_out:     db 0
wb_y:       db 0

; ------------------------------------------------------------
; LUZES DO TOPO: coracoes (tiles $A1/$B1 do GB) nas 4 posicoes x=40+16k, y=16
hearts_flush:                   ; fase grafica, mesa principal (um coracao por chamada)
        call hearts_want
        and $0F
        ld hl,hearts_drawn
        xor (hl)
        and $0F
        ret z
        ld e,0
        ld c,1
.f:     rrca
        jr c,.got
        inc e
        sla c
        jr .f
.got:   ld a,(hl)
        xor c
        ld (hl),a
        and c
        ld hl,heartgfx
        jr nz,.on
        ld hl,heartoff
.on:    jp heart_draw

heart_draw:                     ; E = luz (0..3), HL = desenho 8x2 bytes
        ld (hd_src),hl
        ld a,e
        add a,a
        add a,5                 ; coluna de byte: (40+16k)/8
        ld (hd_col),a
        ld l,a
        ld h,0
        ld bc,tablegfx+16*20
        add hl,bc
        ld de,(hd_src)
        ld b,8
.t:     ld a,(de)
        ld (hl),a
        inc de
        inc hl
        ld a,(de)
        ld (hl),a
        inc de
        push de
        ld de,19
        add hl,de
        pop de
        djnz .t
        ld a,(cam)
        or a
        ret nz                  ; so visivel com a camara de cima
        ld a,(hd_col)
        inc a                   ; +8 px do ecra
        add a,a
        add a,a
        add a,a
        ld c,a
        ld b,16
        call scraddr
        ld de,(hd_src)
        ld b,8
.s:     ld a,(de)
        ld (hl),a
        inc de
        inc l
        ld a,(de)
        ld (hl),a
        inc de
        dec l
        call downhl
        djnz .s
        ret

hearts_drawn: db $0F
hd_src:     dw 0
hd_col:     db 0


; ------------------------------------------------------------
; Elementos da mesa que mudam de desenho (rolos, cabecas, letreiro, crocodilos
; da parede, coracoes): no maximo um por frame, a vez, para o desenho da bola
; nunca se atrasar (cada um volta a ter vez de 5 em 5 frames = 0,1 s).
decor_flush:
        call wb_pri             ; pinos da parede primeiro; depois a palheta a rodar
        ret nz
        call sun_flush          ; sol a rodar (coracoes completos)
        ret nz
        ld a,(head_pend)        ; as bocas das cabecas primeiro: o que se ve tem de
        or a                    ; ser o que a fisica usa (abrir/fechar decide a captura)
        jp nz,heads_flush
        call anim_flush         ; as animacoes dos bumpers tem prioridade
        ret nz
        ld hl,decor_turn
        ld a,(hl)
        inc a
        cp 7
        jr c,.ok
        xor a
.ok:    ld (hl),a
        or a
        jp z,slot_flush
        dec a
        jp z,heads_flush
        dec a
        jp z,sign_flush
        dec a
        jp z,wall_flush
        dec a
        jp z,wbars_flush
        dec a
        jp z,lanes_flush
        jp hearts_flush
decor_turn: db 0


; ------------------------------------------------------------
; ANIMACOES DOS BUMPERS (GB: fisgas acendem 10 frames - $C32C; flores
; fecham ~12 frames - $C32A). So no ecra: a tabela fica com o desenho normal,
; que serve para repor no fim.  Objetos: y, coluna, largura, altura, desenho aceso.
ANIM_N      EQU 11
animtab:
        INCLUDE "animtab.inc"
anim_t:     ds ANIM_N           ; tempo restante aceso
anim_on:    ds ANIM_N           ; o que esta desenhado (0 normal / 1 aceso)

anim_bonus:                     ; HL = desenhos (esq + dir) das fisgas do bonus
        ld (anim_bp6),hl
        ld de,57
        add hl,de
        ld (anim_bp7),hl
        ld hl,anim_t            ; limpar todas (anim_t e anim_on seguidos)
        ld b,ANIM_N*2
.c:     ld (hl),0
        inc hl
        djnz .c
        ret

anim_start:                     ; A = objeto, B = frames
        ld e,a
        ld d,0
        ld hl,anim_t
        add hl,de
        ld (hl),b
        ret

anim_tick:                      ; fase logica (60 Hz)
        ld hl,anim_t
        ld b,ANIM_N
.l:     ld a,(hl)
        or a
        jr z,.n
        dec (hl)
.n:     inc hl
        djnz .l
        ret

; fase grafica: no maximo um objeto por frame. NZ se desenhou.
anim_flush:
        ld c,0
.f:     ld b,0
        ld hl,anim_t
        add hl,bc
        ld a,(hl)
        or a
        ld a,0
        jr z,.z
        inc a
.z:     ld hl,anim_on
        add hl,bc
        cp (hl)
        jr nz,.go
        inc c
        ld a,c
        cp ANIM_N
        jr nz,.f
        xor a
        ret
.go:    ld (hl),a
        ld (an_lit),a
        ; entrada da tabela: 6 bytes
        ld a,c
        add a,a
        add a,c
        add a,a
        ld e,a
        ld d,0
        ld ix,animtab
        add ix,de
        ; visivel? y no ecra = y - cam
        ld a,(cam)
        ld b,a
        ld a,(ix+0)
        sub b
        jr c,.out
        ld b,a
        add a,(ix+3)
        jr c,.out
        cp 193
        jr nc,.out
        ; origem: aceso -> desenho guardado; normal -> tabela (y*20 + coluna)
        ld a,(an_lit)
        or a
        jr z,.nrm
        ld l,(ix+4)
        ld h,(ix+5)
        ld a,h                  ; desenhos da mesa nas colunas escondidas da
        sub high(mask)          ; mascara ($D6xx-$EFxx): passo 32
        cp $F0-high(mask)
        ld a,32
        jr c,.st
        ld a,(ix+2)
.st:    ld (an_stride),a
        jr .src
.nrm:   push bc
        ld l,(ix+0)
        ld h,0
        add hl,hl
        add hl,hl
        ld d,h
        ld e,l
        add hl,hl
        add hl,hl
        add hl,de
        ld e,(ix+1)
        ld d,0
        add hl,de
        ld de,tablegfx
        add hl,de
        pop bc
        ld a,20
        ld (an_stride),a
.src:   ex de,hl                ; DE = origem
        ld a,(ix+1)
        inc a
        add a,a
        add a,a
        add a,a
        ld c,a                  ; x no ecra
        call scraddr
        ld c,(ix+3)             ; altura
.r:     push de
        push hl
        ld b,(ix+2)
.c:     ld a,(de)
        ld (hl),a
        inc de
        inc l
        djnz .c
        pop hl
        pop de
        ld a,(an_stride)
        add a,e
        ld e,a
        jr nc,.n2
        inc d
.n2:    call downhl
        dec c
        jr nz,.r
        or 1
        ret
.out:   xor a
        ret

an_lit:     db 0
an_stride:  db 0


; ============================================================
; ZONA DO TOPO (seccoes 0-1 do GB): banco 1 (o fim do banco tem os efeitos).
; Linha 0 = topo da mesa; a linha 144 do topo e a linha 0 da zona de cima.
; Entra-se pela PORTA do canto superior direito da zona de cima, que o GB abre
; quando se completa o lado direito ($28B1). Flippers 8 px a direita (como na zona de cima).


; ---- PORTA DA PAREDE ESQUERDA (mesa principal, x 8-23, y 24-47): abre com os
; 3 alvos da parede ($28D1, bit 0 de $C33C) e da passagem para a zona de cima
; pelo corredor da esquerda. Fecha quando a bola sobe.
mdoor:      db 0
mdoor_close:                    ; (sem redesenhar: quem chama muda de ecra)
        xor a
        jr mdoor_set
mdoor_open:
        ld a,1
        call mdoor_set
        ld a,(cam)              ; com a camara de cima ve-se logo
        or a
        ret nz
        jp set_cam
mdoor_set:                      ; A = 0 fechar / 1 abrir: mesa e mascara (banco 0)
        ld (mdoor),a
        ld hl,mdoor_data
        or a
        jr z,.s
        ld hl,mdoor_data+96
.s:     ld b,24
        ld de,tablegfx+24*20+1
        ld ix,mask+(24+8)*MASKW+2
.r:     push bc
        ld a,6
        call page_bank          ; ler 4 bytes do banco 6
        ld b,(hl)
        inc hl
        ld c,(hl)
        inc hl
        ld a,(hl)
        inc hl
        push af
        ld a,(hl)
        inc hl
        push af
        xor a
        call page_bank          ; escrever no banco 0
        pop af
        ld (ix+1),a
        pop af
        ld (ix+0),a
        ld a,b
        ld (de),a
        inc de
        ld a,c
        ld (de),a
        push hl
        ld hl,19
        add hl,de
        ex de,hl
        ld bc,MASKW
        add ix,bc
        pop hl
        pop bc
        djnz .r
        ret

; ---- ciclo da cabeca central: depois de cuspir a bola fica 9 frames fechada,
; 64 aberta, 12 fechada e depois recolhe (como observado no GB)
cg_state:   db 1                ; 0 recolhida, 1 fechada, 2 aberta
cg_t:       db 0
cg_phase:   db 0
cg_start:
        ld a,1
        ld (cg_state),a
        ld (cg_phase),a
        ld a,9
        ld (cg_t),a
        ret
cg_tick:
        ld a,(cg_t)
        or a
        ret z
        dec a
        ld (cg_t),a
        ret nz
        ld a,(cg_phase)
        inc a
        ld (cg_phase),a
        cp 2
        jr nz,.p3
        ld a,2                  ; abre
        ld (cg_state),a
        ld a,64
        ld (cg_t),a
        ret
.p3:    cp 3
        jr nz,.p4
        ld a,1                  ; fecha
        ld (cg_state),a
        ld a,12
        ld (cg_t),a
        ret
.p4:    xor a                   ; recolhe
        ld (cg_state),a
        ret

go_top:
        xor a                   ; (os voadores foram-se)
        ld hl,fl_a
        ld b,16
.z:     ld (hl),a
        inc hl
        djnz .z
        ld a,(posy+1)
        add a,UPSHIFT
        ld (posy+1),a
        ld a,(posx+1)           ; pela porta: entra a direito no corredor do topo
        cp 8+136
        jr c,.nd
        ld a,8+148
        ld (posx+1),a
        ld hl,0
        ld (velx),hl
        ld hl,-$0300
        ld (vely),hl
.nd:
        ld a,4
        ld (game_mode),a
        ld a,1
        call world_switch
        ld hl,0                 ; ecra novo: peixes e criatura por desenhar
        ld (fs_dx),hl           ; (so com o banco 1 ligado: estao la)
        ld (cr_d),hl
        jr door_apply
top_drain:                      ; (GB: apanhada pela cabeca central, que a cospe)
        call go_up_from_top
        ld a,7                 ; vinda do topo: a cabeca so cospe (nunca bonus 2)
        ld (hold_act),a
        ld a,45
        ld (hold_t),a
        ld a,8+80
        ld (posx+1),a
        ld a,8+44
        ld (posy+1),a
        call stop_ball
        ret
go_up_from_top:
        xor a                   ; a flor acesa do topo nao passa para a zona de cima
        ld (anim_t+10),a
        ld (anim_on+10),a
        ; ao sair do topo a porta fecha e o lado direito da zona de cima volta
        ; (aproximacao: no GB o bit 1 de $C33C volta a 0 noutra altura)
        ld a,(posy+1)
        sub UPSHIFT
        ld (posy+1),a
        ld a,2
        ld (game_mode),a
        ld a,6
        call world_switch
        ld a,1                  ; a porta so fecha quando a bola se afastar dela
        ld (door_pend),a        ; (fechar ja prendia a bola que vinha a descer)
        xor a
        jp set_cam

; porta: escrever a mascara e o desenho (fechada/aberta) no banco atual
; zona de cima: linhas 0..23 ; topo: linhas 144..167 ; colunas x 136..151
door_apply:
        ld a,(game_mode)
        cp 2
        ld hl,mask+8*MASKW+18
        ld de,tablegfx+17
        ld bc,door6             ; (zona de cima: dados seguidos, passo 2, blocos de 48)
        ld ix,2
        jr z,.w
        cp 4
        ret nz
        ld hl,mask+(144+8)*MASKW+18
        ld de,tablegfx+144*20+17
        ld bc,DOOR1             ; (topo: nas colunas 30-31 da mascara, passo 32)
        ld ix,32
.w:     ld (dsrc),bc
        ld (dstep),ix
        push de
        ex de,hl                ; DE = destino mascara
        ld hl,(dsrc)            ; blocos: fechada m, aberta m, fechada g, aberta g
        ld a,(door_open)
        call .blk
        ld bc,MASKW
        call .cp
        pop de                  ; DE = destino grafico
        ld hl,(dsrc)
        ld a,(door_open)
        add a,2
        call .blk
        ld bc,20
.cp:    ld a,24
.l:     push af
        ld a,(hl)
        ld (de),a
        inc hl
        inc de
        ld a,(hl)
        ld (de),a
        dec hl
        dec de
        push bc
        ld bc,(dstep)
        add hl,bc
        pop bc
        ex de,hl
        add hl,bc
        ex de,hl
        pop af
        dec a
        jr nz,.l
        ret
.blk:   or a                    ; HL += A blocos (24 linhas de passo dstep)
        ret z
        push bc
        ld b,a
.b:     push bc
        ld bc,(dstep)
        ld a,24
.b2:    add hl,bc
        dec a
        jr nz,.b2
        pop bc
        djnz .b
        pop bc
        ret

door_open:  db 0
dsrc:       dw 0
dstep:      dw 0


; ============================================================
; TOP 5 (como o ecra de pontuacoes do GB): 5 recordes com 3 iniciais.
; Mostrado numa caixa por cima da mesa no fim do jogo; se a pontuacao
; entrar, escolhem-se as iniciais: Z/M mudam a letra, ESPACO aceita.
HS_N        EQU 5
HS_ROW      EQU 5               ; linha de caracteres do topo da caixa (10 linhas)
HS_COL      EQU 3               ; coluna da esquerda (15 colunas de largura)
; entradas: 3 letras (indice na fonte) + 4 bytes BCD
hs_table:
        db 8,1,12,   $00,$00,$50,$00    ; HAL  50000 (valores iniciais)
        db 7,1,20,   $00,$00,$40,$00    ; GAT  40000
        db 16,9,14,  $00,$00,$30,$00    ; PIN  30000
        db 2,1,12,   $00,$00,$20,$00    ; BAL  20000
        db 26,24,19, $00,$00,$10,$00    ; ZXS  10000
hs_pos:     db $FF              ; linha a editar ($FF = nenhuma)
hs_letter:  db 0                ; 0..2
hs_keys:    db 0                ; teclas no frame anterior
hs_show:    db 0                ; caixa no ecra (os desenhos da mesa esperam)
hs_blink:   db 0

; no fim do jogo: entra no TOP 5? -> hs_pos
hs_inv:     db 0

; ---- SAVERS CENTRAIS (GB $C337-$C33A, $4229, $4D6F): cabeca de crocodilo entre os
; flippers de cada zona, solida. Desce 1 a cada 16 frames; abaixo de 15 pisca;
; a 0 desaparece. Zonas: 0 topo, 1 zona de cima, 2 mesa (cima), 3 mesa (baixo).
cen_t:      ds 4
cen_d:      db 0                ; desenhados (bit por zona)
cen_m:      db 0                ; mascaras solidas (bit por zona)
cen_c:      db 0
; (variaveis do saver central no buffer da impressora, livre: o jogo usa a ROM
; de 48K, que nao mexe em $5B00-$5B5B)
cb_src      EQU $5B00
cb_tab      EQU $5B02
cb_sy       EQU $5B04
cb_mode     EQU $5B06
cb_cnt      EQU $5B07
cb_cur      EQU $5B08
cen_r       EQU $5B09
; minijogo do topo (zeradas no arranque)
pg_feed     EQU $5B10           ; peixes comidos (2 por par)
pg_pose     EQU $5B11           ; pose desenhada
cr_on       EQU $5B12
cr_x        EQU $5B13
cr_y        EQU $5B14
cr_vx       EQU $5B15
cr_t        EQU $5B16
cr_d        EQU $5B17           ; (2) x,y desenhados (x = 0: nada)
xs_sh       EQU $5B19
b3_str      EQU $5B1B
xb_on       EQU $5B1C
ex_t        EQU $5B1D           ; explosao da bola extra: 0 nada, 1.. frames           ; EXTRA BALL escrito no topo (no lugar dos jacares das lancas)
pg_eat      EQU $5B1A           ; tempo da pose a comer (GB: 53 frames)
roll_st     EQU $5B1E           ; (3) luzes de passagem da zona de cima: 0/1/2 (GB $C347)
ic_t        EQU $5B21           ; jacarezinhos da zona de cima: tempo do piscar
ic_k        EQU $5B22           ;   e qual se desenha neste frame
PBUF        EQU $5B5D           ; 160 bytes (pose do jacare; depois de BANKM)
; por zona: modo, y (2), ligado (2), desligado (2), coluna, mascara (2)
cen_tab:    db 4
            dw 128,TOPMASK+120*32+28,TOPMASK+136*32+28
            db 9
            dw TOPMASK+136*32+10
            db 2
            dw 128,mask+24,mask+26
            db 9
            dw mask+136*32+10
            db 0
            dw 128,mask+200*32+24,mask+200*32+26
            db 8
            dw mask+136*32+9
            db 0
            dw 272,mask+200*32+24,mask+200*32+28
            db 8
            dw mask+280*32+9
cen_gfx:                        ; (fase grafica: topo, zona de cima e mesa)
        ld hl,cen_c             ; -1 a cada 16 frames do GB (59,7 Hz) = 13,4 nossos:
        ld a,(hl)               ; +19/256 por frame
        add a,19
        ld (hl),a
        jr nc,.nt
        ld hl,cen_t
        ld b,4
.dt:    ld a,(hl)
        or a
        jr z,.z
        dec (hl)
.z:     inc hl
        djnz .dt
.nt:    ld ix,cen_tab
        ld hl,cen_t
        ld c,1
.e:     ld a,(game_mode)
        cp (ix+0)
        jr nz,.nx
        ld a,(hl)               ; mascara: solida enquanto dura (so quando muda)
        or a
        jr z,.m1
        ld a,c
.m1:    ld b,a
        ld a,(cen_m)
        and c
        xor b
        jr z,.dr
        ld a,(cen_m)
        xor c
        ld (cen_m),a
        push hl
        push bc
        ld a,b
        or a
        jr z,.m0
        ld a,$FF
.m0:    ld l,(ix+8)
        ld h,(ix+9)
        ld b,8
.ml:    ld (hl),a
        inc l
        ld (hl),a
        ld de,31
        add hl,de
        djnz .ml
        pop bc
        pop hl
.dr:    ld a,(hl)               ; desenho: ligado, ou a piscar nos ultimos 4 s
        or a
        jr z,.w
        cp 15
        ld a,c
        jr nc,.w
        ld a,(hl)
        and 1
        jr z,.w
        ld a,c
.w:     and c                   ; A = bit se deve estar desenhado
        ld b,a
        ld a,(cen_d)
        and c
        xor b
        jr z,.nx
        ld a,(fl_drew)          ; um flipper ja desenhou neste frame: fica para o seguinte
        or a
        jr nz,.nx
        ld a,(cen_d)
        xor c
        ld (cen_d),a
        push hl
        push bc
        ld a,b
        call cen_draw
        pop bc
        pop hl
.nx:    inc hl
        ld de,10
        add ix,de
        sla c
        bit 4,c
        jp z,.e
        ret
cen_draw:                       ; IX -> zona; A = 0 desligado / outro ligado / $80 repor o topo
        ld b,16
        cp $80
        jr nz,.rw
        ld b,8
.rw:    push bc                 ; B = linhas
        ld l,(ix+3)
        ld h,(ix+4)
        ld b,1                  ; 8 linhas de cima (as pontas dos flippers): OR
        or a
        jr nz,.o
        ld l,(ix+5)
        ld h,(ix+6)
        ld a,1                  ; desligar: os flippers repoem essas linhas
        ld (fl_pend),a
        ld (fl_pend+1),a
        inc b
.o:     ld (cb_src),hl
        ld a,b
        ld (cb_mode),a
        ld l,(ix+1)
        ld h,(ix+2)
        push hl
        add hl,hl
        add hl,hl
        ld d,h
        ld e,l
        add hl,hl
        add hl,hl
        add hl,de
        ld e,(ix+7)
        ld d,0
        add hl,de
        ld de,tablegfx
        add hl,de
        ex (sp),hl              ; (pilha: tabela)
        ld a,(cam)
        ld e,a
        ld d,0
        or a
        sbc hl,de
        ld (cb_sy),hl
        pop de                  ; DE = tabela
        ld hl,(cb_src)          ; HL = origem
        exx
        ld h,0                  ; HL' = ecra (H' = 0: ainda por calcular)
        exx
        pop bc
        ld c,8                  ; C = linhas de cima que restam
.r:     ld a,c
        or a
        jr z,.k
        dec c
        ld a,(cb_mode)
.k:     ex af,af'               ; A' = 0 copiar / 1 OR / 2 nao escrever no ecra
        push bc
        push hl
        ldi
        ldi
        ex de,hl
        ld bc,18
        add hl,bc
        ex de,hl
        ld hl,(cb_sy)
        ld a,h
        or a
        jr nz,.ns
        ld a,l
        cp 192
        jr nc,.ns
        exx
        inc h
        dec h
        jr nz,.hv
        ld b,a
        ld a,(ix+7)
        inc a
        add a,a
        add a,a
        add a,a
        ld c,a
        call scraddr
.hv:    pop de                  ; DE' = origem
        push de
        ex af,af'
        or a
        jr z,.cp
        dec a
        jr nz,.sk
        ld a,(de)
        or (hl)
        ld (hl),a
        inc de
        inc l
        ld a,(de)
        or (hl)
        jr .w
.cp:    ld a,(de)
        ld (hl),a
        inc de
        inc l
        ld a,(de)
.w:     ld (hl),a
        dec l
.sk:    call downhl
        exx
.ns:    ld hl,(cb_sy)
        inc hl
        ld (cb_sy),hl
        pop hl
        ld bc,32
        add hl,bc
        pop bc
        djnz .r
        ld a,1                  ; (as outras animacoes esperam pelo frame seguinte)
        ld (fl_drew),a
        ret


; ---- TOPO: 3 dentes por baixo da cabeca da esquerda (GB $4421): +300 cada; os
; 3: +1 bonus e savers (2 laterais + 1 central). A flor do meio levanta-os outra
; vez. Saver lateral (GB $4260): devolve a bola para cima, +500, desaparece.
; Central (GB $4229): solido, 75 x 16 frames (20 s), pisca nos ultimos 4 s.
; Comer um par de peixes tira os savers. Desenhos nas colunas 25-29 da mascara.
TG_DN       EQU TOPMASK+104*32+25
TG_UP       EQU TOPMASK+136*32+25
SV_CEN      EQU TOPMASK+120*32+28 ; central 16x16: ligado; +16 linhas: desligado
gb_src:     dw 0
gb_yc:      dw 0
gb_w:       db 0
; HL = origem (passo 32), D = y, E = coluna, B = linhas, C = largura: mesa e ecra
gblit:  ld (gb_src),hl
        ld (gb_yc),de
        ld a,c
        ld (gb_w),a
.r:     push bc
        ld de,(gb_yc)
        ld l,d
        ld h,0
        add hl,hl
        add hl,hl
        ld b,h
        ld c,l
        add hl,hl
        add hl,hl
        add hl,bc
        ld b,0
        ld c,e
        add hl,bc
        ld bc,tablegfx
        add hl,bc
        push hl
        ld b,d
        ld a,e
        inc a                   ; (margem de 8 no ecra)
        add a,a
        add a,a
        add a,a
        ld c,a
        call scraddr
        pop de
        ld bc,(gb_src)
        ld a,(gb_w)
.c:     push af
        ld a,(bc)
        ld (de),a
        ld (hl),a
        inc bc
        inc de
        inc l
        pop af
        dec a
        jr nz,.c
        ld hl,(gb_src)
        ld bc,32
        add hl,bc
        ld (gb_src),hl
        ld hl,gb_yc+1
        inc (hl)
        pop bc
        djnz .r
        ret
tg_draw:                        ; C = dente (0-2), A = 0 levantado / 1 derrubado
        ld hl,TG_UP
        or a
        jr z,.u
        ld hl,TG_DN
.u:     ld b,16
        ld a,c
        or a
        jr z,.o
        ld b,8
        ld de,16*32
        add hl,de
        dec a
        jr z,.o
        ld de,8*32
        add hl,de
.o:     ld a,c
        add a,4
        ld e,a
        ld d,32
        ld c,1
        jr gblit
top_sv:                         ; (topo, uma vez por frame)
        ld a,(tz_tgt)           ; os 3 dentes em baixo: a flor do meio levanta-os
        cp 7
        jr nz,.cen
        ld a,(anim_t+10)
        or a
        jr z,.cen
        xor a
        ld (tz_tgt),a
        ld c,a
.up:    push bc
        xor a
        call tg_draw
        pop bc
        inc c
        ld a,c
        cp 3
        jr nz,.up
.cen:   ret


; ---- TOPO: crocodilos com asas (GB). A cada par de peixes (1.o a 3.o) saem dois do buraco:
; A voa para a esquerda (0,75 px/frame, a balancar) e sai do ecra; B desce aos
; ziguezagues (x 78-140) ate aos flippers. Acertar-lhes: +100, a bola ressalta.
; Desenhos (4: asas 1/2, esquerda/direita) nas colunas 26-27 da mascara do topo.
FLY_GFX     EQU TOPMASK+120*32+26
; por voador: vivo, x, y, dx, x desenhado (0 = nada), y desenhado, origem (2)
fl_a:       ds 8
fl_b:       ds 8
fl_init:    db 1,100,58,-1         ; (so os campos vivos de A e de B)
            db 2,106,26,2
fl_feed:    db 0
fl_t:       db 0
fl_p100:    db 0,0,0,0,$10,$00,0,17,0
top_fx:                         ; fase grafica do topo
        call pit_gfx
        call top_sv
        ld a,(pg_feed)          ; o 1.o par de peixes acabou de ser comido?
        ld hl,fl_feed
        cp (hl)
        ld (hl),a
        jr z,.n
        bit 0,a                 ; um par comido: tira os savers
        jr nz,.n
        ld hl,lane_bits
        res 6,(hl)
        res 7,(hl)
        ld hl,cen_t
        ld (hl),0
        dec a                   ; pares 1, 2 e 3 (2/4/6): saem 2 voadores (GB; no 4.o sai
        cp 6                    ; a criatura; 0 = recomeco depois da bola extra)
        jr nc,.n
        ld hl,fl_init           ; so os campos vivos (0-3): os do desenho (4-7)
        ld de,fl_a              ; ficam, para o desenho dos voadores que ainda
        ld bc,4                 ; voam ser apagado (XOR); antes ficava um fantasma
        ldir
        ld de,fl_b
        ld c,4
        ldir
.n:     ld hl,fl_t
        inc (hl)
        ld ix,fl_a              ; um voador por frame (A nos pares, B nos impares),
        ld a,(hl)               ; com passos a dobrar: o tempo de desenho fica a metade
        rra
        jr nc,fly1
        ld ix,fl_b
fly1:   ld a,(ix+4)             ; apagar o desenho antigo (XOR)
        or a
        jr z,.ne
        ld b,a
        ld c,(ix+5)
        ld e,(ix+6)
        ld d,(ix+7)
        call xspr
        ld (ix+4),0
.ne:    ld a,(ix+0)
        or a
        ret z
        ld a,(fl_t)
        ld c,a
        ld a,(ix+0)             ; tipo: 1 = A, 2 = B
        cp 2
        jr z,.b
        dec (ix+1)              ; A: para a esquerda, 3 px em cada 4 frames
        ld a,c
        and 2
        jr z,.ay
        dec (ix+1)
.ay:    ld a,c                  ; balanco (55/57)
        and 8
        rrca
        rrca
        add a,55
        ld (ix+2),a
        ld a,(ix+1)
        cp 3
        jr c,.kill
        jr .hit
.b:     ld a,c                  ; B: ziguezague (2 px por vez) e desce 1 px a cada 4 frames
        and 2
        jr nz,.bx
        inc (ix+2)
.bx:    ld a,(ix+1)
        add a,(ix+3)
        ld (ix+1),a
        cp 140
        jr c,.b1
        ld (ix+3),-2
.b1:    cp 79
        jr nc,.b2
        ld (ix+3),2
.b2:    ld a,(ix+2)
        cp 150
        jr nc,.kill
.hit:   ld a,(posx+1)           ; a bola acerta-lhe? (centro a menos de 12 px)
        sub 8+8
        sub (ix+1)
        jr nc,.q
        neg
.q:     cp 12
        jr nc,.drw
        ld a,(posy+1)
        sub 8+8
        sub (ix+2)
        jr nc,.q2
        neg
.q2:    cp 12
        jr nc,.drw
        ld hl,(vely)            ; ressalto
        xor a
        sub l
        ld l,a
        sbc a,a
        sub h
        ld h,a
        ld (vely),hl
        push ix
        ld ix,fl_p100
        call award              ; +100
        pop ix
.kill:  ld (ix+0),0
        ret
.drw:   ld a,(ix+3)             ; desenho: asas pelo tempo, lado pelo dx
        and 64                  ; (dx -1: 64, desenhos 2-3 virados a esquerda)
        ld b,a
        ld a,(fl_t)
        and 8
        add a,a
        add a,a
        add a,b                 ; (0/32 asas) + (0/64 lado), em linhas de 16
        ld l,a
        ld h,0
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl               ; desenho k (0-3) -> k*16 linhas*32 = k*512
        ld de,FLY_GFX
        add hl,de
        ex de,hl
        ld (ix+6),e
        ld (ix+7),d
        ld b,(ix+1)
        ld c,(ix+2)
        ld (ix+4),b
        ld (ix+5),c
        jp xspr

; desenhos 16x16 so da mesa principal (parede 0-7, slot 8-15) nas colunas 24-31
; da mascara (banco 0, linhas 80+): copiar o desenho A para gapbuf -> DE
gapbuf:     ds 32
gapimg:
        ld l,a
        and 3
        add a,a
        add a,24
        ld e,a
        ld a,l
        and $FC
        add a,a
        add a,a
        add a,80
        ld l,a
        ld h,0
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        ld d,h
        ld a,l
        or e
        ld e,a
        ld hl,mask
        add hl,de
        ld de,gapbuf
        ld b,16
.l:     ld a,(hl)
        ld (de),a
        inc hl
        inc de
        ld a,(hl)
        ld (de),a
        inc de
        ld a,l
        add a,31
        ld l,a
        jr nc,.n
        inc h
.n:     djnz .l
        ld de,gapbuf
        ret

; ---- BONUS DOS OVOS (GB): ao 5.o toque o bebe sai do ovo e fica a voar ao lado
; dele (15 px para cada lado, 1 px a cada 4 frames, a balancar 5 px, virado
; para onde vai); acertar-lhe da +100 e +500 e o ovo desaparece.
b2_bb:      ds 15               ; por bebe: x, y, lado desenhados (x = 0: nada)
b2_bt:      db 0                ; tempo (0..119)
b2_by2:     db 0                ; y da bola ajustado ao bebe (para b2_one)
b2_sp:      dw 0
b2_bface:   db 0
; C = ovo -> A = x do bebe, E = y (destroi B, D, HL)
b2_bpos:
        ld a,c
        add a,a
        add a,a
        add a,a
        ld b,a
        add a,a
        add a,b
        add a,c                 ; c*25 (cada bebe na sua fase e no seu frame)
        ld b,a
        ld a,(b2_bt)
        add a,b
        cp 120
        jr c,.u
        sub 120
.u:     srl a
        srl a                   ; 0..29
        ld b,0
        cp 15
        jr nc,.rt
        neg
        add a,14                ; a ir para a esquerda: p = 14..0
        jr .p
.rt:    sub 15                  ; a ir para a direita: p = 0..14
        ld b,32
.p:     ld e,a
        ld a,b
        ld (b2_bface),a
        ld a,e                  ; balanco: |p-7| * 3/4
        sub 7
        jr nc,.ab
        neg
.ab:    ld d,a
        srl a
        srl a
        neg
        add a,d
        ld d,a
        ld b,0
        ld hl,b2_pos
        add hl,bc
        add hl,bc
        ld a,(hl)               ; x0
        inc hl
        ld l,(hl)               ; y0
        add a,e
        inc a                   ; x = x0+1+p (como no GB)
        ld h,a
        ld a,l
        sub 3
        add a,d                 ; y = y0-3+balanco
        ld e,a
        ld a,h
        ret
; (b2_one) C = ovo, E = estado -> A = x da bola ajustado; b2_by2 = y ajustado
b2_gx:
        push bc
        push de
        ld a,(b2_by)
        ld (b2_by2),a
        ld a,e
        cp 5
        ld a,(b2_bx)
        jr nz,.r
        call b2_bpos
        ld b,0
        ld hl,b2_pos
        add hl,bc
        add hl,bc
        sub (hl)
        ld d,a                  ; dx = x do bebe - x0
        inc hl
        ld a,e
        sub (hl)
        ld e,a                  ; dy
        ld a,(b2_by)
        sub e
        ld (b2_by2),a
        ld a,(b2_bx)
        sub d
.r:     pop de
        pop bc
        ret
; fase grafica do bonus dos ovos. Cada bebe so e apagado e redesenhado quando
; muda de sitio ou de lado, quando a bola esta perto (o apagar da bola leva
; pixels do bebe) ou quando ha ovos por desenhar (podem tapa-lo).
b2_babies:
        ld hl,b2_bt
        inc (hl)
        ld a,(hl)
        cp 120
        jr c,.t
        ld (hl),0
.t:     ld ix,b2_bb
        ld c,0
.e:     ld a,(ix+0)
        or a
        jr z,.ne                ; nada desenhado
        call b2_st5
        jr nz,.e2               ; ja nao voa: apagar
        ld a,(b2_dirty)
        or a
        jr nz,.e2
        push bc
        call b2_bpos            ; A = x, E = y (pretendidos)
        pop bc
        ld d,a
        cp (ix+0)
        jr nz,.er
        ld a,e
        cp (ix+1)
        jr nz,.er
        ld a,(b2_bface)
        cp (ix+2)
        jr nz,.er
        ld a,(posx+1)           ; bola perto?
        sub 8
        sub d
        add a,24
        cp 48
        jr nc,.ne
        ld a,(posy+1)
        sub 8
        sub e
        add a,24
        cp 48
        jr nc,.ne
.er:    ld a,e                  ; (D, E = posicao pretendida, quando conhecida)
        cp (ix+1)
        jr nz,.e2
        ld a,d
        xor (ix+0)
        and $F8
        jr nz,.e2
        ld (ix+0),a             ; mesmos 3 bytes x 16 linhas: o desenho novo tapa
        jr .ne                  ; o antigo, nao e preciso apagar
.e2:    ld d,(ix+0)
        ld e,(ix+1)
        ld (ix+0),0
        push bc
        call b2_rest
        pop bc
.ne:    call b2_nx
        jr nz,.e
        call b2_fchk            ; um ovo pendente (se nao houve flipper)
        call b2_dchk            ; ovo desenhado com a bola no alto: os bebes apagados
        ret nz                  ; voltam no frame seguinte (a bola nao pisca)
        ld ix,b2_bb
        ld c,0
.d:     ld a,(ix+0)
        or a
        jr nz,.nd               ; continua desenhado
        call b2_st5
        jr nz,.nd
        push bc
        call b2_bpos
        ld (ix+0),a
        ld d,a
        ld (ix+1),e
        ld a,(b2_bface)
        ld (ix+2),a
        call b2_drw
        pop bc
.nd:    call b2_nx
        jr nz,.d
        ret
b2_st5: ld hl,b2_state          ; Z se o ovo C tem o bebe a voar
        ld b,0
        add hl,bc
        ld a,(hl)
        cp 5
        ret
b2_nx:  inc ix                  ; proximo bebe; NZ enquanto houver
        inc ix
        inc ix
        inc c
        ld a,c
        cp B2N
        ret
b2_addrs:                       ; D = x, E = y -> HL = ecra, DE = tabela
        ld b,e
        ld a,d
        add a,8                 ; (margem de 8 no ecra)
        ld c,a
        call scraddr
        push hl
        ld l,e
        ld h,0
        add hl,hl
        add hl,hl
        push hl
        add hl,hl
        add hl,hl
        pop bc
        add hl,bc               ; y*20
        ld a,d
        rrca
        rrca
        rrca
        and 31
        ld c,a
        ld b,0
        add hl,bc
        ld bc,tablegfx
        add hl,bc
        ex de,hl
        pop hl
        ret
b2_rest:                        ; D = x, E = y: 16 linhas x 3 bytes, tabela -> ecra
        call b2_addrs
        ld b,16
.r:     ld a,(de)
        ld (hl),a
        inc de
        inc l
        ld a,(de)
        ld (hl),a
        inc de
        inc l
        ld a,(de)
        ld (hl),a
        dec l
        dec l
        push bc
        ex de,hl
        ld bc,18
        add hl,bc
        ex de,hl
        pop bc
        call downhl
        djnz .r
        ret
b2_drw:                         ; D = x, E = y: tabela OR bebe -> ecra
        ld a,d
        and 7                   ; deslocamento: saltar (7-desl.) blocos de 5 bytes
        neg
        add a,7
        ld c,a
        add a,a
        add a,a
        add a,c
        ld (.j+1),a
        push de
        ld a,(b2_bface)
        ld e,a
        ld d,0
        ld hl,b2baby
        add hl,de
        ld (b2_sp),hl
        pop de
        call b2_addrs           ; HL = ecra, DE = tabela
        ld b,16
.r:     push hl
        ld hl,(b2_sp)
        ld a,(hl)
        inc hl
        ld c,(hl)
        inc hl
        ld (b2_sp),hl
        ld h,a
        ld l,c
        xor a
.j:     jr $+2                  ; (deslocamento escrito acima)
        REPT 7
        srl h
        rr l
        rra
        ENDR
        ld c,a                  ; C = 3.o byte
        ld a,l
        ex af,af'               ; A' = 2.o byte
        ld a,h                  ; A = 1.o byte
        pop hl                  ; ecra
        ex de,hl
        or (hl)
        ex de,hl
        ld (hl),a
        inc de
        inc l
        ex af,af'
        ex de,hl
        or (hl)
        ex de,hl
        ld (hl),a
        inc de
        inc l
        ld a,(de)
        or c
        ld (hl),a
        dec l
        dec l
        ld a,e
        add a,18
        ld e,a
        jr nc,.n
        inc d
.n:     inc h                   ; linha de baixo no ecra
        ld a,h
        and 7
        jr nz,.d
        ld a,l
        add a,32
        ld l,a
        jr c,.d
        ld a,h
        sub 8
        ld h,a
.d:     djnz .r
        ret

SPRGAP      EQU mask+8*MASKW+24 ; mola: 4 desenhos 16x64 nas colunas 24-31 da mascara da mesa
TOPMASK     EQU $D680           ; mascara da zona do topo (banco 1)
FONTGAP     EQU low(TOPMASK)+24
wb_t:   db 0
wb_tick:
        ld a,(wb_t)
        or a
        ret z
        dec a
        ld (wb_t),a
        ret nz
        ld (grp_bits+2),a       ; os 3 pinos voltam a sair
        ret
; coracoes a mostrar: o alvo do skill shot pisca enquanto se lanca
hearts_want:
        ld a,(inlane)
        ld hl,skill_t
        or (hl)
        ld a,(grp_bits+4)
        ret z
        ld a,(head_tick)
        and 8
        ld a,(grp_bits+4)
        ret z
        ld a,(sk_tgt)
        ld b,a
        inc b
        ld a,$80
.s:     rlca
        djnz .s
        ld b,a
        ld a,(grp_bits+4)
        xor b
        ret

; zona de cima: a bola que sobe pelo corredor da porta da mesa chega a um bolso
; fechado; sai por cima, para a zona de cima (no GB fica presa e volta a descer)
pocket_kick:
        ld hl,(vely)
        bit 7,h
        ret z
        ld a,(posx+1)
        cp 8+28
        ret nc
        ld a,(posy+1)
        cp 8+80
        ret c
        cp 8+96
        ret nc
        ld a,8+26
        ld (posx+1),a
        ld a,8+70
        ld (posy+1),a
        ld hl,$0180
        ld (velx),hl
        ld hl,-$0100
        ld (vely),hl
        ret
; ---- empurrao nas portas: a bola que entra a subir numa porta aberta chega
; sempre ao outro lado (porta da esquerda da mesa -> zona de cima; porta da
; zona de cima -> topo)
door_boost:
        ld hl,(vely)
        ld a,(game_mode)
        or a
        jr nz,.u0
        ld a,(mdoor)
        or a
        ret z
        ld a,(cam)
        or a
        ret nz
        ld a,(posx+1)           ; mesa: dentro do corredor da porta empurra sempre
        cp 8+24
        ret nc
        ld a,(posy+1)
        cp 8+50
        ret nc
        jr .b
.u0:    ret
.b:     ld de,$0300             ; pelo menos 3 px/frame para cima
        add hl,de
        bit 7,h
        ret nz                  ; ja vai mais depressa (vy < -3)
        ld hl,-$0300
        ld (vely),hl
        ret
door_pend:  db 0
; ---- empurrar a mesa: a borda pisca a branco e ouve-se um toque (a mesa nao
; se mexe no ecra: mudar a camara fora das 3 posicoes estragava o desenho)
shake_start:
        ld a,7
        ld b,8
        call border_flash
        ld a,1
        jp play_sfx
; ---- MODO FRENESIM ("GATOR FRENZY", nosso): visitar os 3 bonus no mesmo jogo.
; Durante ~30 s: pontos a dobrar, cabecas de boca aberta, todas as luzes dos
; corredores acesas e a borda a mudar de cor.
bon_seen:   db 0                ; bits 0/1/2 = bonus 1 / ovos / estrelas
fz_t:       db 0                ; tempo (x16 passos)
fz_d:       db 0
bon_mark:                       ; A = bit do bonus acabado de visitar
        ld hl,bon_seen
        or (hl)
        ld (hl),a
        ret
fz_check:                       ; a sair de um bonus: os 3 vistos?
        ld a,(bon_seen)
        cp 7
        ret nz
        xor a
        ld (bon_seen),a
        ld a,112                ; ~30 s
        ld (fz_t),a
        ld a,$FF
        ld (lane_bits),a
        ld a,1
        ld (heads_open),a
        ld a,1
        call show_msg           ; GATOR FRENZY
        ld a,19
        jp play_sfx
fz_tick:                        ; (logica, todas as zonas)
        ld a,(fz_t)
        or a
        ret z
        ld hl,fz_d
        inc (hl)
        ld a,(hl)
        and 7                   ; borda a mudar de cor
        jr nz,.n
        ld a,(hl)
        rrca
        rrca
        rrca
        and 7
        out ($FE),a
.n:     ld a,(hl)
        and 15
        ret nz
        ld hl,fz_t
        dec (hl)
        ret nz
        xor a                   ; fim
        out ($FE),a
        ld (heads_open),a
        ret

; ---- SOL A RODAR depois dos 4 coracoes (GB $46BD: $C333=150, uma fase a cada
; 4 frames durante ~10 s; desenhos no banco 6). Mesa: x 56, y 40, 32x32.
sun_t:  db 0
sun_d:  db 0
sun_dr: db $FF                  ; fase desenhada ($FE = mesa normal)
sun_cm: db $FF
sun_tick:                       ; (logica da mesa)
        ld a,(sun_t)
        or a
        ret z
        ld hl,sun_d
        inc (hl)
        ld a,(hl)
        and 3
        ret nz
        ld hl,sun_t
        dec (hl)
        ret
sun_flush:                      ; Z se nao desenhou
        ld a,(cam)
        ld hl,sun_cm
        cp (hl)
        jr z,.c
        ld (hl),a
        ld a,$FF
        ld (sun_dr),a
.c:     ld a,(sun_t)
        or a
        ld b,$FE
        jr z,.w
        and 7
        ld b,a
.w:     ld a,(sun_dr)
        cp b
        jr z,.no
        cp $FF                  ; sem nada desenhado e sem animacao: nada a fazer
        jr nz,.go
        ld a,b
        cp $FE
        jr nz,.go
        ld (sun_dr),a
        jr .no
.go:    ld a,b
        ld (sun_dr),a
        ld a,(cam)
        cp 96
        jr z,.no
        ld a,b
        cp $FE
        jr z,.rest
        rrca                    ; fase * 128
        and $80
        ld e,a
        ld a,b
        srl a
        ld d,a
        ld hl,sunanim
        add hl,de
        ld a,6
        call page_bank
        ld de,4                 ; passo da origem
        call .blit
        call page_home
        or 1
        ret
.rest:  ld hl,tablegfx+40*20+7  ; repor a mesa
        ld de,20
        call .blit
        or 1
        ret
.no:    xor a
        ret
.blit:  ld (sun_step),de        ; (rapido: endereco do ecra so na 1.a linha visivel)
        ld a,(cam)
        neg
        add a,40
        ld c,a                  ; y do ecra da linha 0 (pode ser negativo)
        ld b,32
.k:     ld a,c                  ; saltar as linhas acima do ecra
        cp 192
        jr c,.v
        ld de,(sun_step)
        add hl,de
        inc c
        djnz .k
        ret
.v:     push hl
        push bc
        ld b,c
        ld c,64
        call scraddr
        ex de,hl                ; DE = ecra
        pop bc
        pop hl                  ; HL = origem
.r:     push bc
        ldi
        ldi
        ldi
        ldi
        ld bc,(sun_step)        ; origem: proxima linha
        add hl,bc
        ld bc,-4
        add hl,bc
        dec e
        dec e
        dec e
        dec e
        inc d                   ; ecra: linha de baixo
        ld a,d
        and 7
        jr nz,.n
        ld a,e
        add a,32
        ld e,a
        jr c,.n
        ld a,d
        sub 8
        ld d,a
.n:     pop bc
        djnz .r
        ret
sun_step:   dw 0

; chamar uma rotina do banco 3 (HL) como se fosse o banco de casa; devolve AF
b3run:  ld a,3
        ld (home_bank),a
        call page_bank
        call jphl
        push af
        xor a
        ld (home_bank),a
        call page_bank
        pop af
        ret
hs_check:
        ld hl,hs_check3
        jr b3run
hs_edit:
        ld hl,hs_edit3
        jr b3run

; desenho da palheta (x 120, y 48 da mesa; so com a camara 0 ou 48)
spin_dr:    db $FF
spin_cam:   db $FF
spin_flush:                     ; Z se nao desenhou
        ld a,(cam)
        ld hl,spin_cam
        cp (hl)
        jr z,.c
        ld (hl),a
        ld a,$FF
        ld (spin_dr),a
.c:     ld a,(cam)
        cp 96
        jr z,.no
        ld a,(spin_a+1)
        rrca
        and 7
        ld hl,spin_dr
        cp (hl)
        jr z,.no
        ld (hl),a
        add a,a
        add a,a
        add a,a
        add a,a
        add a,a                 ; *32
        ld e,a
        ld d,0
        ld a,7
        call page_bank
        ld hl,spinner
        add hl,de
        ex de,hl
        ld a,(cam)
        neg
        add a,48
        ld b,a                  ; y no ecra
        ld c,128                ; x no ecra (120 + 8)
        call scraddr
        ld b,16
.r:     ld a,(de)
        ld (hl),a
        inc de
        inc l
        ld a,(de)
        ld (hl),a
        inc de
        dec l
        call downhl
        djnz .r
        call page_home
        or 1
        ret
.no:    xor a
        ret
dr_jump:                        ; pose de boca aberta (banco 6): 50 linhas, x 56, y 110
        ld a,6
        call page_bank
        ld hl,drjump
        ld b,110
.r:     push bc
        push hl
        ld c,56
        call scraddr
        ex de,hl
        pop hl
        ld bc,8
        ldir
        pop bc
        inc b
        ld a,b
        cp 160
        jr nz,.r
        ld a,7
        jp page_bank
drain_anim:                     ; a animacao corre no banco 7 (banco de casa = 7)
        ld a,7
        ld (home_bank),a
        call page_bank
        call drain_b7
        ld a,6                  ; ecra de pontuacao (GB), no banco 6
        call page_bank
        call score6
        xor a
        ld (home_bank),a
        call page_bank
        ld a,CAMBOT             ; voltar a mesa
        jp set_cam
; ---- BONUS: fisgas, corredores de dentro e de fora (medido no GB, iguais nos 3)
;            x0 larg y0 alt premio
bz_tab: db 26,12, 84,16, 0, 0   ; fisga esq.        10
        db 106,12,84,16, 0, 0   ; fisga dir.        10
        db 16,8,  88,16, 1, 0   ; corredor int. esq 100
        db 120,8, 88,16, 1, 0   ; corredor int. dir 100
        db 0,8,   88,16, 2, 0   ; corredor ext. esq 500
        db 128,16,76,28, 2, 0   ; corredor ext. dir 500
        db 12,16, 2,10,  0, 5   ; canto sup. esq.   (so nas estrelas) 10
        db 124,16,6,14,  0, 5   ; canto sup. dir.   (so nas estrelas)
        db 12,16, 2,10,  0, 3   ; os mesmos cantos no bonus dos ovos
        db 124,16,6,14,  0, 3   ; 10
        db 62,26, 46,24, 2, 5   ; centro das estrelas 500 (so no bonus das estrelas)
BZ_N    EQU 11
bz_in:  ds BZ_N
bz_pr:  db 0,0,0,0,$01,$00,0,$FF,0
        db 0,0,0,0,$10,$00,0,1,0
        db 0,0,0,0,$50,$00,0,1,0
bonus_zones:
        ld a,(posx+1)
        sub 8
        ld c,a
        ld a,(posy+1)
        sub 8
        ld b,a
        ld ix,bz_tab
        ld e,0
.l:     ld d,0
        ld hl,bz_in
        add hl,de
        ld a,c
        sub (ix+0)
        cp (ix+1)
        jr nc,.out
        ld a,b
        sub (ix+2)
        cp (ix+3)
        jr nc,.out
        ld a,(ix+5)             ; so num modo?
        or a
        jr z,.am
        push hl
        ld hl,game_mode
        cp (hl)
        pop hl
        jr nz,.nx
.am:    ld a,(hl)
        or a
        jr nz,.nx
        ld (hl),1
        push bc
        push de
        push ix
        ld a,(ix+4)
        ld e,a
        add a,a
        add a,a
        add a,a
        add a,e                 ; *9
        ld e,a
        ld d,0
        ld ix,bz_pr
        add ix,de
        call award
        pop ix
        pop de
        pop bc
        jr .nx
.out:   ld (hl),0
.nx:    push de
        ld de,6
        add ix,de
        pop de
        inc e
        ld a,e
        cp BZ_N
        jr c,.l
        ret

; ---- LUZES DOS CORREDORES DE FORA (6): 0/1 mesa em cima, 2/3 mesa em baixo,
; 4/5 zona de cima (GB: bits 4-7 e 2-3 de $C33B; sprites $36). Acesas = kickback.
;            x ecra, y mesa, lado (0 esq espelhada / 16 dir)
lane_pos:   db 15,96,0,  137,96,16,  15,240,0,  137,240,16,  31,100,0,  137,100,16,  19,96,0,  137,96,16 ; (x do GB + 8)
lane_wm:    db $FF
lanes_flush:
        ld a,(game_mode)
        ld b,%00001111
        or a
        jr z,.m
        ld b,%00110000
        cp 2
        jr z,.m
        ld b,%11000000
        cp 4
        ret nz
.m:     ld a,b
        ld (ln_mask),a
        ld a,(game_mode)        ; mudou de mundo ou de camara: redesenhar
        ld hl,lane_wm
        cp (hl)
        jr nz,.rst
        ld a,(cam)
        ld hl,lane_cam
        cp (hl)
        jr z,.c
.rst:   ld a,(game_mode)
        ld (lane_wm),a
        ld a,(cam)
        ld (lane_cam),a
        xor a
        ld (lane_drawn),a
.c:     ld a,(lane_bits)        ; acesas (os laterais nao tem tempo)
        ld hl,lane_drawn
        xor (hl)
        ld hl,ln_mask
        and (hl)
        ret z
        ld e,0
        ld c,1
.f:     rrca
        jr c,.g
        inc e
        sla c
        jr .f
.g:     ld hl,lane_drawn
        ld a,(hl)
        xor c
        ld (hl),a
        and c
        ld (ln_on),a
        ld a,e                  ; entrada da tabela
        add a,a
        add a,e
        ld e,a
        ld d,0
        ld hl,lane_pos
        add hl,de
        ld a,(hl)
        ld (ln_x),a
        inc hl
        ld b,(hl)               ; y na mesa
        inc hl
        ld a,(hl)
        ld (ln_side),a
        ld a,(cam)
        ld c,a
        ld a,b
        sub c
        ret c
        cp 192-16
        ret nc
        ld (ln_sy),a
        ld l,b
        ld h,0
        add hl,hl
        add hl,hl
        ld d,h
        ld e,l
        add hl,hl
        add hl,hl
        add hl,de
        ld a,(ln_x)
        rrca
        rrca
        rrca
        and 31
        dec a
        ld e,a
        ld d,0
        add hl,de
        ld de,tablegfx
        add hl,de
        push hl
        ld a,(ln_side)
        ld e,a
        ld d,0
        ld hl,lanelight
        add hl,de
        ex de,hl
        ld a,(ln_sy)
        ld b,a
        ld a,(ln_x)
        ld c,a
        call scraddr
        pop ix
        ld b,16
.r:     push bc
        ld a,(ln_on)
        or a
        ld a,(de)
        jr nz,.on
        xor a
.on:    ld c,0                  ; desenho deslocado ao pixel (x & 7): 2 bytes
        ld b,a
        ld a,(ln_x)
        and 7
        jr z,.ns
.sh:    srl b
        rr c
        dec a
        jr nz,.sh
.ns:    ld a,b
        or (ix+0)
        ld (hl),a
        inc l
        ld a,c
        or (ix+1)
        ld (hl),a
        dec l
        pop bc
        inc de
        push de
        ld de,20
        add ix,de
        pop de
        call downhl
        djnz .r
        ret
ln_on:  db 0
ln_x:   db 0
ln_sy:  db 0
ln_side: db 0
ln_mask: db 0
lanelight: incbin "lanelight.bin"
lane_hit:                       ; A = luz 0..7 (mesa cima/baixo, zona de cima, topo)
        ld e,a
        ld b,a
        inc b
        ld a,1
        jr .s
.l:     add a,a
.s:     djnz .l
        ld c,a
        ld hl,lane_bits
        and (hl)
        jr z,.off
        ld a,c
        cpl
        and (hl)
        ld (hl),a
        ld a,c
        and %00001100           ; so os de baixo da mesa principal dao bonus
        jr z,.nb
        ld a,1
        call bonus_add          ; as de baixo: +1 bonus
.nb:    ld l,e                  ; KICKBACK (GB $42C5): a bola vai para um ponto fixo
        ld h,0                  ; do corredor (tabela $60C4) e sobe (vy=$FE00)
        add hl,hl
        ld de,lane_kp
        add hl,de
        ld a,(hl)
        ld (posx+1),a
        inc hl
        ld a,(cam)
        ld c,a
        ld a,(hl)
        sub c
        ld (posy+1),a
        xor a
        ld (posx),a
        ld (posy),a
        ld h,a
        ld l,a
        ld (velx),hl
        ld hl,-$0200
        ld (vely),hl
        ld a,4
        ld b,30
        call border_flash
        ld ix,lane_p500
        jp award
.off:   ld ix,lane_p30
        jp award
lane_kp:    db 16+8,96+8, 132+8,96+8, 11+8,240+8, 133+8,240+8  ; x,y (+8) por luz
            db 27+8,100+8, 133+8,100+8, 11+8,96+8, 133+8,96+8
lane_p500:  db 0,0,0,0,$50,$00,0,12,0
lane_p30:   db 0,0,0,0,$50,$00,0,1,0


heart_p400: db 0,0,0,0,$40,$00,0,$FF,0
hearts_done:                    ; GB $4D07: os 4 coracoes ligam os savers da mesa (cima)
        ld a,150                ; e o sol roda ~10 s (GB $46BD)
        ld (sun_t),a
        push de
        ld a,(lane_bits)
        or %00000011
        ld (lane_bits),a
        ld a,75                 ; e o saver central da mesa (cima) 20 s ($C339)
        ld (cen_t+2),a
.t:     pop de
        ret
sunlit:     incbin "sunlit.bin"   ; sol aceso
; ============================================================
; EXTRAS DO PINBALL GATOR (nao existem no Game Boy)
;  - borda a piscar nos grandes momentos
;  - empurrar a mesa (ESPACO / Kempston cima) com aviso e TILT
;  - salva-bola nos primeiros 8 s de cada bola (uma vez por bola)
;  - skill shot: acertar no crocodilo da slot logo a seguir ao lancamento
brd_t:      db 0
brd_c:      db 0
key_ng:     db 0                ; empurrar (agora)
ng_prev:    db 0
tilt_m:     db 0                ; medidor do abanao
tilt_w:     db 0                ; ja houve aviso nesta bola
tilted:     db 0                ; TILT: flippers mortos ate perder a bola
save_t:     db 0                ; salva-bola (x4 passos)
save_div:   db 0
save_used:  db 0
skill_t:    db 0                ; skill shot (passos)
lpl:        db 0                ; forca da mola no lancamento
exit_arm:   db 0
sk_tgt:     db 0                ; buraco/coracao alvo do skill shot (0..3)
; a bola sai do canal do lancador para o canal de cima: velocidade conforme
; a forca (13 -> 1,2 px/f, cai no buraco da direita; 27 -> 2,9, cai no da esquerda)
; um coracao foi tocado (B = codigo do alvo): o 1.o depois do lancamento decide
skill_heart:
        ld a,(skill_t)
        or a
        ret z
        xor a
        ld (skill_t),a
        ld a,(sk_tgt)
        push bc
        ld c,a
        ld a,b
        and 15
        ld b,c
        inc b
.r:     rrca
        djnz .r
        pop bc
        ret nc
        ld ix,skill_prize
        call award              ; SKILL SHOT +25000
        ld a,11
        call show_msg
        ld a,6
        ld b,80
        jr border_flash         ; amarelo

border_flash:                   ; A = cor, B = frames
        ld (brd_c),a
        ld a,b
        ld (brd_t),a
        ld a,(brd_c)
        out ($FE),a
        ret
border_tick:                    ; (cada frame) pisca e volta a preto
        ld a,(brd_t)
        or a
        ret z
        dec a
        ld (brd_t),a
        jr z,.off
        and 4
        ld a,(brd_c)
        jr nz,.o
.off:   xor a
.o:     out ($FE),a
        ret

extras_tick:                    ; (cada passo de logica, a jogar)
        ld a,(tilt_m)           ; o medidor desce sozinho
        or a
        jr z,.m
        dec a
        ld (tilt_m),a
.m:     ld a,(skill_t)
        or a
        jr z,.s
        dec a
        ld (skill_t),a
        call exit_boost
.s:     ld hl,save_div
        inc (hl)
        ld a,(hl)
        and 3
        jr nz,.n
        ld a,(save_t)
        or a
        jr z,.n
        dec a
        ld (save_t),a
.n:     call sv_ind             ; salva-bola ativo: BALLS a piscar no painel
        ; empurrar
        ld a,(key_ng)
        ld hl,ng_prev
        ld b,(hl)
        ld (hl),a
        or a
        ret z
        ld a,b
        or a
        ret nz                  ; so no momento em que se carrega
        ld a,(tilted)
        or a
        ret nz
        ld a,(inlane)
        or a
        ret nz
        ld a,(hold_t)
        or a
        ret nz
        call shake_start        ; a mesa da um safanao no ecra
        ld hl,(vely)            ; abanao: para cima e um pouco para o lado
        ld de,-$0140
        add hl,de
        ld (vely),hl
        call rand
        and $7F
        sub $40
        ld e,a
        sbc a,a
        ld d,a
        ld hl,(velx)
        add hl,de
        ld (velx),hl
        ld a,(tilt_m)
        add a,55
        jr nc,.c
        ld a,255
.c:     ld (tilt_m),a
        cp 120
        ret c
        ld a,(tilt_w)
        or a
        jr nz,.tilt
        ld a,1
        ld (tilt_w),a
        ld a,9
        call show_msg           ; DANGER
        ld a,2
        ld b,40
        jp border_flash
.tilt:  xor a                   ; TILT: todos os salva-bolas desligados
        ld (save_t),a           ; (o nosso das 8 s, os centrais e os laterais)
        call sv_all
        ld a,1
        ld (tilted),a
        ld a,8
        call show_msg           ; TILT
        ld a,2
        ld b,150
        jp border_flash

; salva-bola ativo (e ainda por usar, sem TILT): "BALLS" e o numero a piscar
; (bit FLASH dos atributos do painel)
sv_ind: ld a,(save_t)
        or a
        jr z,.o
        ld a,(save_used)
        ld hl,tilted
        or (hl)
        ld a,$80
        jr z,.o2
.o:     xor a
.o2:    ld c,a
        ld hl,$5800+15*32+23
        ld b,6
        call .f
        ld hl,$5800+17*32+25
        ld b,3
.f:     ld a,(hl)
        and $7F
        or c
        ld (hl),a
        inc hl
        djnz .f
        ret

; desenhos das cabecas estao no banco 3: copiar um quadro (72 bytes) para hbuf
hfetch: add hl,de
        push bc
        push de
        ld a,3
        call page_bank
        ld de,hbuf
        ld bc,72
        ldir
        call page_home
        pop de
        pop bc
        ld hl,hbuf
        ret
; (hbuf: no arranque tem o codigo que so corre uma vez; depois e o buffer das cabecas)
hbuf:
boot2:  call sound_init         ; carrega os bancos da fita (so num 128K)
        ld a,(has128)
        or a
        jr z,.n48
.k:     xor a                   ; o ecra de carregamento fica ate carregar numa tecla
        in a,($FE)
        cpl
        and $1F
        jr z,.k
        ret
.n48:   ld a,$F4                ; 48K: aviso por baixo do ecra de carregamento e parar
        ld (23739),a            ; (o BASIC desligou o PRINT com POKE 23739,111)
        ld a,2
        call $1601
        ld hl,.msg
.p:     ld a,(hl)
        inc hl
        cp $FF
        jr z,.h
        rst $10
        jr .p
.h:     jr .h
.msg:   db 22,21,7,17,2,16,7,"128K ONLY, NOT 48K",$FF
        ASSERT $ <= hbuf+72
        ORG hbuf+72
; ---- cor da mesa (atributos das colunas 0-20): preto em branco nas mesas
; normais; nos bonus, tinta preta sobre papel de cor
PLAYATTR    EQU $78             ; brilho, papel branco, tinta preta
play_attr:                      ; A = atributo
        ld hl,$5800
        ld b,24
.r:     push bc
        ld b,21
.c:     ld (hl),a
        inc hl
        djnz .c
        ld bc,11
        add hl,bc
        pop bc
        djnz .r
        ret
bonus_cols: db $60,$68,$70      ; bonus 1 verde, 2 ciano, 3 amarelo (com brilho)

plg_div:    db 0
egg_dy:     db 0
heads_open: db 0
wg_sp:      db 1
lane_bits:  db 0
lane_drawn: db 0
lane_cam:   db $FF
; chamar uma rotina do banco 1 (HL) a partir da mesa principal; A, BC, DE passam
b1call: push af
        ld a,1
.pb:    call page_bank
        pop af
        call jphl
        push af
        call page_home
        pop af
        ret
up_lanes:                       ; zona de cima (frame sem flipper): luzes e jacarezinhos
        call lanes_flush
        ld hl,up_icons
b7call: push af                 ; HL = rotina no banco 7
        ld a,7
        jr b1call.pb

uh_cool:    db 0
b1fl_prize: db 0,0,0,0,$50,$00,0,2,0

; edicao das iniciais (chamado em cada passo de logica enquanto hs_pos < 5)
; devolve Z quando terminou
b3_flush:
        ld a,(b3_dirty)
        or a
        ret z
        ld e,0
        ld c,1
.f:     rrca
        jr c,.g
        inc e
        sla c
        jr .f
.g:     ld a,c
        cpl
        ld hl,b3_dirty
        and (hl)
        ld (hl),a
        ld d,0
        ld hl,b3_pos
        add hl,de
        add hl,de
        ld a,(hl)
        ld (b3_x),a
        inc hl
        ld a,(hl)
        ld (b3_y),a
        ld hl,b3_state
        add hl,de
        ld a,(hl)
        ld (b3_st),a
        ld hl,b3_anim
        add hl,de
        ld a,(hl)
        ld (b3_an),a
        ; caixa 24x24 (x-8..x+15, y-8..y+15) montada em PBUF (tabela + estrela
        ; acesa ou crocodilo) e copiada de uma vez para o ecra: sem piscar
        ld a,(b3_y)
        sub 8
        ld b,a
        ld a,(b3_x)
        sub 8
        call b3_tabaddr         ; HL = tabela, DE = ecra
        push de
        ld de,PBUF
        ld bc,24*256+255        ; (os LDI so gastam C: 72 < 255)
.r:     ldi
        ldi
        ldi
        ld a,l
        add a,17
        ld l,a
        jr nc,.r1
        inc h
.r1:    djnz .r
        ld a,(b3_st)
        or a
        jr z,.cp                ; normal: so a tabela
        dec a
        jr z,.gator
        ld hl,b3gfx             ; acesa: 16x16 opaca (linha 8, byte 1)
        ld de,PBUF+8*3+1
        ld bc,16*256+255
.s:     ldi
        ldi
        inc de
        djnz .s
        jr .cp
.gator: ld a,(b3_an)            ; desenho (anim/16)&1; espelhado se anim&64 (esses
        rrca                    ; estao nas colunas escondidas da mascara, b3_mkimg)
        rrca
        rrca
        rrca
        and 1
        ld c,a
        ld a,(b3_an)
        and 64
        jr z,.nm
        ld a,c
        add a,a
        add a,high(mask)
        ld h,a
        ld l,low(mask)+24
        ld a,26
        jr .st
.nm:    ld hl,b3gators
        or c
        jr z,.n0
        ld hl,b3gators+96
.n0:    xor a
.st:    ld (b3_str),a
        ld de,PBUF
        ld b,16
.gr:    push bc
        ld b,3
.gb:    ld a,(de)
        and (hl)                ; mascara
        inc hl
        or (hl)                 ; desenho
        inc hl
        ld (de),a
        inc de
        djnz .gb
        ld a,(b3_str)
        ld c,a
        ld b,0
        add hl,bc
        pop bc
        djnz .gr
.cp:    ld a,1                  ; (as fisgas esperam pelo frame seguinte)
        ld (fl_drew),a
        pop de                  ; ecra
        ld hl,PBUF
        ld bc,24*256+255        ; (os LDI so gastam C)
.c:     ldi
        ldi
        ldi
        dec e
        dec e
        dec e
        ex de,hl
        call downhl
        ex de,hl
        djnz .c
        ret
; os 4 desenhos do crocodilo (2 x normal, 2 x espelhado) para as colunas escondidas
; da mascara do bonus 3 (depois de a descomprimir)
b3_mkimg:
        ld hl,b3gators
        ld de,mask+24+4
        ld b,32
.m:     push bc
        push de
        ld b,3
.mb:    ld a,(hl)
        call rev8
        ld (de),a
        inc hl
        inc de
        ld a,(hl)
        call rev8
        ld (de),a
        inc hl
        dec de
        dec de
        dec de
        djnz .mb
        pop de
        ex de,hl
        ld bc,32
        add hl,bc
        ex de,hl
        pop bc
        djnz .m
        ret

b3_st:      db 0
b3_an:      db 0
b3_gfx_note: ; os 4 desenhos do crocodilo (2 desenhos x 2 lados), 24x16 com mascara
b3gators:   incbin "b3gators.bin"


; ============================================================
; MENU INICIAL: caixa por cima da mesa (como o TOP 5).
;   1 = teclado (Q/O flippers, A lanca)   2 = Kempston (esquerda/fogo, baixo lanca)
;   0 (ou o lancador do controlo escolhido) = jogar
ctrl:       db 0                ; 0 teclado, 1 Kempston
m_keys:     db 0
; logica do menu: devolve NZ para comecar o jogo
menu_keys:
        ld a,(hs_show)
        or a
        jr nz,.md
        ld hl,menu_draw         ; (re)desenhar a caixa se nao estiver no ecra
        call b1call
.md:
        call ss_check           ; Z, X: escolha de nivel
        ret nz
        ld a,(ss_on)
        or a
        jr z,.mk
        xor a                   ; (com a escolha no ecra, as outras teclas nao contam)
        ret
.mk:    ld hl,menu7             ; teclas e Kempston (banco 7): A = 0 nada, 1 mudou, 2 jogar
        call b7call
        or a
        ret z
        dec a
        ret nz                  ; jogar
        ld hl,menu_arrow        ; a seta mudou: so a seta
        call b1call
        xor a
        ret

; cor do painel muda com os pontos: de 50 000 em 50 000
panel_lvl:  db $FF
panel_cols: db $4F,$5F,$57,$47,$0F,$1F,$17,$07    ; papel azul, magenta, vermelho, preto (brilho / normal), tinta branca
panel_color:
        ld a,(score+1)          ; pontos/10 = d5d4 d3d2 d1d0 (BCD em score+1..3)
        ld b,a
        and $F0
        rrca
        ld c,a                  ; dezenas*8
        rrca
        rrca                    ; dezenas*2
        add a,c                 ; dezenas*10
        ld c,a
        ld a,b
        and 15
        add a,c                 ; d5d4 em binario (= pontos / 100 000)
        add a,a
        ld c,a
        ld a,(score+2)
        cp $50
        jr c,.h
        inc c                   ; +1 se passou de mais meio
.h:     ld a,c
        and 7
        ld hl,panel_lvl
        cp (hl)
        ret z
        ld (hl),a
        ld e,a
        ld d,0
        ld hl,panel_cols
        add hl,de
        ld a,(hl)
        ld hl,$5800+21
        ld b,24
.r:     push bc
        ld b,11
.c:     ld (hl),a
        inc hl
        djnz .c
        ld bc,21
        add hl,bc
        pop bc
        djnz .r
        ret




; As mesas dos bonus estao deslocadas 8 px para a esquerda (para os flippers
; ficarem nas colunas da mesa principal), por isso a 1.a coluna do GB (parede de
; tijolos da esquerda) nao cabia. Desenha-se aqui na coluna 0 do ecra.
bwall_draw:
        ld de,bwall
        jr bwall_fill
bwall_clear:
        ld de,0
bwall_fill:                     ; DE = tijolo (8 bytes) ou 0 = limpar
        ld b,0
.r:     push bc
        ld c,0
        call scraddr
        pop bc
        ld a,d
        or e
        jr z,.z
        ld a,b
        and 7
        push de
        add a,e
        ld e,a
        jr nc,.nc
        inc d
.nc:    ld a,(de)
        pop de
.z:     ld (hl),a
        inc b
        ld a,b
        cp 192
        jr nz,.r
        ret
bwall:  db %11111110,%10000001,%10111011,%10100101,%10101111,%10011001,%10101011,%01111111


; ------------------------------------------------------------
; ESCOLHA DE NIVEL (para testar): no menu, carregar Z e depois X.
; 1 mesa, 2 zona de cima, 3 topo, 4-6 bonus 1-3.
ss_on:      db 0                ; caixa da escolha no ecra
ss_z:       db 0                ; ja carregou em Z
ss_keys:    db 0
; chamado pelo menu: NZ = comecar (A = nivel 1..6 em ss_lvl)
ss_check:
        ld bc,$FEFE             ; SHIFT Z X C V
        in a,(c)
        cpl
        and %00000110
        ld e,a
        ld a,(ss_keys)
        cpl
        and e
        ld d,a                  ; acabadas de carregar
        ld a,e
        ld (ss_keys),a
        bit 1,d
        jr z,.nz
        ld a,1                  ; Z
        ld (ss_z),a
.nz:    bit 2,d
        jr z,.nx
        ld a,(ss_z)
        or a
        jr z,.nx
        ld hl,ss_draw
        call b1call            ; Z e depois X: mostrar a escolha
.nx:    ld a,(ss_on)
        or a
        ret z
        ; 1..5 = $F7FE bits 0-4, 6 = $EFFE bit 4
        ld bc,$F7FE
        in a,(c)
        cpl
        and 31
        ld e,a
        ld bc,$EFFE
        in a,(c)
        cpl
        and %00010000
        rlca                    ; bit 5
        or e
        ret z
        ld c,0
.b:     inc c
        rrca
        jr nc,.b
        ld a,c
        ld (ss_lvl),a
        or a                    ; NZ
        ret
ss_lvl:     db 0

; depois de start_game: ir para o nivel escolhido
ss_go:
        xor a
        ld (ss_on),a
        ld (ss_z),a
        ld a,(ss_lvl)
        or a
        ret z
        ld b,a
        xor a
        ld (ss_lvl),a
        ld (inlane),a
        ld a,b
        dec a
        ret z                   ; 1 = mesa (normal)
        dec a
        jp z,bonus_exit         ; 2 = zona de cima (como ao sair de um bonus)
        dec a
        jr nz,.b
        call bonus_exit         ; 3 = topo: zona de cima e sobe pela porta
        ld a,8+4                ; (como uma bola a sair da porta da direita)
        ld (posy+1),a
        ld a,8+148
        ld (posx+1),a
        xor a
        ld (hold_t),a
        ld (hold_act),a
        jp go_top
.b:     dec a
        jp z,bonus_enter        ; 4
        dec a
        jp z,bonus2_enter       ; 5
        jp bonus3_enter         ; 6

; ------------------------------------------------------------
; Bola a tocar num flipper que esta a subir?
; Replica FFAE/FFB0/FFB1 do GB: o angulo vem da posicao do flipper
; (tabela $39C5) e a velocidade de saida da distancia ao pivo ($3A90).
; Saida: NZ se tratou o choque.
flipper_hit:
        ld a,(fl_cool)          ; GB ($32E0/$32EE): depois de uma pancada, 5 frames
        or a                    ; sem nova pancada do flipper
        jr z,.go
        dec a
        ld (fl_cool),a
        xor a
        ret
.go:    ; alguma sonda a tocar? (a ponta da lamina e testada mesmo sem sondas)
        ld hl,hits
        ld b,16
        xor a
.any:   or (hl)
        inc hl
        djnz .any
        ld (fl_anyp),a
        ; ---- teste do GB ($2F5C/$2F9C): a bola tem de estar na caixa do flipper
        ; (x 43-69 esq / 73-100 dir, y 106-132 da seccao) e do lado de baixo da
        ; linha pivo->ponta, a menos de ~6 px (produto vetorial entre 0 e $83)
        ld a,(zone_u)
        call fl_pivy
        jr c,.yok
        ld a,(zone_l)
        call fl_pivy
        jp nc,.no
.yok:   ; B = y da bola - y do pivo (com sinal)
        ld a,b
        ld (fl_dyb),a
        call posx_rel           ; x da bola + 8 (espaco da mascara)
        sub 8
        cp 43
        jp c,.no
        cp 70
        jr c,.left
        cp 77                   ; para la da ponta do esquerdo (x 70-76):
        jr nc,.r0               ;   esquerdo se estiver a subir, senao direito
        ld b,a
        ld a,(fl_move)
        cp $FF
        ld a,b
        jr z,.left
.r0:    cp 101
        jp nc,.no
        ; --- direito: pivo x=101
        ld b,a
        ld a,101
        sub b
        ld (fl_dxb),a           ; px - bx (espelho)
        ld a,(fl_move+1)
        cp $FF
        jp nz,.no
        ld a,1
        ld (fl_side),a
        ld a,(fl_dxb)           ; GB: a lamina so conta ate x 69 (caixa $39E9);
        cp 27                   ; mais longe e so a ponta
        jp nc,.tip
        ld c,1
        call fl_sweep           ; A = estado em que a lamina apanha a bola
        jp nc,.tip
        ld (fl_hits),a          ; (GB: basta o teste da lamina, $2F9C)
        ld a,(fl_dxb)           ; d = 101 - X
        ld c,a
        ld a,(fl_hits)
        call flipang
        neg                     ; espelho
        call fl_near
        jp .apply
.left:  sub 43
        ld (fl_dxb),a           ; bx - px
        ld a,(fl_move)
        cp $FF
        jp nz,.no
        xor a
        ld (fl_side),a
        ld a,(fl_dxb)
        cp 27
        jp nc,.tip
        ld c,0
        call fl_sweep
        jp nc,.tip
        ld (fl_hits),a          ; (GB: basta o teste da lamina, $2F9C)
        ld a,(fl_dxb)           ; d = X - 43 (indice da tabela $3A90)
        ld c,a
        ld a,(fl_hits)
        call flipang
        call fl_near
        jp .apply
        ; ---- PONTA: a bola esta para la da ponta (GB: sai para cima e para fora,
        ; mais fraca quanto mais longe: medido 3,8 / 3,4 / 2,0 px/frame). Angulo da
        ; superficie pelas sondas (como num choque normal), impulso pela tabela com
        ; indice 37 - distancia ao pivo.
.tip:   ; a bola esta perto da PONTA da lamina (estado atual)? (GB: a ponta funciona
        ; como um ponto: a bola sai na direcao ponta->bola, mais fraca quanto mais
        ; longe do pivo; medido no GB 3,8 / 3,4 / 2,0 px/frame)
        ld a,(fl_dxb)
        cp 23                   ; so com a bola para la da ponta (lamina ~21 px)
        jp c,.no
        ld b,a
        ld a,33                 ; impulso: tabela[33 - d] (3,8 px/f logo a seguir a ponta)
        sub b
        ld (fl_tipd),a
        ; ponta (relativa ao pivo, no referencial do flipper esquerdo)
        ld a,(fl_side)
        ld e,a
        ld d,0
        ld hl,fl_state
        add hl,de
        ld a,(hl)
        add a,a
        ld e,a
        ld hl,fliptip
        add hl,de
        ld a,(hl)               ; dx da ponta
        ld hl,fl_dxb
        sub (hl)                ; rx = ponta - bola (no referencial do flipper)
        ld c,a
        ld a,e
        ld e,a
        ld hl,fliptip+1
        add hl,de
        ld a,(hl)               ; dy da ponta
        ld hl,fl_dyb
        sub (hl)
        ld b,a                  ; ry
        ; no direito o referencial esta espelhado: rx troca de sinal
        ld a,(fl_side)
        or a
        jr z,.tl
        xor a
        sub c
        ld c,a
.tl:    ; |rx|+|ry| <= 9 ?
        ld a,c
        bit 7,a
        jr z,.t1
        neg
.t1:    ld d,a
        ld a,b
        bit 7,a
        jr z,.t2
        neg
.t2:    add a,d
        cp 10
        jp nc,.no
        ; sonda mais proxima do vetor (rx,ry): direcao do contacto
        ld hl,probetab
        ld e,0                  ; k
        ld d,$FF                ; melhor distancia
        ld a,0
        ld (fl_bestk),a
.pk:    ld a,(hl)
        sub c
        jr nc,.p1
        neg
.p1:    push af
        inc hl
        ld a,(hl)
        sub b
        jr nc,.p2
        neg
.p2:    inc hl
        ld (fl_tmp),a
        pop af
        push hl
        ld hl,fl_tmp
        add a,(hl)
        pop hl
        cp d
        jr nc,.pn
        ld d,a
        ld a,e
        ld (fl_bestk),a
.pn:    inc e
        ld a,e
        cp 16
        jr nz,.pk
        ld a,(fl_bestk)
        ld e,a
        ld d,0
        ld hl,dirang
        add hl,de
        ld a,(fl_dxb)           ; logo a seguir a ponta (d 23-26) sai menos de lado
        cp 27                   ; (GB: x 66 sai a ~25 graus)
        ld a,(hl)
        jr nc,.ta
        sra a
.ta:    ld e,a
        ld a,(fl_tipd)
        ld c,a
        ld a,e
.apply: ld (curang),a
        ; impulso = tabela[min(max(d,0),27)]
        ld a,c
        bit 7,a
        jr z,.dpos
        xor a
.dpos:  cp 28
        jr c,.dok
        ld a,27
.dok:   add a,a
        ld e,a
        ld d,0
        ld hl,impulse
        add hl,de
        ld e,(hl)
        inc hl
        ld d,(hl)
        ld hl,0
        or a
        sbc hl,de
        ld (ny),hl              ; componente normal = -impulso
        ; cos/sin do angulo
        ld a,(curang)
        call cossin_any
        ; x' = (c*vx + s*vy)/4
        ld de,(velx)
        ld a,(cosv)
        call smul
        push hl
        ld de,(vely)
        ld a,(sinv)
        call smul
        pop de
        add hl,de
        sra h
        rr l
        sra h
        rr l
        ld (nx),hl
        call rotate_back
        ; empurrar a bola para cima enquanto o centro estiver dentro do flipper
        ld b,12
.up:    push bc
        call center_solid
        pop bc
        jr z,.free
        ld a,(posy+1)
        dec a
        ld (posy+1),a
        djnz .up
.free:  ld a,5
        ld (fl_cool),a
        or 1                    ; NZ
        ret
.no:    xor a                   ; Z
        ret


; ---- ajudas do teste geometrico dos flippers
; A = inicio do bloco do flipper (y local+8 da linha 112 do par, $FF = nenhum)
; -> carry se a bola esta na faixa y 106..132 da seccao; B = y bola - y pivo (119)
fl_pivy:
        cp $FF
        jr z,.n
        ld b,a
        ld a,(posy+1)
        sub b                   ; y da bola - 112 (relativo ao bloco)
        add a,6
        cp 27
        ret nc                  ; fora de 106..132
        sub 6+7                 ; y - 119
        ld b,a
        scf
        ret
.n:     or a
        ret


; perto da ponta (d 23..26): a bola sai mais para fora e com menos forca
; (medido no GB: x 66 -> 3,3-3,8 px/f a +24..34 graus; x 68 -> 2,5-3,4 a +34..60)
; A = angulo, C = d -> A e C ajustados
fl_near:
        ld b,a
        ld a,c
        sub 23
        jr nc,.n
        ld a,b
        ret
.n:     inc a                   ; 1..4
        add a,a
        add a,a
        add a,a                 ; *8 (~11 graus por pixel): angulo minimo para fora
        ld e,a
        ld a,(fl_side)
        or a
        jr nz,.r
        ld a,b                  ; esquerdo: angulo = max(lamina, minimo)
        sub e
        jp p,.k                 ; (b - e >= 0 com sinal: fica b)
        ld b,e
        jr .k
.r:     xor a                   ; direito: espelho -> min(lamina, -minimo)
        sub e
        ld e,a
        ld a,e
        sub b
        jp p,.k
        ld b,e
.k:     ld a,33
        sub c
        ld c,a                  ; impulso tabela[33-d]
        ld a,b
        ret

; GB: o flipper sobe 1 estado de cada vez (3 por frame) e o teste e feito em
; cada um. Aqui: testar os estados entre o anterior+1 e o atual (lado C).
; Carry + A = primeiro estado em que a bola fica do lado certo da lamina.
fl_sweep:
        ld b,0
        ld hl,fl_prev
        add hl,bc
        ld a,(hl)
        inc a
        ld (fl_sw),a
        ld hl,fl_state
        add hl,bc
        ld a,(hl)
        ld (fl_swend),a
.l:     ld a,(fl_sw)
        ld hl,fl_swend
        cp (hl)
        jr z,.t
        jr nc,.no
.t:     push af
        call fl_cross
        jr c,.yes
        pop af
        inc a
        ld (fl_sw),a
        jr .l
.yes:   pop af
        scf
        ret
.no:    or a
        ret

; A = estado do flipper (0..17). Produto vetorial do GB:
;   (bx-px)*dyPonta - dxPonta*(by-py)   (dx,dy da ponta: tabela $39A1)
; carry se 0 <= resultado < $84
fl_cross:
        add a,a
        ld e,a
        ld d,0
        ld hl,fliptip
        add hl,de
        ld a,(hl)               ; dx da ponta
        ld (fl_tdx),a
        inc hl
        ld a,(hl)               ; dy da ponta
        ld e,a
        ld a,(fl_dxb)
        call smul88             ; HL = (bx-px)*dy
        push hl
        ld a,(fl_tdx)
        ld e,a
        ld a,(fl_dyb)
        call smul88             ; HL = dx*(by-py)
        ex de,hl
        pop hl
        or a
        sbc hl,de
        ld a,h
        or a
        ret nz                  ; negativo ou >= 256: nao
        ld a,l
        cp $84
        ret

; HL = A * E (com sinal, 8x8 -> 16)
smul88:
        ld h,a
        xor e
        push af                 ; bit 7 = sinal do resultado
        ld a,h
        bit 7,a
        jr z,.a
        neg
.a:     ld h,a
        ld a,e
        bit 7,a
        jr z,.b
        neg
.b:     ld e,a
        ld d,0
        ld l,d
        ld b,8
.m:     add hl,hl
        jr nc,.s
        add hl,de
.s:     djnz .m
        pop af
        bit 7,a
        ret z
        xor a
        sub l
        ld l,a
        sbc a,a
        sub h
        ld h,a
        ret

fl_dxb:     db 0
fl_tipd:    db 0
fl_cool:    db 0
fl_anyp:    db 0
fl_side:    db 0
fl_bestk:   db 0
fl_tmp:     db 0
dirang:     db $C0,$CA,$E0,$F6,$00,$0A,$20,$36,$40,$4A,$60,$76,$80,$8A,$A0,$B6   ; angulo da normal para cada sonda (convencao dos flippers)
fl_prev:    db 0,0
fl_sw:      db 0
fl_swend:   db 0
fl_hits:    db 0
fl_dyb:     db 0
fl_tdx:     db 0
fliptip:    ; tabela $39A1 do GB: ponta do flipper esquerdo (dx,dy) por estado 0..17
        db 20,9, 21,8, 21,7, 21,6, 21,5, 21,4, 21,3, 21,2, 21,1
        db 21,0, 21,-1, 21,-2, 20,-3, 20,-4, 20,-5, 19,-6, 19,-7, 18,-8

; A = estado 0..17 -> A = angulo do flipper esquerdo
flipang:
        ld e,a
        ld d,0
        ld hl,flipangtab
        add hl,de
        ld a,(hl)
        ret

; A = angulo (0..255) -> cosv, sinv (escala 127), via tabela de 64 entradas
cossin_any:
        push af
        rrca
        rrca
        and $3F
        ld e,a
        ld d,0
        ld hl,sintab
        add hl,de
        ld a,(hl)
        ld (sinv),a
        pop af
        add a,$40               ; cos(a) = sin(a+64)
        rrca
        rrca
        and $3F
        ld e,a
        ld d,0
        ld hl,sintab
        add hl,de
        ld a,(hl)
        ld (cosv),a
        ret

; Z se o centro da bola esta livre
center_solid:
        ld a,(posx+1)
        ld c,a
        ld a,(posy+1)
        ld l,a
        ld h,0
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        ld a,c
        rrca
        rrca
        rrca
        and 31
        ld e,a
        ld d,0
        add hl,de
        ld de,(maskbase)
        add hl,de
        ld a,c
        and 7
        ld de,bittab
        add a,e
        ld e,a
        jr nc,.n
        inc d
.n:     ld a,(de)
        and (hl)
        ret

; ------------------------------------------------------------
; Desenhar/apagar a bola (XOR), 8x8 centrada em (mx, my)
; BOLA com mascara (em vez de XOR): guarda o fundo, desenha (fundo AND mascara) OR bola
; e repoe o fundo ao apagar. Assim a bola fica limpa por cima de tudo (ex.: o embolo),
; com um anel branco de 1 px a volta.
draw_ball:
        ld a,(posx+1)
        sub 4
        ld c,a                  ; x ecra
        ld a,(posy+1)
        sub 12
        ld b,a                  ; y ecra
        cp 192-8
        jr c,.vis
        xor a
        ld (bdrawn),a
        ret
.vis:   ld (dbpos),bc
        ld a,1
        ld (bdrawn),a
        call scraddr
        ld a,c
        and 7
        add a,a
        add a,a
        add a,a
        add a,a
        add a,a                 ; *32 (8 linhas x 4 bytes)
        ld e,a
        ld d,0
        push hl
        ld hl,ballmask
        add hl,de
        ex de,hl                ; DE = mascara/bola
        pop hl
        ld ix,ballsave
        ld b,8
.l:     ld a,(hl)               ; byte da esquerda
        ld (ix+0),a
        ex de,hl
        and (hl)                ; mascara
        inc hl
        inc hl
        or (hl)                 ; bola
        dec hl
        ex de,hl
        ld (hl),a
        inc l
        ld a,(hl)               ; byte da direita
        ld (ix+1),a
        ex de,hl
        and (hl)
        inc hl
        inc hl
        or (hl)
        inc hl
        ex de,hl
        ld (hl),a
        dec l
        inc ix
        inc ix
        call downhl
        djnz .l
        ret

erase_ball:
        ld a,(bdrawn)
        or a
        ret z
        xor a
        ld (bdrawn),a
        ld bc,(dbpos)
        call scraddr
        ld de,ballsave
        ld b,8
.l:     ld a,(de)
        ld (hl),a
        inc de
        inc l
        ld a,(de)
        ld (hl),a
        inc de
        dec l
        call downhl
        djnz .l
        ret

ballsave:   ds 16

; graficos pendentes (chamado com a bola apagada)
flush_gfx:
        xor a
        ld (fl_drew),a
        ; no maximo UM flipper por frame (se os dois mudarem, o outro fica para o
        ; frame seguinte: a mascara de colisao ja esta certa, so o desenho atrasa 20 ms)
        ld a,(fl_pend)
        ld hl,fl_pend+1
        and (hl)
        jr z,.one
        ld hl,fl_turn           ; os dois pendentes: alternar
        ld a,(hl)
        xor 1
        ld (hl),a
        jr nz,.right
        jr .left
.one:   ld a,(fl_pend)
        or a
        jr z,.r
.left:  ld a,1
        ld (fl_drew),a
        xor a
        ld (fl_pend),a
        ld c,0
        ld a,(fl_pose)
        ld b,a
        call flip_screen
        jr .spr
.r:     ld a,(fl_pend+1)
        or a
        jr z,.spr
.right: ld a,1
        ld (fl_drew),a
        xor a
        ld (fl_pend+1),a
        ld c,1
        ld a,(fl_pose+1)
        ld b,a
        call flip_screen
.spr:
        ; mola do lancador (so visivel com a camara de baixo)
        ld a,(cam)
        cp CAMBOT
        ret nz
        ld a,(spr_state)
        ld hl,spr_drawn
        cp (hl)
        ret z
        ld (hl),a
        push af
        ld a,1
        ld (fl_drew),a          ; a mola tambem conta (os decorativos esperam)
        pop af
        ; origem: colunas escondidas da mascara (24+2*estado, passo 32)
        add a,a
        add a,low(SPRGAP)
        ld e,a
        ld d,high(SPRGAP)
        ld b,216-CAMBOT
        ld c,152
        call scraddr
        ld b,64
.row:   ld a,(de)
        ld (hl),a
        inc e
        inc l
        ld a,(de)
        ld (hl),a
        dec e
        dec l
        ld a,e
        add a,32
        ld e,a
        jr nc,.nc
        inc d
.nc:    call downhl
        djnz .row
        ret

; mola: estado 0..3 conforme o tempo seguro (GB: muda a cada 4 frames
; a partir do 8.o); ao largar volta 1 estado a cada 2 frames
spring_update:
        ld a,(gstate)
        cp GS_PLAY
        jr nz,.decay
        ld a,(inlane)
        or a
        jr z,.decay
        ld a,(sp_lock)
        or a
        jr nz,.decay
        ld a,(key_sp)
        or a
        jr z,.decay
        ld a,(plunge)
        ld b,0
        cp 7
        jr c,.s
        inc b
        cp 11
        jr c,.s
        inc b
        cp 15
        jr c,.s
        inc b
.s:     ld a,b
        ld (spr_state),a
        ret
.decay: ld hl,spr_tick
        inc (hl)
        bit 0,(hl)
        ret z
        ld a,(spr_state)
        or a
        ret z
        dec a
        ld (spr_state),a
        ret

; B=y, C=x -> HL endereco no ecra
scraddr:
        ld a,b
        and 7
        or $40
        ld h,a
        ld a,b
        rra
        rra
        rra
        and $18
        or h
        ld h,a
        ld a,b
        rla
        rla
        and $E0
        ld l,a
        ld a,c
        rra
        rra
        rra
        and $1F
        or l
        ld l,a
        ret

; ------------------------------------------------------------
hist_l: db 0
hist_r: db 0
key_sp: db 0
inlane: db 0
plunge: db 0
stuckt: db 150
lastx:  db 0
lasty:  db 0
key_l:  db 0
key_r:  db 0
fl_state: db 0,0                ; +0 esq, +1 dir
fl_move:  db 0,0                ; +2: $FF sobe, $80 desce
fl_pose:  db 0,0                ; +4
fl_pend:  db 0,0                ; +6
fl_turn:  db 0
fl_xoff:  db 0
fl_drew:  db 0
curang: db 0
cam:    db 0
kickamt: dw 0
hold_t: db 0
hold_sfx: db 0
bonus:  db 1
mult:   db 1
bonchg: db 1
kick:   db 0
bdrawn: db 0
dbpos:  dw 0
spr_state: db 0
spr_drawn: db 0
spr_tick: db 0
gstate: db 0
gtimer: db 0
balls:  db 0
sp_lock: db 0
hiscore: db 0,0,$50,0
hichg:  db 0
ballchg: db 0
dig_y:  db 0
collided: db 0
bx:     db 0
byh:    db 0
score:  db 0,0,0,0
scorechg: db 1
gate_open: db 0
maskbase: dw mask
zone_u: db 0
zone_l: db 0
posx:   dw 0
posy:   dw 0
velx:   dw 0
vely:   dw 0
nx:     dw 0
ny:     dw 0
cosv:   db 0
sinv:   db 0
msign:  db 0
curdir: db 0
bestlen: db 0
bestdir: db 0
rs_start: db 0
hits:   ds 32

; sondas (dx, dy) - tabela $3A70 do GB, 0=direita, 4=baixo, 8=esquerda, 12=cima
probetab:
        db 4,0, 4,1, 3,3, 1,4, 0,4, -1,4, -3,3, -4,1
        db -4,0, -4,-1, -3,-3, -1,-4, 0,-4, 1,-4, 3,-3, 4,-1
bittab: db $80,$40,$20,$10,$08,$04,$02,$01
cossin: incbin "cossin.bin"
pushtab: incbin "pushout.bin"
gatemask: incbin "gate.bin"
digits: incbin "digits.bin"
heartgfx: incbin "heart.bin"
wbars:  incbin "wbars.bin"     ; 3 alvos da parede: grafico + mascara
ballmask: incbin "ballmask.bin"
flipgfx: incbin "flipgfx.bin"
flipmask: incbin "flipmask.bin"
flipangtab: incbin "flipang.bin"
impulse: incbin "impulse.bin"
sintab: incbin "sin64.bin"
low_end:
        ASSERT low_end <= $C000
        ORG $C000
tablegfx: incbin "table.bin"
mask:   incbin "mask.bin",0,308*32
; ---- linhas 308-319 da mascara da mesa: a bola nunca chega aqui (provado com
; trajetorias iguais com estas linhas cheias de lixo). Codigo so da mesa
; principal (corre com o banco 0 ligado, a partir de decor_flush).
wall_flush:                     ; fase grafica, mesa principal (um crocodilo por chamada)
        call wg_want            ; acertados + o especial a piscar
        ld hl,wall_drawn
        xor (hl)
        and $0F
        ret z                   ; nenhum mudou
        ld e,0
        ld c,1
.f:     rrca
        jr c,.got
        inc e
        sla c
        jr .f
.got:   ld a,(hl)               ; marcar este como desenhado
        xor c
        ld (hl),a
        and c                   ; estado novo deste crocodilo
        ld a,0
        jr z,.d
        inc a
.d:     jp wall_draw

wall_draw:                      ; E = crocodilo, A = estado (0/1)
        ; origem = wallgfx + (k*2+estado)*32
        ld d,a
        ld a,e
        add a,a
        add a,d                 ; desenho k*2+estado (0-7) no espaco escondido
        push de
        call gapimg
        ex de,hl
        pop de
        push hl
        ; tabela: linha 152+16k, coluna 1
        ld a,e
        add a,a
        add a,a
        add a,a
        add a,a
        add a,152
        ld (wd_y),a
        ld l,a
        ld h,0
        add hl,hl
        add hl,hl
        ld b,h
        ld c,l
        add hl,hl
        add hl,hl
        add hl,bc
        ld bc,tablegfx+1
        add hl,bc
        pop de
        push de
        ld b,16
.t:     ld a,(de)
        ld (hl),a
        inc de
        inc hl
        ld a,(de)
        ld (hl),a
        inc de
        push de
        ld de,19
        add hl,de
        pop de
        djnz .t
        pop de
        ; ecra: y = 152+16k - cam (so as linhas visiveis)
        ld a,(cam)
        ld c,a
        ld a,(wd_y)
        sub c
        ld b,a                  ; y no ecra
        ld c,16
.s:     ld a,b
        cp 192
        jr nc,.skip
        push bc
        ld c,16                 ; x no ecra
        call scraddr
        pop bc
        ld a,(de)
        ld (hl),a
        inc de
        inc l
        ld a,(de)
        ld (hl),a
        inc de
        jr .nx
.skip:  inc de
        inc de
.nx:    inc b
        dec c
        jr nz,.s
        ret

wbars_flush:
        ld a,(grp_bits+2)
        and 7
        ld hl,wbars_drawn
        xor (hl)
        and 7
        ret z
        ld e,0
        ld c,1
.f:     rrca
        jr c,.g
        inc e
        sla c
        jr .f
.g:     ld a,(hl)
        xor c
        ld (hl),a
        and c
        ld (wb_out),a           ; NZ = recolhida
        ; origem: wbars + k*16 (8 grafico + 8 mascara)
        ld a,e
        add a,a
        add a,a
        add a,a
        add a,a
        ld l,a
        ld h,0
        ld bc,wbars
        add hl,bc
        push hl
        ; tabela: linha 48+8k, coluna 2 ; mascara: linha 56+8k, byte 3
        ld a,e
        add a,a
        add a,a
        add a,a
        add a,48
        ld (wb_y),a
        ld l,a
        ld h,0
        add hl,hl
        add hl,hl
        ld d,h
        ld c,l
        add hl,hl
        add hl,hl
        ld b,d
        add hl,bc
        ld bc,tablegfx+2
        add hl,bc
        ex de,hl                ; DE = tabela
        pop hl                  ; HL = origem
        push hl
        ld b,8
.t:     ld a,(wb_out)
        or a
        ld a,(hl)
        jr z,.t1
        xor a
.t1:    ld (de),a
        inc hl
        push hl
        ld hl,20
        add hl,de
        ex de,hl
        pop hl
        djnz .t
        ; mascara
        push hl
        ld a,(wb_y)
        add a,8
        ld l,a
        ld h,0
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        ld bc,mask+3
        add hl,bc
        ex de,hl
        pop hl
        ld b,8
.m:     ld a,(wb_out)
        or a
        ld a,(hl)
        jr z,.m1
        xor a
.m1:    ld (de),a
        inc hl
        push hl
        ld hl,MASKW
        add hl,de
        ex de,hl
        pop hl
        djnz .m
        pop hl                  ; origem do grafico outra vez (para o ecra)
        ; ecra: so com as camaras de cima e do meio
        ld a,(cam)
        cp CAMBOT
        ret nc
        ld b,a
        ld a,(wb_y)
        sub b
        ld b,a
        ld c,16+8
        push hl
        call scraddr
        pop de
        ld b,8
.s:     ld a,(wb_out)
        or a
        ld a,(de)
        jr z,.s1
        xor a
.s1:    ld (hl),a
        inc de
        call downhl
        djnz .s
        ret
; (do letreiro BONUS: so corre na mesa principal, com o banco 0 ligado)
sign_digit:                     ; A = algarismo, C = x na mesa
        add a,a
        add a,a
        add a,a
        ld e,a
        ld d,0
        ld hl,digits
        add hl,de
        ex de,hl                ; DE = glifo
        ; mesa: linha SIGNY, coluna x/8
        ld a,c
        rrca
        rrca
        rrca
        and 31
        ld l,a
        ld h,0
        push bc
        ld bc,tablegfx+SIGNY*20
        add hl,bc
        pop bc
        push de
        push hl
        ld b,8
.t:     ld a,(de)
        cpl
        ld (hl),a
        inc de
        push de
        ld de,20
        add hl,de
        pop de
        djnz .t
        pop hl
        pop de
        ; ecra (visivel com as camaras do meio e de baixo)
        ld a,(cam)
        cp 40
        ret c
        ld b,a
        ld a,SIGNY
        sub b
        ld b,a
        ld a,c
        add a,8
        ld c,a
        call scraddr
        ld b,8
.s:     ld a,(de)
        cpl
        ld (hl),a
        inc de
        call downhl
        djnz .s
        ret

main_hi_end0:
; ---- 3 PINOS DA PAREDE (mesa, de cima): o GB conta o toque de qualquer lado; aqui
; escolhe-se o pino ainda saido que a bola toca (os recolhidos ja nao batem).
; Codigo nas colunas 24-31 das linhas 216-232 da mascara da mesa (a bola nunca la chega).
; (fica no lugar do incbin da mascara: os bytes $FF dessas colunas sao substituidos)
        ORG mask+216*32+24
pins_hit:
        ld a,(posy+1)
        ld hl,cam
        jr pins_r217
        ASSERT $ <= mask+216*32+32
        ORG mask+217*32+24
pins_r217:
        add a,(hl)
        sub 8
        ld c,a                  ; C = y do centro da bola (mesa)
        jr pins_r218
        ASSERT $ <= mask+217*32+32
        ORG mask+218*32+24
pins_r218:
        ld a,(bx)
        sub 20                  ; face dos pinos: x 20
        jr pins_r219
        ASSERT $ <= mask+218*32+32
        ORG mask+219*32+24
pins_r219:
        jr nc,pins_x
        xor a
pins_x:
        ld d,a                  ; D = distancia em x
        ld b,1
        jr pins_r220
        ASSERT $ <= mask+219*32+32
        ORG mask+220*32+24
pins_r220:
        ld a,(grp_bits+2)
        ld e,a
        ld l,48                 ; pino 1: y 48-53 (8 em 8)
        jr pins_r221
        ASSERT $ <= mask+220*32+32
        ORG mask+221*32+24
pins_r221:
pins_lp:
        ld a,e
        and b
        jp nz,pins_nx               ; recolhido: nao bate
        jr pins_r222
        ASSERT $ <= mask+221*32+32
        ORG mask+222*32+24
pins_r222:
        ld a,l
        sub c
        jp nc,pins_dy
        jr pins_r223
        ASSERT $ <= mask+222*32+32
        ORG mask+223*32+24
pins_r223:
        ld a,c
        sub l
        sub 5
        jr nc,pins_dy
        jr pins_r224
        ASSERT $ <= mask+223*32+32
        ORG mask+224*32+24
pins_r224:
        xor a
pins_dy:
        add a,d
        cp 8
        jr pins_r225
        ASSERT $ <= mask+224*32+32
        ORG mask+225*32+24
pins_r225:
        jp c,pins_got
pins_nx:
        ld a,l
        add a,8
        jr pins_r226
        ASSERT $ <= mask+225*32+32
        ORG mask+226*32+24
pins_r226:
        ld l,a
        sla b
        bit 3,b
        jr pins_r227
        ASSERT $ <= mask+226*32+32
        ORG mask+227*32+24
pins_r227:
        jp z,pins_lp
        jp pins_none
        ASSERT $ <= mask+227*32+32
        ORG mask+228*32+24
pins_r228:
pins_got:
        jp wb_clr               ; a mascara do pino sai ja (o desenho segue logo a seguir)
        ASSERT $ <= mask+228*32+32
        ORG mask+229*32+24
pins_r229:
        ld ix,pw_p300
        jr pins_r230
        ASSERT $ <= mask+229*32+32
        ORG mask+230*32+24
pins_r230:
        call award
        pop af
        jr pins_r231
        ASSERT $ <= mask+230*32+32
        ORG mask+231*32+24
pins_r231:
        jp group_hit.ng
        ASSERT $ <= mask+231*32+32
        ORG mask+232*32+24
pins_r232:
pw_p300:
        db 0,0,0,0,$30,$00,0,5
        ASSERT $ <= mask+232*32+32
        ORG mask+233*32+24
pins_none:                      ; nenhum pino tocado: a zona nao fica 20 frames bloqueada
        ld hl,zstate+2*((pins_zone-zones)/9)
        ld (hl),0
        ret
        ASSERT $ <= mask+233*32+32
        ORG mask+234*32+24
wb_pri:                         ; pino acertado: a mascara e o desenho mudam ja (antes
        ld a,(grp_bits+2)       ; esperava a vez na roda dos desenhos e o pino ja
        and 7                   ; contado ainda segurava a bola ate ~1 s)
        jr wb_r235
        ASSERT $ <= mask+234*32+32
        ORG mask+235*32+24
wb_r235:
        ld hl,wbars_drawn
        xor (hl)
        and 7
        jr wb_r236
        ASSERT $ <= mask+235*32+32
        ORG mask+236*32+24
wb_r236:
        jr z,wb_none
        call wbars_flush
        jr wb_r237
        ASSERT $ <= mask+236*32+32
        ORG mask+237*32+24
wb_r237:
        or $FF
        ret
wb_none:
        jp spin_flush
        ASSERT $ <= mask+237*32+32
        ORG mask+238*32+24
wb_clr:                         ; L = y do pino na mesa: mascara linha L+8, byte 3
        ld a,l
        add a,8
        ld l,a
        jr wb_r239
        ASSERT $ <= mask+238*32+32
        ORG mask+239*32+24
wb_r239:
        ld h,0
        add hl,hl
        add hl,hl
        add hl,hl
        jr wb_r240
        ASSERT $ <= mask+239*32+32
        ORG mask+240*32+24
wb_r240:
        add hl,hl
        add hl,hl
        ld de,mask+3
        jr wb_r241
        ASSERT $ <= mask+240*32+32
        ORG mask+241*32+24
wb_r241:
        add hl,de
        ld c,8
        ld de,32
        jr wb_r242
        ASSERT $ <= mask+241*32+32
        ORG mask+242*32+24
wb_r242:
wb_cl:  ld (hl),0
        add hl,de
        dec c
        jr nz,wb_cl
        jr wb_r243
        ASSERT $ <= mask+242*32+32
        ORG mask+243*32+24
wb_r243:
        ld a,b
        or $20
        push af
        jp pins_r229
        ASSERT $ <= mask+243*32+32
        ORG mask+244*32+24
stuck_kick:                     ; (banco 0, a jogar na mesa)
        ld hl,-$0200
        ld (vely),hl
        jr sk_r245
        ASSERT $ <= mask+244*32+32
        ORG mask+245*32+24
sk_r245:
        ld a,(posx+1)
        cp 8+80
        jr sk_r246
        ASSERT $ <= mask+245*32+32
        ORG mask+246*32+24
sk_r246:
        ld hl,-$0120            ; do lado direito: para a esquerda
        jr nc,sk_r248
        jr sk_r247
        ASSERT $ <= mask+246*32+32
        ORG mask+247*32+24
sk_r247:
        ld hl,$0120             ; do lado esquerdo: para a direita
        jr sk_r248
        ASSERT $ <= mask+247*32+32
        ORG mask+248*32+24
sk_r248:
        ld (velx),hl
        jp stuck_check.moved
        ASSERT $ <= mask+248*32+32
        ORG main_hi_end0
main_hi_end:
        ASSERT main_hi_end <= mask+320*32
        ORG mask+320*32
exit_boost:
        ld a,(guide_x)          ; a guiar a bola ate ao buraco escolhido?
        or a
        jr z,.ng
        ld a,(posy+1)
        cp 8+24
        jr nc,.gend             ; ja caiu
        ld a,(guide_x)
        ld b,a
        ld a,(posx+1)
        sub 8
        cp b
        jr c,.drop
        ld hl,0                 ; ainda a caminho: rola pelo topo sem cair
        ld (vely),hl
        ld hl,-$0200
        ld (velx),hl
        ret
.drop:  ld hl,0                 ; por cima do buraco: deixar cair a direito
        ld (velx),hl
.gend:  xor a
        ld (guide_x),a
        ret
.ng:    ld a,(exit_arm)
        or a
        ret z
        ld a,(game_mode)
        or a
        ret nz
        ld a,(cam)
        or a
        ret nz
        ld a,(posx+1)
        cp 8+132
        ret nc
        ld a,(posy+1)
        cp 8+20
        ret nc
        xor a
        ld (exit_arm),a
        ld a,(lpl)              ; forca -> buraco: 13-15 dir., 16-19, 20-23, 24-27 esq.
        ld hl,drop_x
        cp 16
        jr c,.t
        inc hl
        cp 20
        jr c,.t
        inc hl
        cp 24
        jr c,.t
        inc hl
.t:     ld a,(hl)
        ld (guide_x),a
        ld hl,-$0200
        ld (velx),hl
        ld hl,0
        ld (vely),hl
        ret
drop_x:     db 96,79,63,47      ; centro de cada buraco entre os pinos de cima
guide_x:    db 0

; ---- PALHETA GIRATORIA por baixo do crocodilo do canto superior direito
; (GB $46EF/$474E, objeto $C30E): a bola ao passar poe-na a rodar com
; velocidade (|vx|+|vy|)/2 (min $5C), que desce 2 por frame; cada meia volta
; da +30 e um som. (O desenho a rodar fica por fazer: so som e pontos.)
spin_v: dw 0
spin_a: dw 0
spin_in: db 0
spin_p: db 0,0,0,0,$03,$00,0,1,0
neghl:  xor a
        sub l
        ld l,a
        sbc a,a
        sub h
        ld h,a
        ret
spin_tick:
        ld a,(cam)              ; so na parte de cima da mesa
        or a
        jr nz,.rot
        ld a,(posx+1)
        sub 8+118
        cp 19
        jr nc,.outz
        ld a,(posy+1)
        sub 8+50
        cp 17
        jr nc,.outz
        ld a,(spin_in)
        or a
        jr nz,.rot
        inc a
        ld (spin_in),a
        ld a,(slot_phase)       ; a bola a passar pela palheta (em qualquer sentido)
        bit 7,a                 ; tambem poe a slot a rodar, se estiver parada
        call nz,slot_restart
        ld hl,(velx)            ; |vx| + |vy|
        bit 7,h
        call nz,neghl
        ex de,hl
        ld hl,(vely)
        bit 7,h
        call nz,neghl
        add hl,de
        srl h
        rr l
        ld de,$005C
        or a
        sbc hl,de
        add hl,de
        jr nc,.v
        ex de,hl
.v:     ld (spin_v),hl
        jr .rot
.outz:  xor a
        ld (spin_in),a
.rot:   ld hl,(spin_v)
        ld a,h
        or l
        ret z
        ex de,hl
        ld hl,(spin_a)
        ld b,h
        add hl,de
        ld (spin_a),hl
        ld a,h                  ; meia volta = 8 unidades
        xor b
        and $F8
        jr z,.d
        push de
        ld ix,spin_p
        call award
        pop de
.d:     ex de,hl
        ld de,-2
        add hl,de
        jr c,.s
        ld hl,0
.s:     ld (spin_v),hl
        ret



; ---- LUZES DOS CORREDORES EXTERIORES (GB: $C33B, sprites $36 junto aos
; corredores; $425B): apagadas dao 30; acesas dao 500 e apagam-se, e as de
; baixo dao +1 bonus. A estrela da slot acende as 4 por ~60 s ($E1 x 16 frames).

; ---- CROCODILOS DA PAREDE DE BAIXO (GB $47E9/$4882): um deles (ao acaso)
; pisca; acertar-lhe deixa as 3 cabecas de boca meio aberta. Os 4: +1 bonus,
; as 2 luzes dos corredores de baixo acendem ~20 s ($4B x 16 frames) e
; recomeca com outro especial.
wg_want:                        ; A = estado a desenhar (bits 0..3)
        ld a,(wg_sp)
        bit 7,a
        ld c,0
        jr nz,.n
        ld b,a
        inc b
        ld a,1
        jr .s
.l:     add a,a
.s:     djnz .l
        ld c,a
        ld a,(head_tick)        ; pisca de 16 em 16 passos
        and 16
        jr nz,.n
        ld c,0
.n:     ld a,(grp_bits+1)
        or c
        and $0F
        ret
wg_hit:                         ; B = codigo do alvo ($1x: bit x)
        ld a,(wg_sp)
        bit 7,a
        ret nz
        push bc
        ld c,a
        ld a,b
        and 15
        ld b,c
        inc b
.r:     rrca
        djnz .r
        pop bc
        ret nc
        ld a,1                  ; acertou no que pisca
        ld (heads_open),a
        ld a,$80
        ld (wg_sp),a
        ret
wg_done:
        push de
        ld a,(lane_bits)
        or %00001100            ; luzes dos corredores de baixo
        ld (lane_bits),a
        ld a,75                 ; e o saver central da mesa (baixo) 20 s ($C33A)
        ld (cen_t+3),a
.t:     xor a
        ld (heads_open),a
        call rand
        and 3
        ld (wg_sp),a
        pop de
        ret
        ORG $FFF0
heartoff:   ds 16               ; coracao apagado (zeros; tambem no banco 6, mesmo endereco)
end_of_code:
        ASSERT end_of_code <= $10000

        SLOT 3
        PAGE 1
        ORG $C000
        incbin "bank1.bin"              ; efeitos no fim ($F400-)
        ORG $C000
        incbin "bank1top.bin",0,3840    ; zona do topo: grafico
        ORG $CF00
; (codigo que so corre com o banco 1 ligado: zona do topo, modo 4)
; logica da zona do topo (depois da fisica)
top_frame:
        call xb_chk
        ld a,(posx+1)
        sub 8
        ld c,a
        ld a,(posy+1)
        sub 8
        ld b,a
        ; buraco do canto superior direito ($4473: apanha a bola; no GB leva ao Bonus Stage 3)
        ld a,(top_cool)
        or a
        jr z,.h
        dec a
        ld (top_cool),a
        jr .roll
.h:     ld a,c
        sub 118
        cp 13
        jr nc,.roll
        ld a,b
        sub 22
        cp 13
        jr nc,.roll
        ld a,5
        ld (hold_act),a
        ld a,45
        ld (hold_t),a
        ld hl,0
        ld (velx),hl
        ld (vely),hl
        ld ix,head_prize
        ld (ix+7),13            ; som do GB $0D
        jp award                ; +1000
.roll:  ; canal do meio: a bola pousa em cima da cabeca central da zona de cima;
        ; no GB a boca dela abre e apanha-a. Aqui: passa para a zona de cima ja apanhada.
        ld a,c
        sub 70
        cp 21
        jr nc,.r2
        ld a,b
        cp 164
        jr c,.r2
        ld a,(cg_state)
        cp 2
        jr z,.cap
        or a
        call z,cg_start         ; recolhida: a cabeca volta a sair
        jr .r2
.cap:   ld a,7                  ; vinda do topo: so cospe (nunca bonus 2)
        ld (hold_act),a
        ld a,60
        ld (hold_t),a
        ld hl,0
        ld (velx),hl
        ld (vely),hl
        ld ix,head_prize
        ld (ix+7),14            ; som do GB $0F
        call award              ; +1000
        jp go_up_from_top
.r2:    call top_zones
        call top_kick
        call pit_logic
        ld a,(posx+1)
        sub 8
        ld c,a
        ld a,(posy+1)
        sub 8
        ld b,a
        ; passagem da esquerda ($43E9: +1000, som $19)
        ld a,c
        sub 28
        cp 15
        jr nc,.out
        ld a,b
        sub 56
        cp 19
        jr nc,.out
        ld a,(top_in)
        or a
        ret nz
        ld a,1
        ld (top_in),a
        ld ix,top_prize
        jp award
.out:   xor a
        ld (top_in),a
        ret


; ---- outros elementos da zona do topo (medidos no GB atirando a bola a cada um):
; flor do meio 500; os 3 alvos a volta do crocodilo da bolha (canto sup. esq.)
; 300 cada ($4421: os 3 dao +1 bonus); fisgas 500.  Caixas a volta de cada um.
TZ_N        EQU 9
top_zones:
        ld a,(posx+1)
        sub 8
        ld c,a
        ld a,(posy+1)
        sub 8
        ld b,a
        ld ix,tz_tab
        ld e,0
.l:     ld a,c
        sub (ix+0)
        cp (ix+1)
        jp nc,.out
        ld a,b
        sub (ix+2)
        cp (ix+3)
        jp nc,.out
        ; dentro: so conta ao entrar
        ld d,0
        ld hl,tz_in
        add hl,de
        ld a,(hl)
        or a
        jp nz,.nx
        ld (hl),1
        ld a,(ix+7)             ; um dente ja derrubado nao conta (GB: deixa de bater)
        dec a
        cp 4
        jr nc,.ok
        inc a
        ld hl,tz_tgt
        and (hl)
        jp nz,.nx
.ok:    push bc
        push de
        push ix
        ld a,(ix+4)             ; pontos (dezenas, BCD) e som
        ld (tz_prize+4),a
        ld a,(ix+5)
        ld (tz_prize+5),a
        ld a,(ix+6)
        ld (tz_prize+7),a
        ld ix,tz_prize
        call award
        pop ix
        pop de
        pop bc
        ld a,e                  ; a flor acende 10 frames (como o sol da mesa)
        or a
        jr nz,.nf
        push bc
        push de
        ld a,10
        ld b,10
        call anim_start
        pop de
        pop bc
.nf:
        ld a,(ix+7)             ; bit dos 3 alvos (0 = nao e alvo; $8x = corredor x)
        or a
        jr z,.nx
        jp p,.tg
        and 7
        push bc
        push de
        push ix
        call lane_hit
        pop ix
        pop de
        pop bc
        jr .nx
.tg:    push bc
        push de
        push ix
        ld c,a
        ld hl,tz_tgt
        or (hl)
        ld (hl),a
        push af
        ld a,c                  ; bit -> dente (1,2,4 -> 0,1,2): desenha-lo em baixo
        cp 4
        jr nz,.t1
        dec a
.t1:    dec a
        ld c,a
        ld a,1
        call tg_draw
        pop af
        cp 7
        jr nz,.tx               ; os 3 ficam em baixo ate a flor (GB $4462)
        ld a,75                 ; os 3: +1 bonus (GB: som $1A), savers laterais
        ld (cen_t),a            ; ($C33B |= 3) e central ($C337=$4B)
        ld a,(lane_bits)
        or %11000000
        ld (lane_bits),a
        ld a,1
        call bonus_add
        ld a,11
        call play_sfx
.tx:    pop ix
        pop de
        pop bc
        jr .nx
.out:   ld d,0
        ld hl,tz_in
        add hl,de
        ld (hl),0
.nx:    push de
        ld de,8
        add ix,de
        pop de
        inc e
        ld a,e
        cp TZ_N
        jp c,.l
        ret

;           x0 largura y0 altura  pontos(lo,hi) som  bit-alvo
; (caixas medidas na auditoria contra o GB)
tz_tab: db 70,22,  46,22,  $50,$00, 2, 0    ; flor            500
        db 26,10,  34,12,  $30,$00, 5, 1    ; alvo 1          300
        db 38,10,  34,12,  $30,$00, 5, 2    ; alvo 2          300
        db 50,10,  34,12,  $30,$00, 5, 4    ; alvo 3          300
        db 28,6,   12,10,  $50,$00, 2, 0    ; canto sup. esq. 500 (GB: so na ponta
        db 128,6,  1,8,    $50,$00, 2, 0    ; canto sup. dir. 500  do peixe)
        db 4,12,   84,20,  $00,$00, $FF,$86 ; corredor ext. esq. (luz 6)
        db 124,16, 84,20,  $00,$00, $FF,$87 ; corredor ext. dir. (luz 7)
        db 140,12, 124,12, $00,$03, 10, 0   ; corredor da direita em baixo 3000
tz_prize:   db 0,0,0,0,0,0,0,0,0
tz_in:      ds TZ_N
tz_tgt:     db 0
tz_k:       db 0

top_prize:  db 0,0,0,0,$00,$01,0,19,0
top_cool:   db 0
top_in:     db 0


; ---- LETREIRO "BONUS STAGE n" com os dois passaros (sprites do GB ao entrar
; num bonus). Desenhado opaco no ecra, a partir daqui (banco 1).
        INCLUDE "banner.inc"
bn_sign:                        ; A = numero do bonus (1..3)
        push af
        ld de,BN_SIGN
        ld b,61
        ld c,41
        ld a,40
        ld (bn_x),a
        ld a,10
        ld (bn_w),a
        call bn_blit
        pop af
        dec a
        ld e,a
        add a,a
        add a,a
        add a,a                 ; *8
        add a,e
        add a,e
        add a,e
        add a,e
        add a,e                 ; *13
        ld e,a
        ld d,0
        ld hl,BN_DIG
        add hl,de
        ex de,hl
        ld b,BN_DROW
        ld c,BN_DR
        ld a,40+BN_DCOL*8
        ld (bn_x),a
        ld a,BN_DC
        ld (bn_w),a
        jr bn_blit
bn_birds:                       ; A = 0/1 (asas)
        ld de,BN_B0
        or a
        jr z,.b
        ld de,BN_B1
.b:     ld b,38
        ld c,23
        ld a,40
        ld (bn_x),a
        ld a,10
        ld (bn_w),a
bn_blit:                        ; DE dados, B y, C linhas
.r:     push bc
        ld a,(bn_x)
        ld c,a
        call scraddr
        ld a,(bn_w)
        ld b,a
.c:     ld a,(de)
        ld (hl),a
        inc de
        inc l
        djnz .c
        pop bc
        inc b
        dec c
        jr nz,.r
        ret
bn_x:       db 0
bn_w:       db 0
banner:     incbin "banner.bin"

; ---- desenho do menu, do TOP 5 e da escolha de nivel (so ecra + fonte): banco 1
hs_draw:
        call hs_box
        ; "TOP 5"
        ld b,HS_ROW+1
        ld c,HS_COL+5
        ld a,20                 ; T
        call hs_char
        inc c
        ld a,15                 ; O
        call hs_char
        inc c
        ld a,16                 ; P
        call hs_char
        inc c
        inc c
        ld a,5
        call hs_dig
        ; entradas
        ld ix,hs_table
        ld b,HS_ROW+3
        ld e,1
.e:     push de
        ld c,HS_COL+1
        ld a,e
        call hs_dig             ; posicao
        inc c
        inc c
        ld a,(ix+0)
        call hs_char
        inc c
        ld a,(ix+1)
        call hs_char
        inc c
        ld a,(ix+2)
        call hs_char
        inc c
        inc c
        ; pontos: bytes 1..3 (6 digitos) + '0', como no painel
        ld a,(ix+4)
        call hs_bcd
        ld a,(ix+5)
        call hs_bcd
        ld a,(ix+6)
        call hs_bcd
        xor a
        call hs_dig
        ld de,7
        add ix,de
        pop de
        inc e
        inc b
        ld a,b
        cp HS_ROW+8
        jr nz,.e
        ret

hs_bcd: push af
        rrca
        rrca
        rrca
        rrca
        and 15
        call hs_dig
        inc c
        pop af
        and 15
        call hs_dig
        inc c
        ret

hs_dig: add a,27                ; os digitos da fonte comecam no indice 27
; A = indice na fonte, B = linha, C = coluna (caracteres): escrito invertido
hs_char:                        ; a fonte vive nas colunas 24/25 da mascara do topo
        push bc                 ; (bytes nunca lidos pela fisica): 1 linha a cada 32
        push de
        push hl
        cp 27
        ld e,FONTGAP
        jr c,.f0
        sub 27
        inc e
.f0:    add a,high(TOPMASK)
        ld d,a
        ld a,b
        add a,a
        add a,a
        add a,a
        ld b,a
        ld a,c
        add a,a
        add a,a
        add a,a
        ld c,a
        call scraddr
        ld b,8
.l:     ld a,(hs_inv)
        or a
        ld a,(de)
        jr nz,.ni
        cpl
.ni:    ld (hl),a
        ld a,e
        add a,32
        ld e,a
        jr nc,.nc
        inc d
.nc:    inc h
        djnz .l
        pop hl
        pop de
        pop bc
        ret
menu_draw:
        call hs_box
        ld bc,(HS_ROW+1)*256+HS_COL+1
        ld hl,m_title
        call m_str
        ld bc,(HS_ROW+3)*256+HS_COL+3
        ld hl,m_key
        call m_str
        ld bc,(HS_ROW+4)*256+HS_COL+5
        ld hl,m_keyh
        call m_str
        ld bc,(HS_ROW+6)*256+HS_COL+3
        ld hl,m_kemp
        call m_str
        ld bc,(HS_ROW+8)*256+HS_COL+3
        ld hl,m_play
        call m_str
menu_arrow:                     ; so a seta (ao mudar de opcao nao se redesenha a caixa)
        ld a,(ctrl)
        ld bc,(HS_ROW+3)*256+HS_COL+1
        call .one               ; linha 3: seta se teclado
        ld a,(ctrl)
        xor 1
        ld b,HS_ROW+6           ; linha 6: seta se Kempston
.one:   or a
        ld a,39                 ; seta
        jr z,.d
        xor a                   ; vazio
.d:     jp hs_char
m_str:  ld a,(hl)               ; texto terminado em 255 na linha B, coluna C
        cp 255
        ret z
        call hs_char
        inc hl
        inc c
        jr m_str

; caixa vazia (15 x 9 caracteres)
hs_box:
        ld a,1
        ld (hs_show),a
        ld b,HS_ROW
.r:     ld c,HS_COL
.c:     xor a
        call hs_char
        inc c
        ld a,c
        cp HS_COL+15
        jr nz,.c
        inc b
        ld a,b
        cp HS_ROW+10
        jr nz,.r
        ret

ss_draw:
        call hs_box
        ld a,1
        ld (ss_on),a
        ld hl,ss_tab
        ld b,HS_ROW+1
.l:     ld e,(hl)
        inc hl
        ld d,(hl)
        inc hl
        ld a,d
        or e
        ret z
        push hl
        push bc
        ex de,hl
        ld c,HS_COL+1
        call m_str
        pop bc
        pop hl
        inc b
        ld a,b
        cp HS_ROW+2
        jr nz,.l
        inc b                   ; linha em branco depois do titulo
        jr .l
ss_tab: dw ss_t,ss_1,ss_2,ss_3,ss_4,ss_5,ss_6,0


; ---- topo: o corredor da direita (vindo da porta) acaba num buraco (GB $4C4C);
; a bola sai pela esquerda, para a zona do topo
top_kick:
        ld hl,(vely)
        bit 7,h
        ret z
        ld a,(posx+1)
        cp 8+140
        ret c
        ld a,(posy+1)
        cp 8+78
        ret c
        cp 8+96
        ret nc
        ld a,8+130
        ld (posx+1),a
        ld a,8+68
        ld (posy+1),a
        ld hl,-$0200
        ld (velx),hl
        ld hl,-$0100
        ld (vely),hl
        ld a,1
        jp play_sfx
bank1_code_end:
        ASSERT bank1_code_end <= $D680
        ORG $D680
        incbin "bank1top.bin",$1680     ; mascara
; ---- EXTRA BALL no meio do topo (GB): os jacares das lancas dao lugar ao texto
; ate a bola sair da zona. Linhas 73-111, colunas 6-13 da mesa: grafico ^= diferenca
; (guardada nas colunas 0-23 das linhas 200-212 da mascara, 3 linhas de 8 bytes cada).
; Codigo nas colunas 0-23 das linhas 0-5 da mascara (a bola nunca la chega).
        ORG TOPMASK+0*32
xb_chk:                         ; (top_frame) a bola a sair por baixo: repor os jacares
        ld a,(xb_on)
        or a
        ret z
        ld a,(posy+1)
        cp 8+140
        ret c
        jp xb_tog
ex_fin: ld de,$FFFF             ; (explosao) redesenhar os flippers, se algum mexeu
        ld (fl_pose),de         ; por baixo dela
        jp ex_go
ex_fine:
        ASSERT ex_fine <= TOPMASK+0*32+24
        ORG TOPMASK+1*32
xb_xor:
        ld de,TOPMASK+196*32
        ld hl,$C000+73*20+6
        ld bc,73*256+2
.r:     push bc
        push hl
        ld c,56
        call scraddr
        push hl
        pop ix
        pop hl
        jr xb_x2
        ORG TOPMASK+2*32
xb_x2:  ld b,8
.b:     ld a,(de)
        ld c,a
        xor (hl)
        ld (hl),a
        ld a,c
        xor (ix+0)
        ld (ix+0),a
        inc ix
        inc hl
        inc de
        djnz .b
        jr xb_x3
        ORG TOPMASK+3*32
xb_x3:  ld bc,12
        add hl,bc
        pop bc
        dec c
        jr nz,.n
        ld c,2
        ld a,e
        add a,16
        ld e,a
        jr nc,.n
        inc d
.n:     inc b
        ld a,b
        cp 112
        jr nz,xb_xor.r
        ret
xb_x3e:
        ASSERT xb_x3e <= TOPMASK+3*32+24
        ORG TOPMASK+4*32
xb_event:                       ; bola extra: fanfarra do GB (musica 7) e o texto
        ld a,7
        call play_song
        ld a,130                ; (a regra da musica espera que acabe)
        ld (mus_hold),a
        ld a,(xb_on)
        or a
        call z,xb_tog
        ld a,1                  ; e a explosao no sitio da criatura
        ld (ex_t),a
        ret
xb_evee:
        ASSERT xb_evee <= TOPMASK+4*32+24
        ORG TOPMASK+5*32
xb_tog: call erase_ball          ; (a bola guarda o fundo: tira-la antes de mudar)
        xor a                   ; (a sair: sem explosao pendente)
        ld (ex_t),a
        ld a,(xb_on)
        xor 1
        ld (xb_on),a
        push ix
        call xb_xor
        pop ix
        ret
xb_toge:
        ASSERT xb_toge <= TOPMASK+5*32+24
; ---- EXPLOSAO da bola extra (GB: sprites $A8/$AA/$AC): 16x16 durante ~5 frames,
; depois 32x32 durante 4, centrada na criatura. Sprites XOR (xspr) guardados nas
; colunas 16-23 das linhas 196-211 e 26-27 das linhas 192-207 da mascara.
EX_P1   EQU TOPMASK+196*32+16
        ORG TOPMASK+6*32
ex_fx:  ld a,(ex_t)             ; (fase grafica do topo; cada linha da mascara
        or a                    ; so tem 24 bytes: os blocos acabam em saltos)
        ret z
        inc a
        ld (ex_t),a
        ld hl,ex_tab
        ld b,1                  ; t=2: desenhar a pequena
        cp 2
        jr z,ex_go
        jr ex_fx2
ex_fx1:
        ASSERT ex_fx1 <= TOPMASK+6*32+24
        ORG TOPMASK+7*32
ex_fx2: ld b,3                  ; t=7: apagar a pequena e metade de cima da grande
        cp 7
        jr z,ex_go
        ld b,2                  ; t=8: metade de baixo (2 sprites por frame: o
        ld hl,ex_tab+12         ; frame nao fica pesado demais)
        cp 8
        jr z,ex_go
        jr ex_fx3
ex_fx2e:
        ASSERT ex_fx2e <= TOPMASK+7*32+24
        ORG TOPMASK+8*32
ex_tab: dw EX_P1                ; desenho, dx, dy (a partir de cr_x, cr_y)
        db 0,0
        dw EX_P1+2
        db -8,-8
        dw EX_P1+4
        db 8,-8
        dw EX_P1+6
        db -8,8
        dw TOPMASK+192*32+26
        db 8,8
ex_tabe:
        ASSERT ex_tabe <= TOPMASK+8*32+24
        ORG TOPMASK+9*32
ex_go:  push bc                 ; HL = lista, B = quantos
        ld e,(hl)
        inc hl
        ld d,(hl)
        inc hl
        ld a,(cr_x)
        add a,(hl)
        inc hl
        ld b,a
        ld a,(cr_y)
        add a,(hl)
        inc hl
        ld c,a
        push hl
        call xspr
        jr ex_go2
ex_go1:
        ASSERT ex_go1 <= TOPMASK+9*32+24
        ORG TOPMASK+10*32
ex_go2: pop hl
        pop bc
        djnz ex_go
        ret
ex_fx3: cp 12                   ; t=11: apagar a metade de cima; t=12: a de baixo
        jr z,.f
        ld hl,ex_tab+4
        cp 11
        jr z,ex_go
        ret
.f:     xor a
        ld (ex_t),a
        jp ex_fin
ex_ende:
        ASSERT ex_ende <= TOPMASK+10*32+24
; ---- NOVO JOGO (topo, banco 1): peixes nos cantos, EXTRA BALL tirado, dentes de pe.
; Linha 11 da mascara do topo (a bola nunca passa da linha 15).
        ORG TOPMASK+11*32
game_reset1:
        ld hl,0
        ld (fs_st),hl
        ld hl,119*256+25
        ld (fs_x),hl
        ld a,(xb_on)
        or a
        call nz,xb_tog          ; o texto EXTRA BALL sai da mesa
        jp top_sv.up-5          ; (xor a / ld (tz_tgt),a / ld c,a: os 3 dentes de pe)
        ASSERT $ <= TOPMASK+11*32+24
        ORG $F180                       ; (entre a mascara do topo e os efeitos)
        INCLUDE "menustr.inc"
        INCLUDE "ssstr.inc"

; ---- MINI-JOGO DO TOPO (GB): 2 peixes nos cantos de cima; a bola num peixe da
; +500 e o peixe nada ate ao crocodilo do buraco, que o come. 2 peixes: o
; crocodilo senta-se; 4: levanta-se e sai uma criatura que desce a voar;
; acertar-lhe da uma bola extra. Desenhos nas colunas 26-31 da mascara do topo.
PG_POSE     EQU TOPMASK+26      ; 3 poses 32x40 (linhas 0, 40, 80)
PG_SPR      EQU TOPMASK+30      ; peixe esq., peixe dir., criatura (16x16)
DOOR1       EQU TOPMASK+48*32+30 ; porta vista do topo: 4 blocos de 24 linhas (cols 30-31)
fs_x:       db 25,119
fs_st:      db 0,0              ; 0 no canto, 1 a nadar, $FF comido, $80 volta (par)
fs_dx:      db 0,0              ; x desenhado (0 = nada)
pit_logic:
        ld hl,pg_eat
        ld a,(hl)
        or a
        jr z,.e0
        dec (hl)
.e0:    ld ix,fs_x
        ld c,0                  ; 0 = esquerdo, 1 = direito
.f:     ld a,(ix+2)
        or a
        jr nz,.sw
        ld a,(posy+1)           ; bola junto ao peixe?
        cp 8+26
        jp nc,.nx
        ld a,(ix+0)
        add a,8+8
        ld hl,posx+1
        sub (hl)
        jr nc,.p
        neg
.p:     cp 12
        jr nc,.nx
        inc (ix+2)              ; a nadar
        push bc
        push ix
        ld ix,lane_p500
        call award              ; +500
        pop ix
        pop bc
        jr .nx
.sw:    cp 1
        jr nz,.hid
        ld a,c                  ; nada 2 px por frame ate ao buraco (GB):
        add a,a                 ; +2 o esquerdo (25 -> 71), -2 o direito (119 -> 73)
        add a,a
        neg
        add a,2
        add a,(ix+0)
        ld (ix+0),a
        sub 71
        cp 3
        jr nc,.nx
.eat:   ld (ix+2),255           ; comido: escondido ate ao par
        ld a,53                 ; o jacare come (GB: 53 frames de boca aberta)
        ld (pg_eat),a
        ld hl,(fs_st)           ; o outro tambem ja foi comido? (GB $1EEB: o
        ld a,l                  ; jacare so muda com o par)
        and h
        rla
        jr nc,.nx
        ld hl,$8080             ; par: os dois voltam ja ao canto
        ld (fs_st),hl
        ld hl,pg_feed
        inc (hl)
        inc (hl)
        ld a,(hl)
        cp 8                    ; 4.o par: sai a criatura (GB: C343 = $40)
        jr nz,.nx
        ld a,1                  ; 4 peixes: sai a criatura
        ld (cr_on),a
        ld (cr_vx),a
        ld hl,40*256+72
        ld (cr_x),hl
        jr .nx
.hid:   ld a,(cr_on)            ; (com a criatura fora, ficam escondidos)
        or a
        jr nz,.nx
        ld a,(ix+2)             ; $FF: comido, fica escondido ate o outro ser comido
        inc a                   ; (GB $1EEB: so voltam os dois, com o par)
        jr z,.nx
        ld (ix+2),0             ; volta ao canto
        ld a,c
        or a
        ld a,25
        jr z,.h
        ld a,119
.h:     ld (ix+0),a
.nx:    inc ix
        inc c
        ld a,c
        cp 2
        jp nz,.f
        ld a,(cr_on)            ; criatura: desce devagar, aos ziguezagues
        or a
        ret z
        ld hl,cr_t
        inc (hl)
        bit 0,(hl)
        ret nz
        ld hl,cr_y
        inc (hl)
        ld a,(hl)
        cp 150
        jr c,.cy
        ld (hl),20
.cy:    ld a,(cr_vx)
        ld hl,cr_x
        add a,(hl)
        ld (hl),a
        cp 40
        jr c,.flip
        cp 112
        jr c,.hit
.flip:  ld a,(cr_vx)
        neg
        ld (cr_vx),a
.hit:   ld a,(posx+1)           ; a bola acerta-lhe? (caixa 16x16)
        sub 8+8
        sub (hl)
        jr nc,.q
        neg
.q:     cp 12
        ret nc
        ld a,(posy+1)
        sub 8+8
        ld hl,cr_y
        sub (hl)
        jr nc,.q2
        neg
.q2:    cp 12
        ret nc
        xor a                   ; BOLA EXTRA
        ld (cr_on),a
        ld (pg_feed),a
        ld hl,balls
        inc (hl)
        ld a,1
        ld (ballchg),a
        ld a,4
        ld b,80
        call border_flash       ; verde
        ld a,7
        call show_msg           ; EXTRA BALL (no painel)
        jp xb_event             ; GB: fanfarra e EXTRA BALL escrito no meio da mesa
; fase grafica (topo, com a bola apagada): pose do crocodilo e sprites em XOR
pit_gfx:
        call ex_fx              ; explosao da bola extra (GB)
        call pose_want
        ld hl,pg_pose
        cp (hl)
        call nz,pg_blit
        ld ix,fs_x              ; peixes (com mascara: visiveis sobre os tijolos)
        ld de,PG_SPR
        call pg_fish
        inc ix
        ld de,PG_SPR+16*32
        call pg_fish
        ld bc,(cr_d)            ; criatura: apagar e voltar a desenhar
        ld a,c
        or a
        ld de,PG_SPR+32*32
        call nz,xspr2
        xor a
        ld (cr_d),a
        ld a,(cr_on)
        or a
        ret z
        ld a,(cr_x)
        ld c,a
        ld a,(cr_y)
        ld b,a
        ld (cr_d),bc
        ld de,PG_SPR+32*32
xspr2:  ld a,b                  ; (C = x, B = y) -> xspr (B = x, C = y)
        ld b,c
        ld c,a
        jr xspr
pg_blit:                        ; A = pose (HL = pg_pose): 32x40 para a mesa e o ecra
        ld (hl),a
        call pose_fetch         ; (do banco 6 para PBUF)
        ld hl,PBUF
        ld de,tablegfx+8
        ld b,40
.t:     push bc
        ld bc,4
        ldir
        ex de,hl
        ld bc,16
        add hl,bc
        ex de,hl
        pop bc
        djnz .t
        ld de,tablegfx+8        ; ecra (camara 0)
        ld b,0
.s:     push bc
        push de
        ld c,72                 ; (coluna 8 da mesa = x 72 no ecra)
        call scraddr
        pop de
        push de
        ex de,hl
        ldi
        ldi
        ldi
        ldi
        pop hl
        ld bc,20
        add hl,bc
        ex de,hl
        pop bc
        inc b
        ld a,b
        cp 40
        jr nz,.s
        ret
; sprite 16x16 em XOR: DE = origem (colunas da mascara, passo 32), B = x, C = y
xspr:   ld a,b
        and 7
        ld (xs_sh),a
        push de
        ld a,b
        add a,8                 ; (x da mesa -> x do ecra: margem de 8)
        ld b,c
        ld c,a
        call scraddr
        pop de
        ld b,16
.r:     push bc
        push de
        ld a,(de)
        ld c,a
        inc de
        ld a,(de)
        ld e,a
        ld d,0
        ld a,(xs_sh)
        or a
        jr z,.ns
        ld b,a
.sh:    srl c
        rr e
        rr d
        djnz .sh
.ns:    ld a,(hl)
        xor c
        ld (hl),a
        inc l
        ld a,(hl)
        xor e
        ld (hl),a
        inc l
        ld a,(hl)
        xor d
        ld (hl),a
        dec l
        dec l
        call downhl
        pop de
        ld a,e
        add a,32
        ld e,a
        jr nc,.nc
        inc d
.nc:    pop bc
        djnz .r
        ret
pg_fish:                        ; IX = peixe, DE = desenho (mascara 8 linhas abaixo)
        ld a,(ix+2)             ; x pretendido (0 = escondido)
        cp 2
        ld a,(ix+0)
        jr c,.v
        xor a
.v:     cp (ix+4)
        ret z
        push af
        push de
        ld d,(ix+4)             ; apagar o antigo (tabela -> ecra)
        ld e,8
        ld a,d
        or a
        call nz,b2_rest
        pop de
        pop af
        jp pgf2
bank1_data_end:
        ASSERT bank1_data_end <= $F400
        ORG $FF88                       ; (fim do banco 1, livre)
pgf2:   ld (ix+4),a
        or a
        ret z
        ld b,a
        ld c,8                  ; y: desce ate 15 perto do buraco (x 72)
        sub 72
        jr nc,.p
        neg
.p:     srl a
        cp 8
        jr nc,mspr
        neg
        add a,15
        ld c,a
; sprite 16x8 com mascara (8 linhas abaixo): DE = origem (passo 32), B = x, C = y
mspr:   ld a,b
        and 7
        ld (xs_sh),a
        push de
        ld a,b
        add a,8
        ld b,c
        ld c,a
        call scraddr
        pop de
        ld b,8
.r:     push bc
        push de
        push hl
        ex de,hl
        ld e,(hl)               ; desenho
        inc hl
        ld d,(hl)
        ld bc,8*32-1
        add hl,bc
        ld c,(hl)               ; mascara
        inc hl
        ld b,(hl)
        ld h,0
        ld a,(xs_sh)
        ld l,a
        xor a
        inc l
        jr .t
.s:     srl e
        rr d
        rra
        srl c
        rr b
        rr h
.t:     dec l
        jr nz,.s
        ld l,a                  ; H = 3.o byte da mascara, L = do desenho
        ex (sp),hl              ; HL = ecra
        ld a,c
        cpl
        and (hl)
        or e
        ld (hl),a
        inc l
        ld a,b
        cpl
        and (hl)
        or d
        ld (hl),a
        inc l
        pop bc
        ld a,b
        cpl
        and (hl)
        or c
        ld (hl),a
        dec l
        dec l
        call downhl
        pop de
        ld a,e
        add a,32
        ld e,a
        jr nc,.n
        inc d
.n:     pop bc
        djnz .r
        ret
bank1_hi_end:
        ASSERT bank1_hi_end <= $10000
        SAVEBIN "bank1_full.bin",$C000,$4000
        PAGE 3
        ORG $C000
        incbin "bank3.bin"
msgs:   incbin "msgs.bin"         ; mensagens do painel (lidas com o banco 3 ligado)
headgfx: incbin "headgfx.bin"   ; cabecas da mesa (copiadas para hbuf quando precisas)
; TOP 5: verificar e escrever as iniciais (corre no banco 3, com o banco de casa = 3)
hs_check3:
        ld ix,hs_table
        ld c,0
.l:     ld hl,score
        push ix
        pop de
        inc de
        inc de
        inc de                  ; DE = pontos da entrada
        ld b,4
.cmp:   ld a,(de)
        cp (hl)
        jr c,.ins               ; entrada < pontos
        jr nz,.nx               ; entrada > pontos
        inc hl
        inc de
        djnz .cmp
.nx:    ld de,7
        add ix,de
        inc c
        ld a,c
        cp HS_N
        jr nz,.l
        ld a,$FF
        ld (hs_pos),a
        ret
.ins:   ; descer as entradas c..3 uma posicao (de baixo para cima)
        ld a,c
        ld (hs_pos),a
        ld hl,hs_table+HS_N*7-1-7       ; ultimo byte da entrada 3
        ld de,hs_table+HS_N*7-1         ; ultimo byte da entrada 4
        ld a,HS_N-1
        sub c
        jr z,.put
        ld b,a                          ; entradas a mover
        xor a
.mv:    add a,7
        djnz .mv
        ld c,a
        ld b,0
        lddr
.put:   ld a,(hs_pos)
        ld b,a
        xor a
.m7:    dec b
        jp m,.m7d
        add a,7
        jr .m7
.m7d:   ld e,a
        ld d,0
        ld hl,hs_table
        add hl,de
        ld (hl),1               ; "AAA"
        inc hl
        ld (hl),1
        inc hl
        ld (hl),1
        inc hl
        ex de,hl
        ld hl,score
        ld bc,4
        ldir
        xor a
        ld (hs_letter),a
        ld a,$FF
        ld (hs_keys),a          ; esperar que larguem as teclas
        ret

; desenhar a caixa inteira
hs_edit3:
        ; teclas com detecao de flanco
        ld c,0                  ; bits: 0=Z 1=M 2=ESPACO
        ld a,(key_l)
        or a
        jr z,.k1
        set 0,c
.k1:    ld a,(key_r)
        or a
        jr z,.k2
        set 1,c
.k2:    ld a,(key_sp)
        or a
        jr z,.k3
        set 2,c
.k3:
        ld a,(hs_keys)
        cpl
        and c
        ld b,a                  ; acabadas de carregar
        ld a,c
        ld (hs_keys),a
        ; letra atual
        ld a,(hs_pos)
        ld e,a
        add a,a
        add a,a
        add a,a
        sub e                   ; *7
        ld e,a
        ld a,(hs_letter)
        add a,e
        ld e,a
        ld d,0
        ld hl,hs_table
        add hl,de               ; HL = letra a editar
        bit 0,b
        jr z,.nz
        dec (hl)
        jr nz,.nz
        ld (hl),26              ; A -> Z
.nz:    bit 1,b
        jr z,.nm
        inc (hl)
        ld a,(hl)
        cp 27
        jr c,.nm
        ld (hl),1               ; Z -> A
.nm:    bit 2,b
        jr z,.show
        xor a                   ; antes de passar a letra seguinte, deixar esta
        ld (hs_blink),a         ; desenhada (podia ficar na fase apagada)
        call .show
        ld a,(hs_letter)
        inc a
        ld (hs_letter),a
        cp 3
        jr c,.show
        ld a,$FF
        ld (hs_pos),a
        ld hl,hs_draw
        call b1call
        xor a                   ; Z: terminou
        ret
.show:  ; desenhar a letra (a piscar)
        ld a,(hs_blink)
        inc a
        ld (hs_blink),a
        ld a,(hs_pos)
        add a,HS_ROW+3
        ld b,a
        ld a,(hs_letter)
        add a,HS_COL+3
        ld c,a
        ld a,(hs_blink)
        and 16
        ld a,(hl)
        jr z,.d
        xor a                   ; apagada metade do tempo
.d:     ld hl,hs_char
        call b1call
        or 1                    ; NZ: continua
        ret



; ============================================================
; BONUS STAGE 3: animacao (memoria baixa, a correr com o banco 4 ligado)
; No GB o crocodilo sai da estrela, fica ~2 s a mexer-se (2 desenhos, e vira-se
; para os dois lados) e volta a esconder-se; so se lhe acertares nesse tempo e
; que a estrela acende.
; ---- desenho (fase grafica): uma estrela por frame
headmask: incbin "headmask.bin"
msg_go: ld l,a                  ; (banco 3: desenha a mensagem A no painel)
        ld h,0
        add hl,hl
        add hl,hl
        add hl,hl
        ld d,h
        ld e,l
        add hl,hl
        add hl,hl
        add hl,de               ; *40
        add hl,hl               ; *80
        add hl,de               ; *88
        ld de,msgs
        add hl,de
        ex de,hl
        ld b,16
.row:   push bc
        ld c,168
        call scraddr
        ex de,hl
        ld bc,11
        ldir
        ex de,hl
        pop bc
        inc b
        ld a,b
        cp 24
        jr nz,.row
        ret
bank3_end:
        ASSERT bank3_end <= $10000
        SAVEBIN "bank3_full.bin",$C000,$4000
;-------------------------------------------------------------
; BANCO 6: zona de cima da mesa + o seu codigo
;-------------------------------------------------------------
; BANCO 4: Bonus Stage 2 + o seu codigo
        PAGE 4
        ORG $C000
        incbin "bank4.bin",0,3840
        ORG $CF00

; ============================================================
; BONUS STAGE 2 (seccao 12 do GB; logica $2208/$223F do banco 0)
; Banco 4 (como o Bonus Stage 1 no banco 7). Cinco ovos (sprites no GB):
; cada toque +100 (som $11; $18 nos dois ultimos); ao 3.o toque sai um
; crocodilo; ao 6.o desaparece e da +500. Os cinco: +30000 e, 60 frames
; depois, ovos novos (som $19).
B2N         EQU 5
b2_reset:
        xor a
        ld hl,b2_state
        ld b,B2N
.c:     ld (hl),a
        inc hl
        djnz .c
        ld hl,b2_bb
        ld b,15
.z:     ld (hl),a
        inc hl
        djnz .z
        ld a,$1F
        ld (b2_alive),a
        ld (b2_dirty),a
        xor a
        ld (b2_timer),a
        ld c,0
.w:     push bc
        call b2_table
        pop bc
        inc c
        ld a,c
        cp B2N
        jr nz,.w
        ret

; ---- por frame (fase logica): ovos novos depois de os partir todos
b2_frame:
        ld hl,b2_cool
        ld b,B2N
.d:     ld a,(hl)
        or a
        jr z,.n
        dec (hl)
.n:     inc hl
        djnz .d
        ; balanco dos ovos (GB: 1 px para baixo e para cima, 15 frames cada,
        ; desfasados 3 frames de ovo para ovo)
        ld a,(b2_bobt)
        inc a
        cp 30
        jr c,.bt
        xor a
.bt:    ld (b2_bobt),a
        ld c,0
.bl:    ld a,c
        add a,a
        add a,c
        ld b,a
        ld a,(b2_bobt)
        sub b
        jr z,.tg
        cp 15
        jr nz,.nb
.tg:    ld b,0
        ld hl,b2_state
        add hl,bc
        ld a,(hl)
        cp 3
        jr nc,.nb
        ld hl,b2_bob
        add hl,bc
        ld a,(hl)
        xor 1
        ld (hl),a
        push bc
        call b2_table
        pop bc
        ld b,c                  ; marcar o ovo para o ecra
        inc b
        ld a,$80
.sb:    rlca
        djnz .sb
        ld hl,b2_dirty
        or (hl)
        ld (hl),a
.nb:    inc c
        ld a,c
        cp B2N
        jr nz,.bl
        ld a,(b2_timer)
        or a
        ret z
        dec a
        ld (b2_timer),a
        ret nz
        call b2_reset
        ld a,19                 ; som do GB $19
        jp play_sfx

; ---- choques da bola com os ovos (caixas), depois da fisica
b2_collide:
        ld a,(posx+1)
        sub 8
        ld (b2_bx),a
        ld a,(posy+1)
        sub 8
        ld (b2_by),a
        ld ix,b2_pos
        ld c,0
.e:     ld a,(b2_alive)
        ld b,c
        inc b
.sh:    rrca
        djnz .sh
        jr nc,.next             ; este ovo ja nao existe
        push ix
        call b2_one
        pop ix
.next:  inc ix
        inc ix
        inc c
        ld a,c
        cp B2N
        jr nz,.e
        ret

; IX -> (x,y) do ovo (canto do corpo do ovo, ja deslocado 8 px); C = ovo
b2_one:
        ld hl,b2_cool
        ld b,0
        add hl,bc
        ld a,(hl)
        or a
        ret nz
        ; caixa: x0-4 .. x0+19 ; y: ovo y0-4..y0+19, crocodilo (estados 3-4) y0-12..y0+27
        ld hl,b2_state
        add hl,bc
        ld e,(hl)               ; E = estado
        call b2_gx              ; (estado 5: caixa no bebe a voar)
        sub (ix+0)
        add a,4
        cp 24
        ret nc
        ld d,a                  ; D = x relativo (0..23)
        ld a,e
        cp 3
        ld a,(b2_by2)
        jr c,.egg
        cp 5
        jr nc,.egg
        sub (ix+1)
        add a,12
        cp 40
        ret nc
        sub 8
        jr .hit
.egg:   sub (ix+1)
        add a,4
        cp 24
        ret nc
.hit:   ; A = y relativo; ressalto: lado com menor penetracao
        push bc
        ld b,a
        ld a,d
        cp 12
        jr c,.l
        ; direita
        ld a,b
        cp 6
        jr c,.top
        cp 18
        jr nc,.bot
        ld hl,(velx)
        call absHL
        ld (velx),hl
        jr .done
.l:     ld a,b
        cp 6
        jr c,.top
        cp 18
        jr nc,.bot
        ld hl,(velx)
        call absHL
        call negHL
        ld (velx),hl
        jr .done
.top:   ld hl,(vely)
        call absHL
        call negHL
        ld (vely),hl
        jr .done
.bot:   ld hl,(vely)
        call absHL
        ld (vely),hl
.done:  pop bc
        ld hl,b2_cool
        ld b,0
        add hl,bc
        ld (hl),12
        ; estado seguinte
        ld hl,b2_state
        add hl,bc
        inc (hl)
        ld a,(hl)
        ld e,a
        ; desenhar no proximo frame
        ld a,1
        inc c
.bs:    dec c
        jr z,.bk
        add a,a
        jr .bs
.bk:    ld d,a                  ; D = bit do ovo
        ld hl,b2_dirty
        or (hl)
        ld (hl),a
        push de
        push bc
        ld c,(ix+0)             ; (recuperar o indice: IX aponta para b2_pos+2*ovo)
        push ix
        pop hl
        ld de,b2_pos
        or a
        sbc hl,de
        srl l
        ld c,l
        call b2_table
        pop bc
        pop de
        ld a,e
        cp 6
        jr nc,.gone
        cp 4
        ld a,17                 ; som do GB $11
        jr c,.s
        ld a,18                 ; som do GB $18
.s:     ld ix,b2_p100
        ld (ix+7),a
        jp award                ; +100
.gone:  push de
        ld ix,b2_p100           ; o ultimo toque tambem da +100 (GB: 100 e 500)
        ld (ix+7),18
        call award
        pop de
        ld a,d
        cpl
        ld hl,b2_alive
        and (hl)
        ld (hl),a
        ld ix,b2_p500
        call award              ; +500
        ld a,(b2_alive)
        or a
        ret nz
        ld ix,b2_p30k           ; os cinco: +30000
        call award
        ld a,60
        ld (b2_timer),a
        ret

absHL:  bit 7,h
        ret z
negHL:  xor a
        sub l
        ld l,a
        sbc a,a
        sub h
        ld h,a
        ret

; ---- desenhar os ovos alterados (fase grafica): tabela do banco 4 + ecra
b2_flush:                       ; desenha o primeiro ovo pendente
        ld a,(b2_dirty)
        or a
        ret z
        ld c,0
        ld b,1
.r:     rrca
        jr c,.go
        inc c
        sla b
        jr .r
.go:    ld a,b
        cpl
        ld hl,b2_dirty
        and (hl)
        ld (hl),a
        jp b2_screen

b2_table:                       ; C = ovo: escreve o desenho na tabela (fase logica)
        ld b,0
        ld hl,b2_state
        add hl,bc
        ld a,(hl)
        ld hl,b2_pos
        add hl,bc
        add hl,bc
        ld d,(hl)               ; x0
        inc hl
        ld e,(hl)               ; y0
        push af                 ; ovos inteiros (estados 0-2): y + balanco (0/1)
        cp 3
        jr nc,.nb
        push hl
        ld hl,b2_bob
        add hl,bc
        ld a,e
        add a,(hl)
        ld e,a
        pop hl
.nb:    pop af
        ; origem: estado 0..5 -> b2eggs + estado*96 ; 6 = vazio
        cp 5                    ; 5 (bebe a voar) e 6: celula vazia
        ld hl,b2_blank
        push af
        ld a,1
        jr nc,.ob
        xor a
.ob:    ld (b2_isblank),a
        pop af
        jr nc,.o
        ld l,a
        ld h,0
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl               ; *32
        push de
        ld d,h
        ld e,l
        add hl,hl
        add hl,de               ; *96
        pop de
        ld bc,b2eggs
        add hl,bc
.o:     ld (b2_src),hl
        ; caixa: x = x0-8 (24 px), y = y0-8 (32 linhas)
        ld a,d
        sub 8
        ld (b2_x),a
        ld a,e
        sub 8
        ld (b2_y),a
        ; tabela (banco 4): y*20 + x/8
        ld l,a
        ld h,0
        add hl,hl
        add hl,hl
        ld b,h
        ld c,l
        add hl,hl
        add hl,hl
        add hl,bc
        ld a,(b2_x)
        rrca
        rrca
        rrca
        and 31
        ld c,a
        ld b,0
        add hl,bc
        ld bc,tablegfx
        add hl,bc
        ld de,(b2_src)
        ld b,32
.t:     ld a,(de)
        ld (hl),a
        inc de
        inc hl
        ld a,(de)
        ld (hl),a
        inc de
        inc hl
        ld a,(de)
        ld (hl),a
        inc de
        push de
        ld de,18
        add hl,de
        pop de
        ld a,(b2_isblank)       ; o vazio nao avanca
        or a
        jr z,.t2
        dec de
        dec de
        dec de
.t2:    djnz .t
        ret

b2_screen:                      ; C = ovo: copia da tabela para o ecra (fase grafica)
        ld b,0
        ld hl,b2_pos
        add hl,bc
        add hl,bc
        ld a,(hl)
        sub 8
        ld (b2_x),a
        inc hl
        ld a,(hl)
        sub 8
        ld (b2_y),a
        ; ecra (camara 0): x+8
        ld a,(b2_x)
        add a,8
        ld c,a
        ld a,(b2_y)
        ld b,a
        call scraddr
        ; copiar da tabela para o ecra
        push hl
        ld a,(b2_y)
        ld l,a
        ld h,0
        add hl,hl
        add hl,hl
        ld b,h
        ld c,l
        add hl,hl
        add hl,hl
        add hl,bc
        ld a,(b2_x)
        rrca
        rrca
        rrca
        and 31
        ld c,a
        ld b,0
        add hl,bc
        ld bc,tablegfx
        add hl,bc
        ex de,hl
        pop hl
        ld b,32
.s:     ld a,(de)
        ld (hl),a
        inc de
        inc l
        ld a,(de)
        ld (hl),a
        inc de
        inc l
        ld a,(de)
        ld (hl),a
        dec l
        dec l
        push hl
        ld hl,18
        add hl,de
        ex de,hl
        pop hl
        call downhl
        djnz .s
        ret

; posicoes (corpo do ovo, ja com o deslocamento de 8 px da mesa do bonus)
b2_pos:     db 32,16, 96,16, 64,36, 32,56, 96,56
b2_p100:    db 0,0,0,0,$10,$00,0,17,0
b2_p500:    db 0,0,0,0,$50,$00,0,18,0
b2_p30k:    db 0,0,0,0,$00,$30,0,10,0
b2_blank:   db 0,0,0
b2eggs:     incbin "b2eggs.bin"


; ============================================================
; BONUS STAGE 3 (seccao 10 do GB; logica $21A2/$21CC/$2A5D do banco 0)
; Entra-se pelo buraco do canto superior direito da zona do topo ($4473).
; 8 estrelas em circulo: acertar numa estrela faz sair um crocodilo (+10,
; som $03); acertar no crocodilo apaga-o e a estrela fica acesa (+1000, som $0E);
; estrela ja acesa: +50. As 8 acesas: +50000 e recomeca (GB $4ABE).
; As mesas dos bonus 2 e 3 estao comprimidas (LZ) no fim do banco 4 e sao
; descomprimidas para o grafico/mascara ao entrar.
B3N         EQU 8

; HL = origem comprimida, DE = destino (as copias vem do proprio destino)
unlz:   ld a,(hl)
        inc hl
        or a
        ret z
        bit 7,a
        jr nz,.m
        ld c,a
        ld b,0
        ldir
        jr unlz
.m:     and $7F
        add a,4
        ld c,a
        ld b,0
        push hl
        ld a,(hl)
        inc hl
        ld h,(hl)
        ld l,a
        push de
        ex de,hl
        or a
        sbc hl,de
        pop de
        ldir
        pop hl
        inc hl
        inc hl
        jr unlz

b2_init:
        ld hl,Z_B2G
        ld de,tablegfx
        call unlz
        ld hl,Z_B2M
        ld de,mask
        call unlz
        jp b2_reset

b3_init:
        ld hl,Z_B3G
        ld de,tablegfx
        call unlz
        ld hl,Z_B3M
        ld de,mask
        call unlz
        call b3_mkimg
b3_reset:
        ld hl,b3_state
        ld b,B3N*3+2
.c:     ld (hl),0
        inc hl
        djnz .c
        ret

; ---- choques com as estrelas (no GB sao objetos: caixa, nao mascara)
b3_collide:
        ld a,(posx+1)
        sub 8
        ld c,a
        ld a,(posy+1)
        sub 8
        ld b,a                  ; (C,B) = centro da bola
        ld ix,b3_pos
        ld e,0
.k:     ld a,c
        sub (ix+0)
        add a,4
        cp 24
        jr nc,.nx
        ld d,a                  ; x relativo 0..23
        ld a,b
        sub (ix+1)
        add a,4
        cp 24
        jr c,.got
.nx:    inc ix
        inc ix
        inc e
        ld a,e
        cp B3N
        jr nz,.k
        ret
.got:   ; A = y relativo, D = x relativo (12 = centro)
        ld (b3_ry),a
        push af
        ld a,d
        ld (b3_rx),a
        pop af
        push de
        ld h,a
        ld l,d
        ld d,0
        push hl
        ld hl,b3_cool
        add hl,de
        ld a,(hl)
        ld (hl),8               ; (enquanto a bola estiver por cima, nao conta outra vez)
        or a
        pop hl
        pop de
        ret nz
        ; (GB: as estrelas nao sao solidas, a bola passa sempre por cima; conta ao entrar)
        ld d,0
        ld hl,b3_state
        add hl,de
        ld a,(hl)
        cp 2
        jr nc,.lit
        inc (hl)
        or a
        ld ix,b3_p10
        jr z,.d1
        ld ix,b3_p1000
.d1:    push de
        call award
        pop de
        ld hl,b3_anim           ; o crocodilo comeca a contar o tempo fora
        add hl,de
        ld (hl),0
        ld hl,b3_dirty
        ld a,e
        call setbit
        ld hl,b3_state
        ld b,B3N
.a:     ld a,(hl)
        cp 2
        ret nz
        inc hl
        djnz .a
        ld a,60
        ld (b3_timer),a
        ret
.lit:   ld ix,b3_p50
        jp award

; HL = velocidade com pelo menos 1 px/frame no mesmo sentido
minspd: push af
        bit 7,h
        jr nz,.n
        ld a,h
        or a
        jr nz,.ok
        ld hl,$0100
        jr .ok
.n:     ld a,h
        cp $FF
        jr nz,.ok
        ld hl,-$0100
.ok:    pop af
        ret

setbit:                         ; (HL) |= 1 << A
        ld b,a
        inc b
        ld a,1
        jr .s
.l:     add a,a
.s:     djnz .l
        or (hl)
        ld (hl),a
        ret

b3_pos:     db 64,16, 88,24, 96,48, 88,72, 64,80, 40,72, 32,48, 40,24
b3_p10:     db 0,0,0,0,$01,$00,0,1,0
b3_p1000:   db 0,0,0,0,$00,$01,0,4,0
b3_p50:     db 0,0,0,0,$05,$00,0,0,0
b3_round:   db 0,0,0,0,$00,$50,0,10,0   ; as 8 acesas: +50000 (GB $4ABE: DE=$5000)
; variaveis do bonus 2 (so usadas com o banco 4 ligado)
b2_state:   ds 5
b2_cool:    ds 5
b2_alive:   db 0
b2_dirty:   db 0
b2_timer:   db 0
b2_bx:      db 0
b2_by:      db 0
b2_src:     dw 0
b2_x:       db 0
b2_y:       db 0
b2_isblank: db 0
b2_bobt:    db 0
b2_bob:     ds 5
b3_state:   ds B3N
b3_cool:    ds B3N
b3_dirty:   db 0
b3_timer:   db 0
b3_anim:    ds B3N
b3_x:       db 0
b3_y:       db 0
b3_rx:      db 0
b3_ry:      db 0

; (passadas da memoria baixa para aqui: so correm com o banco 4 ligado)
B3OUT       EQU 143             ; 2,4 s como no GB (143 passos de logica)
b3_frame:
        ld hl,b3_cool
        ld b,B3N
.d:     ld a,(hl)
        or a
        jr z,.n
        dec (hl)
.n:     inc hl
        djnz .d
        ; crocodilos fora: animacao e tempo
        ld c,0
.g:     ld b,0
        ld hl,b3_state
        add hl,bc
        ld a,(hl)
        cp 1
        jr nz,.gn
        ld hl,b3_anim
        add hl,bc
        inc (hl)
        ld a,(hl)
        cp B3OUT
        jr c,.ga
        ld (hl),0               ; esconde-se: estrela normal outra vez
        ld hl,b3_state
        add hl,bc
        ld (hl),0
        jr .gd
.ga:    and 15                  ; de 16 em 16 passos muda o desenho (GB)
        jr nz,.gn
.gd:    ld hl,b3_dirty
        ld a,c
        push bc
        call setbit
        pop bc
.gn:    inc c
        ld a,c
        cp B3N
        jr nz,.g
        ld a,(b3_timer)
        or a
        ret z
        dec a
        ld (b3_timer),a
        ret nz
        ld ix,b3_round          ; as 8 acesas: +50000 e estrelas novas
        call award
        call b3_reset
        xor a
        jp set_cam

b3_tabaddr:

        ld c,a
        push bc
        ld l,b
        ld h,0
        add hl,hl
        add hl,hl
        ld d,h
        ld e,l
        add hl,hl
        add hl,hl
        add hl,de
        ld a,c
        rrca
        rrca
        rrca
        and 31
        ld e,a
        ld d,0
        add hl,de
        ld de,tablegfx
        add hl,de
        pop bc
        push hl
        ld a,c
        add a,8
        ld c,a
        call scraddr
        ex de,hl
        pop hl
        ret



rev8:   push bc                 ; inverte a ordem dos bits de A
        ld c,a
        ld b,8
.r:     rr c
        rla
        djnz .r
        pop bc
        ret
b2baby:     incbin "b2baby.bin" ; (bebes do bonus 2: 16x16 para a esquerda; espelhado)
bank4_code_end:
        ASSERT bank4_code_end <= $D680
        ORG $D680
        incbin "bank4.bin",5760,(8+168)*MASKW   ; mascara (linhas -8..167) do bonus ativo
        ; mesas dos bonus 2 e 3 comprimidas + desenhos do bonus 3
        INCLUDE "bonuszip.inc"
bonuszip:   incbin "bonuszip.bin"
b3gfx:      incbin "b3gfx.bin"
sling_b2:   incbin "sling_b2.bin"   ; fisgas acesas dos bonus 2 e 3
sling_b3:   incbin "sling_b3.bin"
; bonus dos ovos: com a bola na metade de cima do ecra, num frame em que se desenha
; um ovo os bebes apagados so voltam no frame seguinte: o frame nao se atrasa e a bola
; e desenhada antes de o feixe la chegar (deixa de piscar)
b2_fchk: ld a,(fl_drew)
        ld hl,bn_on             ; com o letreiro BONUS STAGE os ovos esperam
        or (hl)                 ; (no fim o set_cam redesenha a mesa com eles)
        ret nz
        ld a,(b2_dirty)
        or a
        ret z
        ld a,(posy+1)
        cp 8+96
        sbc a,a                 ; $FF com a bola no alto
        ld (b2_skipd),a
        jp b2_flush
b2_dchk: ld hl,b2_skipd         ; NZ: nao desenhar bebes neste frame
        ld a,(hl)
        ld (hl),0
        or a
        ret
b2_skipd: db 0
bank4_data_end:
        ASSERT bank4_data_end <= $10000
        SAVEBIN "bank4_full.bin",$C000,$4000
        PAGE 6
        ORG $C000
        incbin "bank6.bin",0,3840       ; grafico, linhas 0..191
        ORG $CF00
; (codigo que so corre com o banco 6 ligado: modo 2)
upblk_reset:
        ld hl,upblk_on
        ld b,upblk_n
.c:     ld (hl),1
        inc hl
        djnz .c
        ld a,upblk_n
        ld (upblk_cnt),a
        ld a,21
        ld (upblk_l),a
        ld (upblk_r),a
        call tgt_reset
        ld ix,upblocks
        ld b,upblk_n
.r:     push bc
        ld d,(ix+0)
        ld e,(ix+1)
        ld a,1
        call upblk_set
        inc ix
        inc ix
        pop bc
        djnz .r
        ret

upblk_gaddr:                    ; D = linha, E = coluna -> HL = grafico (linha*8*20 + coluna)
        ld a,d
        add a,a
        add a,a
        add a,a
        ld l,a
        ld h,0
        add hl,hl
        add hl,hl
        ld b,h
        ld c,l
        add hl,hl
        add hl,hl
        add hl,bc
        ld c,e
        ld b,0
        add hl,bc
        ld bc,tablegfx
        add hl,bc
        ret
upblk_maddr:                    ; D = linha, E = coluna -> HL = mascara ((linha*8+8)*32 + coluna+1)
        ld a,d
        add a,a
        add a,a
        add a,a
        add a,8
        ld l,a
        ld h,0
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        ld c,e
        inc c
        ld b,0
        add hl,bc
        ld bc,mask
        add hl,bc
        ret

upblk_set:                      ; D = linha, E = coluna, A = 0 apagar / 1 repor (grafico e mascara)
        ld (ub_mode),a
        push de
        call .do
        pop de
        ret
.do:    push de
        call upblk_gaddr
        ld de,blocktile
        ld b,8
.g:     ld a,(ub_mode)
        or a
        ld a,0
        jr z,.gz
        ld a,(de)
.gz:    ld (hl),a
        inc de
        push de
        ld de,20
        add hl,de
        pop de
        djnz .g
        pop de
        call upblk_maddr
        ld de,blocktile+8
        ld b,8
.m:     ld a,(ub_mode)
        or a
        ld a,0
        jr z,.mz
        ld a,(de)
.mz:    ld (hl),a
        inc de
        push de
        ld de,32
        add hl,de
        pop de
        djnz .m
        ret

; choque na zona de cima: A = direcao do contacto. NZ = bola apanhada (sem ressalto)
upper_hit:
        add a,a
        ld e,a
        ld d,0
        ld hl,probetab
        add hl,de
        ld a,(posx+1)
        sub 8
        add a,(hl)
        ld c,a                  ; x do contacto
        inc hl
        ld a,(posy+1)
        sub 8
        add a,(hl)
        ld b,a                  ; y do contacto
        ; --- cabeca de crocodilo ao centro (boca: x 72-87, y 36-55)
        ld a,(cg_cool)
        or a
        jr nz,.blk
        ld a,c
        sub 72
        cp 16
        jr nc,.blk
        ld a,b
        sub 36
        cp 20
        jr nc,.blk
        ld a,(cg_state)
        cp 2
        jr z,.cap
        xor a                   ; boca fechada ou recolhida: so ressalta
        ret
.cap:   ld a,4
        ld (hold_act),a
        ld a,60
        ld (hold_t),a
        ld hl,0
        ld (velx),hl
        ld (vely),hl
        ld ix,head_prize
        ld (ix+7),14
        call award              ; +1000
        or 1
        ret
.blk:   ; --- blocos (celulas de 8x8): ponto de contacto e, se nao houver bloco,
        ; 4 px a esquerda e a direita (o contacto pode cair mesmo na aresta)
        ld (uh_xy),bc
        call .cell
        ret nz
        ld bc,(uh_xy)
        ld a,c
        sub 4
        ld c,a
        call .cell
        ret nz
        ld bc,(uh_xy)
        ld a,c
        add a,4
        ld c,a
        call .cell
        ret nz
        ld bc,(uh_xy)           ; e 2 px abaixo: a bola pousada em cima de um bloco
        inc b                   ; toca-o 1 px acima da celula (ficava parada em
        inc b                   ; cima dele sem o partir)
.cell:  ld a,b
        rrca
        rrca
        rrca
        and 31
        ld d,a                  ; linha
        ld a,c
        rrca
        rrca
        rrca
        and 31
        ld e,a                  ; coluna
        push de
        call tgt_hit            ; alvo nesta celula?
        pop de
        ret nz
        ld ix,upblocks
        ld hl,upblk_on
        ld b,upblk_n
.s:     ld a,(ix+0)
        cp d
        jr nz,.n
        ld a,(ix+1)
        cp e
        jr nz,.n
        ld a,(hl)
        or a
        jr z,.no
        ld (hl),0
        xor a
        call upblk_set          ; apagar
        ld a,(ub_qn)            ; desenhar no proximo frame
        cp 4
        jr nc,.full
        ld l,a
        inc a
        ld (ub_qn),a
        ld h,0
        add hl,hl
        ld bc,ub_q
        add hl,bc
        ld (hl),d
        inc hl
        ld (hl),e
.full:  ld a,e                  ; grupo da esquerda (colunas < 9) ou da direita
        cp 9
        ld hl,upblk_l
        jr c,.gl
        ld hl,upblk_r
.gl:    dec (hl)
        call up_checks
.pts:   ld ix,egg_prize
        call award              ; +100, som do GB $0C
        or 1                    ; NZ: encontrou (mas a bola ressalta normalmente)
        ret
.n:     inc ix
        inc ix
        inc hl
        djnz .s
.no:    xor a
        ret

; desenhar as celulas de blocos partidos (fase grafica)
upblk_flush:
        ld a,(ub_qn)
        or a
        ret z
        ld b,a
        xor a
        ld (ub_qn),a
        ld hl,ub_q
.c:     push bc
        ld d,(hl)
        inc hl
        ld e,(hl)
        inc hl
        push hl
        call upblk_gaddr
        push hl
        ld a,e
        add a,a
        add a,a
        add a,a
        add a,8
        ld c,a
        ld a,d
        add a,a
        add a,a
        add a,a
        ld b,a
        call scraddr
        pop de
        ld b,8
.l:     ld a,(de)
        ld (hl),a
        push hl
        ld hl,20
        add hl,de
        ex de,hl
        pop hl
        call downhl
        djnz .l
        pop hl
        pop bc
        djnz .c
        ret

upblk_on:   ds upblk_n,1
upblk_cnt:  db upblk_n
ub_mode:    db 0
ub_qn:      db 0
ub_q:       ds 8


; ---- alvos do topo da zona de cima (GB $454A: 5+5, +300, som $10)
; (medido no GB: em cada lado 3 alvos na linha de cima e 2 na parede;
;  bits 0..4 de $C355/$C356 pela ordem: parede de baixo, parede de cima, linha)
tgt_rows:   db 6,4,1,1,1, 6,4,1,1,1
tgt_cols:   db 1,1,3,5,7, 18,18,16,14,12
tgt_hit:                        ; D = linha, E = coluna da celula tocada
        ld hl,tgt_cols
        ld b,10
        ld c,0
.f:     ld a,(hl)
        cp e
        jr nz,.nf
        push hl
        ld hl,tgt_rows
        push bc
        ld b,0
        add hl,bc
        pop bc
        ld a,(hl)
        pop hl
        cp d
        jr z,.got
.nf:    inc hl
        inc c
        djnz .f
        xor a
        ret
.got:   ; C = alvo 0..9
        ld a,c
        cp 5
        ld hl,tgt_l
        jr c,.s
        ld hl,tgt_r
        sub 5
.s:     ld b,a
        inc b
        ld a,1
        jr .b2
.b1:    add a,a
.b2:    djnz .b1                ; A = bit do alvo dentro do conjunto
        ld b,a
        and (hl)
        jr z,.new
        xor a                   ; ja estava em baixo
        ret
.new:   ld a,b
        or (hl)
        ld (hl),a
        push bc
        ld a,c
        ld b,0                  ; apagar a celula
        call tgt_set
        pop bc
        ld a,(ub_qn)            ; desenhar no proximo frame
        cp 4
        jr nc,.q
        ld l,a
        inc a
        ld (ub_qn),a
        ld h,0
        add hl,hl
        ld de,ub_q
        add hl,de
        push hl
        ld hl,tgt_rows
        ld e,c
        ld d,0
        add hl,de
        ld a,(hl)
        pop hl
        ld (hl),a               ; linha
        inc hl
        push hl
        ld hl,tgt_cols
        add hl,de
        ld a,(hl)
        pop hl
        ld (hl),a               ; coluna
.q:     ld ix,tgt_prize
        call award              ; +300
        call up_checks
        or 1
        ret

; A = alvo 0..9, B = 0 apagar / 1 repor  (grafico e mascara, linha 1)
tgt_set:
        push af
        ld a,b
        ld (ub_mode),a
        pop af
        push af
        ld e,a
        ld d,0
        ld hl,tgt_rows
        add hl,de
        ld b,(hl)               ; linha
        ld hl,tgt_cols
        add hl,de
        ld e,(hl)               ; coluna
        ld d,b
        pop af
        add a,a
        add a,a
        add a,a
        add a,a                 ; *16
        ld c,a
        ld b,0
        ld hl,uptargets
        add hl,bc
        push hl                 ; origem (8 grafico + 8 mascara)
        push de
        call upblk_gaddr
        pop de
        ex (sp),hl              ; HL = origem, (sp) = destino grafico
        pop bc                  ; BC = destino grafico
        push de
        ld e,8
.g:     ld a,(ub_mode)
        or a
        ld a,0
        jr z,.gz
        ld a,(hl)
.gz:    ld (bc),a
        inc hl
        push hl
        ld hl,20
        add hl,bc
        ld b,h
        ld c,l
        pop hl
        dec e
        jr nz,.g
        pop de
        push hl
        call upblk_maddr
        ld b,h
        ld c,l
        pop hl
        ld e,8
.m:     ld a,(ub_mode)
        or a
        ld a,0
        jr z,.mz
        ld a,(hl)
.mz:    ld (bc),a
        inc hl
        push hl
        ld hl,32
        add hl,bc
        ld b,h
        ld c,l
        pop hl
        dec e
        jr nz,.m
        ret

tgt_reset:                      ; todos os alvos de pe
        xor a
        ld (tgt_l),a
        ld (tgt_r),a
        ld c,0
.r:     ld a,c
        ld b,1
        push bc
        call tgt_set
        pop bc
        inc c
        ld a,c
        cp 10
        jr nz,.r
        ret

; grupos completos: +1 bonus; esquerda completa (alvos + blocos) arma o bonus 2;
; direita completa: +10000 e volta tudo (aproximacao: o GB faz outra coisa em $28B1)
up_checks:
        ld a,(tgt_l)
        cp $1F
        jr nz,.right            ; esquerda incompleta: ver so a direita
        ld a,(upblk_l)
        or a
        jr nz,.right
        ld a,(b2_armed)
        or a
        jr nz,.right
        ld a,1
        ld (b2_armed),a
        call bonus_add          ; +1 bonus
        ld a,11                 ; som (GB $1A)
        call play_sfx
.right: ld a,(tgt_r)
        cp $1F
        ret nz
        ld a,(upblk_r)
        or a
        ret nz
        ld a,(door_open)
        or a
        ret nz
        ld a,1                  ; GB $28B1: abre a porta do canto superior direito
        ld (door_open),a
        call door_apply
        ld a,11
        call play_sfx
        xor a
        jp set_cam

up_reset_left:                  ; (GB $461E) alvos e blocos da esquerda de volta
        xor a
        ld (tgt_l),a
        ld c,0
.t:     ld a,c
        ld b,1
        push bc
        call tgt_set
        pop bc
        inc c
        ld a,c
        cp 5
        jr nz,.t
        ld a,21
        ld (upblk_l),a
        ld b,0
        jr up_reset_side
up_reset_right:
        xor a
        ld (tgt_r),a
        ld c,5
.t:     ld a,c
        ld b,1
        push bc
        call tgt_set
        pop bc
        inc c
        ld a,c
        cp 10
        jr nz,.t
        ld a,21
        ld (upblk_r),a
        ld b,1
up_reset_side:                  ; B = 0 esquerda (colunas < 9) / 1 direita
        ld ix,upblocks
        ld hl,upblk_on
        ld c,upblk_n
.r:     ld a,(ix+1)
        cp 9
        ld a,0
        jr c,.lft
        inc a
.lft:   cp b
        jr nz,.nx
        ld a,(hl)
        or a
        jr nz,.nx
        ld (hl),1
        push bc
        push hl
        ld d,(ix+0)
        ld e,(ix+1)
        ld a,1
        call upblk_set
        ld hl,upblk_cnt
        inc (hl)
        pop hl
        pop bc
.nx:    inc ix
        inc ix
        inc hl
        dec c
        jr nz,.r
        ret

tgt_prize:  db 0,0,0,0,$30,$00,0,5,0
tgt_l:      db 0
tgt_r:      db 0
upblk_l:    db 21
upblk_r:    db 21
uptargets:  incbin "uptargets.bin"


; ---- CABECA CENTRAL da zona de cima: 3 desenhos (GB: tiles $95/$97/$AB, o 4.o
; crocodilo da rotina das cabecas, temporizador $C366): recolhida, fechada, aberta.
; Escreve o desenho e a mascara (x 72-87, y 24-55) na tabela do banco 6.
cg_apply:
        ld a,(cg_state)
        ld (cg_drawn),a
        add a,a
        add a,a
        add a,a
        add a,a
        add a,a
        add a,a                 ; *64
        ld e,a
        ld d,0
        ld hl,cghead
        add hl,de
        push hl
        ld de,tablegfx+24*20+9
        ld b,32
.g:     ld a,(hl)
        ld (de),a
        inc hl
        inc de
        ld a,(hl)
        ld (de),a
        inc hl
        push hl
        ld hl,19
        add hl,de
        ex de,hl
        pop hl
        djnz .g
        pop hl
        ld de,192
        add hl,de               ; mascaras
        ld de,mask+(24+8)*MASKW+10
        ld b,32
.m:     ld a,(hl)
        ld (de),a
        inc hl
        inc de
        ld a,(hl)
        ld (de),a
        inc hl
        push hl
        ld hl,MASKW-1
        add hl,de
        ex de,hl
        pop hl
        djnz .m
        ret

; fase grafica: copiar a cabeca da tabela para o ecra (camara 0, x+8)
cg_logic:                       ; fase logica: tabela e mascara do banco 6
        ld a,(cg_state)
        ld hl,cg_drawn
        cp (hl)
        ret z
        call cg_apply
        ld a,1
        ld (cg_scr),a
        ret
cg_flush:                       ; fase grafica: so copiar para o ecra
        call up_hearts
        ld a,(cg_scr)
        or a
        ret z
        xor a
        ld (cg_scr),a
        ld b,24
        ld c,72+8
        call scraddr
        ld de,tablegfx+24*20+9
        ld b,32
.s:     ld a,(de)
        ld (hl),a
        inc de
        inc l
        ld a,(de)
        ld (hl),a
        dec l
        push hl
        ld hl,19
        add hl,de
        ex de,hl
        pop hl
        call downhl
        djnz .s
        ret

cg_drawn:   db $FF           ; forca o primeiro desenho
cg_scr:     db 0
cghead:     incbin "cghead.bin"


; ---- BURACOS DA ZONA DE CIMA (medidos no GB):
;  - parede direita (x 140, y 80; GB $4688 tipo 2): +100, som $08, fica la 45
;    frames e sai disparada para cima e para a esquerda ($2AA2 indice 5)
;  - canto superior esquerdo (x 12, y 11): +1000 e a bola vai sair pela boca
;    da cabeca central (como uma passagem)
up_holes:
        ld a,(hold_t)
        or a
        ret nz
        ld a,(uh_cool)
        or a
        jr z,.c
        dec a
        ld (uh_cool),a
        ret
.c:     ld a,(posx+1)
        sub 8
        ld c,a
        ld a,(posy+1)
        sub 8
        ld b,a
        ld a,c                  ; (o GB apanha a bola no buraco mesmo com a porta aberta)
        sub 134
        cp 13
        jr nc,.tl
        ld a,b
        sub 74
        cp 13
        jr nc,.tl
        ld a,6
        ld e,140
        ld d,80
        ld ix,uh_p100
        jr .cap
.tl:    ld a,c
        sub 6
        cp 13
        ret nc
        ld a,b
        sub 5
        cp 13
        ret nc
        ld a,4
        ld e,12
        ld d,11
        ld ix,uh_p1000
.cap:   ld (hold_act),a
        ld a,e
        add a,8
        ld (posx+1),a
        ld a,d
        add a,8
        ld (posy+1),a
        xor a
        ld (posx),a
        ld (posy),a
        ld a,45
        ld (hold_t),a
        ld hl,0
        ld (velx),hl
        ld (vely),hl
        jp award
uh_p100:    db 0,0,0,0,$10,$00,0,12,0
uh_p1000:   db 0,0,0,0,$00,$01,0,3,0

blocktile: incbin "blocktile.bin"
upblocks: incbin "upblocks.bin"

door_boost6:                    ; zona de cima: dentro da porta aberta (a bola nao vem
                                ; do topo) e levada para cima, ao centro da porta
        ld a,(door_open)
        or a
        ret z
        ld hl,(vely)            ; so a bola que sobe (a que desce do topo passa)
        bit 7,h
        ret z
        ld a,(posx+1)
        cp 8+134
        ret c
        ld a,(posy+1)
        cp 8+40
        ret nc
        ld a,(posx+1)           ; vx = (145 - x) * 16
        sub 8+145
        neg
        ld l,a
        add a,a
        sbc a,a
        ld h,a
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        ld (velx),hl
        ld hl,-$0300
        ld (vely),hl
        ret
bank6_code_end:
        ASSERT bank6_code_end <= $D680
        ORG $D680
        incbin "bank6.bin",$1680,216*32 ; mascara de colisao (linhas 0..215)
; linhas 216+ da mascara: a bola nunca chega la (sai para a mesa em y 184)
up_hearts:                      ; coracoes do topo da mesa principal, vistos no fundo
        ld a,(grp_bits+4)       ; da zona de cima (linhas 160-167 = mesa 16-23)
        and $0F
        ld hl,uh_hd
        cp (hl)
        ret z
        ld (hl),a
        ld c,a
        ld de,tablegfx+160*20+5
        ld b,4
.k:     rr c
        push bc
        ld hl,heartoff
        jr nc,.o
        ld hl,heartgfx
.o:     push de
        ld b,8
.r:     ld a,(hl)
        ld (de),a
        inc hl
        inc de
        ld a,(hl)
        ld (de),a
        inc hl
        ld a,e
        add a,19
        ld e,a
        jr nc,.n
        inc d
.n:     djnz .r
        pop de
        inc de
        inc de
        pop bc
        djnz .k
        ld hl,tablegfx+160*20+5 ; e para o ecra
        ld b,160
.s:     push bc
        push hl
        ld c,48
        call scraddr
        ex de,hl
        pop hl
        push hl
        ld bc,8
        ldir
        pop hl
        ld c,20
        add hl,bc
        pop bc
        inc b
        ld a,b
        cp 168
        jr nz,.s
        ret
uh_hd:  db $08                  ; o desenho de origem tem o coracao 3
mdoor_data: incbin "mdoor.bin"  ; porta da parede esquerda: fechada / aberta (24 linhas x g,g,m,m)
; ------------------------------------------------------------
; ECRA DE PONTUACAO (GB): depois do crocodilo comer a bola. Desenho do GB (SCORE,
; moldura, 2 jacares) comprimido (LZ, por colunas), TOP e 1P, caixa do BONUS a
; descer para os pontos e o 1P a piscar; ~5 s ao todo.
SCY     EQU 20                  ; linha do ecra do topo do desenho (152 linhas)
score6: ld a,6
        ld (home_bank),a
        ld a,$FF
        call play_song
        xor a
        ld (sc_f),a
        ld b,a                  ; limpar x 0-175
.cl:    push bc
        ld c,0
        call scraddr
        ld b,22
.c2:    ld (hl),0
        inc l
        djnz .c2
        pop bc
        inc b
        ld a,b
        cp 192
        jr nz,.cl
        call sc_unlz
        ld hl,hiscore+1
        ld b,SCY+72
        call sc_num
        call sc_1p
        call sc_bon             ; o bonus fica ~2 s a vista antes de contar (GB: 135
        ld b,50                 ; frames dele)
.w:     push bc
        call sc_w2
        pop bc
        djnz .w
.cnt:   call sc_bon
        ld a,(tilted)           ; com TILT nao ha bonus
        or a
        jr nz,.bl
        ld a,(bonus)
        or a
        jr z,.bl
        ld a,(score+2)          ; +1000 x multiplicador
        ld hl,mult
        add a,(hl)
        daa
        ld (score+2),a
        ld a,(score+1)
        adc a,0
        daa
        ld (score+1),a
        ld a,(score)
        adc a,0
        daa
        ld (score),a
        ld a,(bonus)
        sub 1
        daa
        ld (bonus),a
        ld a,1
        ld (scorechg),a
        ld (bonchg),a
        call draw_panel
        call sc_1p
        ld a,1
        call play_sfx
        call sc_w2
        jr .cnt
.bl:    ld a,(sc_f)             ; o 1P pisca ate aos ~5 s
        cp 250
        ret nc
        and 8
        ld (sc_blank),a
        call sc_1p
        xor a
        ld (sc_blank),a
        call sc_w2
        jr .bl
sc_w2:  call .h                 ; 2 frames
.h:     halt
        call sound_frame
        ld hl,sc_f
        inc (hl)
        ret nz
        dec (hl)
        ret
sc_1p:  ld hl,score+1
        ld b,SCY+88
sc_num: ld c,9*8                ; HL = 3 bytes BCD, B = linha: "0" + 6 digitos + "0"
        xor a
        call sc_dig
        ld e,3
.b:     ld a,(hl)
        rrca
        rrca
        rrca
        rrca
        call sc_dig
        ld a,(hl)
        call sc_dig
        inc hl
        dec e
        jr nz,.b
        xor a
sc_dig: push hl                 ; digito A (0-9), 8x8, em (C, B); C += 8
        push de
        push bc
        and 15
        add a,a
        add a,a
        add a,a
        ld l,a
        ld h,0
        ld de,sc_d8
        add hl,de
        ld a,(sc_blank)
        or a
        jr z,.n
        ld hl,heartoff
.n:     ex de,hl
        call scraddr
        ld b,8
.r:     ld a,(de)
        ld (hl),a
        inc de
        call downhl
        djnz .r
        pop bc
        ld a,c
        add a,8
        ld c,a
        pop de
        pop hl
        ret
sc_bon: ld a,(bonus)            ; caixa do BONUS: 2 digitos + "000" + x + multiplicador
        ld c,8*8
        push af
        rrca
        rrca
        rrca
        rrca
        call sc_d16
        pop af
        call sc_d16
        xor a
        call sc_d16
        xor a
        call sc_d16
        xor a
        call sc_d16
        ld a,(mult)
        ld c,14*8
sc_d16: push bc                 ; digito A em 8x16: a letra 8x8 com as linhas a dobrar,
        and 15                  ; branca em fundo preto
        add a,a
        add a,a
        add a,a
        ld l,a
        ld h,0
        ld de,sc_d8
        add hl,de
        ex de,hl
        ld b,SCY+134
        call scraddr
        ld b,8
.r:     ld a,(de)
        cpl
        ld c,a
        ld (hl),a
        call downhl
        ld (hl),c
        call downhl
        inc de
        djnz .r
        pop bc
        ld a,c
        add a,8
        ld c,a
        ret
; LZ (formato da musica) descomprimido para o ecra por colunas: coluna 0-19
; (x 8-167), linhas SCY..SCY+151; as copias leem o proprio ecra
sc_unlz:
        ld hl,sc_lz
        ld de,0                 ; D = coluna, E = linha
.tok:   ld a,d
        cp 20
        ret z
        ld a,(hl)
        inc hl
        bit 7,a
        jr nz,.m
        ld b,a
.lit:   ld a,(hl)
        inc hl
        call .put
        djnz .lit
        jr .tok
.m:     and $7F
        add a,4
        ld b,a                  ; B = quantos
        ld c,(hl)               ; deslocamento para tras
        inc hl
        ld a,(hl)
        inc hl
        push hl
        push bc
        push de
        ld b,a                  ; BC = deslocamento
        ld a,e                  ; HL = linha - deslocamento (com sinal)
        sub c
        ld l,a
        ld a,0
        sbc a,b
        ld h,a
        ld bc,152
.s:     bit 7,h                 ; negativo: coluna anterior
        jr z,.s1
        add hl,bc
        dec d
        jr .s
.s1:    ld e,l
        ld (sc_src),de
        pop de
        pop bc
.cp:    push de
        ld de,(sc_src)
        call .get
        inc e
        push af
        ld a,e
        cp 152
        jr c,.g1
        ld e,0
        inc d
.g1:    ld (sc_src),de
        pop af
        pop de
        call .put
        djnz .cp
        pop hl
        jr .tok
.get:   push bc                 ; A = ecra (coluna D, linha E)
        push hl
        call .adr
        ld a,(hl)
        pop hl
        pop bc
        ret
.put:   push bc                 ; ecra (D, E) = A; avancar
        push hl
        push af
        call .adr
        pop af
        ld (hl),a
        pop hl
        pop bc
        inc e
        ld a,e
        cp 152
        ret c
        ld e,0
        inc d
        ret
.adr:   ld a,e
        add a,SCY
        ld b,a
        ld a,d
        inc a
        add a,a
        add a,a
        add a,a
        ld c,a
        jp scraddr
sc_f:   db 0
sc_blank: db 0
sc_src: dw 0
sc_d8:  incbin "sc_d8.bin"
sc_lz:  incbin "sc_lz.bin"
up_hearts_end:
        ASSERT up_hearts_end <= $F880
; ---- NOVO JOGO (zona de cima, banco 6): blocos e alvos, luzes de passagem, porta fechada
game_reset6:
        call upblk_reset
        ld hl,door_open
        xor a
        or (hl)
        ret z
        xor a                   ; Z: door_apply+5 segue o caminho da zona de cima
        ld (hl),a
        jp door_apply+5
        ASSERT $ <= $F880
        ORG $F880                       ; (depois da mascara: livre)

; ---- ZONA DE CIMA, parte de baixo (medido no GB):
;  - corredores de fora (GB $C30C 3/4): apagados 500, acesos kickback (luzes 4/5)
;  - 3 luzes de passagem ($C311, $44B8): cada passagem +100 e avanca a luz
;    (apagada -> meia -> acesa -> apagada); as 3 acesas: luzes dos corredores
;    de fora ~20 s e +1 bonus; as 3 apagadas: apagam-se
;  - corredor da esquerda, em baixo ($C30A 4): +3000
;            x0 larg y0 alt tipo arg
uz_tab: db 22,12, 92,14, 1,4
        db 126,12,92,14, 1,5
        db 56,16, 86,20, 2,0
        db 74,13, 86,20, 2,1
        db 89,13, 86,20, 2,2
        db 2,16, 122,16, 3,0
UZ_N    EQU 6
uz_in:  ds UZ_N
uz_p100:  db 0,0,0,0,$10,$00,0,1,0
uz_p3000: db 0,0,0,0,$00,$03,0,10,0
up_zones:
        call door_boost6
        call pocket_kick
        ld a,(door_pend)        ; porta por fechar depois de voltar do topo?
        or a
        jr z,.dp
        ld a,(posy+1)
        cp 8+44                 ; bola ja longe da porta (abaixo de y 44 ou a esquerda)
        jr nc,.cl
        ld a,(posx+1)
        cp 8+120
        jr nc,.dp
.cl:    xor a
        ld (door_pend),a
        ld (door_open),a
        call door_apply
        call up_reset_right
        ld a,(cam)              ; mostrar a porta fechada
        call set_cam
.dp:
        ld a,(posx+1)
        sub 8
        ld c,a
        ld a,(posy+1)
        sub 8
        ld b,a
        ld ix,uz_tab
        ld e,0
.l:     ld d,0
        ld hl,uz_in
        add hl,de
        ld a,c
        sub (ix+0)
        cp (ix+1)
        jr nc,.out
        ld a,b
        sub (ix+2)
        cp (ix+3)
        jr nc,.out
        ld a,(hl)
        or a
        jr nz,.nx
        ld (hl),1
        push bc
        push de
        push ix
        call .act
        pop ix
        pop de
        pop bc
        jr .nx
.out:   ld (hl),0
.nx:    push de
        ld de,6
        add ix,de
        pop de
        inc e
        ld a,e
        cp UZ_N
        jr c,.l
        ret
.act:   ld a,(ix+4)
        dec a
        jr nz,.a2
        ld a,(ix+5)
        jp lane_hit
.a2:    dec a
        jr nz,.a3
        ld e,(ix+5)
        ld d,0
        ld hl,roll_st
        add hl,de
        ld a,(hl)
        inc a
        cp 3
        jr c,.r
        xor a
.r:     ld (hl),a
        ld ix,uz_p100
        call award
        ld hl,roll_st           ; as 3 acesas?
        ld a,(hl)
        inc hl
        and (hl)
        inc hl
        and (hl)
        cp 2
        jr nz,.n2
        ld a,(lane_bits)
        or %00110000
        ld (lane_bits),a
        ld a,240                ; e o saver central da zona de cima 64 s ($4F46)
        ld (cen_t+1),a
.t:     ld a,1
        call bonus_add
        ld a,19
        jp play_sfx
.n2:    ld hl,roll_st           ; as 3 apagadas?
        ld a,(hl)
        inc hl
        or (hl)
        inc hl
        or (hl)
        ret nz
        ld a,(lane_bits)
        and %11001111
        ld (lane_bits),a
        ret
.a3:    ld ix,uz_p3000
        jp award

door6:      incbin "door.bin"   ; porta do canto superior direito (zona de cima)
sunanim:    incbin "sunanim.bin" ; sol da mesa: 8 fases com um raio a acender (GB $5CBB)
drjump:     incbin "drjump.bin"  ; crocodilo do ralo a saltar de boca aberta (GB)
        ASSERT $ <= $FFF0
        ORG $FFF0
        ds 16                   ; = heartoff (zeros) com o banco 6 ligado
bank6_hi_end:
        ASSERT bank6_hi_end <= $10000
        SAVEBIN "bank6_full.bin",$C000,$4000
;-------------------------------------------------------------
; BANCO 7: Bonus Stage 1 + o seu codigo
        PAGE 7
        ORG $C000
        incbin "bank7.bin",0,3840
        ORG $CF00
; (codigo que so corre com o banco 7 ligado: modo 1)
eggs_reset:                     ; ovos todos de volta (grafico e mascara do banco 7)
        xor a
        ld (eggbits),a
        ld (eggbits+1),a
        ld (eggbits+2),a
        ld (gfall_t),a
        ld a,$50
        ld (gx),a
        ld a,GATOR_TOP
        ld (gy),a
        xor a
        ld (gdir),a
        ld (gfall),a
        ld a,$FF
        ld (eggdirty),a
        ld (eggdirty+1),a
        ld (eggdirty+2),a
        ld hl,eggs
        ld de,tablegfx+24*20+1
        ld b,24
.g:     push bc
        ld bc,16
        ldir
        ex de,hl
        ld bc,4
        add hl,bc
        ex de,hl
        pop bc
        djnz .g
        ld de,mask+(24+8)*MASKW+2
        ld b,24
.m:     push bc
        ld bc,16
        ldir
        ex de,hl
        ld bc,MASKW-16
        add hl,bc
        ex de,hl
        pop bc
        djnz .m
        ret

; ovo partido? (A = direcao do contacto 0..15, chamado depois de um choque)
egg_check:
        add a,a
        ld e,a
        ld d,0
        ld hl,probetab
        add hl,de
        ld a,(posx+1)
        sub 8
        add a,(hl)
        ld c,a                  ; x do contacto
        inc hl
        ld a,(hl)
        ld (egg_dy),a           ; sentido do contacto (para tentar a fila ao lado)
        ld a,(posy+1)
        sub 8
        add a,(hl)
        sub 22                  ; (a bola por cima dos ovos toca 1-2 px acima
        ret c                   ;  da fila de cima: tambem conta)
        cp 26
        ret nc
        sub 2
        jr nc,.ry
        xor a
.ry:    rrca
        rrca
        rrca
        and 3
        ld d,a                  ; D = fila
        ld a,c
        sub 8
        ret c
        cp 128
        ret nc
        rrca
        rrca
        rrca
        rrca
        and 7
        ld e,a                  ; E = ovo
        ld hl,bit1tab
        ld b,0
        ld c,e
        add hl,bc
        ld c,(hl)               ; C = bit do ovo
.try:   ld hl,eggbits
        ld a,d
        add a,l
        ld l,a
        jr nc,.a1
        inc h
.a1:    ld a,(hl)
        and c
        jr z,.new
        ; ja partido: o contacto caiu no buraco; o ovo que a bola toca e o da fila
        ; seguinte no sentido do contacto
        ld a,(egg_dy)
        or a
        ret z
        jp m,.upr
        ld a,d
        cp 2
        ret nc
        inc d
        jr .try
.upr:   ld a,d
        or a
        ret z
        dec d
        jr .try
.new:
        ld a,(hl)
        or c
        ld (hl),a
        ld hl,eggdirty
        ld a,d
        add a,l
        ld l,a
        jr nc,.a2
        inc h
.a2:    ld a,(hl)
        or c
        ld (hl),a
        ; apagar grafico e mascara do ovo
        push de
        call egg_gfx_addr
        ld b,8
.eg:    ld (hl),0
        inc hl
        ld (hl),0
        ld de,19
        add hl,de
        djnz .eg
        pop de
        ; mascara: linha y+8, colunas 2+2k e 3+2k
        ld a,d
        add a,a
        add a,a
        add a,a
        add a,24+8
        ld l,a
        ld h,0
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        ld a,e
        add a,a
        add a,2
        ld c,a
        ld b,0
        add hl,bc
        ld bc,mask
        add hl,bc
        ld b,8
        ld de,MASKW-1
.em:    ld (hl),0
        inc hl
        ld (hl),0
        add hl,de
        djnz .em
        ld ix,egg_prize
        jp award                ; +100, som do GB $0C

; D = fila, E = ovo -> HL = endereco no grafico da mesa (y*20 + 1+2k)
egg_gfx_addr:
        ld a,d
        add a,a
        add a,a
        add a,a
        add a,24
        ld l,a
        ld h,0
        add hl,hl
        add hl,hl
        ld b,h
        ld c,l
        add hl,hl
        add hl,hl
        add hl,bc
        ld a,e
        add a,a
        inc a
        ld c,a
        ld b,0
        add hl,bc
        ld bc,tablegfx
        add hl,bc
        ret

bit1tab:    db 1,2,4,8,16,32,64,128

; desenhar os ovos alterados (fase grafica)
egg_flush:
        ld d,0
.f:     ld hl,eggdirty
        ld a,d
        add a,l
        ld l,a
        jr nc,.n1
        inc h
.n1:    ld a,(hl)
        or a
        jr z,.nf
        ld c,a
        ld (hl),0
        ld e,0
.k:     srl c
        jr nc,.nk
        push bc
        push de
        call egg_draw
        pop de
        pop bc
.nk:    inc e
        ld a,e
        cp 8
        jr nz,.k
.nf:    inc d
        ld a,d
        cp 3
        jr nz,.f
        ret

egg_draw:                       ; D = fila, E = ovo: copiar da mesa para o ecra
        push de
        call egg_gfx_addr
        pop de
        push hl
        ld a,e
        add a,a
        add a,a
        add a,a
        add a,a
        add a,16                ; x no ecra
        ld c,a
        ld a,d
        add a,a
        add a,a
        add a,a
        add a,24
        ld b,a                  ; y no ecra (camara 0)
        call scraddr
        pop de
        ld b,8
.l:     ld a,(de)
        ld (hl),a
        inc de
        inc l
        ld a,(de)
        ld (hl),a
        dec l
        push hl
        ld hl,19
        add hl,de
        ex de,hl
        pop hl
        call downhl
        djnz .l
        ret

; ------------------------------------------------------------
; crocodilo que anda por cima dos ovos (GB $20FF / $49E6 / $4A01)
gator_frame:
        ld a,(gfall_t)
        or a
        jr z,.walk
        dec a
        ld (gfall_t),a
        ret nz
        ld a,(posy+1)           ; GB: so recomeca com a bola longe dos ovos
        sub 8
        cp 64
        jr nc,.ok
        ld a,1
        ld (gfall_t),a
        ret
.ok:    ld ix,round_prize
        call award              ; +10000
        jp eggs_reset
.walk:  ld hl,gtick
        inc (hl)
        ld a,(hl)
        and 3
        cp 2
        jr nz,.chk
        ld a,(gfall)
        or a
        jr z,.side
        ld a,(gy)
        add a,2
        ld (gy),a
        cp $80
        ret c
        ld a,45
        ld (gfall_t),a
        ret
.side:  ld a,(gx)
        ld b,a
        ld a,(gdir)
        or a
        jr nz,.right
        ld a,b
        dec a
        cp $1C
        jr nc,.sl
        ld a,1
        ld (gdir),a
        ld a,$1C
.sl:    ld (gx),a
        jr .chk
.right: ld a,b
        inc a
        cp $85
        jr c,.sr
        xor a
        ld (gdir),a
        ld a,$84
.sr:    ld (gx),a
.chk:   ld a,(gfall)
        or a
        ret nz
        ld a,(gx)
        sub $18
        rrca
        rrca
        rrca
        rrca
        and 15
        cp 7
        ret nc
        ld e,a
        ld d,0
        ld hl,gcolmask
        add hl,de
        ld b,(hl)
        ld a,(eggbits)
        ld hl,eggbits+1
        and (hl)
        inc hl
        and (hl)
        and b
        cp b
        ret nz
        ld a,1                  ; os ovos debaixo dele acabaram: cai
        ld (gfall),a
        ld a,9                  ; som (GB $13)
        jp play_sfx

gcolmask:   db 3,6,12,24,48,96,192

gator_erase:
        ld a,(gs_drawn)
        or a
        ret z
        xor a
        ld (gs_drawn),a
        ld bc,(gs_pos)
        jr gator_xor
gator_draw:
        ld a,(gx)
        add a,4
        ld c,a
        ld a,(gy)
        sub 8
        ld b,a
        ld (gs_pos),bc
        ld a,1
        ld (gs_drawn),a
gator_xor:                      ; B=y, C=x: sprite 24x16 por XOR (8 versoes pre-deslocadas)
        call scraddr
        ld a,c
        and 7
        rrca
        rrca                    ; *64 (16 linhas x 4 bytes)
        ld e,a
        and $C0
        ld e,a
        ld a,c
        and 7
        rrca
        rrca
        and $01
        ld d,a                  ; DE = deslocamento*64
        push hl
        ld hl,gatorshift
        add hl,de
        ex de,hl
        pop hl
        ld b,16                 ; (gatorshift alinhado: blocos de 64 bytes, inc e)
.r:     ld a,(de)
        xor (hl)
        ld (hl),a
        inc e
        inc l
        ld a,(de)
        xor (hl)
        ld (hl),a
        inc e
        inc l
        ld a,(de)
        xor (hl)
        ld (hl),a
        inc e
        inc l
        ld a,(de)
        xor (hl)
        ld (hl),a
        inc e
        dec l
        dec l
        dec l
        inc h                   ; linha seguinte (downhl em linha)
        ld a,h
        and 7
        jr nz,.n
        ld a,l
        add a,32
        ld l,a
        jr c,.n
        ld a,h
        sub 8
        ld h,a
.n:     djnz .r
        ret

; so redesenhar o crocodilo quando se mexe (ou se algo vai ser desenhado por cima)
gator_needs:
        ld a,(gs_drawn)
        or a
        jr z,.yes
        ld a,(gy)               ; flippers so tocam no crocodilo se ele estiver em baixo
        cp 102
        ld a,0
        jr c,.nf
        ld a,(fl_pend)
        ld hl,fl_pend+1
        or (hl)
.nf:    ld hl,eggdirty
        or (hl)
        inc hl
        or (hl)
        inc hl
        or (hl)
        jr nz,.yes
        ld a,(gx)
        add a,4
        ld c,a
        ld a,(gy)
        sub 8
        ld b,a
        ld hl,(gs_pos)
        ld a,l
        cp c
        jr nz,.yes
        ld a,h
        cp b
        jr nz,.yes
        xor a                   ; Z: nao precisa
        ret
.yes:   or 1
        ret



; ---- QUARTO DO CROCODILO (GB, seccao 16): quando a bola se perde, cai por um
; buraco no tecto e o crocodilo apanha-a na boca, come-a e deita-se contente.
; Desenho so no ecra (colunas 0-20); a mesa e redesenhada no fim.
dr_room:
        ld b,0                  ; limpar
.cl:    push bc
        ld c,0
        call scraddr
        ld b,21
.c0:    ld (hl),0
        inc l
        djnz .c0
        pop bc
        inc b
        ld a,b
        cp 192
        jr nz,.cl
        ld b,0                  ; tecto (y 0-31) com buraco em x 72-87 (colunas 9-10)
.t:     push bc
        ld c,0
        call scraddr
        pop bc
        push bc
        ld a,b
        and 7
        ld e,a
        ld d,0
        push hl
        ld hl,dr_brick
        add hl,de
        ld a,(hl)
        pop hl
        ld b,21
        ld c,0
.t1:    ld e,a
        ld a,c
        cp 9
        jr z,.gap
        cp 10
        jr z,.gap
        ld (hl),e
.gap:   ld a,e
        inc l
        inc c
        djnz .t1
        pop bc
        inc b
        ld a,b
        cp 32
        jr nz,.t
        ld b,160                ; chao (y 160-175)
.f:     push bc
        ld c,0
        call scraddr
        pop bc
        push bc
        ld a,b
        and 7
        ld e,a
        ld d,0
        push hl
        ld hl,dr_brick
        add hl,de
        ld a,(hl)
        pop hl
        ld b,21
.f1:    ld (hl),a
        inc l
        djnz .f1
        pop bc
        inc b
        ld a,b
        cp 176
        jr nz,.f
        ret
dr_brick:   db $FF,$80,$80,$80,$FF,$08,$08,$08

dr_pose:                        ; A = pose 0..3 (crocodilo em x 56, y 118)
        ld hl,drainA
        cp 2
        jr c,.a
        ld hl,drainB
        sub 2
.a:     or a
        jr z,.b
        ld de,336
        add hl,de
.b:     ex de,hl
        ld b,118
.r:     push bc
        ld c,56
        call scraddr
        ld b,8
.c:     ld a,(de)
        ld (hl),a
        inc de
        inc l
        djnz .c
        pop bc
        inc b
        ld a,b
        cp 118+42
        jr nz,.r
        ret

dr_ball:                        ; B = y: bola 8x8 em XOR (x 80)
        ld de,dr_bspr
        ld c,72+8
        push bc
        call scraddr
        pop bc
        ld b,8
.r:     ld a,(de)
        xor (hl)
        ld (hl),a
        inc de
        call downhl
        djnz .r
        ret
dr_bspr:    db $3C,$7E,$FF,$FF,$FF,$FF,$7E,$3C
drainA:     incbin "drainA.bin"  ; esperar de boca aberta, mastigar 1
        ASSERT (gatorshift & 63) == 0
; ---- NOVO JOGO: variaveis do jogo na memoria baixa como no arranque (banco 7 ligado)
game_reset7:
        xor a
        ld (bn_on),a            ; letreiro BONUS STAGE
        ld (b2_armed),a
        ld (cg_cool),a          ; cabeca central da zona de cima
        ld (cg_t),a
        ld (cg_phase),a
        ld (pg_feed),a          ; topo: peixes comidos, crocodilo, criatura
        ld (pg_eat),a
        ld (cr_on),a
        ld (ex_t),a
        ld (fl_feed),a
        ld (wb_t),a
        ld (door_pend),a
        ld (fz_d),a
        ld (uh_cool),a
        ld (brd_t),a
        ld hl,fl_a              ; jacares voadores
        ld b,16
.f:     ld (hl),a
        inc hl
        djnz .f
        ld hl,tilt_m            ; abanao, TILT, salva-bola, skill shot, lancamento
        ld b,9
.t:     ld (hl),a
        inc hl
        djnz .t
        ld (roll_st),a          ; luzes de passagem da zona de cima
        ld (roll_st+1),a
        ld (roll_st+2),a
        inc a
        ld (cg_state),a         ; cabeca central fechada
        ret

; ---- ZONA DE CIMA: 3 jacarezinhos por cima dos flippers (GB $2054, tiles 2x2 em
; $9BA7/9/B): mostram as 3 luzes de passagem (roll_st 0/1/2 = GB 0/2/4): nada,
; pequeno, crescido, a piscar entre 2 desenhos. So no ecra (a mesa por baixo e
; vazia); um por chamada, sempre redesenhado (volta sozinho depois de um set_cam).
up_icons:
        ld hl,ic_t
        inc (hl)
        ld a,(ic_k)
        inc a
        cp 3
        jr c,.k
        xor a
.k:     ld (ic_k),a
        ld e,a                  ; E = jacarezinho 0..2
        ld d,0
        ld hl,roll_st
        add hl,de
        ld a,(hl)               ; nivel 0..2
        ld hl,0                 ; (nivel 0: vazio)
        or a
        jr z,.d0
        dec a
        add a,a                 ; desenho 0 ou 2
        ld b,a
        ld a,(ic_t)
        rrca
        rrca
        rrca
        rrca
        and 1                   ; a piscar (troca a cada 16 chamadas, como o GB)
        add a,b
        rrca
        rrca
        rrca                    ; x 32 bytes
        ld l,a
        ld h,0
        ld bc,upicons
        add hl,bc
.d0:    push hl
        ld a,e
        add a,a
        add a,a
        add a,a
        add a,a
        add a,56+8              ; mesa x 56/72/88 (+8 no ecra)
        ld c,a
        ld b,88
        call scraddr
        pop de                  ; DE = desenho (0 = vazio)
        ld b,16
.r:     ld a,d
        or e
        jr z,.z
        ld a,(de)
        ld (hl),a
        inc de
        inc l
        ld a,(de)
        ld (hl),a
        inc de
        dec l
        jr .n
.z:     ld (hl),a
        inc l
        ld (hl),a
        dec l
.n:     call downhl
        djnz .r
        ret
upicons:    incbin "upicons.bin" ; 4 desenhos 16x16 (GB tiles $21.., $45.., $35.., $39..)

bank7_code_end:
        ASSERT bank7_code_end <= $D680
        ORG $D680
        incbin "bank7.bin",5760
        ; dados do bonus nas linhas 180+ da mascara (o bonus so usa ate ~160;
        ; as linhas 264+ sao escritas pelos flippers de baixo, por isso ficam livres)
        ORG $D680+180*MASKW
eggs:   incbin "eggs.bin"
gatorshift: incbin "gatorshift.bin"
panel:  incbin "panel.bin"      ; painel (so desenhado no arranque)
sling_b1: incbin "sling_b1.bin" ; fisgas acesas do Bonus Stage 1
b1flower: incbin "b1flower.bin" ; meia flor da parede direita, fechada
drainB:     incbin "drainB.bin"  ; mastigar 2, deitado contente
spinner:    incbin "spinner.bin"  ; palheta: 8 posicoes (16x16, com o fundo)

; ---- animacao da bola perdida (desenhos no banco 7)
dr_y:   dw 0
dr_vy:  dw 0
dr_f:   db 0
dr_on:  db 0
dr_snd: db 0
dr_jmp: db 0
drain_b7:
        call dr_room
        xor a
        call dr_pose
        ld hl,24*256
        ld (dr_y),hl
        ld hl,0
        ld (dr_vy),hl
        ld a,1
        ld (dr_on),a
        xor a
        ld (dr_f),a
        ld (dr_jmp),a
.fr:    halt
        call sound_frame        ; (volta ao banco de casa, que aqui e o 7)
        ld a,(dr_on)            ; bola a cair
        or a
        jr z,.nb
        ld a,(dr_f)
        cp 10
        jr c,.nb                ; espera antes de cair
        ld a,(dr_f)
        cp 10
        jr z,.first
        ld a,(dr_y+1)
        ld b,a
        call dr_ball            ; apagar
.first:
        ld hl,(dr_vy)
        ld de,16                ; gravidade (50 Hz)
        add hl,de
        ld (dr_vy),hl
        ex de,hl
        ld hl,(dr_y)
        add hl,de
        ld (dr_y),hl
        ld a,h
        cp 122
        jr nc,.eat
        cp 84                   ; a bola chega perto: salta de boca aberta (GB)
        jr c,.dj
        ld a,(dr_jmp)
        or a
        jr nz,.dj
        inc a
        ld (dr_jmp),a
        call dr_jump            ; (desenho no banco 6, via memoria baixa)
.dj:    ld a,(dr_y+1)
        ld b,a
        call dr_ball            ; desenhar
        jr .nb
.eat:   xor a                   ; na boca: comida
        ld (dr_on),a
        ld a,1
        ld (dr_snd),a
.nb:    ld a,(dr_f)             ; poses
        cp 95
        ld c,1
        jr z,.p
        cp 112
        ld c,2
        jr z,.p
        cp 129
        ld c,1
        jr z,.p
        cp 140
        ld c,3
        jr nz,.np
.p:     push bc
        ld b,110                ; apagar a parte de cima do salto
.cl:    push bc
        ld c,56
        call scraddr
        ld b,8
.c0:    ld (hl),0
        inc l
        djnz .c0
        pop bc
        inc b
        ld a,b
        cp 118
        jr nz,.cl
        pop bc
        ld a,c
        call dr_pose
.np:    ld a,(dr_snd)
        or a
        jr z,.ns
        xor a
        ld (dr_snd),a
        ld a,13
        call play_sfx
.ns:    ld hl,dr_f
        inc (hl)
        ld a,(hl)
        cp 175
        jp nz,.fr
        ret

; ---- MENU (logica, banco 7): 1/2/0 no teclado; Kempston: cima = teclado, baixo =
; Kempston, fogo = jogar. Devolve A: 0 nada, 1 seta mudou, 2 jogar.
menu7:  ld bc,$F7FE             ; 1 2 3 4 5
        in a,(c)
        cpl
        and 3
        ld e,a
        ld bc,$EFFE             ; 0 9 8 7 6
        in a,(c)
        cpl
        and 1
        rlca
        rlca
        or e
        ld e,a                  ; bits: 0 = '1', 1 = '2', 2 = '0'
        in a,($1F)              ; Kempston (so se os bits 5-7 vierem a 0: sem
        ld d,a                  ; interface o porto pode dar lixo)
        and $E0
        jr nz,.nk
        bit 3,d                 ; cima -> '1'
        jr z,.u
        set 0,e
.u:     bit 2,d                 ; baixo -> '2'
        jr z,.d
        set 1,e
.d:     bit 4,d                 ; fogo -> jogar com o Kempston
        jr z,.nk
        set 3,e
.nk:    ld a,(m_keys)
        cpl
        and e
        ld d,a                  ; acabadas de carregar
        ld a,e
        ld (m_keys),a
        xor a
        bit 0,d
        jr nz,.sel
        inc a
        bit 1,d
        jr nz,.sel
        bit 2,d
        jr nz,.go
        bit 3,d
        jr nz,.fire
        ld a,(ctrl)             ; com o teclado escolhido, o lancador (A) tambem joga
        or a
        ld a,0                  ; (com o Kempston escolhido devolvia 1 = "mudou": a
        ret nz                  ; caixa era redesenhada em todos os frames)
        ld a,(key_sp)
        or a
        ret z
.go:    ld a,2
        ret
.fire:  ld a,1                  ; (quem carrega no fogo joga com o Kempston)
        ld (ctrl),a
        jr .go
.sel:   ld (ctrl),a
        ld a,1
        ret
bank7_data_end:
        ASSERT bank7_data_end <= $10000
        SAVEBIN "bank7_full.bin",$C000,$4000
        PAGE 0
        PAGE 5                  ; (.sna: o ecra de carregamento, como na fita)
        ORG $4000
        incbin "loading.scr"             ; ecra de carregamento final (17 dez)
        PAGE 0
        SAVESNA "pinball_gator.sna", start
        SAVEBIN "pinball_gator.bin", start, end_of_code-start
