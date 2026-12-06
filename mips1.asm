# =============================================================================
# checkers.asm - English checkers cho MARS MIPS
#
# Cach chay: mo file trong MARS -> Assemble (F3) -> Run (F5), nhap so vao o Run I/O.
# Luu y: MARS syscall 5 (read int) chi nhan SO. Tat ca cau hoi yes/no deu nhap 1 hoac 0.
#
# Tinh nang da tich hop:
#   - read_int doc chuoi (syscall 8) va tu chuyen thanh so -> nhap chu khong lam MARS bao loi
#   - Bang danh so o 01..32 (mac dinh BAT), bat/tat trong Settings
#   - Custom board: Reset ban co, Promote menu (single / all / unpromote all), Settings
#   - Advanced rulesets:
#       1. Enforce capturing (bat buoc an quan + tu in danh sach nuoc an bat buoc)
#       2. Maximum capture (bat buoc an chuoi nhieu quan nhat - de quy quay lui DFS)
#       3. 40-move draw rule (hoa sau 40 nuoc lien tiep khong an quan / khong tien tot)
#   - Lich su van dau thoi gian thuc (5 nuoc gan nhat duoi ban co + xem full trong Options)
#   - Undo last move (di lai nuoc vua danh, khoi phuc nguyen trang ban co & bo dem 40 nuoc)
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
        .eqv END_UNDO    4              # di lai nuoc vua danh
        .eqv MAX_HIST    256            # luu toi da 256 luot di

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
str_hint:         .asciiz "(Enter 0 as starting square for draw / resign / undo / history / settings)\n"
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

str_options:      .asciiz "--- OPTIONS ---\n1. Offer a draw\n2. Resign\n3. Undo last move\n4. View full move history\n5. Settings\n0. Back to the game\nChoose (0-5): "
str_offers_draw:  .asciiz " offers a draw.\n"
str_accept_black: .asciiz "Black, accept the draw? (1 = yes, 0 = no): "
str_accept_red:   .asciiz "Red, accept the draw? (1 = yes, 0 = no): "
str_declined:     .asciiz "Draw declined.\n"
str_confirm_resign: .asciiz "Are you sure you want to resign? (1 = yes, 0 = no): "
str_no_undo:      .asciiz "No moves to undo yet!\n"
str_confirm_undo: .asciiz "Undo the last move? (1 = yes, 0 = no): "
str_undid_move:   .asciiz "Undid move #"
str_invalid_0_5:  .asciiz "Invalid choice! Enter 0..5.\n"
str_invalid_0_3:  .asciiz "Invalid choice!\n"
str_invalid_0_2:  .asciiz "Invalid choice! Enter 0..2.\n"

        .align 2
show_ref_board:   .word 1               # 1 = hien bang so ke ben (mac dinh), 0 = chi hien ban co
show_history:     .word 1               # 1 = hien lich su gan nhat duoi ban co, 0 = tat
enforce_capture:  .word 0               # luat nang cao: 1 = bat buoc an quan, 0 = tat
max_capture:      .word 0               # luat nang cao: 1 = bat buoc an toi da, 0 = tat
rule_40_move:     .word 1               # luat nang cao: 1 = hoa sau 40 nuoc khong tien trien, 0 = tat
no_progress_cnt:  .word 0               # bo dem so nuoc Vua di khong an quan
hist_count:       .word 0               # so luot da luu trong van hien tai

inbuf:            .space 16             # bo dem doc 1 dong nhap (read_int)
# Bo nho lich su nuoc di: moi ban ghi 16 byte [0]=player, [1]=kind, [2]=len, [3..15]=sq[0..12]
hist_entries:     .space 4096           # 256 * 16 bytes
# Snapshot truoc moi nuoc di de ho tro Undo (32 byte ban co + 4 byte bo dem 40 nuoc)
undo_boards:      .space 8192           # 256 * 32 bytes
undo_40_cnt:      .space 1024           # 256 * 4 bytes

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
str_settings_e:   .asciiz "]\n0. Back\nChoose (0-2): "
str_on:           .asciiz "ON"
str_off:          .asciiz "OFF"

