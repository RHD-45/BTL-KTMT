# =============================================================================
# checkers.asm - English checkers cho MARS MIPS (dich tu main_1.cpp)
#
# Cach chay: mo file trong MARS -> Assemble (F3) -> Run (F5), nhap so vao o Run I/O.
# Luu y: MARS syscall 5 (read int) chi nhan SO. Tat ca cau hoi yes/no deu nhap 1 hoac 0.
#
# Quy uoc thanh ghi (giong C++ -> MIPS thong thuong):
#   $a0-$a3 : tham so       $v0 : gia tri tra ve
#   $s0-$s5 : bien cuc bo cua ham (phai luu/khoi phuc neu ham goi ham khac)
#   $t0-$t5 : tam thoi, mat sau moi lenh "jal"
# Ham co goi ham khac (non-leaf) deu luu $ra + cac $s dung len stack.
#
# Tinh nang them o ban MIPS (chua co trong main.cpp):
#   - read_int doc chuoi (syscall 8) va tu chuyen thanh so -> nhap chu khong lam MARS bao loi
#   - ask_yes_no chi chap nhan 0 / 1, sai thi hoi lai
#   - Bang danh so o 01..32 (mac dinh BAT), bat/tat trong Settings
#   - Custom board: Reset ban co, Promote menu (single / all / unpromote all), Settings
#   - Advanced rulesets: Enforce capturing (bat buoc an quan), bat/tat ON/OFF
#
# Khac C++ (chi de gon, hanh vi giu nguyen):
#   - mid_square(from,to): C++ viet cong thuc o giua 2 lan (validate_move, apply_move),
#     o day tach thanh 1 ham.
#   - step_target(sq,d,s): C++ lap lai cach tinh (dr,dc) o can_capture_from va
#     can_move_from, o day tach thanh 1 ham dung chung.
# =============================================================================

        .eqv EMPTY      0
        .eqv B_PAWN     1               # 'b'
        .eqv R_PAWN     2               # 'r'
        .eqv B_KING     3               # 'B'
        .eqv R_KING     4               # 'R'
        .eqv BLACK      1
        .eqv RED        2
        .eqv END_NONE   0               # van chua ket thuc
        .eqv END_RESIGN 1               # nguoi dang di chiu thua
        .eqv END_DRAW   2               # hai ben dong y hoa

        .data
board:      .space 32                   # board[sq-1] = quan o o so sq (sq = 1..32)
piece_char: .asciiz "0brBR"             # piece_char[gia tri quan] = ky tu in ra

str_black:        .asciiz "Black"
str_red:          .asciiz "Red"
str_wins:         .asciiz " wins!\n"
str_turn:         .asciiz "'s turn.\n"
str_resigns:      .asciiz " resigns. "
str_draw_agreed:  .asciiz "Both players agreed. The game is a draw!\n"
str_customize:    .asciiz "Customize the board before playing? (1 = yes, 0 = no): "
str_play_again:   .asciiz "Play again? (1 = yes, 0 = no): "
str_goodbye:      .asciiz "Goodbye!\n"
str_hint:         .asciiz "(Enter 0 as starting square for draw / resign / settings)\n"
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

