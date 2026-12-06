# =============================================================================
# checkers.asm - English checkers cho MARS MIPS
#
# Tinh nang da tich hop:
#   - read_int doc chuoi (syscall 8) va tu chuyen thanh so -> nhap chu khong loi
#   - Bang danh so o 01..32 (mac dinh BAT), bat/tat trong Settings
#   - Custom board: Reset ban co, Promote menu, Advanced rulesets, Settings
#   - Advanced rulesets:
#       1. Enforce capturing (bat buoc an quan)
#       2. Maximum capture (bat buoc an chuoi nhieu quan nhat - de quy DFS)
#       3. 40-move draw rule (hoa sau 40 nuoc Vua di chuyen khong an quan)
#   - Real-time Move History: luu va in ky hieu nuoc di (21-17, 9x18x27) theo
#     thoi gian thuc, xem lich su gan nhat duoi ban co va xem toan bo lich su.
# =============================================================================

        .eqv EMPTY       0
        .eqv B_PAWN      1              # 'b'
        .eqv R_PAWN      2              # 'r'
        .eqv B_KING      3              # 'B'
        .eqv R_KING      4              # 'R'
        .eqv BLACK       1
        .eqv RED         2
        .eqv END_NONE    0              # van chua ket thuc
        .eqv END_RESIGN  1              # nguoi dang di chiu thua
        .eqv END_DRAW    2              # hai ben dong y hoa
        .eqv END_DRAW_40 3              # hoa do luat 40 nuoc khong tien trien
        .eqv MAX_HIST    200            # luu toi da 200 luot di

        .data
board:      .space 32                   # board[sq-1] = quan o o so sq (sq = 1..32)
piece_char: .asciiz "0brBR"             # piece_char[gia tri quan] = ky tu in ra

str_black:        .asciiz "Black"
str_red:          .asciiz "Red"
str_wins:         .asciiz " wins!\n"
str_turn:         .asciiz "'s turn.\n"
str_resigns:      .asciiz " resigns. "
str_draw_agreed:  .asciiz "Both players agreed. The game is a draw!\n"
str_draw_40_msg:  .asciiz "Draw! 40 consecutive moves without capture or pawn advance.\n"
str_customize:    .asciiz "Customize the board before playing? (1 = yes, 0 = no): "
str_play_again:   .asciiz "Play again? (1 = yes, 0 = no): "
str_goodbye:      .asciiz "Goodbye!\n"
str_hint:         .asciiz "(Enter 0 as starting square for draw / resign / history / settings)\n"
str_enter_start:  .asciiz "Enter starting square: "
str_enter_land:   .asciiz "Enter landing square: "
str_invalid_move: .asciiz "Not a valid move! Try again.\n"
str_captured:     .asciiz "Captured "
str_s_piece:      .asciiz "'s piece.\n"
str_chaining:     .asciiz "Chaining possible.\n"

str_custom_menu:  .asciiz "\n--- CUSTOM BOARD MENU ---\n1. View the board\n2. Add / remove pieces\n3. Promote pieces to kings\n4. Reset board to the starting position\n5. Advanced rulesets\n6. Settings\n7. Start the match\nChoose: "
str_invalid_menu: .asciiz "Invalid choice! Choose an option from the menu.\n"
str_need_pieces:  .asciiz "Each side needs at least one piece to start!\n"
str_enter_promote: .asciiz "Enter square (1..32) to promote, 0 = back: "
str_invalid_sq:   .asciiz "Invalid square! Enter 1..32.\n"
str_edit_menu:    .asciiz "\n--- ADD / REMOVE PIECES ---\n1. Place red piece\n2. Place black piece\n3. Delete one square\n4. Clear the whole board\n0. Back\nChoose (0-4): "
str_invalid_0_4:  .asciiz "Invalid choice! Enter 0..4.\n"
str_clear_confirm: .asciiz "Clear the whole board? (1 = yes, 0 = no): "
str_board_cleared: .asciiz "Board cleared!\n"
str_enter_sq_back: .asciiz "Enter square (1..32), 0 = back: "
str_removed:      .asciiz "Removed the piece at square "
str_placed:       .asciiz "Placed a piece at square "
str_cleared_sq:   .asciiz "Cleared square "
str_no_piece:     .asciiz "No piece at square "
str_already_king: .asciiz "This piece is already a king.\n"
str_promoted:     .asciiz "Promoted the piece at square "
str_dot_nl:       .asciiz ".\n"
str_board_sep:    .asciiz "    |    "

str_options:      .asciiz "--- OPTIONS ---\n1. Offer a draw\n2. Resign\n3. View full move history\n4. Settings\n0. Back to the game\nChoose (0-4): "
str_offers_draw:  .asciiz " offers a draw.\n"
str_accept_black: .asciiz "Black, accept the draw? (1 = yes, 0 = no): "
str_accept_red:   .asciiz "Red, accept the draw? (1 = yes, 0 = no): "
str_declined:     .asciiz "Draw declined.\n"
str_confirm_resign: .asciiz "Are you sure you want to resign? (1 = yes, 0 = no): "
str_invalid_0_3:  .asciiz "Invalid choice!\n"
show_ref_board:   .word 1               # 1 = hien bang so ke ben (mac dinh), 0 = tat
show_history:     .word 1               # 1 = hien lich su nuoc di thoi gian thuc, 0 = tat
enforce_capture:  .word 0               # luat nang cao 1: bat buoc an quan
max_capture:      .word 0               # luat nang cao 2: bat buoc an toi da
rule_40_move:     .word 1               # luat nang cao 3: hoa sau 40 nuoc khong tien trien
no_progress_cnt:  .word 0               # bo dem so nuoc Vua di khong an quan

# Bo nho luu lich su van dau: moi entry 16 byte
# [0]=player (1/2), [1]=kind (1='-', 2='x'), [2]=len (2..13), [3..15]=sq[0..12]
hist_entries:     .space 3200           # 200 * 16 bytes
hist_count:       .word 0               # tong so luot da luu

inbuf:            .space 16             # bo dem doc 1 dong nhap (read_int)
str_yn_invalid:   .asciiz "Please enter 1 or 0.\n"
str_reset_confirm: .asciiz "Reset the board to the starting position? (1 = yes, 0 = no): "
str_board_reset:  .asciiz "Board reset to the starting position!\n"
str_promote_menu: .asciiz "\n--- PROMOTE PIECES ---\n1. Promote a single piece\n2. Promote all pieces\n3. Unpromote all kings\n0. Back\nChoose (0-3): "
str_all_promoted: .asciiz "All pieces are now kings.\n"
str_promote_all_ask: .asciiz "Promote ALL pawns to kings? (1 = yes, 0 = no): "
str_unpromote_all_ask: .asciiz "Turn ALL kings back into pawns? (1 = yes, 0 = no): "
str_all_unpromoted: .asciiz "All kings were turned back into pawns.\n"
str_unpromote_note: .asciiz "Note: kings standing on their own promotion row were kept, because a pawn cannot stay on that row.\n"

str_settings_a:   .asciiz "\n--- SETTINGS ---\n1. Show numbering board ["
str_settings_b:   .asciiz "]\n2. Show live move history ["
str_settings_end: .asciiz "]\n0. Back\nChoose (0-2): "
str_invalid_0_2:  .asciiz "Invalid choice! Enter 0..2.\n"
str_invalid_0_1:  .asciiz "Invalid choice! Enter 0 or 1.\n"
str_on:           .asciiz "ON"
str_off:          .asciiz "OFF"

str_adv_a:        .asciiz "\n--- ADVANCED RULESETS ---\n1. Enforce capturing ["
str_adv_b:        .asciiz "]\n2. Maximum capture ["
str_adv_c:        .asciiz "]\n3. 40-move draw rule ["
str_adv_end:      .asciiz "]\n0. Back\nChoose (0-3): "

str_ec_desc:      .asciiz "\n--- ENFORCE CAPTURING ---\nWhen ON, a player who can capture must capture (normal moves are rejected).\nCurrent state: "
str_mc_desc:      .asciiz "\n--- MAXIMUM CAPTURE ---\nWhen ON, a player must choose the capture sequence that takes the MOST enemy pieces.\nCurrent state: "
str_40_desc:      .asciiz "\n--- 40-MOVE DRAW RULE ---\nWhen ON, the game ends in a draw after 40 consecutive moves without a capture or pawn advance.\nCurrent state: "
str_ask_turn_on:  .asciiz "Turn it ON? (1 = yes, 0 = no): "
str_ask_turn_off: .asciiz "Turn it OFF? (1 = yes, 0 = no): "
str_rule_now:     .asciiz "Rule state is now "
str_must_capture: .asciiz "You must capture when a capture is available!\n"
str_must_max_a:   .asciiz "Maximum capture is ON! You must capture "
str_must_max_b:   .asciiz " piece(s) in this turn.\n"
str_must_max_ch:  .asciiz "Maximum capture is ON! Choose the jump path that captures the most pieces.\n"
str_40_status_a:  .asciiz "[40-Move Rule Counter: "
str_40_status_b:  .asciiz "/40]\n"