str_adv_a:        .asciiz "\n--- ADVANCED RULESETS ---\n1. Enforce capturing ["
str_adv_b:        .asciiz "]\n2. Maximum capture ["
str_adv_c:        .asciiz "]\n3. 40-move draw rule ["
str_adv_e:        .asciiz "]\n0. Back\nChoose (0-3): "
str_ec_desc:      .asciiz "\n--- ENFORCE CAPTURING ---\nWhen this rule is ON, a player who can capture an enemy piece must capture: normal moves are rejected.\n(Chain captures are always mandatory.)\nCurrent state: "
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
str_mand_cap_lbl: .asciiz "[Mandatory captures available]: "
str_mand_max_a:   .asciiz "[Mandatory captures (Max = "
str_mand_max_b:   .asciiz ")]: "
str_chain_avail:  .asciiz "[Available chain jumps]: "
str_arrow:        .asciiz " -> "
str_comma_sp:     .asciiz ", "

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
        beqz  $t3, ri_end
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

# int ask_yes_no(char* prompt): chi nhan 1 hoac 0, nhap khac thi hoi lai
ask_yes_no:
        addiu $sp, $sp, -8
        sw    $ra, 0($sp)
        sw    $s0, 4($sp)
        move  $s0, $a0
ayn_loop:
        move  $a0, $s0
        jal   print_str
        jal   read_int
        beqz  $v0, ayn_end
        li    $t0, 1
        beq   $v0, $t0, ayn_end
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

# int owner_of(int p): 0 (o trong), BLACK hoac RED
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

# void print_player_name(int player)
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

# copy_board_32(byte* dst, byte* src): sao chep trang thai 32 o ban co
copy_board_32:
        li    $t0, 0
cb32_loop:
        li    $t1, 32
        bge   $t0, $t1, cb32_done
        addu  $t2, $a1, $t0
        lb    $t3, 0($t2)
        addu  $t4, $a0, $t0
        sb    $t3, 0($t4)
        addiu $t0, $t0, 1
        j     cb32_loop
cb32_done:
        jr    $ra

# ---------- Chuyen doi o so <-> (hang, cot) ----------
# int sq_row(int sq) = (sq - 1) >> 2
sq_row:
        addiu $v0, $a0, -1
        srl   $v0, $v0, 2
        jr    $ra

# int sq_col(int sq): hang chan -> 2*i+1, hang le -> 2*i  (i = (sq-1)&3)
sq_col:
        addiu $t0, $a0, -1
        srl   $t1, $t0, 2
        andi  $t2, $t0, 3
        sll   $t2, $t2, 1
        andi  $t1, $t1, 1
        bnez  $t1, sqc_odd
        addiu $v0, $t2, 1
        jr    $ra
sqc_odd:
        move  $v0, $t2
        jr    $ra

# int rc_to_sq(int row, int col): so o 1..32, hoac 0 neu ngoai ban / o trang
rc_to_sq:
        bltz  $a0, rc_zero
        li    $t0, 7
        bgt   $a0, $t0, rc_zero
        bltz  $a1, rc_zero
        bgt   $a1, $t0, rc_zero
        addu  $t1, $a0, $a1
        andi  $t1, $t1, 1
        beqz  $t1, rc_zero
        sll   $v0, $a0, 2
        srl   $t2, $a1, 1
        addu  $v0, $v0, $t2
        addiu $v0, $v0, 1
        jr    $ra
rc_zero:
        li    $v0, 0
        jr    $ra

# ---------- Khoi tao va in ban co ----------
init_board:
        la    $t0, board
        li    $t1, 1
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
        sb    $t4, -1($t5)
        addiu $t1, $t1, 1
        j     ib_loop
ib_done:
        jr    $ra

clear_board:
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
        move  $s0, $a0
        move  $s1, $a1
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
        lb    $s3, -1($t1)
        beqz  $s3, vm_zero
        move  $a0, $s3
        jal   owner_of
        bne   $v0, $s2, vm_zero
        la    $t0, board
        addu  $t1, $t0, $s1
        lb    $t2, -1($t1)
        bnez  $t2, vm_zero

        move  $a0, $s1
        jal   sq_row
        move  $s4, $v0
        move  $a0, $s0
        jal   sq_row
        subu  $s4, $s4, $v0
        move  $a0, $s1
        jal   sq_col
        move  $s5, $v0
        move  $a0, $s0
        jal   sq_col
        subu  $s5, $s5, $v0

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