str_options:      .asciiz "--- OPTIONS ---\n1. Offer a draw\n2. Resign\n3. Settings\n0. Back to the game\nChoose (0-3): "
str_offers_draw:  .asciiz " offers a draw.\n"
str_accept_black: .asciiz "Black, accept the draw? (1 = yes, 0 = no): "
str_accept_red:   .asciiz "Red, accept the draw? (1 = yes, 0 = no): "
str_declined:     .asciiz "Draw declined.\n"
str_confirm_resign: .asciiz "Are you sure you want to resign? (1 = yes, 0 = no): "
str_invalid_0_3:  .asciiz "Invalid choice!\n"
show_ref_board:   .word 1               # 1 = hien bang so ke ben (mac dinh), 0 = chi hien ban co
enforce_capture:  .word 0               # luat nang cao: 1 = bat buoc an quan, 0 = tat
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
str_bracket_tail: .asciiz "]\n0. Back\nChoose (0-1): "
str_invalid_0_1:  .asciiz "Invalid choice! Enter 0 or 1.\n"
str_on:           .asciiz "ON"
str_off:          .asciiz "OFF"
str_adv_a:        .asciiz "\n--- ADVANCED RULESETS ---\n1. Enforce capturing ["
str_ec_desc:      .asciiz "\n--- ENFORCE CAPTURING ---\nWhen this rule is ON, a player who can capture an enemy piece must capture: normal moves are rejected.\n(Chain captures are always mandatory.)\nCurrent state: "
str_ask_turn_on:  .asciiz "Turn it ON? (1 = yes, 0 = no): "
str_ask_turn_off: .asciiz "Turn it OFF? (1 = yes, 0 = no): "
str_ec_now:       .asciiz "Enforce capturing is now "
str_must_capture: .asciiz "You must capture when a capture is available!\n"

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
# (co chu, dong trong, dau cach, qua 9 chu so). Khong dung syscall 5 vi nhap chu se lam MARS dung chuong trinh.
#   $t0 = con tro ky tu, $t1 = gia tri, $t2 = so chu so, $t3 = ky tu hien tai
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

# int ask_yes_no(char* prompt): in cau hoi ($a0), chi nhan 1 hoac 0, nhap khac thi hoi lai   $s0 = prompt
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
# int abs_val(int x)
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

# ---------- Chuyen doi o so <-> (hang, cot) ----------
# int sq_row(int sq) = (sq-1)/4
sq_row:
        addiu $v0, $a0, -1
        srl   $v0, $v0, 2
        jr    $ra

# int sq_col(int sq): hang chan -> 2*i+1, hang le -> 2*i  (i = (sq-1)%4)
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

# int rc_to_sq(int row, int col): so o 1..32, hoac 0 neu ngoai ban / o trang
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
# void init_board(): o 1..12 = R_PAWN, 13..20 = EMPTY, 21..32 = B_PAWN
init_board:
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

# void clear_board()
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

# void print_board()   $s0 = row, $s1 = col, $s2 = sq_num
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

        # --- Nua ben trai: ban co hien tai ---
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

        # --- Kiem tra co bat bang so doi chieu hay khong ---
pb_chk_ref:
        lw    $t0, show_ref_board
        beqz  $t0, pb_endrow            # neu == 0 thi xuong dong luon

        la    $a0, str_board_sep
        jal   print_str

        # --- Nua ben phai: bang danh so o 01..32 ---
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
# int mid_square(int from, int to) = rc_to_sq((rowF+rowT)/2, (colF+colT)/2)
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
        move  $s2, $v0                  # row(from)
        move  $a0, $s1
        jal   sq_row
        addu  $s2, $s2, $v0
        srl   $s2, $s2, 1               # (rowF+rowT)/2
        move  $a0, $s0
        jal   sq_col
        move  $s3, $v0                  # col(from)
        move  $a0, $s1
        jal   sq_col
        addu  $s3, $s3, $v0
        srl   $s3, $s3, 1               # (colF+colT)/2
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
# int validate_move(int from, int to, int player): 0 = sai, 1 = di thuong, 2 = nhay bat
#   $s0 = from, $s1 = to, $s2 = player, $s3 = p (quan), $s4 = dr -> adr, $s5 = dc -> adc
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
        blt   $s0, $t0, vm_zero         # from < 1
        li    $t0, 32
        bgt   $s0, $t0, vm_zero         # from > 32
        li    $t0, 1
        blt   $s1, $t0, vm_zero         # to < 1
        li    $t0, 32
        bgt   $s1, $t0, vm_zero         # to > 32

        la    $t0, board
        addu  $t1, $t0, $s0
        lb    $s3, -1($t1)              # p = board[from-1]
        beqz  $s3, vm_zero              # o xuat phat khong co quan
        move  $a0, $s3
        jal   owner_of
        bne   $v0, $s2, vm_zero         # khong phai quan cua minh
        la    $t0, board
        addu  $t1, $t0, $s1
        lb    $t2, -1($t1)              # board[to-1]
        bnez  $t2, vm_zero              # o dich phai trong

        move  $a0, $s1
        jal   sq_row
        move  $s4, $v0                  # row(to)
        move  $a0, $s0
        jal   sq_row
        subu  $s4, $s4, $v0             # dr = row(to) - row(from)
        move  $a0, $s1
        jal   sq_col
        move  $s5, $v0                  # col(to)
        move  $a0, $s0
        jal   sq_col
        subu  $s5, $s5, $v0             # dc = col(to) - col(from)

        li    $t0, B_PAWN
        bne   $s3, $t0, vm_not_bpawn
        bgez  $s4, vm_zero              # pawn den chi di len (hang giam): dr >= 0 -> sai
