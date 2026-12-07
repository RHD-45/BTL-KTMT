#!/bin/bash
# Dung: ./run_demo.sh demo_chain.txt                (nap the co roi go tiep bang tay)
#       ./run_demo.sh demo_draw40_auto.txt auto      (tu chay het, khong can go gi)
# Doi ASM/JAR neu ten file khac:  ASM=mips1_1.asm JAR=Mars4_5.jar ./run_demo.sh demo_chain.txt
ASM=${ASM:-checkers.asm}
JAR=${JAR:-Mars4_5.jar}
f=$1
mode=$2
(
  sleep 1                                  # cho MARS khoi dong
  while IFS= read -r l; do
    sleep 0.2
    echo "$l" >&2                           # hien dong "vua go" len man hinh (gia lap phim go)
    echo "$l"                               # dua dong do vao chuong trinh
  done < "$f"
  [ "$mode" = "auto" ] || cat               # het file -> nhan phim that cua ban
) | java -jar "$JAR" nc "$ASM"