# ---------- Luat an quan toi da (Maximum Capture - De quy quay lui DFS) ----------
# int max_captures_from(int sq, int player): so quan an duoc nhieu nhat bat dau tu o sq
max_captures_from:
        addiu $sp, $sp, -24
        sw    $ra, 0($sp)
        sw    $s0, 4($sp)
        sw    $s1, 8($sp)
        sw    $s2, 12($sp)
        sw    $s3, 16($sp)
        sw    $s4, 20($sp)

        move  $s0, $a0                  # sq
        move  $s1, $a1                  # player
        li    $s2, 0                    # huong d = 0..3
        li    $s3, 0                    # best = 0

mcf_loop:
        li    $t0, 4
        bge   $s2, $t0, mcf_done
        move  $a0, $s0
        move  $a1, $s2
        li    $a2, 2
        jal   step_target
        move  $s4, $v0
        beqz  $s4, mcf_next
        move  $a0, $s0
        move  $a1, $s4
        move  $a2, $s1
        jal   validate_move
        li    $t0, 2
        bne   $v0, $t0, mcf_next

        move  $a0, $s0
        move  $a1, $s4
        move  $a2, $s1
        jal   eval_jump_captures        # mo phong nhay va goi de quy tiep
        ble   $v0, $s3, mcf_next
        move  $s3, $v0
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
        addiu $sp, $sp, 24
        jr    $ra

# int eval_jump_captures(int from, int to, int player): mo phong 1 buoc nhay + de quy DFS, sau do hoan tac ban co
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

        move  $s0, $a0                  # from
        move  $s1, $a1                  # to
        move  $s2, $a2                  # player

        move  $a0, $s0
        move  $a1, $s1
        jal   mid_square
        move  $s3, $v0                  # mid

        la    $t0, board
        addu  $t1, $t0, $s0
        lb    $s4, -1($t1)              # luu quan tai from
        addu  $t2, $t0, $s3
        lb    $s5, -1($t2)              # luu quan bi an tai mid
        sb    $zero, -1($t1)
        sb    $zero, -1($t2)

        # Kiem tra phong vua tam thoi neu cham hang cuoi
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
        addiu $s6, $v0, 1               # 1 + so quan an tiep tu o dich

        # Hoan tac trang thai ban co (backtrack)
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

# int max_captures_player(int player): tim so quan an toi da tren toan ban co cho player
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

# ---------- Hien thi goi y nuoc an bat buoc / an lien hoan ----------
# print_capture_hints(int only_sq, int player):
#   only_sq == 0 -> quet toan ban co (1..32) khi bat Enforce/Maximum capture
#   only_sq >  0 -> chi quet tai o only_sq khi dang an lien hoan (chaining)
print_capture_hints:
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

        move  $s0, $a0                  # only_sq
        move  $s1, $a1                  # player
        li    $s6, 0                    # req_max = 0
        li    $s7, 0                    # so cap da in

        bnez  $s0, pch_chain
pch_all:
        lw    $t0, max_capture
        bnez  $t0, pch_get_max
        lw    $t0, enforce_capture
        beqz  $t0, pch_end
        move  $a0, $s1
        jal   has_any_capture
        beqz  $v0, pch_end
        la    $a0, str_mand_cap_lbl
        jal   print_str
        li    $s2, 1
        li    $s3, 32
        j     pch_sq_loop

pch_get_max:
        move  $a0, $s1
        jal   max_captures_player
        move  $s6, $v0
        beqz  $s6, pch_end
        la    $a0, str_mand_max_a
        jal   print_str
        move  $a0, $s6
        jal   print_int
        la    $a0, str_mand_max_b
        jal   print_str
        li    $s2, 1
        li    $s3, 32
        j     pch_sq_loop

pch_chain:
        lw    $t0, max_capture
        beqz  $t0, pch_chain_hdr
        move  $a0, $s0
        move  $a1, $s1
        jal   max_captures_from
        move  $s6, $v0
pch_chain_hdr:
        la    $a0, str_chain_avail
        jal   print_str
        move  $s2, $s0
        move  $s3, $s0