str_hist_live:    .asciiz "--- LIVE MOVE HISTORY (Recent) ---\n"
str_hist_full:    .asciiz "\n=== FULL MATCH HISTORY ===\n"
str_hist_empty:   .asciiz "No moves have been played yet.\n"
str_hist_rec:     .asciiz "Recorded move #"
str_hist_colon:   .asciiz ": "
str_hist_sep_end: .asciiz "----------------------------------\n"

        .text
        .globl main

# ---------- Chuong trinh chinh ----------
main:
main_loop:
        jal   play_game
        la    $a0, str_play_again
        jal   ask_yes_no
        bnez  $v0, main_loop            # nhap 1 -> choi lai
        la    $a0, str_goodbye
        jal   print_str
        li    $v0, 10                   # exit
        syscall

# ---------- Ham vao/ra co ban (bao syscall) ----------
print_str:                              # in chuoi tai $a0
        li    $v0, 4
        syscall
        jr    $ra

print_int:                              # in so nguyen $a0
        li    $v0, 1
        syscall
        jr    $ra

# int read_int(): doc 1 dong va doi thanh so. Tra ve so >= 0, hoac -1 neu nhap sai
read_int:
        li    $v0, 8                    # syscall 8: doc chuoi
        la    $a0, inbuf
        li    $a1, 12
        syscall
        la    $t0, inbuf
        li    $t1, 0
        li    $t2, 0
ri_loop:
        lb    $t3, 0($t0)
        beqz  $t3, ri_end               # het chuoi
        li    $t4, 10
        beq   $t3, $t4, ri_end          # '\n'
        li    $t4, 13
        beq   $t3, $t4, ri_end          # '\r'
        li    $t4, 48
        blt   $t3, $t4, ri_bad          # nho hon '0'
        li    $t4, 57
        bgt   $t3, $t4, ri_bad          # lon hon '9'
        li    $t4, 10
        mul   $t1, $t1, $t4
        addiu $t3, $t3, -48
        addu  $t1, $t1, $t3
        addiu $t2, $t2, 1
        li    $t4, 9
        bgt   $t2, $t4, ri_bad          # qua 9 chu so -> tranh tran so
        addiu $t0, $t0, 1
        j     ri_loop
ri_end:
        beqz  $t2, ri_bad               # khong co chu so nao
        move  $v0, $t1
        jr    $ra
ri_bad:
        li    $v0, -1
        jr    $ra

# int ask_yes_no(char* prompt): in cau hoi ($a0), chi nhan 1 hoac 0
ask_yes_no:
        addiu $sp, $sp, -8
        sw    $ra, 0($sp)
        sw    $s0, 4($sp)
        move  $s0, $a0
ayn_loop:
        move  $a0, $s0
        jal   print_str
        jal   read_int
        beqz  $v0, ayn_end              # 0 -> khong
        li    $t0, 1
        beq   $v0, $t0, ayn_end         # 1 -> co
        la    $a0, str_yn_invalid
        jal   print_str
        j     ayn_loop
ayn_end:
        lw    $ra, 0($sp)
        lw    $s0, 4($sp)
        addiu $sp, $sp, 8
        jr    $ra

# void print_onoff(int flag): in "ON" neu flag != 0, nguoc lai in "OFF"
print_onoff:
        addiu $sp, $sp, -4
        sw    $ra, 0($sp)
        beqz  $a0, po_off
        la    $a0, str_on
        j     po_print
po_off:
        la    $a0, str_off
po_print:
        jal   print_str
        lw    $ra, 0($sp)
        addiu $sp, $sp, 4
        jr    $ra

# ---------- Ham tien ich ----------
abs_val:
        bgez  $a0, abs_pos
        subu  $v0, $zero, $a0
        jr    $ra
abs_pos:
        move  $v0, $a0
        jr    $ra

owner_of:
        beqz  $a0, own_zero
        li    $t0, B_PAWN
        beq   $a0, $t0, own_black
        li    $t0, B_KING
        beq   $a0, $t0, own_black
        li    $v0, RED
        jr    $ra
own_zero:
        li    $v0, 0
        jr    $ra
own_black:
        li    $v0, BLACK
        jr    $ra

print_player_name:
        addiu $sp, $sp, -4
        sw    $ra, 0($sp)
        li    $t0, BLACK
        bne   $a0, $t0, ppn_red
        la    $a0, str_black
        j     ppn_print
ppn_red:
        la    $a0, str_red
ppn_print:
        jal   print_str
        lw    $ra, 0($sp)
        addiu $sp, $sp, 4
        jr    $ra

# ---------- Quan ly lich su nuoc di (Checkers Notation) ----------
# void hist_start_move(int player, int from, int to, int kind)
hist_start_move:
        lw    $t0, hist_count
        li    $t1, MAX_HIST
        bge   $t0, $t1, hsm_end
        sll   $t1, $t0, 4               # offset = hist_count * 16
        la    $t2, hist_entries
        addu  $t2, $t2, $t1
        sb    $a0, 0($t2)               # player
        sb    $a3, 1($t2)               # kind (1 = '-', 2 = 'x')
        li    $t3, 2
        sb    $t3, 2($t2)               # len = 2
        sb    $a1, 3($t2)               # sq[0] = from
        sb    $a2, 4($t2)               # sq[1] = to
hsm_end:
        jr    $ra

# void hist_append_chain(int to): them o dap tiep theo vao chuoi an quan hien tai
hist_append_chain:
        lw    $t0, hist_count
        li    $t1, MAX_HIST
        bge   $t0, $t1, hac_end_fn
        sll   $t1, $t0, 4
        la    $t2, hist_entries
        addu  $t2, $t2, $t1
        lb    $t3, 2($t2)               # len hien tai
        li    $t4, 13
        bge   $t3, $t4, hac_end_fn      # toi da 13 o (12 lan nhay)
        addu  $t5, $t2, $t3
        sb    $a0, 3($t5)               # sq[len] = to
        addiu $t3, $t3, 1
        sb    $t3, 2($t2)               # len++
hac_end_fn:
        jr    $ra

# void hist_commit(): xac nhan hoan tat 1 luot di trong lich su
hist_commit:
        lw    $t0, hist_count
        li    $t1, MAX_HIST
        bge   $t0, $t1, hc_end
        addiu $t0, $t0, 1
        sw    $t0, hist_count
hc_end:
        jr    $ra

# void print_history_entry(int idx): in 1 dong lich su theo dang "1. Black: 21-17"
#   $s0 = idx, $s1 = base_addr, $s2 = len, $s3 = j, $s4 = sep_char
print_history_entry:
        addiu $sp, $sp, -24
        sw    $ra, 0($sp)
        sw    $s0, 4($sp)
        sw    $s1, 8($sp)
        sw    $s2, 12($sp)
        sw    $s3, 16($sp)
        sw    $s4, 20($sp)

        move  $s0, $a0
        sll   $t0, $s0, 4
        la    $s1, hist_entries
        addu  $s1, $s1, $t0

        addiu $a0, $s0, 1
        jal   print_int
        li    $a0, 46                   # '.'
        li    $v0, 11
        syscall
        li    $a0, 32                   # ' '
        li    $v0, 11
        syscall

        lb    $a0, 0($s1)               # player
        jal   print_player_name
        la    $a0, str_hist_colon
        jal   print_str

        lb    $t1, 1($s1)               # kind
        li    $s4, 45                   # '-'
        li    $t2, 1
        beq   $t1, $t2, phe_sep_ok
        li    $s4, 120                  # 'x'
phe_sep_ok:
        lb    $s2, 2($s1)               # len
        lb    $a0, 3($s1)               # sq[0]
        jal   print_int

        li    $s3, 1                    # j = 1..len-1
phe_sq_loop:
        bge   $s3, $s2, phe_done
        move  $a0, $s4                  # '-' hoac 'x'
        li    $v0, 11
        syscall
        addu  $t0, $s1, $s3
        lb    $a0, 3($t0)               # sq[j]
        jal   print_int
        addiu $s3, $s3, 1
        j     phe_sq_loop

phe_done:
        li    $a0, 10                   # '\n'
        li    $v0, 11
        syscall
        lw    $ra, 0($sp)
        lw    $s0, 4($sp)
        lw    $s1, 8($sp)
        lw    $s2, 12($sp)
        lw    $s3, 16($sp)
        lw    $s4, 20($sp)
        addiu $sp, $sp, 24
        jr    $ra

# void print_last_move_banner(): in ngay nuoc vua di xong theo thoi gian thuc
print_last_move_banner:
        addiu $sp, $sp, -4
        sw    $ra, 0($sp)
        lw    $t0, hist_count
        beqz  $t0, plmb_end
        la    $a0, str_hist_rec
        jal   print_str
        lw    $t0, hist_count
        addiu $a0, $t0, -1
        jal   print_history_entry
