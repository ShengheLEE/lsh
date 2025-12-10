# ==============================================================================
# 0. 設置環境變數和路徑 (Settings and Paths)
# ==============================================================================

# 假設 OP-TEE 的頂層目錄在 ~/optee
OPTEE_ROOT := $(HOME)/optee
OUT_DIR := $(OPTEE_ROOT)/out-br

# 引入 Buildroot 的環境變數設定
# 確保我們使用的是 OP-TEE 專案的交叉編譯工具鏈
# 您可能需要調整此路徑以指向您實際的 buildroot 設置
ifeq ($(wildcard $(OUT_DIR)/.config),)
$(error "Buildroot environment not found at $(OUT_DIR). Please check OPTEE_ROOT path.")
endif

# 獲取 Buildroot 設置的工具鏈前綴 (e.g., aarch64-linux-gnu-)
CROSS_COMPILE := $(shell sed -n 's/^BR2_TOOLCHAIN_EXTERNAL_PREFIX="\(.*\)"/\1/p' $(OUT_DIR)/.config)
# 獲取 Buildroot 的目標執行檔輸出目錄
TARGET_ROOTFS := $(OUT_DIR)/target/root
TA_LIB_DIR := $(TARGET_ROOTFS)/lib/optee_armtz
# TEE 核心頭文件和庫文件路徑
TA_DEV_KIT := $(OUT_DIR)/export-ta_arm64

# ==============================================================================
# 1. Host CA 編譯配置 (Client Application)
# ==============================================================================
CA_SRCS := $(wildcard host/*.c) $(wildcard host/src/*.c)
CA_OBJS := $(patsubst %.c, %.o, $(CA_SRCS))
CA_NAME := darknetp # 最終的 Host 執行檔名稱

# CA 編譯器和編譯選項
# Darknet 可能需要 C++ 編譯器來處理某些庫或頭文件，故使用 G++
CA_CC := $(CROSS_COMPILE)g++
CA_CFLAGS := -O2 -Wall -fPIC -D_GNU_SOURCE
CA_CFLAGS += -Ihost/include -I$(TA_DEV_KIT)/include
CA_LDFLAGS := -L$(TA_DEV_KIT)/lib -lteec -lpthread -lm

# ==============================================================================
# 2. TA 編譯配置 (Trusted Application)
# ==============================================================================
TA_SRCS := $(wildcard ta/*.c) $(wildcard ta/src/*.c)
TA_NAME := 44444444-4444-4444-4444-444444444444 # 替換為 DarkneTZ TA 的 UUID
TA_OUT_NAME := $(TA_NAME).ta

# TA 編譯器和編譯選項 (使用 TA DEV KIT 的環境變數)
TA_CC := $(CROSS_COMPILE)gcc
TA_CFLAGS := -Wall -Werror -DTA_UUID="$(TA_UUID_DARKNETZ)" # TA_UUID_DARKNETZ 應在 ta/Makefile 中定義

# ==============================================================================
# 3. 目標規則 (Targets)
# ==============================================================================

.PHONY: all clean install

all: $(CA_NAME) $(TA_OUT_NAME)

# --- CA 編譯規則 ---
$(CA_NAME): $(CA_OBJS)
	$(CA_CC) $(CA_OBJS) $(CA_LDFLAGS) -o $@

# 由於 DarkneTZ 包含多個源文件，這裡使用通配符編譯
host/%.o: host/%.c
	$(CA_CC) $(CA_CFLAGS) -c $< -o $@

host/src/%.o: host/src/%.c
	$(CA_CC) $(CA_CFLAGS) -c $< -o $@

# --- TA 編譯規則 (這裡簡化，通常 TA 會有自己的 Makefile) ---
# 為了獨立編譯，我們需要確保 ta/Makefile 被正確調用或內容整合。
# 這裡假設 TA 的編譯邏輯比較獨立，通常會使用 TA_DEV_KIT 的環境變數。
# 警告：這個簡化版可能不適用於所有 TA，實際應用中應檢查 ta/ 目錄的 Makefile。
$(TA_OUT_NAME):
	$(MAKE) -C ta

# --- 安裝規則 (參考 aes 專案) ---
install: all
	@echo "Installing $(CA_NAME) to $(TARGET_ROOTFS)..."
	mkdir -p $(TARGET_ROOTFS)/models/mnist # 創建模型目錄以防止錯誤
	cp $(CA_NAME) $(TARGET_ROOTFS)/
	@echo "Installing $(TA_OUT_NAME) to $(TA_LIB_DIR)..."
	mkdir -p $(TA_LIB_DIR)
	cp ta/$(TA_OUT_NAME) $(TA_LIB_DIR)/

clean:
	rm -f $(CA_NAME) $(CA_OBJS)
	rm -f ta/$(TA_OUT_NAME) ta/*.o
	rm -f host/*.o host/src/*.o
