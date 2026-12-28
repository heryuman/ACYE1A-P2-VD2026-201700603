#include <stdio.h>

extern void _mainp2(void);


int main(){
    printf("Ejecutando P2ARQ1-DESDE C\n");
    _mainp2();
}

// aarch64-linux-gnu-gcc -static -o editor main.c out/*.o

// /mnt/dsk_skynet/USAC/ARQUI1/LAB-VACASD2026/ACYE1A-P2-VD2026-201700603/src/        -- salida del editor
// /mnt/dsk_skynet/USAC/ARQUI1/LAB-VACASD2026/ACYE1A-P2-VD2026-201700603/img/         --- entradas 