plmb_end:
        lw    $ra, 0($sp)
        addiu $sp, $sp, 4
        jr    $ra

# void print_recent_history(): in toi da 5 nuoc gan nhat duoi ban co
#   $s0 = i, $s1 = end
print_recent_history:
        addiu $sp, $sp, -12
        sw    $ra, 0($sp)
        sw    $s0, 4($sp)
        sw    $s1, 8($sp)

        lw    $t0, show_history
        beqz  $t0, prh_end
        lw    $s1, hist_count
        beqz  $s1, prh_end

        la    $a0, str_hist_live
        jal   print_str
        addiu $s0, $s1, -5
        bgez  $s0, prh_loop
        li    $s0, 0
prh_loop:
        bge   $s0, $s1, prh_footer
        move  $a0, $s0
        jal   print_history_entry
        addiu $s0, $s0, 1
        j     prh_loop
prh_footer:
        la    $a0, str_hist_sep_end
        jal   print_str
prh_end:
        lw    $ra, 0($sp)
        lw    $s0, 4($sp)
        lw    $s1, 8($sp)
        addiu $sp, $sp, 12
        jr    $ra

# void print_full_history(): in toan bo lich su van dau
#   $s0 = i, $s1 = end
print_full_history:
        addiu $sp, $sp, -12
        sw    $ra, 0($sp)
        sw    $s0, 4($sp)
        sw    $s1, 8($sp)

        la    $a0, str_hist_full
        jal   print_str
        lw    $s1, hist_count
        bnez  $s1, pfh_has
        la    $a0, str_hist_empty
        jal   print_str
        j     pfh_end
pfh_has:
        li    $s0, 0
pfh_loop:
        bge   $s0, $s1, pfh_footer
        move  $a0, $s0
        jal   print_history_entry
        addiu $s0, $s0, 1
        j     pfh_loop
pfh_footer:
        la    $a0, str_hist_sep_end
        jal   print_str
pfh_end:
        lw    $ra, 0($sp)
        lw    $s0, 4($sp)
        lw    $s1, 8($sp)
        addiu $sp, $sp, 12
        jr    $ra

# ---------- Chuyen doi o so <-> (hang, cot) ----------
sq_row:
        addiu $v0, $a0, -1
        srl   $v0, $v0, 2
        jr    $ra

sq_col:
        addiu $t0, $a0, -1              # idx
        srl   $t1, $t0, 2               # row
        andi  $t2, $t0, 3               # i
        sll   $t2, $t2, 1               # 2*i
        andi  $t1, $t1, 1               # row % 2
        bnez  $t1, sqc_odd
        addiu $v0, $t2, 1
        jr    $ra
sqc_odd:
        move  $v0, $t2
        jr    $ra

rc_to_sq:
        bltz  $a0, rc_zero
        li    $t0, 7
        bgt   $a0, $t0, rc_zero
        bltz  $a1, rc_zero
        bgt   $a1, $t0, rc_zero
        addu  $t1, $a0, $a1
        andi  $t1, $t1, 1
        beqz  $t1, rc_zero              # (row+col) chan -> o trang
        sll   $v0, $a0, 2               # row*4
        srl   $t2, $a1, 1               # col/2
        addu  $v0, $v0, $t2
        addiu $v0, $v0, 1
        jr    $ra
rc_zero:
        li    $v0, 0
        jr    $ra

# ---------- Khoi tao va in ban co ----------
init_board:
        sw    $zero, no_progress_cnt    # reset bo dem 40 nuoc
        sw    $zero, hist_count         # reset lich su van dau
        la    $t0, board
        li    $t1, 1                    # sq
ib_loop:
        li    $t2, 32
        bgt   $t1, $t2, ib_done
        li    $t3, 12
        ble   $t1, $t3, ib_red
        li    $t3, 20
        ble   $t1, $t3, ib_empty
        li    $t4, B_PAWN
        j     ib_store
ib_red: li    $t4, R_PAWN
        j     ib_store
ib_empty:
        li    $t4, EMPTY
ib_store:
        addu  $t5, $t0, $t1
        sb    $t4, -1($t5)              # board[sq-1]
        addiu $t1, $t1, 1
        j     ib_loop
ib_done:
        jr    $ra

clear_board:
        sw    $zero, no_progress_cnt
        sw    $zero, hist_count
        la    $t0, board
        li    $t1, 0
clr_loop:
        li    $t2, 32
        bge   $t1, $t2, clr_done
        addu  $t3, $t0, $t1
        sb    $zero, 0($t3)
        addiu $t1, $t1, 1
        j     clr_loop
clr_done:
        jr    $ra

print_board:
        addiu $sp, $sp, -16
        sw    $ra, 0($sp)
        sw    $s0, 4($sp)
        sw    $s1, 8($sp)
        sw    $s2, 12($sp)

        li    $s0, 0                    # row = 0..7
pb_row:
        li    $t0, 8
        bge   $s0, $t0, pb_done

        li    $s1, 0                    # col = 0..7
pb_col_left:
        li    $t0, 8
        bge   $s1, $t0, pb_chk_ref
        move  $a0, $s0
        move  $a1, $s1
        jal   rc_to_sq
        bnez  $v0, pb_piece
        li    $a0, 95                   # '_'
        li    $v0, 11
        syscall
        j     pb_space_left
pb_piece:
        la    $t0, board
        addu  $t0, $t0, $v0
        lb    $t1, -1($t0)
        la    $t2, piece_char
        addu  $t2, $t2, $t1
        lb    $a0, 0($t2)
        li    $v0, 11
        syscall
pb_space_left:
        li    $t0, 7
        bge   $s1, $t0, pb_next_left
        li    $a0, 32                   # ' '
        li    $v0, 11
        syscall
pb_next_left:
        addiu $s1, $s1, 1
        j     pb_col_left

pb_chk_ref:
        lw    $t0, show_ref_board
        beqz  $t0, pb_endrow

        la    $a0, str_board_sep
        jal   print_str

        li    $s1, 0                    # col = 0..7
pb_col_right:
        li    $t0, 8
        bge   $s1, $t0, pb_endrow
        move  $a0, $s0
        move  $a1, $s1
        jal   rc_to_sq
        move  $s2, $v0
        bnez  $s2, pb_print_sq
        li    $a0, 95                   # '_'
        li    $v0, 11
        syscall
        li    $a0, 32                   # ' '
        li    $v0, 11
        syscall
        j     pb_space_right
pb_print_sq:
        li    $t0, 10
        bge   $s2, $t0, pb_two_digits
        li    $a0, 48                   # '0'
        li    $v0, 11
        syscall
pb_two_digits:
        move  $a0, $s2
        jal   print_int
pb_space_right:
        li    $t0, 7
        bge   $s1, $t0, pb_next_right
        li    $a0, 32                   # ' '
        li    $v0, 11
        syscall
pb_next_right:
        addiu $s1, $s1, 1
        j     pb_col_right

pb_endrow:
        li    $a0, 10                   # '\n'
        li    $v0, 11
        syscall
        addiu $s0, $s0, 1
        j     pb_row

pb_done:
        lw    $ra, 0($sp)
        lw    $s0, 4($sp)
        lw    $s1, 8($sp)
        lw    $s2, 12($sp)
        addiu $sp, $sp, 16
        jr    $ra

# ---------- Ham dung chung: o o giua hai o cheo cach nhau 2 ----------
mid_square:
        addiu $sp, $sp, -20
        sw    $ra, 0($sp)
        sw    $s0, 4($sp)
        sw    $s1, 8($sp)
        sw    $s2, 12($sp)
        sw    $s3, 16($sp)
        move  $s0, $a0                  # from
        move  $s1, $a1                  # to
        move  $a0, $s0
        jal   sq_row
        move  $s2, $v0
        move  $a0, $s1
        jal   sq_row
        addu  $s2, $s2, $v0
        srl   $s2, $s2, 1
        move  $a0, $s0
        jal   sq_col
        move  $s3, $v0
        move  $a0, $s1
        jal   sq_col
        addu  $s3, $s3, $v0
        srl   $s3, $s3, 1
        move  $a0, $s2
        move  $a1, $s3
        jal   rc_to_sq
        lw    $ra, 0($sp)
        lw    $s0, 4($sp)
        lw    $s1, 8($sp)
        lw    $s2, 12($sp)
        lw    $s3, 16($sp)
        addiu $sp, $sp, 20
        jr    $ra

