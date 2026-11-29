// checkers.cpp - English checkers, viet theo phong cach de dich sang MIPS
// Quy tac phong cach: chi dung int/char, mang 1 chieu, if/while/for, ham toi da 4 tham so,
// khong dung vector/string/struct/de quy. Chuoi in ra chi dung ASCII (MARS khong hien thi dau).
#include <cstdio>

// ---------- Hang so ----------
#define EMPTY  0
#define B_PAWN 1   // 'b'
#define R_PAWN 2   // 'r'
#define B_KING 3   // 'B'
#define R_KING 4   // 'R'

#define BLACK 1
#define RED   2

// Ket qua cua mot luot choi
#define END_NONE   0   // van chua ket thuc
#define END_RESIGN 1   // nguoi dang di chiu thua
#define END_DRAW   2   // hai ben dong y hoa

// ---------- Du lieu toan cuc ----------
char board[32];                      // board[sq-1] = quan o o so sq (sq = 1..32)
const char PIECE_CHAR[] = "0brBR";   // PIECE_CHAR[gia tri quan] = ky tu in ra

// ---------- Ham tien ich ----------
int abs_val(int x) {
    if (x < 0) return -x;
    return x;
}

// Tra ve chu so huu quan: 0 (o trong), BLACK hoac RED
int owner_of(int p) {
    if (p == EMPTY) return 0;
    if (p == B_PAWN || p == B_KING) return BLACK;
    return RED;
}

void print_player_name(int player) {
    if (player == BLACK) printf("Black");
    else printf("Red");
}

// Doc 1 so nguyen. Nhap chu -> bo ca dong va tra ve -1 (chi can cho ban C++,
// ban MIPS chi la syscall 5)
int read_int() {
    int x = 0;
    if (scanf("%d", &x) != 1) {
        int c = getchar();
        while (c != '\n' && c != EOF) c = getchar();
        return -1;
    }
    return x;
}

// Hoi co/khong: 1 = co, con lai = khong
int ask_yes_no() {
    return read_int() == 1;
}

// ---------- Chuyen doi o so <-> (hang, cot) ----------
int sq_row(int sq) {
    return (sq - 1) / 4;
}

int sq_col(int sq) {
    int idx = sq - 1;
    int row = idx / 4;
    int i = idx % 4;
    if (row % 2 == 0) return 2 * i + 1;   // hang chan (0,2,4,6): o toi nam o cot le
    return 2 * i;                         // hang le: o toi nam o cot chan
}

// Tra ve so o (1..32), hoac 0 neu ra ngoai ban co / la o trang
int rc_to_sq(int row, int col) {
    if (row < 0 || row > 7 || col < 0 || col > 7) return 0;
    if ((row + col) % 2 == 0) return 0;
    return row * 4 + col / 2 + 1;
}

// ---------- Khoi tao va in ban co ----------
void init_board() {
    for (int sq = 1; sq <= 32; sq++) {
        if (sq <= 12) board[sq - 1] = R_PAWN;
        else if (sq <= 20) board[sq - 1] = EMPTY;
        else board[sq - 1] = B_PAWN;
    }
}

void clear_board() {
    for (int i = 0; i < 32; i++) {
        board[i] = EMPTY;
    }
}

void print_board() {
    for (int row = 0; row < 8; row++) {
        for (int col = 0; col < 8; col++) {
            int sq = rc_to_sq(row, col);
            if (sq == 0) putchar('_');
            else putchar(PIECE_CHAR[(int)board[sq - 1]]);
            if (col < 7) putchar(' ');
        }
        putchar('\n');
    }
}

// ---------- Kiem tra nuoc di ----------
// Tra ve: 0 = khong hop le, 1 = di thuong, 2 = nhay bat quan
int validate_move(int from, int to, int player) {
    if (from < 1 || from > 32 || to < 1 || to > 32) return 0;

    int p = board[from - 1];
    if (p == EMPTY) return 0;                  // o xuat phat khong co quan
    if (owner_of(p) != player) return 0;       // khong phai quan cua minh
    if (board[to - 1] != EMPTY) return 0;      // o dich phai trong

    int dr = sq_row(to) - sq_row(from);
    int dc = sq_col(to) - sq_col(from);

    if (p == B_PAWN && dr >= 0) return 0;      // pawn den chi di len (hang giam)
    if (p == R_PAWN && dr <= 0) return 0;      // pawn do chi di xuong (hang tang)

    int adr = abs_val(dr);
    int adc = abs_val(dc);

    if (adr == 1 && adc == 1) return 1;        // buoc thuong 1 o cheo

    if (adr == 2 && adc == 2) {                // nhay 2 o cheo
        int mid = rc_to_sq((sq_row(from) + sq_row(to)) / 2,
                           (sq_col(from) + sq_col(to)) / 2);
        int mp = board[mid - 1];
        if (mp != EMPTY && owner_of(mp) != player) return 2;
    }
    return 0;
}