vm_not_bpawn:
        li    $t0, R_PAWN
        bne   $s3, $t0, vm_dir_ok
        blez  $s4, vm_zero              # pawn do chi di xuong (hang tang): dr <= 0 -> sai
vm_dir_ok:
        move  $a0, $s4
        jal   abs_val
        move  $s4, $v0                  # adr
        move  $a0, $s5
        jal   abs_val
        move  $s5, $v0                  # adc

        li    $t0, 1
        bne   $s4, $t0, vm_jump
        bne   $s5, $t0, vm_jump
        li    $v0, 1                    # buoc thuong 1 o cheo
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
        lb    $s3, -1($t1)              # mp = board[mid-1]
        beqz  $s3, vm_zero              # o giua trong -> khong bat duoc
        move  $a0, $s3
        jal   owner_of
        beq   $v0, $s2, vm_zero         # o giua la quan cua minh
        li    $v0, 2                    # nhay bat quan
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
# int step_target(int sq, int d, int s): d = 0..3, s = 1 (buoc) hoac 2 (nhay)
#   d<2 -> hang giam (dr=-s), nguoc lai dr=+s;  d chan -> cot giam (dc=-s), le -> dc=+s
#   Tra ve so o (1..32) hoac 0 neu ra ngoai ban co
step_target:
        addiu $sp, $sp, -20
        sw    $ra, 0($sp)
        sw    $s0, 4($sp)
        sw    $s1, 8($sp)
        sw    $s2, 12($sp)
        sw    $s3, 16($sp)
        move  $s3, $a0                  # sq
        move  $s0, $a1                  # d
        move  $s1, $a2                  # s
        move  $a0, $s3
        jal   sq_row
        move  $s2, $v0                  # row(sq)
        move  $a0, $s3
        jal   sq_col                    # $v0 = col(sq)
        move  $t0, $s1                  # dr = s
        move  $t1, $s1                  # dc = s
        li    $t2, 2
        bge   $s0, $t2, st_dr_ok
        subu  $t0, $zero, $s1           # d < 2 -> dr = -s
st_dr_ok:
        andi  $t2, $s0, 1
        bnez  $t2, st_dc_ok
        subu  $t1, $zero, $s1           # d chan -> dc = -s
st_dc_ok:
        addu  $a0, $s2, $t0             # row + dr
        addu  $a1, $v0, $t1             # col + dc
        jal   rc_to_sq
        lw    $ra, 0($sp)
        lw    $s0, 4($sp)
        lw    $s1, 8($sp)
        lw    $s2, 12($sp)
        lw    $s3, 16($sp)
        addiu $sp, $sp, 20
        jr    $ra

# int can_capture_from(int sq, int player): quan o sq co nhay bat duoc khong?
#   $s0 = sq, $s1 = player, $s2 = d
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
        beqz  $v0, ccf_next             # ra ngoai ban co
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

# int can_move_from(int sq, int player): quan o sq co nuoc di nao (thuong/bat) khong?
#   $s0 = sq, $s1 = player, $s2 = d, $s3 = s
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
        bnez  $v0, cmf_yes              # validate != 0 -> co nuoc di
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