# ---------- Kiem tra nuoc di ----------
validate_move:
        addiu $sp, $sp, -28
        sw    $ra, 0($sp)
        sw    $s0, 4($sp)
        sw    $s1, 8($sp)
        sw    $s2, 12($sp)
        sw    $s3, 16($sp)
        sw    $s4, 20($sp)
        sw    $s5, 24($sp)
        move  $s0, $a0
        move  $s1, $a1
        move  $s2, $a2
        li    $t0, 1
        blt   $s0, $t0, vm_zero
        li    $t0, 32
        bgt   $s0, $t0, vm_zero
        li    $t0, 1
        blt   $s1, $t0, vm_zero
        li    $t0, 32
        bgt   $s1, $t0, vm_zero

        la    $t0, board
        addu  $t1, $t0, $s0
        lb    $s3, -1($t1)              # p = board[from-1]
        beqz  $s3, vm_zero
        move  $a0, $s3
        jal   owner_of
        bne   $v0, $s2, vm_zero
        la    $t0, board
        addu  $t1, $t0, $s1
        lb    $t2, -1($t1)              # board[to-1]
        bnez  $t2, vm_zero

        move  $a0, $s1
        jal   sq_row
        move  $s4, $v0
        move  $a0, $s0
        jal   sq_row
        subu  $s4, $s4, $v0             # dr = row(to) - row(from)
        move  $a0, $s1
        jal   sq_col
        move  $s5, $v0
        move  $a0, $s0
        jal   sq_col
        subu  $s5, $s5, $v0             # dc = col(to) - col(from)

        li    $t0, B_PAWN
        bne   $s3, $t0, vm_not_bpawn
        bgez  $s4, vm_zero
vm_not_bpawn:
        li    $t0, R_PAWN
        bne   $s3, $t0, vm_dir_ok
        blez  $s4, vm_zero
vm_dir_ok:
        move  $a0, $s4
        jal   abs_val
        move  $s4, $v0
        move  $a0, $s5
        jal   abs_val
        move  $s5, $v0

        li    $t0, 1
        bne   $s4, $t0, vm_jump
        bne   $s5, $t0, vm_jump
        li    $v0, 1
        j     vm_end
vm_jump:
        li    $t0, 2
        bne   $s4, $t0, vm_zero
        bne   $s5, $t0, vm_zero
        move  $a0, $s0
        move  $a1, $s1
        jal   mid_square
        la    $t0, board
        addu  $t1, $t0, $v0
        lb    $s3, -1($t1)
        beqz  $s3, vm_zero
        move  $a0, $s3
        jal   owner_of
        beq   $v0, $s2, vm_zero
        li    $v0, 2
        j     vm_end
vm_zero:
        li    $v0, 0
vm_end:
        lw    $ra, 0($sp)
        lw    $s0, 4($sp)
        lw    $s1, 8($sp)
        lw    $s2, 12($sp)
        lw    $s3, 16($sp)
        lw    $s4, 20($sp)
        lw    $s5, 24($sp)
        addiu $sp, $sp, 28
        jr    $ra

# ---------- Ham dung chung: o dich khi di tu sq theo huong d, buoc s ----------
step_target:
        addiu $sp, $sp, -20
        sw    $ra, 0($sp)
        sw    $s0, 4($sp)
        sw    $s1, 8($sp)
        sw    $s2, 12($sp)
        sw    $s3, 16($sp)
        move  $s3, $a0
        move  $s0, $a1
        move  $s1, $a2
        move  $a0, $s3
        jal   sq_row
        move  $s2, $v0
        move  $a0, $s3
        jal   sq_col
        move  $t0, $s1
        move  $t1, $s1
        li    $t2, 2
        bge   $s0, $t2, st_dr_ok
        subu  $t0, $zero, $s1
st_dr_ok:
        andi  $t2, $s0, 1
        bnez  $t2, st_dc_ok
        subu  $t1, $zero, $s1
st_dc_ok:
        addu  $a0, $s2, $t0
        addu  $a1, $v0, $t1
        jal   rc_to_sq
        lw    $ra, 0($sp)
        lw    $s0, 4($sp)
        lw    $s1, 8($sp)
        lw    $s2, 12($sp)
        lw    $s3, 16($sp)
        addiu $sp, $sp, 20
        jr    $ra

can_capture_from:
        addiu $sp, $sp, -16
        sw    $ra, 0($sp)
        sw    $s0, 4($sp)
        sw    $s1, 8($sp)
        sw    $s2, 12($sp)
        move  $s0, $a0
        move  $s1, $a1
        li    $s2, 0
ccf_loop:
        li    $t0, 4
        bge   $s2, $t0, ccf_no
        move  $a0, $s0
        move  $a1, $s2
        li    $a2, 2
        jal   step_target
        beqz  $v0, ccf_next
        move  $a0, $s0
        move  $a1, $v0
        move  $a2, $s1
        jal   validate_move
        li    $t0, 2
        beq   $v0, $t0, ccf_yes
ccf_next:
        addiu $s2, $s2, 1
        j     ccf_loop
ccf_yes:
        li    $v0, 1
        j     ccf_end
ccf_no:
        li    $v0, 0
ccf_end:
        lw    $ra, 0($sp)
        lw    $s0, 4($sp)
        lw    $s1, 8($sp)
        lw    $s2, 12($sp)
        addiu $sp, $sp, 16
        jr    $ra

can_move_from:
        addiu $sp, $sp, -20
        sw    $ra, 0($sp)
        sw    $s0, 4($sp)
        sw    $s1, 8($sp)
        sw    $s2, 12($sp)
        sw    $s3, 16($sp)
        move  $s0, $a0
        move  $s1, $a1
        li    $s2, 0
cmf_d:
        li    $t0, 4
        bge   $s2, $t0, cmf_no
        li    $s3, 1
cmf_s:
        li    $t0, 2
        bgt   $s3, $t0, cmf_next_d
        move  $a0, $s0
        move  $a1, $s2
        move  $a2, $s3
        jal   step_target
        beqz  $v0, cmf_next_s
        move  $a0, $s0
        move  $a1, $v0
        move  $a2, $s1
        jal   validate_move
        bnez  $v0, cmf_yes
cmf_next_s:
        addiu $s3, $s3, 1
        j     cmf_s
cmf_next_d:
        addiu $s2, $s2, 1
        j     cmf_d
cmf_yes:
        li    $v0, 1
        j     cmf_end
cmf_no:
        li    $v0, 0
cmf_end:
        lw    $ra, 0($sp)
        lw    $s0, 4($sp)
        lw    $s1, 8($sp)
        lw    $s2, 12($sp)
        lw    $s3, 16($sp)
        addiu $sp, $sp, 20
        jr    $ra

has_any_move:
        addiu $sp, $sp, -12
        sw    $ra, 0($sp)
        sw    $s0, 4($sp)
        sw    $s1, 8($sp)
        move  $s0, $a0
        li    $s1, 1
ham_loop:
        li    $t0, 32
        bgt   $s1, $t0, ham_no
        la    $t0, board
        addu  $t0, $t0, $s1
        lb    $a0, -1($t0)
        jal   owner_of
        bne   $v0, $s0, ham_next
        move  $a0, $s1
        move  $a1, $s0
        jal   can_move_from
        bnez  $v0, ham_yes
ham_next:
        addiu $s1, $s1, 1
        j     ham_loop
ham_yes:
        li    $v0, 1
        j     ham_end
ham_no:
        li    $v0, 0
ham_end:
        lw    $ra, 0($sp)
        lw    $s0, 4($sp)
        lw    $s1, 8($sp)
        addiu $sp, $sp, 12
        jr    $ra

has_piece:
        addiu $sp, $sp, -12
        sw    $ra, 0($sp)
        sw    $s0, 4($sp)
        sw    $s1, 8($sp)
        move  $s0, $a0
        li    $s1, 1
hp_loop:
        li    $t0, 32
        bgt   $s1, $t0, hp_no
        la    $t0, board
        addu  $t0, $t0, $s1
        lb    $a0, -1($t0)
        jal   owner_of
        beq   $v0, $s0, hp_yes
        addiu $s1, $s1, 1
        j     hp_loop
hp_yes:
        li    $v0, 1
        j     hp_end
hp_no:
        li    $v0, 0
hp_end:
        lw    $ra, 0($sp)
        lw    $s0, 4($sp)
        lw    $s1, 8($sp)
        addiu $sp, $sp, 12
        jr    $ra

has_any_capture:
        addiu $sp, $sp, -12
        sw    $ra, 0($sp)
        sw    $s0, 4($sp)
        sw    $s1, 8($sp)
        move  $s0, $a0
        li    $s1, 1
hac_loop:
        li    $t0, 32
        bgt   $s1, $t0, hac_no
        la    $t0, board
        addu  $t0, $t0, $s1
        lb    $a0, -1($t0)
        jal   owner_of
        bne   $v0, $s0, hac_next
        move  $a0, $s1
        move  $a1, $s0
        jal   can_capture_from
        bnez  $v0, hac_yes
hac_next:
        addiu $s1, $s1, 1
        j     hac_loop
hac_yes:
        li    $v0, 1
        j     hac_end
hac_no:
        li    $v0, 0
hac_end:
        lw    $ra, 0($sp)
        lw    $s0, 4($sp)
        lw    $s1, 8($sp)
        addiu $sp, $sp, 12
        jr    $ra