pch_sq_loop:
        bgt   $s2, $s3, pch_finish
        la    $t0, board
        addu  $t0, $t0, $s2
        lb    $a0, -1($t0)
        jal   owner_of
        bne   $v0, $s1, pch_next_sq

        li    $s4, 0                    # huong d = 0..3
pch_d_loop:
        li    $t0, 4
        bge   $s4, $t0, pch_next_sq
        move  $a0, $s2
        move  $a1, $s4
        li    $a2, 2
        jal   step_target
        move  $s5, $v0
        beqz  $s5, pch_next_d

        move  $a0, $s2
        move  $a1, $s5
        move  $a2, $s1
        jal   validate_move
        li    $t0, 2
        bne   $v0, $t0, pch_next_d

        beqz  $s6, pch_print_pair
        move  $a0, $s2
        move  $a1, $s5
        move  $a2, $s1
        jal   eval_jump_captures
        blt   $v0, $s6, pch_next_d

pch_print_pair:
        beqz  $s7, pch_no_comma
        la    $a0, str_comma_sp
        jal   print_str
pch_no_comma:
        move  $a0, $s2
        jal   print_int
        la    $a0, str_arrow
        jal   print_str
        move  $a0, $s5
        jal   print_int
        addiu $s7, $s7, 1

pch_next_d:
        addiu $s4, $s4, 1
        j     pch_d_loop
pch_next_sq:
        addiu $s2, $s2, 1
        j     pch_sq_loop

pch_finish:
        beqz  $s7, pch_end
        li    $a0, 10
        li    $v0, 11
        syscall
pch_end:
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

# ---------- Quan ly lich su van dau, Undo & bo dem 40 nuoc ----------
on_match_start:
        sw    $zero, no_progress_cnt
        sw    $zero, hist_count
        jr    $ra

hist_start_move:
        lw    $t0, hist_count
        li    $t1, MAX_HIST
        bge   $t0, $t1, hsm_end
        sll   $t1, $t0, 4
        la    $t2, hist_entries
        addu  $t2, $t2, $t1
        sb    $a0, 0($t2)              # player
        sb    $a3, 1($t2)              # kind (1 = '-', 2 = 'x')
        li    $t3, 2
        sb    $t3, 2($t2)              # len = 2
        sb    $a1, 3($t2)              # sq[0] = from
        sb    $a2, 4($t2)              # sq[1] = to
hsm_end:
        jr    $ra

hist_append_chain:
        lw    $t0, hist_count
        li    $t1, MAX_HIST
        bge   $t0, $t1, hac_ex_end
        sll   $t1, $t0, 4
        la    $t2, hist_entries
        addu  $t2, $t2, $t1
        lb    $t3, 2($t2)
        li    $t4, 13
        bge   $t3, $t4, hac_ex_end
        addu  $t5, $t2, $t3
        sb    $a0, 3($t5)
        addiu $t3, $t3, 1
        sb    $t3, 2($t2)
hac_ex_end:
        jr    $ra

hist_commit:
        lw    $t0, hist_count
        li    $t1, MAX_HIST
        bge   $t0, $t1, hc_end
        addiu $t0, $t0, 1
        sw    $t0, hist_count
hc_end:
        jr    $ra

# undo_last_move(): khoi phuc ban co va bo dem 40 nuoc ve truoc luot di gan nhat
undo_last_move:
        addiu $sp, $sp, -8
        sw    $ra, 0($sp)
        sw    $s0, 4($sp)

        lw    $s0, hist_count
        addiu $s0, $s0, -1
        sw    $s0, hist_count

        # Khoi phuc trang thai 32 o ban co
        sll   $t0, $s0, 5
        la    $a0, board
        la    $a1, undo_boards
        addu  $a1, $a1, $t0
        jal   copy_board_32

        # Khoi phuc bo dem luat 40 nuoc
        sll   $t0, $s0, 2
        la    $t1, undo_40_cnt
        addu  $t1, $t1, $t0
        lw    $t2, 0($t1)
        sw    $t2, no_progress_cnt

        # In thong bao nuoc vua hoan tac
        la    $a0, str_undid_move
        jal   print_str
        move  $a0, $s0
        jal   print_history_entry

        lw    $ra, 0($sp)
        lw    $s0, 4($sp)
        addiu $sp, $sp, 8
        jr    $ra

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

        lb    $a0, 0($s1)
        jal   print_player_name
        la    $a0, str_hist_colon
        jal   print_str

        lb    $t1, 1($s1)
        li    $s4, 45                   # '-'
        li    $t2, 1
        beq   $t1, $t2, phe_sep_ok
        li    $s4, 120                  # 'x'