# int has_any_move(int player): $s0 = player, $s1 = sq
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
        lb    $a0, -1($t0)              # board[sq-1]
        jal   owner_of
        bne   $v0, $s0, ham_next        # khong phai quan cua player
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

# int has_piece(int player): ben player con it nhat 1 quan tren ban khong?   $s0 = player, $s1 = sq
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
        lb    $a0, -1($t0)              # board[sq-1]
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

# int has_any_capture(int player): player co quan nao dang an duoc quan doi thu khong?   $s0 = player, $s1 = sq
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
        lb    $a0, -1($t0)              # board[sq-1]
        jal   owner_of
        bne   $v0, $s0, hac_next        # khong phai quan cua player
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

# ---------- Thuc hien nuoc di ----------
# void apply_move(int from, int to, int kind)   $s0 = from, $s1 = to, $s2 = kind, $s3 = p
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
        lb    $s3, -1($t0)              # p = board[from-1]
        li    $t0, 2
        bne   $s2, $t0, am_move
        move  $a0, $s0
        move  $a1, $s1
        jal   mid_square
        la    $t0, board
        addu  $t0, $t0, $v0
        sb    $zero, -1($t0)            # bo quan bi bat: board[mid-1] = EMPTY
am_move:
        la    $t0, board
        addu  $t1, $t0, $s0
        sb    $zero, -1($t1)            # board[from-1] = EMPTY
        addu  $t1, $t0, $s1
        sb    $s3, -1($t1)              # board[to-1] = p
        # phong vua khi toi hang cuoi
        li    $t2, B_PAWN
        bne   $s3, $t2, am_chk_red
        move  $a0, $s1
        jal   sq_row
        bnez  $v0, am_chk_red           # pawn den phong vua khi hang == 0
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
        bne   $v0, $t0, am_end          # pawn do phong vua khi hang == 7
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
# void place_piece(int sq, int color): dat quan; neu o do da co quan cung mau -> xoa.
#   Dat vao hang cuoi cua minh thi tu dong thanh vua.   $s0 = sq, $s1 = color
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
        sb    $zero, -1($t0)            # cung mau -> xoa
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
        move  $t0, $v0                  # row
        la    $t1, board
        addu  $t1, $t1, $s0
        li    $t2, RED
        bne   $s1, $t2, pp_black
        li    $t3, R_PAWN
        li    $t4, 7
        bne   $t0, $t4, pp_store
        li    $t3, R_KING               # quan do vao hang 7 -> vua
        j     pp_store
pp_black:
        li    $t3, B_PAWN
        bnez  $t0, pp_store
        li    $t3, B_KING               # quan den vao hang 0 -> vua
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

# void promote_square(int sq): phong vua cho pawn o o sq   $s0 = sq
promote_square:
        addiu $sp, $sp, -8
        sw    $ra, 0($sp)
        sw    $s0, 4($sp)
        move  $s0, $a0
        la    $t0, board
        addu  $t0, $t0, $s0
        lb    $t1, -1($t0)              # p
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

# void edit_squares(int mode): 1 = dat quan do, 2 = dat quan den, 3 = xoa o; nhap 0 de quay lai
#   $s0 = mode, $s1 = sq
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
        beqz  $s1, es_end               # 0 -> quay lai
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
        sb    $zero, -1($t0)            # xoa o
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

# void edit_menu()   $s0 = choice
edit_menu:
        addiu $sp, $sp, -8
        sw    $ra, 0($sp)
        sw    $s0, 4($sp)
        jal   print_board               # hien ban co (kem bang so) ngay khi vao menu
em_loop:
        la    $a0, str_edit_menu
        jal   print_str
        jal   read_int
        move  $s0, $v0
        beqz  $s0, em_end               # 0 -> quay lai
        li    $t0, 1
        blt   $s0, $t0, em_not123
        li    $t0, 3
        bgt   $s0, $t0, em_not123
        move  $a0, $s0
        jal   edit_squares              # 1..3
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