# ---------- Luat an quan toi da (Maximum Capture - De quy DFS) ----------
# int max_captures_from(int sq, int player): tra ve so quan toi da an duoc tu o sq
#   $s0=sq, $s1=player, $s2=d, $s3=best, $s4=to, $s5=mid, $s6=orig_from, $s7=orig_mid
max_captures_from:
        addiu $sp, $sp, -36
        sw    $ra, 0($sp)
        sw    $s0, 4($sp)
        sw    $s1, 8($sp)
        sw    $s2, 12($sp)
        sw    $s3, 16($sp)
        sw    $s4, 20($sp)
        sw    $s5, 24($sp)
        sw    $s6, 28($sp)
        sw    $s7, 32($sp)

        move  $s0, $a0
        move  $s1, $a1
        li    $s2, 0                    # d = 0..3
        li    $s3, 0                    # best = 0

mcf_loop:
        li    $t0, 4
        bge   $s2, $t0, mcf_done

        move  $a0, $s0
        move  $a1, $s2
        li    $a2, 2
        jal   step_target
        move  $s4, $v0                  # to
        beqz  $s4, mcf_next

        move  $a0, $s0
        move  $a1, $s4
        move  $a2, $s1
        jal   validate_move
        li    $t0, 2
        bne   $v0, $t0, mcf_next        # khong phai nuoc an quan

        move  $a0, $s0
        move  $a1, $s4
        jal   mid_square
        move  $s5, $v0                  # mid

        # Mo phong tam thoi nuoc nhay sq -> to
        la    $t0, board
        addu  $t1, $t0, $s0
        lb    $s6, -1($t1)              # orig_from
        addu  $t2, $t0, $s5
        lb    $s7, -1($t2)              # orig_mid
        sb    $zero, -1($t1)            # board[sq-1] = EMPTY
        sb    $zero, -1($t2)            # board[mid-1] = EMPTY

        # Kiem tra phong Vua tuc thi khi nhay toi hang cuoi
        li    $t4, B_PAWN
        bne   $s6, $t4, mcf_chk_r
        move  $a0, $s4
        jal   sq_row
        bnez  $v0, mcf_no_prom
        li    $t4, B_KING
        j     mcf_place_to
mcf_chk_r:
        li    $t4, R_PAWN
        bne   $s6, $t4, mcf_no_prom
        move  $a0, $s4
        jal   sq_row
        li    $t5, 7
        bne   $v0, $t5, mcf_no_prom
        li    $t4, R_KING
        j     mcf_place_to
mcf_no_prom:
        move  $t4, $s6
mcf_place_to:
        la    $t0, board
        addu  $t3, $t0, $s4
        sb    $t4, -1($t3)              # board[to-1] = piece (hoac King)

        # De quy tim chuoi an tiep theo tu to
        move  $a0, $s4
        move  $a1, $s1
        jal   max_captures_from
        addiu $t6, $v0, 1               # cand = 1 + max_captures_from(to)

        # Hoan tac ban co ve trang thai truoc khi nhay
        la    $t0, board
        addu  $t1, $t0, $s0
        sb    $s6, -1($t1)
        addu  $t2, $t0, $s5
        sb    $s7, -1($t2)
        addu  $t3, $t0, $s4
        sb    $zero, -1($t3)

        ble   $t6, $s3, mcf_next
        move  $s3, $t6                  # cap nhat best
mcf_next:
        addiu $s2, $s2, 1
        j     mcf_loop

mcf_done:
        move  $v0, $s3
        lw    $ra, 0($sp)
        lw    $s0, 4($sp)
        lw    $s1, 8($sp)
        lw    $s2, 12($sp)
        lw    $s3, 16($sp)
        lw    $s4, 20($sp)
        lw    $s5, 24($sp)
        lw    $s6, 28($sp)
        lw    $s7, 32($sp)
        addiu $sp, $sp, 36
        jr    $ra

# int max_captures_player(int player): so quan toi da player an duoc trong luot nay
#   $s0 = player, $s1 = sq, $s2 = best
max_captures_player:
        addiu $sp, $sp, -16
        sw    $ra, 0($sp)
        sw    $s0, 4($sp)
        sw    $s1, 8($sp)
        sw    $s2, 12($sp)

        move  $s0, $a0
        li    $s1, 1
        li    $s2, 0
mcp_loop:
        li    $t0, 32
        bgt   $s1, $t0, mcp_done
        la    $t0, board
        addu  $t0, $t0, $s1
        lb    $a0, -1($t0)
        jal   owner_of
        bne   $v0, $s0, mcp_next
        move  $a0, $s1
        move  $a1, $s0
        jal   max_captures_from
        ble   $v0, $s2, mcp_next
        move  $s2, $v0
mcp_next:
        addiu $s1, $s1, 1
        j     mcp_loop
mcp_done:
        move  $v0, $s2
        lw    $ra, 0($sp)
        lw    $s0, 4($sp)
        lw    $s1, 8($sp)
        lw    $s2, 12($sp)
        addiu $sp, $sp, 16
        jr    $ra

# int eval_jump_captures(int from, int to, int player):
#   Tinh tong so quan an duoc neu chon buoc nhay hop le from -> to
#   $s0=from, $s1=to, $s2=player, $s3=mid, $s4=orig_from, $s5=orig_mid, $s6=res
eval_jump_captures:
        addiu $sp, $sp, -32
        sw    $ra, 0($sp)
        sw    $s0, 4($sp)
        sw    $s1, 8($sp)
        sw    $s2, 12($sp)
        sw    $s3, 16($sp)
        sw    $s4, 20($sp)
        sw    $s5, 24($sp)
        sw    $s6, 28($sp)

        move  $s0, $a0
        move  $s1, $a1
        move  $s2, $a2

        move  $a0, $s0
        move  $a1, $s1
        jal   mid_square
        move  $s3, $v0

        la    $t0, board
        addu  $t1, $t0, $s0
        lb    $s4, -1($t1)
        addu  $t2, $t0, $s3
        lb    $s5, -1($t2)
        sb    $zero, -1($t1)
        sb    $zero, -1($t2)

        li    $t4, B_PAWN
        bne   $s4, $t4, ejc_chk_r
        move  $a0, $s1
        jal   sq_row
        bnez  $v0, ejc_no_prom
        li    $t4, B_KING
        j     ejc_place
ejc_chk_r:
        li    $t4, R_PAWN
        bne   $s4, $t4, ejc_no_prom
        move  $a0, $s1
        jal   sq_row
        li    $t5, 7
        bne   $v0, $t5, ejc_no_prom
        li    $t4, R_KING
        j     ejc_place
ejc_no_prom:
        move  $t4, $s4
ejc_place:
        la    $t0, board
        addu  $t3, $t0, $s1
        sb    $t4, -1($t3)

        move  $a0, $s1
        move  $a1, $s2
        jal   max_captures_from
        addiu $s6, $v0, 1

        # Hoan tac
        la    $t0, board
        addu  $t1, $t0, $s0
        sb    $s4, -1($t1)
        addu  $t2, $t0, $s3
        sb    $s5, -1($t2)
        addu  $t3, $t0, $s1
        sb    $zero, -1($t3)

        move  $v0, $s6
        lw    $ra, 0($sp)
        lw    $s0, 4($sp)
        lw    $s1, 8($sp)
        lw    $s2, 12($sp)
        lw    $s3, 16($sp)
        lw    $s4, 20($sp)
        lw    $s5, 24($sp)
        lw    $s6, 28($sp)
        addiu $sp, $sp, 32
        jr    $ra

# ---------- Thuc hien nuoc di ----------
apply_move:
        addiu $sp, $sp, -20
        sw    $ra, 0($sp)
        sw    $s0, 4($sp)
        sw    $s1, 8($sp)
        sw    $s2, 12($sp)
        sw    $s3, 16($sp)
        move  $s0, $a0
        move  $s1, $a1
        move  $s2, $a2
        la    $t0, board
        addu  $t0, $t0, $s0
        lb    $s3, -1($t0)
        li    $t0, 2
        bne   $s2, $t0, am_move
        move  $a0, $s0
        move  $a1, $s1
        jal   mid_square
        la    $t0, board
        addu  $t0, $t0, $v0
        sb    $zero, -1($t0)
am_move:
        la    $t0, board
        addu  $t1, $t0, $s0
        sb    $zero, -1($t1)
        addu  $t1, $t0, $s1
        sb    $s3, -1($t1)
        li    $t2, B_PAWN
        bne   $s3, $t2, am_chk_red
        move  $a0, $s1
        jal   sq_row
        bnez  $v0, am_chk_red
        la    $t0, board
        addu  $t0, $t0, $s1
        li    $t1, B_KING
        sb    $t1, -1($t0)
am_chk_red:
        li    $t2, R_PAWN
        bne   $s3, $t2, am_end
        move  $a0, $s1
        jal   sq_row
        li    $t0, 7
        bne   $v0, $t0, am_end
        la    $t0, board
        addu  $t0, $t0, $s1
        li    $t1, R_KING
        sb    $t1, -1($t0)