// Quan o o sq co the nhay bat it nhat 1 quan khong?
int can_capture_from(int sq, int player) {
    for (int d = 0; d < 4; d++) {
        int dr = 2;
        int dc = 2;
        if (d < 2) dr = -2;
        if (d % 2 == 0) dc = -2;
        int to = rc_to_sq(sq_row(sq) + dr, sq_col(sq) + dc);
        if (to != 0 && validate_move(sq, to, player) == 2) return 1;
    }
    return 0;
}

// Quan o o sq co nuoc di nao (thuong hoac bat) khong?
int can_move_from(int sq, int player) {
    for (int d = 0; d < 4; d++) {
        for (int s = 1; s <= 2; s++) {
            int dr = s;
            int dc = s;
            if (d < 2) dr = -s;
            if (d % 2 == 0) dc = -s;
            int to = rc_to_sq(sq_row(sq) + dr, sq_col(sq) + dc);
            if (to != 0 && validate_move(sq, to, player) != 0) return 1;
        }
    }
    return 0;
}

// Nguoi choi 'player' con nuoc di nao khong? (het quan hoac bi chan deu tra ve 0)
int has_any_move(int player) {
    for (int sq = 1; sq <= 32; sq++) {
        if (owner_of(board[sq - 1]) == player && can_move_from(sq, player)) return 1;
    }
    return 0;
}

// Ben 'player' con it nhat 1 quan tren ban khong?
int has_piece(int player) {
    for (int sq = 1; sq <= 32; sq++) {
        if (owner_of(board[sq - 1]) == player) return 1;
    }
    return 0;
}

// ---------- Thuc hien nuoc di ----------
// Gia su nuoc di da hop le (kind lay tu validate_move)
void apply_move(int from, int to, int kind) {
    int p = board[from - 1];
    if (kind == 2) {
        int mid = rc_to_sq((sq_row(from) + sq_row(to)) / 2,
                           (sq_col(from) + sq_col(to)) / 2);
        board[mid - 1] = EMPTY;                // bo quan bi bat
    }
    board[from - 1] = EMPTY;
    board[to - 1] = p;

    // phong vua khi toi hang cuoi
    if (p == B_PAWN && sq_row(to) == 0) board[to - 1] = B_KING;
    if (p == R_PAWN && sq_row(to) == 7) board[to - 1] = R_KING;
}

// ---------- Tuy chinh ban co truoc tran ----------
// Dat quan mau 'color' vao o sq. Neu o do da co quan cung mau thi xoa quan.
// Dat vao hang cuoi cua minh thi tu dong thanh vua.
void place_piece(int sq, int color) {
    int idx = sq - 1;
    if (owner_of(board[idx]) == color) {
        board[idx] = EMPTY;
        printf("Removed the piece at square %d.\n", sq);
        return;
    }
    int row = sq_row(sq);
    if (color == RED) {
        if (row == 7) board[idx] = R_KING;
        else board[idx] = R_PAWN;
    } else {
        if (row == 0) board[idx] = B_KING;
        else board[idx] = B_PAWN;
    }
    printf("Placed a piece at square %d.\n", sq);
}

// Phong vua cho quan o o sq (neu la pawn)
void promote_square(int sq) {
    int p = board[sq - 1];
    if (p == B_PAWN) board[sq - 1] = B_KING;
    else if (p == R_PAWN) board[sq - 1] = R_KING;
    else if (p == EMPTY) {
        printf("No piece at square %d.\n", sq);
        return;
    } else {
        printf("This piece is already a king.\n");
        return;
    }
    printf("Promoted the piece at square %d.\n", sq);
}

// mode: 1 = dat quan do, 2 = dat quan den, 3 = xoa o. Nhap 0 de quay lai.
void edit_squares(int mode) {
    while (1) {
        printf("Enter square (1..32), 0 = back: ");
        int sq = read_int();
        if (sq == 0) return;
        if (sq < 1 || sq > 32) {
            printf("Invalid square! Enter 1..32.\n");
            continue;
        }
        if (mode == 1) place_piece(sq, RED);
        else if (mode == 2) place_piece(sq, BLACK);
        else {
            board[sq - 1] = EMPTY;
            printf("Cleared square %d.\n", sq);
        }
        print_board();
    }
}

void edit_menu() {
    while (1) {
        printf("\n--- ADD / REMOVE PIECES ---\n");
        printf("1. Place red piece\n");
        printf("2. Place black piece\n");
        printf("3. Delete one square\n");
        printf("4. Clear the whole board\n");
        printf("0. Back\n");
        printf("Choose (0-4): ");
        int choice = read_int();

        if (choice == 0) return;
        if (choice >= 1 && choice <= 3) edit_squares(choice);
        else if (choice == 4) {
            printf("Clear the whole board? (1 = yes, 0 = no): ");
            if (ask_yes_no()) {
                clear_board();
                printf("Board cleared!\n");
                print_board();
            }
        } else printf("Invalid choice! Enter 0..4.\n");
    }
}