# void promote_squares(): phong vua lien tuc tung o, nhap 0 de quay lai   $s0 = sq
promote_squares:
        addiu $sp, $sp, -8
        sw    $ra, 0($sp)
        sw    $s0, 4($sp)
prs_loop:
        la    $a0, str_enter_promote
        jal   print_str
        jal   read_int
        move  $s0, $v0
        beqz  $s0, prs_end              # 0 -> quay lai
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

# void promote_all(): moi pawn tren ban thanh vua (B_PAWN 1 -> B_KING 3, R_PAWN 2 -> R_KING 4: deu +2)
promote_all:
        la    $t0, board
        li    $t1, 0                    # index = sq - 1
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

# int unpromote_all(): moi vua thanh pawn (-2). Vua dang o hang phong vua cua chinh no
# (den o o 1..4, do o o 29..32) duoc giu nguyen. Tra ve 1 neu co vua bi giu lai, nguoc lai 0
unpromote_all:
        la    $t0, board
        li    $t1, 0                    # index = sq - 1
        li    $v0, 0
ua_loop:
        li    $t2, 32
        bge   $t1, $t2, ua_done
        addu  $t3, $t0, $t1
        lb    $t4, 0($t3)
        li    $t5, B_KING
        bne   $t4, $t5, ua_red
        li    $t6, 4
        blt   $t1, $t6, ua_keep         # vua den o hang 0 -> giu
        j     ua_down
ua_red:
        li    $t5, R_KING
        bne   $t4, $t5, ua_next         # khong phai vua
        li    $t6, 28
        bge   $t1, $t6, ua_keep         # vua do o hang 7 -> giu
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

# void promote_menu()   $s0 = choice, $s1 = co vua bi giu lai
promote_menu:
        addiu $sp, $sp, -12
        sw    $ra, 0($sp)
        sw    $s0, 4($sp)
        sw    $s1, 8($sp)
        jal   print_board               # hien ban co (kem bang so) ngay khi vao menu
pm_loop:
        la    $a0, str_promote_menu
        jal   print_str
        jal   read_int
        move  $s0, $v0
        beqz  $s0, pm_end               # 0 -> quay lai
        li    $t0, 1
        bne   $s0, $t0, pm_not1
        jal   promote_squares
        j     pm_loop
pm_not1:
        li    $t0, 2
        bne   $s0, $t0, pm_not2
        la    $a0, str_promote_all_ask   # hoi xac nhan truoc khi doi ca ban co
        jal   ask_yes_no
        beqz  $v0, pm_loop              # 0 -> huy, khong doi gi
        jal   promote_all
        la    $a0, str_all_promoted
        jal   print_str
        jal   print_board
        j     pm_loop
pm_not2:
        li    $t0, 3
        bne   $s0, $t0, pm_invalid
        la    $a0, str_unpromote_all_ask # hoi xac nhan truoc khi doi ca ban co
        jal   ask_yes_no
        beqz  $v0, pm_loop              # 0 -> huy, khong doi gi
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

# void settings_menu(): 1 = bat/tat bang danh so, 0 = quay lai   $s0 = choice
settings_menu:
        addiu $sp, $sp, -8
        sw    $ra, 0($sp)
        sw    $s0, 4($sp)
se_loop:
        la    $a0, str_settings_a
        jal   print_str
        lw    $a0, show_ref_board
        jal   print_onoff
        la    $a0, str_bracket_tail
        jal   print_str
        jal   read_int
        move  $s0, $v0
        beqz  $s0, se_end               # 0 -> quay lai
        li    $t0, 1
        bne   $s0, $t0, se_invalid
        lw    $t1, show_ref_board
        xori  $t1, $t1, 1               # dao bit: 1 -> 0, 0 -> 1
        sw    $t1, show_ref_board
        jal   print_board               # cho nguoi choi thay ngay thay doi
        j     se_loop
se_invalid:
        la    $a0, str_invalid_0_1
        jal   print_str
        j     se_loop
se_end:
        lw    $ra, 0($sp)
        lw    $s0, 4($sp)
        addiu $sp, $sp, 8
        jr    $ra