am_end:
        lw    $ra, 0($sp)
        lw    $s0, 4($sp)
        lw    $s1, 8($sp)
        lw    $s2, 12($sp)
        lw    $s3, 16($sp)
        addiu $sp, $sp, 20
        jr    $ra

# ---------- Tuy chinh ban co truoc tran ----------
place_piece:
        addiu $sp, $sp, -12
        sw    $ra, 0($sp)
        sw    $s0, 4($sp)
        sw    $s1, 8($sp)
        move  $s0, $a0
        move  $s1, $a1
        la    $t0, board
        addu  $t0, $t0, $s0
        lb    $a0, -1($t0)
        jal   owner_of
        bne   $v0, $s1, pp_place
        la    $t0, board
        addu  $t0, $t0, $s0
        sb    $zero, -1($t0)
        la    $a0, str_removed
        jal   print_str
        move  $a0, $s0
        jal   print_int
        la    $a0, str_dot_nl
        jal   print_str
        j     pp_end
pp_place:
        move  $a0, $s0
        jal   sq_row
        move  $t0, $v0
        la    $t1, board
        addu  $t1, $t1, $s0
        li    $t2, RED
        bne   $s1, $t2, pp_black
        li    $t3, R_PAWN
        li    $t4, 7
        bne   $t0, $t4, pp_store
        li    $t3, R_KING
        j     pp_store
pp_black:
        li    $t3, B_PAWN
        bnez  $t0, pp_store
        li    $t3, B_KING
pp_store:
        sb    $t3, -1($t1)
        la    $a0, str_placed
        jal   print_str
        move  $a0, $s0
        jal   print_int
        la    $a0, str_dot_nl
        jal   print_str
pp_end:
        lw    $ra, 0($sp)
        lw    $s0, 4($sp)
        lw    $s1, 8($sp)
        addiu $sp, $sp, 12
        jr    $ra

promote_square:
        addiu $sp, $sp, -8
        sw    $ra, 0($sp)
        sw    $s0, 4($sp)
        move  $s0, $a0
        la    $t0, board
        addu  $t0, $t0, $s0
        lb    $t1, -1($t0)
        li    $t2, B_PAWN
        bne   $t1, $t2, ps_not_b
        li    $t3, B_KING
        sb    $t3, -1($t0)
        j     ps_done
ps_not_b:
        li    $t2, R_PAWN
        bne   $t1, $t2, ps_not_r
        li    $t3, R_KING
        sb    $t3, -1($t0)
        j     ps_done
ps_not_r:
        beqz  $t1, ps_empty
        la    $a0, str_already_king
        jal   print_str
        j     ps_end
ps_empty:
        la    $a0, str_no_piece
        jal   print_str
        move  $a0, $s0
        jal   print_int
        la    $a0, str_dot_nl
        jal   print_str
        j     ps_end
ps_done:
        la    $a0, str_promoted
        jal   print_str
        move  $a0, $s0
        jal   print_int
        la    $a0, str_dot_nl
        jal   print_str
ps_end:
        lw    $ra, 0($sp)
        lw    $s0, 4($sp)
        addiu $sp, $sp, 8
        jr    $ra

edit_squares:
        addiu $sp, $sp, -12
        sw    $ra, 0($sp)
        sw    $s0, 4($sp)
        sw    $s1, 8($sp)
        move  $s0, $a0
es_loop:
        la    $a0, str_enter_sq_back
        jal   print_str
        jal   read_int
        move  $s1, $v0
        beqz  $s1, es_end
        li    $t0, 1
        blt   $s1, $t0, es_invalid
        li    $t0, 32
        bgt   $s1, $t0, es_invalid
        li    $t0, 1
        bne   $s0, $t0, es_m2
        move  $a0, $s1
        li    $a1, RED
        jal   place_piece
        j     es_print
es_m2:
        li    $t0, 2
        bne   $s0, $t0, es_m3
        move  $a0, $s1
        li    $a1, BLACK
        jal   place_piece
        j     es_print
es_m3:
        la    $t0, board
        addu  $t0, $t0, $s1
        sb    $zero, -1($t0)
        la    $a0, str_cleared_sq
        jal   print_str
        move  $a0, $s1
        jal   print_int
        la    $a0, str_dot_nl
        jal   print_str
es_print:
        jal   print_board
        j     es_loop
es_invalid:
        la    $a0, str_invalid_sq
        jal   print_str
        j     es_loop
es_end:
        lw    $ra, 0($sp)
        lw    $s0, 4($sp)
        lw    $s1, 8($sp)
        addiu $sp, $sp, 12
        jr    $ra

edit_menu:
        addiu $sp, $sp, -8
        sw    $ra, 0($sp)
        sw    $s0, 4($sp)
        jal   print_board
em_loop:
        la    $a0, str_edit_menu
        jal   print_str
        jal   read_int
        move  $s0, $v0
        beqz  $s0, em_end
        li    $t0, 1
        blt   $s0, $t0, em_not123
        li    $t0, 3
        bgt   $s0, $t0, em_not123
        move  $a0, $s0
        jal   edit_squares
        j     em_loop
em_not123:
        li    $t0, 4
        bne   $s0, $t0, em_invalid
        la    $a0, str_clear_confirm
        jal   ask_yes_no
        beqz  $v0, em_loop
        jal   clear_board
        la    $a0, str_board_cleared
        jal   print_str
        jal   print_board
        j     em_loop
em_invalid:
        la    $a0, str_invalid_0_4
        jal   print_str
        j     em_loop
em_end:
        lw    $ra, 0($sp)
        lw    $s0, 4($sp)
        addiu $sp, $sp, 8
        jr    $ra

promote_squares:
        addiu $sp, $sp, -8
        sw    $ra, 0($sp)
        sw    $s0, 4($sp)
prs_loop:
        la    $a0, str_enter_promote
        jal   print_str
        jal   read_int
        move  $s0, $v0
        beqz  $s0, prs_end
        li    $t0, 1
        blt   $s0, $t0, prs_invalid
        li    $t0, 32
        bgt   $s0, $t0, prs_invalid
        move  $a0, $s0
        jal   promote_square
        jal   print_board
        j     prs_loop
prs_invalid:
        la    $a0, str_invalid_sq
        jal   print_str
        j     prs_loop
prs_end:
        lw    $ra, 0($sp)
        lw    $s0, 4($sp)
        addiu $sp, $sp, 8
        jr    $ra

promote_all:
        la    $t0, board
        li    $t1, 0
pa_loop:
        li    $t2, 32
        bge   $t1, $t2, pa_done
        addu  $t3, $t0, $t1
        lb    $t4, 0($t3)
        li    $t5, B_PAWN
        beq   $t4, $t5, pa_up
        li    $t5, R_PAWN
        bne   $t4, $t5, pa_next
pa_up:
        addiu $t4, $t4, 2
        sb    $t4, 0($t3)
pa_next:
        addiu $t1, $t1, 1
        j     pa_loop
pa_done:
        jr    $ra

unpromote_all:
        la    $t0, board
        li    $t1, 0
        li    $v0, 0
ua_loop:
        li    $t2, 32
        bge   $t1, $t2, ua_done
        addu  $t3, $t0, $t1
        lb    $t4, 0($t3)
        li    $t5, B_KING
        bne   $t4, $t5, ua_red
        li    $t6, 4
        blt   $t1, $t6, ua_keep
        j     ua_down
ua_red:
        li    $t5, R_KING
        bne   $t4, $t5, ua_next
        li    $t6, 28
        bge   $t1, $t6, ua_keep
ua_down:
        addiu $t4, $t4, -2
        sb    $t4, 0($t3)
        j     ua_next
ua_keep:
        li    $v0, 1
ua_next:
        addiu $t1, $t1, 1
        j     ua_loop
ua_done:
        jr    $ra

promote_menu:
        addiu $sp, $sp, -12
        sw    $ra, 0($sp)
        sw    $s0, 4($sp)
        sw    $s1, 8($sp)
        jal   print_board
pm_loop:
        la    $a0, str_promote_menu
        jal   print_str
        jal   read_int
        move  $s0, $v0
        beqz  $s0, pm_end
        li    $t0, 1
        bne   $s0, $t0, pm_not1
        jal   promote_squares
        j     pm_loop
pm_not1:
        li    $t0, 2
        bne   $s0, $t0, pm_not2
        la    $a0, str_promote_all_ask
        jal   ask_yes_no
        beqz  $v0, pm_loop
        jal   promote_all
        la    $a0, str_all_promoted
        jal   print_str
        jal   print_board
        j     pm_loop
pm_not2:
        li    $t0, 3
        bne   $s0, $t0, pm_invalid
        la    $a0, str_unpromote_all_ask
        jal   ask_yes_no
        beqz  $v0, pm_loop
        jal   unpromote_all
        move  $s1, $v0
        la    $a0, str_all_unpromoted
        jal   print_str
        beqz  $s1, pm_show
        la    $a0, str_unpromote_note
        jal   print_str
pm_show:
        jal   print_board
        j     pm_loop
pm_invalid:
        la    $a0, str_invalid_0_3
        jal   print_str
        j     pm_loop