void custom_board() {
    while (1) {
        printf("\n--- CUSTOM BOARD MENU ---\n");
        printf("1. View the board\n");
        printf("2. Add / remove pieces\n");
        printf("3. Promote a piece to king\n");
        printf("4. Start the match\n");
        printf("Choose (1-4): ");
        int choice = read_int();

        if (choice == 1) print_board();
        else if (choice == 2) edit_menu();
        else if (choice == 3) {
            printf("Enter square (1..32) to promote: ");
            int sq = read_int();
            if (sq < 1 || sq > 32) printf("Invalid square! Enter 1..32.\n");
            else {
                promote_square(sq);
                print_board();
            }
        }
        else if (choice == 4) {
            if (has_piece(BLACK) && has_piece(RED)) return;
            printf("Each side needs at least one piece to start!\n");
        }
        else printf("Invalid choice! Enter 1..4.\n");
    }
}

// ---------- Menu hoa / chiu thua (nhap 0 o buoc chon o xuat phat) ----------
// Tra ve END_NONE (quay lai van co), END_RESIGN hoac END_DRAW
int turn_menu(int player) {
    printf("--- OPTIONS ---\n");
    printf("1. Offer a draw\n");
    printf("2. Resign\n");
    printf("0. Back to the game\n");
    printf("Choose (0-2): ");
    int choice = read_int();

    if (choice == 1) {
        print_player_name(player);
        printf(" offers a draw.\n");
        print_player_name(3 - player);
        printf(", accept the draw? (1 = yes, 0 = no): ");
        if (ask_yes_no()) return END_DRAW;     // doi thu dong y -> hoa
        printf("Draw declined.\n");
        return END_NONE;                       // bi tu choi -> tiep tuc di nuoc cua minh
    }
    if (choice == 2) {
        printf("Are you sure you want to resign? (1 = yes, 0 = no): ");
        if (ask_yes_no()) return END_RESIGN;
        return END_NONE;
    }
    if (choice != 0) printf("Invalid choice!\n");
    return END_NONE;
}

// ---------- Mot luot choi ----------
// Tra ve END_NONE neu luot di binh thuong, END_RESIGN / END_DRAW neu van ket thuc
int play_turn(int player) {
    int from = 0;
    int to = 0;
    int kind = 0;

    printf("(Enter 0 as starting square for draw / resign)\n");

    // Buoc 1: nhap o xuat phat + o dich cho toi khi hop le (0 = mo menu hoa/chiu thua)
    while (1) {
        printf("Enter starting square: ");
        from = read_int();
        if (from == 0) {
            int r = turn_menu(player);
            if (r != END_NONE) return r;
            continue;
        }
        printf("Enter landing square: ");
        to = read_int();
        kind = validate_move(from, to, player);
        if (kind != 0) break;
        printf("Not a valid move! Try again.\n");
    }
    apply_move(from, to, kind);

    // Buoc 2: neu la bat quan thi xu ly chain capture
    int cur = to;
    while (kind == 2) {
        printf("Captured ");
        print_player_name(3 - player);
        printf("'s piece.\n");
        if (can_capture_from(cur, player) == 0) break;   // het duong nhay -> ket thuc luot

        print_board();
        printf("Chaining possible.\n");
        while (1) {
            printf("Enter landing square: ");
            to = read_int();
            if (validate_move(cur, to, player) == 2) break;   // phai la nhay tiep
            printf("Not a valid move! Try again.\n");
        }
        apply_move(cur, to, 2);
        cur = to;
    }

    return END_NONE;
}

// ---------- Mot van choi ----------
void play_game() {
    int player = BLACK;          // den di truoc
    int result = END_NONE;

    init_board();

    printf("Customize the board before playing? (1 = yes, 0 = no): ");
    if (ask_yes_no()) custom_board();

    while (1) {
        print_board();
        if (has_any_move(player) == 0) {         // het nuoc di -> doi thu thang
            print_player_name(3 - player);
            printf(" wins!\n");
            return;
        }
        print_player_name(player);
        printf("'s turn.\n");
        result = play_turn(player);

        if (result == END_RESIGN) {
            print_player_name(player);
            printf(" resigns. ");
            print_player_name(3 - player);
            printf(" wins!\n");
            return;
        }
        if (result == END_DRAW) {
            printf("Both players agreed. The game is a draw!\n");
            return;
        }
        player = 3 - player;     // doi luot: 1 <-> 2
    }
}

// ---------- Chuong trinh chinh ----------
int main() {
    while (1) {
        play_game();
        printf("Play again? (1 = yes, 0 = no): ");
        if (ask_yes_no() == 0) break;
    }
    printf("Goodbye!\n");
    return 0;
}