# void rule_enforce_capture(): hien mo ta luat + trang thai, hoi bat/tat (cau hoi tuy trang thai hien tai)
rule_enforce_capture:
        addiu $sp, $sp, -4
        sw    $ra, 0($sp)
        la    $a0, str_ec_desc
        jal   print_str
        lw    $a0, enforce_capture
        jal   print_onoff
        la    $a0, str_dot_nl
        jal   print_str
        lw    $t0, enforce_capture
        la    $a0, str_ask_turn_on        # dang OFF -> hoi co muon BAT khong
        beqz  $t0, rec_ask
        la    $a0, str_ask_turn_off       # dang ON  -> hoi co muon TAT khong
rec_ask:
        jal   ask_yes_no
        beqz  $v0, rec_end              # tra loi 0 -> giu nguyen
        lw    $t0, enforce_capture
        xori  $t0, $t0, 1
        sw    $t0, enforce_capture
        la    $a0, str_ec_now
        jal   print_str
        lw    $a0, enforce_capture
        jal   print_onoff
        la    $a0, str_dot_nl
        jal   print_str
rec_end:
        lw    $ra, 0($sp)
        addiu $sp, $sp, 4
        jr    $ra

# void advanced_menu(): danh sach luat nang cao, moi luat co trang thai ON/OFF   $s0 = choice
advanced_menu:
        addiu $sp, $sp, -8
        sw    $ra, 0($sp)
        sw    $s0, 4($sp)
ad_loop:
        la    $a0, str_adv_a
        jal   print_str
        lw    $a0, enforce_capture
        jal   print_onoff
        la    $a0, str_bracket_tail
        jal   print_str
        jal   read_int
        move  $s0, $v0
        beqz  $s0, ad_end               # 0 -> quay lai
        li    $t0, 1
        bne   $s0, $t0, ad_invalid
        jal   rule_enforce_capture
        j     ad_loop
ad_invalid:
        la    $a0, str_invalid_0_1
        jal   print_str
        j     ad_loop
ad_end:
        lw    $ra, 0($sp)
        lw    $s0, 4($sp)
        addiu $sp, $sp, 8
        jr    $ra

# void custom_board()   $s0 = choice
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
        la    $a0, str_reset_confirm      # 4 -> dua ban co ve the co ban dau (co xac nhan)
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
        li    $a0, BLACK                # 7 -> bat dau tran, nhung moi ben phai co it nhat 1 quan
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

# ---------- Menu hoa / chiu thua (nhap 0 o buoc chon o xuat phat) ----------
# int turn_menu(int player): END_NONE / END_RESIGN / END_DRAW   $s0 = player, $s1 = choice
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
        subu  $t0, $t0, $s0             # 3 - player = doi thu
        la    $a0, str_accept_black     # cau hoi hoi doi thu (in ca ten, de ask_yes_no hoi lai van dung)
        li    $t1, BLACK
        beq   $t0, $t1, tm_ask_draw
        la    $a0, str_accept_red
tm_ask_draw:
        jal   ask_yes_no
        beqz  $v0, tm_declined
        li    $v0, END_DRAW             # doi thu dong y -> hoa
        j     tm_end
tm_declined:
        la    $a0, str_declined
        jal   print_str
        li    $v0, END_NONE             # bi tu choi -> tiep tuc di nuoc cua minh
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
        jal   settings_menu             # 3 -> Settings
        j     tm_none
tm_not3:
        beqz  $s1, tm_none              # 0 -> quay lai van co
        la    $a0, str_invalid_0_3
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
# int play_turn(int player): END_NONE neu luot binh thuong, END_RESIGN / END_DRAW neu van ket thuc
#   $s0 = player, $s1 = from, $s2 = to, $s3 = kind, $s4 = cur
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

        # Quay lai tu menu 0 (huy / hoa bi tu choi / Settings): ve lai ban co, luot choi va dong nhac