phe_sep_ok:
        lb    $s2, 2($s1)
        lb    $a0, 3($s1)
        jal   print_int

        li    $s3, 1
phe_sq_loop:
        bge   $s3, $s2, phe_done
        move  $a0, $s4
        li    $v0, 11
        syscall
        addu  $t0, $s1, $s3
        lb    $a0, 3($t0)
        jal   print_int
        addiu $s3, $s3, 1
        j     phe_sq_loop

phe_done:
        li    $a0, 10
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

check_max_capture_start:
        addiu $sp, $sp, -24
        sw    $ra, 0($sp)
        sw    $s0, 4($sp)
        sw    $s1, 8($sp)
        sw    $s2, 12($sp)
        sw    $s3, 16($sp)
        sw    $s4, 20($sp)

        move  $s0, $a0
        move  $s1, $a1
        move  $s2, $a2
        move  $s3, $a3

        lw    $t0, max_capture
        beqz  $t0, cmcs_ok
        move  $a0, $s0
        jal   max_captures_player
        move  $s4, $v0
        beqz  $s4, cmcs_ok

        li    $t0, 2
        bne   $s3, $t0, cmcs_fail
        move  $a0, $s1
        move  $a1, $s2
        move  $a2, $s0
        jal   eval_jump_captures
        bge   $v0, $s4, cmcs_ok

cmcs_fail:
        la    $a0, str_must_max_a
        jal   print_str
        move  $a0, $s4
        jal   print_int
        la    $a0, str_must_max_b
        jal   print_str
        li    $a0, 0
        move  $a1, $s0
        jal   print_capture_hints
        li    $v0, 0
        j     cmcs_end
cmcs_ok:
        li    $v0, 1
cmcs_end:
        lw    $ra, 0($sp)
        lw    $s0, 4($sp)
        lw    $s1, 8($sp)
        lw    $s2, 12($sp)
        lw    $s3, 16($sp)
        lw    $s4, 20($sp)
        addiu $sp, $sp, 24
        jr    $ra

check_max_capture_chain:
        addiu $sp, $sp, -20
        sw    $ra, 0($sp)
        sw    $s0, 4($sp)
        sw    $s1, 8($sp)
        sw    $s2, 12($sp)
        sw    $s3, 16($sp)

        move  $s0, $a0
        move  $s1, $a1
        move  $s2, $a2

        lw    $t0, max_capture
        beqz  $t0, cmcc_ok
        move  $a0, $s0
        move  $a1, $s2
        jal   max_captures_from
        move  $s3, $v0

        move  $a0, $s0
        move  $a1, $s1
        move  $a2, $s2
        jal   eval_jump_captures
        bge   $v0, $s3, cmcc_ok

        la    $a0, str_must_max_ch
        jal   print_str
        move  $a0, $s0
        move  $a1, $s2
        jal   print_capture_hints
        li    $v0, 0
        j     cmcc_end
cmcc_ok:
        li    $v0, 1
cmcc_end:
        lw    $ra, 0($sp)
        lw    $s0, 4($sp)
        lw    $s1, 8($sp)
        lw    $s2, 12($sp)
        lw    $s3, 16($sp)
        addiu $sp, $sp, 20
        jr    $ra

on_move_start:
        addiu $sp, $sp, -20
        sw    $ra, 0($sp)
        sw    $s0, 4($sp)
        sw    $s1, 8($sp)
        sw    $s2, 12($sp)
        sw    $s3, 16($sp)

        move  $s0, $a0
        move  $s1, $a1
        move  $s2, $a2
        move  $s3, $a3

        # Luu snapshot ban co & bo dem 40 nuoc truoc khi thuc hien nuoc di (de phuc vu Undo)
        lw    $t0, hist_count
        li    $t1, MAX_HIST
        bge   $t0, $t1, oms_40
        sll   $t2, $t0, 2
        la    $t3, undo_40_cnt
        addu  $t3, $t3, $t2
        lw    $t4, no_progress_cnt
        sw    $t4, 0($t3)

        sll   $t2, $t0, 5
        la    $a0, undo_boards
        addu  $a0, $a0, $t2
        la    $a1, board
        jal   copy_board_32

