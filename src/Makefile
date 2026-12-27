AS = aarch64-linux-gnu-as
LD = aarch64-linux-gnu-ld
QEMU = qemu-aarch64

OUT_DIR = out
TARGET = $(OUT_DIR)/editor_bmp
SRCS = main.s utils.s data.s bmp.s filters.s stego.s
OBJS = $(patsubst %.s,$(OUT_DIR)/%.o,$(SRCS))

ASFLAGS = -g

.PHONY: all clean run

all: $(TARGET)

$(TARGET): $(OBJS)
	$(LD) -o $@ $^

$(OUT_DIR)/%.o: %.s | $(OUT_DIR)
	$(AS) $(ASFLAGS) -o $@ $<

$(OUT_DIR):
	mkdir -p $(OUT_DIR)

run: $(TARGET)
	$(QEMU) ./$(TARGET)

clean:
	rm -rf $(OUT_DIR)