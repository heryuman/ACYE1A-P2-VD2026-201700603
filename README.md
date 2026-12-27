# Editor de Imágenes BMP y Esteganografía en ARM64

**Curso:** Arquitectura de Computadores y Ensambladores 1  
**Universidad:** Universidad de San Carlos de Guatemala  
**Repositorio:** `ACYE1A-P2-VD2026-201700603`  
**Entorno de ejecución:** Linux AArch64 emulado con `qemu-aarch64` en Arch Linux

---

## 1. Arquitectura del Programa

El proyecto está implementado íntegramente en lenguaje ensamblador **ARM64 (AArch64)**, sin librerías estándar de C (`printf`, `malloc`, `fopen`, etc.) y sin instrucciones de punto flotante ni NEON/SIMD. Toda la interacción con el sistema operativo se realiza mediante llamadas al sistema (*syscalls*) de Linux y se respeta estrictamente la convención de llamadas **AAPCS64** (argumentos en `x0–x7`, retorno en `x0`, preservación de `x19–x28`, `x29` y `x30` en el *stack*).

### Organización Modular

| Archivo | Responsabilidad |
| :--- | :--- |
| `Makefile` | Automatiza el ensamblado (`aarch64-linux-gnu-as`), enlazado (`aarch64-linux-gnu-ld`) y ejecución en QEMU, colocando los binarios en `out/`. |
| `main.s` | Punto de entrada (`_start`), lectura/validación inicial de ruta absoluta y bucle del menú principal. |
| `data.s` | Declaración de cadenas, mensajes de error y búferes en `.bss` (`bmp_buffer` de 16 MB, `stego_msg_buf`, metadatos BMP). |
| `utils.s` | Rutinas reutilizables de E/S por *syscalls* (`strlen`, `print_str`, `read_line`, `print_int`). |
| `bmp.s` | Apertura (`openat`), lectura (`read`), cierre (`close`), validación de cabecera BMP, cálculo de `stride`/`padding` y escritura (`bmp_save_file`). |
| `filters.s` | Implementación de los filtros **Sepia**, **Escala de Grises** y **Negativo Fotográfico**, incluyendo la impresión paso a paso del primer píxel. |
| `stego.s` | Codificación (`hide_message`) y decodificación (`extract_message`) por esteganografía LSB respetando el *padding* por fila. |

---

## 2. Flujo General del Programa (Diagrama de Flujo)
![alt text](img/Diagrama-flujo.png)


---

## 3. Formato de la Cabecera BMP de 24 Bits

El programa lee y valida la cabecera BMP en formato **Little-Endian** (`ldrh` para 16 bits, `ldr wN` para 32 bits):

| Campo | Offset | Tamaño | Validación aplicada |
| :--- | :--- | :--- | :--- |
| Firma | `0x00` | 2 bytes | Debe ser `"BM"` (`0x4D42` en Little-Endian). |
| Offset de píxeles | `0x0A` | 4 bytes | Debe ser $\ge 54$ y menor que el tamaño total del archivo. |
| Ancho | `0x12` | 4 bytes | Debe ser $> 0$. |
| Alto | `0x16` | 4 bytes | Debe ser $\ne 0$ (si es negativo se usa su valor absoluto). |
| Bits por píxel | `0x1C` | 2 bytes | Debe ser exactamente `24`. |
| Compresión | `0x1E` | 4 bytes | Debe ser `0` (`BI_RGB`, sin compresión). |

### Cálculo de *Stride* y *Padding*

Cada fila de un BMP de 24 bits debe ocupar un múltiplo de 4 bytes:

$$\text{stride} = 4 \cdot \left\lfloor \frac{\text{ancho} \times 3 + 3}{4} \right\rfloor$$

$$\text{padding} = \text{stride} - (\text{ancho} \times 3)$$

En ARM64 se evita la división entera aplicando una máscara AND:

```armasm
mul w4, w1, w3      // ancho * 3
add w5, w4, #3      // (ancho * 3) + 3
and w5, w5, #-4     // stride (múltiplo de 4)
sub w6, w5, w4      // padding (0, 1, 2 o 3 bytes)
```

Los píxeles en la matriz se almacenan en orden **B, G, R**.

---

## 4. Rutinas Principales y Fórmulas de los Filtros

Para evitar punto flotante, los filtros lineales escalan los coeficientes por $1024 = 2^{10}$, suman $512$ para redondear al entero más cercano, dividen mediante corrimiento lógico a la derecha (`lsr #10`) y saturan al rango $[0, 255]$.

### 4.1 Filtro Sepia (`apply_sepia` en `filters.s`)

$$R' = \min\Big(255,\ (402 \cdot R + 787 \cdot G + 194 \cdot B + 512) \gg 10\Big)$$
$$G' = \min\Big(255,\ (357 \cdot R + 702 \cdot G + 172 \cdot B + 512) \gg 10\Big)$$
$$B' = \min\Big(255,\ (279 \cdot R + 547 \cdot G + 134 \cdot B + 512) \gg 10\Big)$$