pt_after_menu:
        jal   print_board
        move  $a0, $s0
        jal   print_player_name
        la    $a0, str_turn
        jal   print_str
pt_hint:
        la    $a0, str_hint
        jal   print_str

        # Buoc 1: nhap o xuat phat + o dich cho toi khi hop le (0 = menu hoa/chiu thua/settings)
pt_input:
        la    $a0, str_enter_start
        jal   print_str
        jal   read_int
        move  $s1, $v0                  # from
        bnez  $s1, pt_chk_from
        move  $a0, $s0                  # from == 0 -> mo menu
        jal   turn_menu
        bnez  $v0, pt_end               # END_RESIGN / END_DRAW -> tra ve ngay (v0 giu ket qua)
        j     pt_after_menu
pt_chk_from:
        li    $t0, 1
        blt   $s1, $t0, pt_bad_sq       # -1 (nhap sai) hoac < 1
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
        bnez  $s3, pt_chk_capture
        la    $a0, str_invalid_move
        jal   print_str
        j     pt_input
pt_bad_sq:
        la    $a0, str_invalid_sq       # o nhap sai: bao ngay va hoi lai tu o xuat phat
        jal   print_str
        j     pt_input
pt_chk_capture:
        li    $t0, 1
        bne   $s3, $t0, pt_valid        # nuoc an quan -> luon hop le
        lw    $t0, enforce_capture
        beqz  $t0, pt_valid             # luat bat buoc an dang tat
        move  $a0, $s0
        jal   has_any_capture
        beqz  $v0, pt_valid             # khong co quan nao an duoc -> di thuong
        la    $a0, str_must_capture
        jal   print_str
        j     pt_input
pt_valid:
        move  $a0, $s1
        move  $a1, $s2
        move  $a2, $s3
        jal   apply_move
        move  $s4, $s2                  # cur = to

        # Buoc 2: neu la bat quan thi xu ly chain capture
pt_chain:
        li    $t0, 2
        bne   $s3, $t0, pt_done         # while (kind == 2)
        la    $a0, str_captured
        jal   print_str
        li    $t0, 3
        subu  $a0, $t0, $s0
        jal   print_player_name         # ten doi thu
        la    $a0, str_s_piece
        jal   print_str
        move  $a0, $s4
        move  $a1, $s0
        jal   can_capture_from
        beqz  $v0, pt_done              # het duong nhay -> ket thuc luot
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
        jal   validate_move             # to ngoai 1..32 (ke ca nhap sai) -> validate_move tra ve 0
        li    $t0, 2
        beq   $v0, $t0, pt_chain_ok     # phai la nhay tiep
        la    $a0, str_invalid_move
        jal   print_str
        j     pt_chain_in
pt_chain_ok:
        move  $a0, $s4
        move  $a1, $s2
        li    $a2, 2
        jal   apply_move
        move  $s4, $s2                  # cur = to
        j     pt_chain
pt_done:
        li    $v0, END_NONE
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
# void play_game()   $s0 = player, $s1 = result
play_game:
        addiu $sp, $sp, -12
        sw    $ra, 0($sp)
        sw    $s0, 4($sp)
        sw    $s1, 8($sp)
        li    $s0, BLACK                # den di truoc
        jal   init_board

        la    $a0, str_customize
        jal   ask_yes_no
        beqz  $v0, pg_loop
        jal   custom_board
pg_loop:
        jal   print_board
        move  $a0, $s0
        jal   has_any_move
        bnez  $v0, pg_turn
        li    $t0, 3                    # het nuoc di -> doi thu thang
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
        move  $s1, $v0                  # result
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
        bne   $s1, $t0, pg_next
        la    $a0, str_draw_agreed
        jal   print_str
        j     pg_end
pg_next:
        li    $t0, 3
        subu  $s0, $t0, $s0             # doi luot: 1 <-> 2
        j     pg_loop
pg_end:
        lw    $ra, 0($sp)
        lw    $s0, 4($sp)
        lw    $s1, 8($sp)
        addiu $sp, $sp, 12
        jr    $ra