oms_40:
        li    $t0, 2
        beq   $s3, $t0, oms_reset40
        la    $t0, board
        addu  $t0, $t0, $s1
        lb    $t1, -1($t0)
        li    $t2, B_PAWN
        beq   $t1, $t2, oms_reset40
        li    $t2, R_PAWN
        beq   $t1, $t2, oms_reset40
        lw    $t3, no_progress_cnt
        addiu $t3, $t3, 1
        sw    $t3, no_progress_cnt
        j     oms_hist
oms_reset40:
        sw    $zero, no_progress_cnt
oms_hist:
        move  $a0, $s0
        move  $a1, $s1
        move  $a2, $s2
        move  $a3, $s3
        jal   hist_start_move

        lw    $ra, 0($sp)
        lw    $s0, 4($sp)
        lw    $s1, 8($sp)
        lw    $s2, 12($sp)
        lw    $s3, 16($sp)
        addiu $sp, $sp, 20
        jr    $ra

on_turn_done:
        addiu $sp, $sp, -4
        sw    $ra, 0($sp)

        jal   hist_commit
        jal   print_last_move_banner

        lw    $t0, rule_40_move
        beqz  $t0, otd_none
        lw    $t1, no_progress_cnt
        li    $t2, 40
        bge   $t1, $t2, otd_draw40
otd_none:
        li    $v0, END_NONE
        j     otd_end
otd_draw40:
        li    $v0, END_DRAW_40
otd_end:
        lw    $ra, 0($sp)
        addiu $sp, $sp, 4
        jr    $ra

print_turn_status:
        addiu $sp, $sp, -8
        sw    $ra, 0($sp)
        sw    $s0, 4($sp)
        move  $s0, $a0

        jal   print_recent_history
        lw    $t0, rule_40_move
        beqz  $t0, pts_mand
        lw    $t1, no_progress_cnt
        beqz  $t1, pts_mand
        la    $a0, str_40_status_a
        jal   print_str
        lw    $a0, no_progress_cnt
        jal   print_int
        la    $a0, str_40_status_b
        jal   print_str
pts_mand:
        li    $a0, 0
        move  $a1, $s0
        jal   print_capture_hints

        lw    $ra, 0($sp)
        lw    $s0, 4($sp)
        addiu $sp, $sp, 8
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
        la    $a0, str_settings_e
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
        la    $a0, str_adv_e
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

# ---------- Menu hoa / chiu thua / undo / lich su / cai dat ----------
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
        lw    $t0, hist_count
        bnez  $t0, tm_undo_ask
        la    $a0, str_no_undo
        jal   print_str
        j     tm_none
tm_undo_ask:
        la    $a0, str_confirm_undo
        jal   ask_yes_no
        beqz  $v0, tm_none
        jal   undo_last_move
        li    $v0, END_UNDO
        j     tm_end
tm_not3:
        li    $t0, 4
        bne   $s1, $t0, tm_not4
        jal   print_full_history
        j     tm_none
tm_not4:
        li    $t0, 5
        bne   $s1, $t0, tm_not5
        jal   settings_menu
        j     tm_none
tm_not5:
        beqz  $s1, tm_none
        la    $a0, str_invalid_0_5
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
play_turn:
        addiu $sp, $sp, -24
        sw    $ra, 0($sp)
        sw    $s0, 4($sp)
        sw    $s1, 8($sp)
        sw    $s2, 12($sp)
        sw    $s3, 16($sp)
        sw    $s4, 20($sp)
        move  $s0, $a0
        j     pt_hint

pt_after_menu:
        jal   print_board
        move  $a0, $s0
        jal   print_turn_status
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
        move  $s1, $v0
        bnez  $s1, pt_chk_from
        move  $a0, $s0
        jal   turn_menu
        bnez  $v0, pt_end               # END_RESIGN / END_DRAW / END_UNDO -> tra ve ngay
        j     pt_after_menu