pm_end:
        lw    $ra, 0($sp)
        lw    $s0, 4($sp)
        lw    $s1, 8($sp)
        addiu $sp, $sp, 12
        jr    $ra

# void settings_menu(): 1 = bang so, 2 = lich su thoi gian thuc, 0 = quay lai
settings_menu:
        addiu $sp, $sp, -8
        sw    $ra, 0($sp)
        sw    $s0, 4($sp)
se_loop:
        la    $a0, str_settings_a
        jal   print_str
        lw    $a0, show_ref_board
        jal   print_onoff
        la    $a0, str_settings_b
        jal   print_str
        lw    $a0, show_history
        jal   print_onoff
        la    $a0, str_settings_end
        jal   print_str
        jal   read_int
        move  $s0, $v0
        beqz  $s0, se_end
        li    $t0, 1
        bne   $s0, $t0, se_chk2
        lw    $t1, show_ref_board
        xori  $t1, $t1, 1
        sw    $t1, show_ref_board
        jal   print_board
        j     se_loop
se_chk2:
        li    $t0, 2
        bne   $s0, $t0, se_invalid
        lw    $t1, show_history
        xori  $t1, $t1, 1
        sw    $t1, show_history
        j     se_loop
se_invalid:
        la    $a0, str_invalid_0_2
        jal   print_str
        j     se_loop
se_end:
        lw    $ra, 0($sp)
        lw    $s0, 4($sp)
        addiu $sp, $sp, 8
        jr    $ra

# void toggle_rule_prompt(char* desc_str, int* rule_addr)
#   $s0 = desc_str, $s1 = rule_addr
toggle_rule_prompt:
        addiu $sp, $sp, -12
        sw    $ra, 0($sp)
        sw    $s0, 4($sp)
        sw    $s1, 8($sp)

        move  $s0, $a0
        move  $s1, $a1

        move  $a0, $s0
        jal   print_str
        lw    $a0, 0($s1)
        jal   print_onoff
        la    $a0, str_dot_nl
        jal   print_str

        lw    $t0, 0($s1)
        la    $a0, str_ask_turn_on
        beqz  $t0, trp_ask
        la    $a0, str_ask_turn_off
trp_ask:
        jal   ask_yes_no
        beqz  $v0, trp_end
        lw    $t0, 0($s1)
        xori  $t0, $t0, 1
        sw    $t0, 0($s1)
        la    $a0, str_rule_now
        jal   print_str
        lw    $a0, 0($s1)
        jal   print_onoff
        la    $a0, str_dot_nl
        jal   print_str
trp_end:
        lw    $ra, 0($sp)
        lw    $s0, 4($sp)
        lw    $s1, 8($sp)
        addiu $sp, $sp, 12
        jr    $ra

# void advanced_menu(): 1 = Enforce capture, 2 = Max capture, 3 = 40-move draw, 0 = Back
advanced_menu:
        addiu $sp, $sp, -8
        sw    $ra, 0($sp)
        sw    $s0, 4($sp)
ad_loop:
        la    $a0, str_adv_a
        jal   print_str
        lw    $a0, enforce_capture
        jal   print_onoff
        la    $a0, str_adv_b
        jal   print_str
        lw    $a0, max_capture
        jal   print_onoff
        la    $a0, str_adv_c
        jal   print_str
        lw    $a0, rule_40_move
        jal   print_onoff
        la    $a0, str_adv_end
        jal   print_str

        jal   read_int
        move  $s0, $v0
        beqz  $s0, ad_end

        li    $t0, 1
        bne   $s0, $t0, ad_chk2
        la    $a0, str_ec_desc
        la    $a1, enforce_capture
        jal   toggle_rule_prompt
        j     ad_loop
ad_chk2:
        li    $t0, 2
        bne   $s0, $t0, ad_chk3
        la    $a0, str_mc_desc
        la    $a1, max_capture
        jal   toggle_rule_prompt
        j     ad_loop
ad_chk3:
        li    $t0, 3
        bne   $s0, $t0, ad_invalid
        la    $a0, str_40_desc
        la    $a1, rule_40_move
        jal   toggle_rule_prompt
        j     ad_loop
ad_invalid:
        la    $a0, str_invalid_0_3
        jal   print_str
        j     ad_loop
ad_end:
        lw    $ra, 0($sp)
        lw    $s0, 4($sp)
        addiu $sp, $sp, 8
        jr    $ra

custom_board:
        addiu $sp, $sp, -8
        sw    $ra, 0($sp)
        sw    $s0, 4($sp)
cu_loop:
        la    $a0, str_custom_menu
        jal   print_str
        jal   read_int
        move  $s0, $v0
        li    $t0, 1
        bne   $s0, $t0, cu_not1
        jal   print_board
        j     cu_loop
cu_not1:
        li    $t0, 2
        bne   $s0, $t0, cu_not2
        jal   edit_menu
        j     cu_loop
cu_not2:
        li    $t0, 3
        bne   $s0, $t0, cu_not3
        jal   promote_menu
        j     cu_loop
cu_not3:
        li    $t0, 4
        bne   $s0, $t0, cu_not4
        la    $a0, str_reset_confirm
        jal   ask_yes_no
        beqz  $v0, cu_loop
        jal   init_board
        la    $a0, str_board_reset
        jal   print_str
        jal   print_board
        j     cu_loop
cu_not4:
        li    $t0, 5
        bne   $s0, $t0, cu_not5
        jal   advanced_menu
        j     cu_loop
cu_not5:
        li    $t0, 6
        bne   $s0, $t0, cu_not6
        jal   settings_menu
        j     cu_loop
cu_not6:
        li    $t0, 7
        bne   $s0, $t0, cu_invalid
        li    $a0, BLACK
        jal   has_piece
        beqz  $v0, cu_need
        li    $a0, RED
        jal   has_piece
        bnez  $v0, cu_end
cu_need:
        la    $a0, str_need_pieces
        jal   print_str
        j     cu_loop
cu_invalid:
        la    $a0, str_invalid_menu
        jal   print_str
        j     cu_loop
cu_end:
        lw    $ra, 0($sp)
        lw    $s0, 4($sp)
        addiu $sp, $sp, 8
        jr    $ra

# ---------- Menu hoa / chiu thua / lich su / cai dat ----------
# int turn_menu(int player): END_NONE / END_RESIGN / END_DRAW
turn_menu:
        addiu $sp, $sp, -12
        sw    $ra, 0($sp)
        sw    $s0, 4($sp)
        sw    $s1, 8($sp)
        move  $s0, $a0
        la    $a0, str_options
        jal   print_str
        jal   read_int
        move  $s1, $v0
        li    $t0, 1
        bne   $s1, $t0, tm_not1
        move  $a0, $s0
        jal   print_player_name
        la    $a0, str_offers_draw
        jal   print_str
        li    $t0, 3
        subu  $t0, $t0, $s0
        la    $a0, str_accept_black
        li    $t1, BLACK
        beq   $t0, $t1, tm_ask_draw
        la    $a0, str_accept_red
tm_ask_draw:
        jal   ask_yes_no
        beqz  $v0, tm_declined
        li    $v0, END_DRAW
        j     tm_end
tm_declined:
        la    $a0, str_declined
        jal   print_str
        li    $v0, END_NONE
        j     tm_end
tm_not1:
        li    $t0, 2
        bne   $s1, $t0, tm_not2
        la    $a0, str_confirm_resign
        jal   ask_yes_no
        beqz  $v0, tm_none
        li    $v0, END_RESIGN
        j     tm_end
tm_not2:
        li    $t0, 3
        bne   $s1, $t0, tm_not3
        jal   print_full_history        # 3 -> Xem toan bo lich su van dau
        j     tm_none
tm_not3:
        li    $t0, 4
        bne   $s1, $t0, tm_not4
        jal   settings_menu             # 4 -> Settings
        j     tm_none
tm_not4:
        beqz  $s1, tm_none              # 0 -> quay lai van co
        la    $a0, str_invalid_0_4
        jal   print_str
tm_none:
        li    $v0, END_NONE
tm_end:
        lw    $ra, 0($sp)
        lw    $s0, 4($sp)
        lw    $s1, 8($sp)
        addiu $sp, $sp, 12
        jr    $ra

# ---------- Mot luot choi ----------
# int play_turn(int player): END_NONE / END_RESIGN / END_DRAW / END_DRAW_40
#   $s0 = player, $s1 = from, $s2 = to, $s3 = kind, $s4 = cur, $s5 = req_max/cur_max
play_turn:
        addiu $sp, $sp, -28
        sw    $ra, 0($sp)
        sw    $s0, 4($sp)
        sw    $s1, 8($sp)
        sw    $s2, 12($sp)
        sw    $s3, 16($sp)
        sw    $s4, 20($sp)
        sw    $s5, 24($sp)
        move  $s0, $a0
        j     pt_hint