Guarda el resultado en `salida_sepia.bmp` e imprime en consola el desglose completo del primer píxel.

### 4.2 Escala de Grises (`apply_grayscale` en `filters.s`)

$$Y = (306 \cdot R + 601 \cdot G + 117 \cdot B + 512) \gg 10$$

Se asigna $R' = G' = B' = Y$ y se guarda en `salida_grises.bmp`. Como $306 + 601 + 117 = 1024$, el valor nunca excede 255.

### 4.3 Negativo Fotográfico (`apply_negative` en `filters.s`)

Se invierte cada canal usando XOR con `0xFF` (complemento a uno):

$$R' = R \oplus \text{0xFF}, \quad G' = G \oplus \text{0xFF}, \quad B' = B \oplus \text{0xFF}$$

Se guarda en `salida_negativo.bmp`.

---

## 5. Esteganografía LSB (`stego.s`)

### 5.1 Ocultación (`hide_message`)
1. Lee el mensaje ASCII por teclado y reemplaza el salto de línea (`0x0A`) por el terminador nulo (`0x00`).
2. Verifica que haya espacio suficiente:
   $$(\text{longitud} + 1) \times 8 \le \text{ancho} \times \text{alto} \times 3$$
3. Para cada carácter (incluyendo el byte nulo `0x00` final), extrae cada bit del bit 0 al bit 7, limpia el LSB del siguiente byte de color (`AND 0xFE`) e inserta el bit (`OR bit`).
4. Salta los bytes de `padding` al completar cada fila (`ancho * 3` bytes útiles).
5. Guarda la imagen resultante en `salida_estego.bmp`.

### 5.2 Extracción (`extract_message`)
1. Recorre los bytes de color de la imagen exactamente igual que en `hide_message` (saltando `padding`).
2. Lee bloques de 8 bytes, aísla el bit 0 con `AND 0x01`, lo desplaza con `LSL` y lo une con `OR` para reconstruir el byte ASCII.
3. Si el byte reconstruido es `0x00`, detiene la lectura e imprime el mensaje.
4. Si tras **100 caracteres** no aparece el byte nulo, informa que no existe un mensaje válido.

---

## 6. Pruebas y Verificación (Entero vs. Punto Flotante)

### Comparación numérica para un píxel de referencia $(R=200, G=150, B=100)$

| Filtro / Canal | Fórmula Punto Flotante | Resultado Flotante (redondeado) | Fórmula Entera ARM64 ($\times 1024$) | Resultado Entero | Diferencia |
| :--- | :--- | :---: | :--- | :---: | :---: |
| Sepia $R'$ | $0.393(200)+0.769(150)+0.189(100)$ | $212.85 \approx 213$ | $(402\cdot 200+787\cdot 150+194\cdot 100+512)\gg 10$ | $213$ | $0$ |
| Sepia $G'$ | $0.349(200)+0.686(150)+0.168(100)$ | $189.50 \approx 190$ | $(357\cdot 200+702\cdot 150+172\cdot 100+512)\gg 10$ | $190$ | $0$ |
| Sepia $B'$ | $0.272(200)+0.534(150)+0.131(100)$ | $147.60 \approx 148$ | $(279\cdot 200+547\cdot 150+134\cdot 100+512)\gg 10$ | $148$ | $0$ |
| Grises $Y$ | $0.299(200)+0.587(150)+0.114(100)$ | $159.25 \approx 159$ | $(306\cdot 200+601\cdot 150+117\cdot 100+512)\gg 10$ | $159$ | $0$ |
| Negativo $(R',G',B')$ | $(255-200,\ 255-150,\ 255-100)$ | $(55,\ 105,\ 155)$ | $(200\oplus 255,\ 150\oplus 255,\ 100\oplus 255)$ | $(55,\ 105,\ 155)$ | $0$ |

### Casos de Prueba Verificados
1. **Ruta relativa rechazada:** Al ingresar `imagen.bmp`, el programa muestra error y vuelve a solicitar ruta absoluta.
2. **Archivo inexistente o inválido:** Se reporta error de apertura o cabecera (`BM`, `24 bpp`, compresión `0`).
3. **Filtros sobre BMP de 24 bits:** Generan `salida_sepia.bmp`, `salida_grises.bmp` y `salida_negativo.bmp` abribles en visores estándar, imprimiendo el cálculo paso a paso del primer píxel.
4. **Esteganografía LSB:** Se oculta un mensaje en `salida_estego.bmp` y se extrae de forma exacta hasta `\0`. Al intentar extraer de una imagen sin mensaje, se detiene correctamente a los 100 caracteres.

---

## 7. Compilación y Ejecución

```bash
# Instalar dependencias en Arch Linux
sudo pacman -S aarch64-linux-gnu-binutils qemu-user

# Compilar (binarios generados en out/)
make

# Ejecutar con QEMU
make run

# Limpiar artefactos compilados
make clean
```