pt_chk_from:
        li    $t0, 1
        blt   $s1, $t0, pt_bad_sq
        li    $t0, 32
        bgt   $s1, $t0, pt_bad_sq
        la    $a0, str_enter_land
        jal   print_str
        jal   read_int
        move  $s2, $v0
        li    $t0, 1
        blt   $s2, $t0, pt_bad_sq
        li    $t0, 32
        bgt   $s2, $t0, pt_bad_sq
        move  $a0, $s1
        move  $a1, $s2
        move  $a2, $s0
        jal   validate_move
        move  $s3, $v0
        bnez  $s3, pt_chk_capture
        la    $a0, str_invalid_move
        jal   print_str
        j     pt_input
pt_bad_sq:
        la    $a0, str_invalid_sq
        jal   print_str
        j     pt_input
pt_chk_capture:
        move  $a0, $s0
        move  $a1, $s1
        move  $a2, $s2
        move  $a3, $s3
        jal   check_max_capture_start
        beqz  $v0, pt_input
        li    $t0, 1
        bne   $s3, $t0, pt_valid
        lw    $t0, enforce_capture
        beqz  $t0, pt_valid
        move  $a0, $s0
        jal   has_any_capture
        beqz  $v0, pt_valid
        la    $a0, str_must_capture
        jal   print_str
        li    $a0, 0
        move  $a1, $s0
        jal   print_capture_hints
        j     pt_input
pt_valid:
        move  $a0, $s0
        move  $a1, $s1
        move  $a2, $s2
        move  $a3, $s3
        jal   on_move_start
        move  $a0, $s1
        move  $a1, $s2
        move  $a2, $s3
        jal   apply_move
        move  $s4, $s2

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
        move  $a0, $s4
        move  $a1, $s0
        jal   print_capture_hints
pt_chain_in:
        la    $a0, str_enter_land
        jal   print_str
        jal   read_int
        move  $s2, $v0
        move  $a0, $s4
        move  $a1, $s2
        move  $a2, $s0
        jal   validate_move
        li    $t0, 2
        beq   $v0, $t0, pt_chain_ok
        la    $a0, str_invalid_move
        jal   print_str
        j     pt_chain_in
pt_chain_ok:
        move  $a0, $s4
        move  $a1, $s2
        move  $a2, $s0
        jal   check_max_capture_chain
        beqz  $v0, pt_chain_in
        move  $a0, $s2
        jal   hist_append_chain
        move  $a0, $s4
        move  $a1, $s2
        li    $a2, 2
        jal   apply_move
        move  $s4, $s2
        j     pt_chain
pt_done:
        jal   on_turn_done
pt_end:
        lw    $ra, 0($sp)
        lw    $s0, 4($sp)
        lw    $s1, 8($sp)
        lw    $s2, 12($sp)
        lw    $s3, 16($sp)
        lw    $s4, 20($sp)
        addiu $sp, $sp, 24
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
        beqz  $v0, pg_start_match
        jal   custom_board
pg_start_match:
        jal   on_match_start
pg_loop:
        jal   print_board
        move  $a0, $s0
        jal   print_turn_status
        move  $a0, $s0
        jal   has_any_move
        bnez  $v0, pg_turn
        li    $t0, 3
        subu  $a0, $t0, $s0
        jal   print_player_name
        la    $a0, str_wins
        jal   print_str
        j     pg_end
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
        j     pg_end
pg_chk_draw:
        li    $t0, END_DRAW
        bne   $s1, $t0, pg_chk_draw40
        la    $a0, str_draw_agreed
        jal   print_str
        j     pg_end
pg_chk_draw40:
        li    $t0, END_DRAW_40
        bne   $s1, $t0, pg_chk_undo
        jal   print_board
        la    $a0, str_draw_40_msg
        jal   print_str
        j     pg_end
pg_chk_undo:
        li    $t0, END_UNDO
        bne   $s1, $t0, pg_next
        li    $t0, 3
        subu  $s0, $t0, $s0             # tra lai luot cho nguoi vua di nuoc do
        j     pg_loop
pg_next:
        li    $t0, 3
        subu  $s0, $t0, $s0
        j     pg_loop
pg_end:
        lw    $ra, 0($sp)
        lw    $s0, 4($sp)
        lw    $s1, 8($sp)
        addiu $sp, $sp, 12
        jr    $ra