pt_after_menu:
        jal   print_board
        jal   print_recent_history
        move  $a0, $s0
        jal   print_player_name
        la    $a0, str_turn
        jal   print_str
pt_hint:
        la    $a0, str_hint
        jal   print_str

pt_input:
        la    $a0, str_enter_start
        jal   print_str
        jal   read_int
        move  $s1, $v0                  # from
        bnez  $s1, pt_chk_from
        move  $a0, $s0
        jal   turn_menu
        bnez  $v0, pt_end
        j     pt_after_menu
pt_chk_from:
        li    $t0, 1
        blt   $s1, $t0, pt_bad_sq
        li    $t0, 32
        bgt   $s1, $t0, pt_bad_sq
        la    $a0, str_enter_land
        jal   print_str
        jal   read_int
        move  $s2, $v0                  # to
        li    $t0, 1
        blt   $s2, $t0, pt_bad_sq
        li    $t0, 32
        bgt   $s2, $t0, pt_bad_sq
        move  $a0, $s1
        move  $a1, $s2
        move  $a2, $s0
        jal   validate_move
        move  $s3, $v0                  # kind
        bnez  $s3, pt_chk_rules
        la    $a0, str_invalid_move
        jal   print_str
        j     pt_input
pt_bad_sq:
        la    $a0, str_invalid_sq
        jal   print_str
        j     pt_input

        # --- Kiem tra luat Maximum Capture & Enforce Capture ---
pt_chk_rules:
        lw    $t0, max_capture
        beqz  $t0, pt_chk_enforce       # neu max_capture tat -> kiem tra enforce_capture
        move  $a0, $s0
        jal   max_captures_player
        move  $s5, $v0                  # $s5 = so quan an toi da co the dat duoc
        beqz  $s5, pt_valid             # khong co nuoc an quan -> nuoc di thuong hop le
        li    $t0, 2
        bne   $s3, $t0, pt_fail_max     # chon di thuong trong khi co the an -> sai
        move  $a0, $s1
        move  $a1, $s2
        move  $a2, $s0
        jal   eval_jump_captures        # tinh tong so quan an duoc neu di from -> to
        bge   $v0, $s5, pt_valid        # dat toi da -> hop le
pt_fail_max:
        la    $a0, str_must_max_a
        jal   print_str
        move  $a0, $s5
        jal   print_int
        la    $a0, str_must_max_b
        jal   print_str
        j     pt_input

pt_chk_enforce:
        li    $t0, 1
        bne   $s3, $t0, pt_valid
        lw    $t0, enforce_capture
        beqz  $t0, pt_valid
        move  $a0, $s0
        jal   has_any_capture
        beqz  $v0, pt_valid
        la    $a0, str_must_capture
        jal   print_str
        j     pt_input

        # --- Nuoc di hop le: cap nhat bo dem 40 nuoc & ghi lich su ---
pt_valid:
        li    $t0, 2
        beq   $s3, $t0, pt_reset_40     # nuoc an quan -> reset dem 40 nuoc
        la    $t0, board
        addu  $t0, $t0, $s1
        lb    $t1, -1($t0)              # loai quan dang di chuyen
        li    $t2, B_PAWN
        beq   $t1, $t2, pt_reset_40     # Tot di chuyen -> reset dem 40 nuoc
        li    $t2, R_PAWN
        beq   $t1, $t2, pt_reset_40
        lw    $t3, no_progress_cnt      # Vua di thuong -> tang bo dem
        addiu $t3, $t3, 1
        sw    $t3, no_progress_cnt
        j     pt_record_start
pt_reset_40:
        sw    $zero, no_progress_cnt

pt_record_start:
        move  $a0, $s0                  # player
        move  $a1, $s1                  # from
        move  $a2, $s2                  # to
        move  $a3, $s3                  # kind
        jal   hist_start_move

        move  $a0, $s1
        move  $a1, $s2
        move  $a2, $s3
        jal   apply_move
        move  $s4, $s2                  # cur = to

        # --- Xu ly an lien hoan (Chain capture) ---
pt_chain:
        li    $t0, 2
        bne   $s3, $t0, pt_done
        la    $a0, str_captured
        jal   print_str
        li    $t0, 3
        subu  $a0, $t0, $s0
        jal   print_player_name
        la    $a0, str_s_piece
        jal   print_str
        move  $a0, $s4
        move  $a1, $s0
        jal   can_capture_from
        beqz  $v0, pt_done
        jal   print_board
        la    $a0, str_chaining
        jal   print_str
pt_chain_in:
        la    $a0, str_enter_land
        jal   print_str
        jal   read_int
        move  $s2, $v0                  # to
        move  $a0, $s4
        move  $a1, $s2
        move  $a2, $s0
        jal   validate_move
        li    $t0, 2
        beq   $v0, $t0, pt_chain_chk_max
        la    $a0, str_invalid_move
        jal   print_str
        j     pt_chain_in

pt_chain_chk_max:
        lw    $t0, max_capture
        beqz  $t0, pt_chain_ok
        move  $a0, $s4
        move  $a1, $s0
        jal   max_captures_from
        move  $s5, $v0                  # so quan an toi da con lai tu cur
        move  $a0, $s4
        move  $a1, $s2
        move  $a2, $s0
        jal   eval_jump_captures
        bge   $v0, $s5, pt_chain_ok
        la    $a0, str_must_max_ch
        jal   print_str
        j     pt_chain_in

pt_chain_ok:
        move  $a0, $s2
        jal   hist_append_chain         # ghi them o dap vao chuoi lich su
        move  $a0, $s4
        move  $a1, $s2
        li    $a2, 2
        jal   apply_move
        move  $s4, $s2
        j     pt_chain

pt_done:
        jal   hist_commit               # chot luot di vao lich su
        jal   print_last_move_banner    # in ngay nuoc vua di (thoi gian thuc)

        lw    $t0, rule_40_move
        beqz  $t0, pt_ret_none
        lw    $t1, no_progress_cnt
        li    $t2, 40
        bge   $t1, $t2, pt_ret_draw40
pt_ret_none:
        li    $v0, END_NONE
        j     pt_end
pt_ret_draw40:
        li    $v0, END_DRAW_40
pt_end:
        lw    $ra, 0($sp)
        lw    $s0, 4($sp)
        lw    $s1, 8($sp)
        lw    $s2, 12($sp)
        lw    $s3, 16($sp)
        lw    $s4, 20($sp)
        lw    $s5, 24($sp)
        addiu $sp, $sp, 28
        jr    $ra

# ---------- Mot van choi ----------
play_game:
        addiu $sp, $sp, -12
        sw    $ra, 0($sp)
        sw    $s0, 4($sp)
        sw    $s1, 8($sp)
        li    $s0, BLACK
        jal   init_board

        la    $a0, str_customize
        jal   ask_yes_no
        beqz  $v0, pg_loop
        jal   custom_board
pg_loop:
        jal   print_board
        jal   print_recent_history      # hien lich su nuoc di gan nhat duoi ban co

        # Hien trang thai bo dem luat 40 nuoc neu dang bat va > 0
        lw    $t0, rule_40_move
        beqz  $t0, pg_chk_moves
        lw    $t1, no_progress_cnt
        beqz  $t1, pg_chk_moves
        la    $a0, str_40_status_a
        jal   print_str
        lw    $a0, no_progress_cnt
        jal   print_int
        la    $a0, str_40_status_b
        jal   print_str

pg_chk_moves:
        move  $a0, $s0
        jal   has_any_move
        bnez  $v0, pg_turn
        li    $t0, 3
        subu  $a0, $t0, $s0
        jal   print_player_name
        la    $a0, str_wins
        jal   print_str
        j     pg_end_show_hist
pg_turn:
        move  $a0, $s0
        jal   print_player_name
        la    $a0, str_turn
        jal   print_str
        move  $a0, $s0
        jal   play_turn
        move  $s1, $v0
        li    $t0, END_RESIGN
        bne   $s1, $t0, pg_chk_draw
        move  $a0, $s0
        jal   print_player_name
        la    $a0, str_resigns
        jal   print_str
        li    $t0, 3
        subu  $a0, $t0, $s0
        jal   print_player_name
        la    $a0, str_wins
        jal   print_str
        j     pg_end_show_hist
pg_chk_draw:
        li    $t0, END_DRAW
        bne   $s1, $t0, pg_chk_draw40
        la    $a0, str_draw_agreed
        jal   print_str
        j     pg_end_show_hist
pg_chk_draw40:
        li    $t0, END_DRAW_40
        bne   $s1, $t0, pg_next
        jal   print_board
        la    $a0, str_draw_40_msg
        jal   print_str
        j     pg_end_show_hist
pg_next:
        li    $t0, 3
        subu  $s0, $t0, $s0
        j     pg_loop

pg_end_show_hist:
        jal   print_full_history        # tu dong in toan bo bien ban tran dau khi ket thuc
        lw    $ra, 0($sp)
        lw    $s0, 4($sp)
        lw    $s1, 8($sp)
        addiu $sp, $sp, 12
        jr    $ra
