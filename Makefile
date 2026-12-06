TARGET_NAME := belette
TARGET_BIN_DIR := ./build
SRC_DIR := ./src
ifeq ($(origin CXX),default)
	CXX := clang++
endif

ARCH ?= native
SOFTWARE_PEXT ?= 0
ANDROID_BUILD := 0

ifeq ($(ARCH),avx2)
	ARCH_FLAGS := -march=x86-64-v3
else ifeq ($(ARCH),avx512)
	ARCH_FLAGS := -march=x86-64-v4
else ifeq ($(ARCH),arm64)
	ARCH_FLAGS := -march=armv8-a
	SOFTWARE_PEXT := 1
else ifeq ($(ARCH),android-arm64)
	ARCH_FLAGS := -march=armv8-a
	SOFTWARE_PEXT := 1
	ANDROID_BUILD := 1
else
	ARCH_FLAGS := -march=$(ARCH)
endif

ifneq ($(and $(findstring clang,$(shell $(CXX) --version)),$(findstring LLD,$(shell $(CXX) -fuse-ld=lld -Wl,--version 2>&1))),)
	LD_FLAGS := -fuse-ld=lld
endif

EXE :=

TARGET_SUFFIX =
ifeq ($(OS), Windows_NT)
	TARGET_SUFFIX = .exe
endif

# Portable rm
ifeq ($(shell echo "x"),"x")
	RM := del /q
	FixPath = $(subst /,\\,$1)
else
	RM := rm -f
	FixPath = $1
endif

SRCS := $(wildcard $(SRC_DIR)/*.cpp)

# idea from Stormphrax
PGO_EXEC := profile-belette
PGO_GENERATE := -fprofile-instr-generate
PGO_DATA := belette.profdata
PGO_MERGE := llvm-profdata merge -output=$(PGO_DATA) *.profraw
PGO_USE := -fprofile-instr-use=$(PGO_DATA)

CPPFLAGS := -Wall -std=c++20 -fno-rtti $(ARCH_FLAGS) -D_CRT_SECURE_NO_WARNINGS
ifeq ($(SOFTWARE_PEXT),1)
	CPPFLAGS += -DBELETTE_FORCE_SOFTWARE_PEXT=1
endif
ifeq ($(TUNE),1)
	CPPFLAGS += -DTUNE
endif

RELEASE_OPT_FLAGS ?= -O3 -funroll-loops -finline -fomit-frame-pointer
LTO_FLAGS ?= -flto
STATIC_LINK_FLAGS ?= -static

CPPFLAGS_DEBUG := $(CPPFLAGS) -g -O0 -DDEBUG
CPPFLAGS_RELEASE := $(CPPFLAGS) $(RELEASE_OPT_FLAGS) $(LTO_FLAGS) -DNDEBUG

ifeq ($(ANDROID_BUILD),1)
	CPPFLAGS += -fPIE
	CPPFLAGS_DEBUG += -fPIE
	CPPFLAGS_RELEASE += -fPIE
	LDFLAGS := -Wall -std=c++20 -fno-rtti $(ARCH_FLAGS) $(LD_FLAGS) -fPIE -pie -pthread -Wl,-z,max-page-size=16384 -Wl,-z,common-page-size=16384 -static-libstdc++
else
	LDFLAGS := -Wall -std=c++20 -fno-rtti $(ARCH_FLAGS) $(LD_FLAGS) $(STATIC_LINK_FLAGS)
endif

LDFLAGS_DEBUG := $(LDFLAGS)
LDFLAGS_RELEASE := $(LDFLAGS) $(LTO_FLAGS)

OUT = $(if $(EXE),$(EXE),$(TARGET_BIN_DIR)/$(TARGET_EXEC)$(TARGET_SUFFIX))

.PHONY: all pgo debug release clean

all: release

pgo: $(SRCS)
# idea from Stormphrax
	$(eval TARGET_EXEC = $(TARGET_NAME)-pgo)
	$(CXX) $(CPPFLAGS_RELEASE) $(LDFLAGS_RELEASE) $(PGO_GENERATE) -o $(TARGET_BIN_DIR)/$(PGO_EXEC)$(TARGET_SUFFIX) $^
	$(call FixPath,$(TARGET_BIN_DIR)/$(PGO_EXEC)$(TARGET_SUFFIX)) bench
	-$(RM) $(call FixPath,$(TARGET_BIN_DIR)/$(PGO_EXEC)$(TARGET_SUFFIX))
	$(PGO_MERGE)
	$(CXX) $(CPPFLAGS_RELEASE) $(LDFLAGS_RELEASE) $(PGO_USE) -o $(OUT) $^
	-$(RM) *.profraw $(PGO_DATA)

release: $(SRCS)
	$(eval TARGET_EXEC = $(TARGET_NAME)-release)
	$(CXX) $(CPPFLAGS_RELEASE) $(LDFLAGS_RELEASE) -o $(OUT) $^

debug: $(SRCS)
	$(eval TARGET_EXEC = $(TARGET_NAME)-debug)
	$(CXX) $(CPPFLAGS_DEBUG) $(LDFLAGS_DEBUG) -o $(OUT) $^

clean:
	$(RM) $(call FixPath,$(TARGET_BIN_DIR)/$(TARGET_NAME)-release$(TARGET_SUFFIX))
	$(RM) $(call FixPath,$(TARGET_BIN_DIR)/$(TARGET_NAME)-debug$(TARGET_SUFFIX))
	$(RM) $(call FixPath,$(TARGET_BIN_DIR)/$(TARGET_NAME)-pgo$(TARGET_SUFFIX))
