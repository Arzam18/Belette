# Belette Android ARM64 NEON port — verification notes

## Backend design

- x86-64 with BMI2 continues to use `_pext_u64`.
- AArch64 uses a software PEXT equivalent for the current PEXT-indexed sliding
  attack tables. The attack table layout and move-generation interfaces are
  unchanged.
- AArch64 population counts use NEON `CNT` and `ADDV`.
- No NNUE evaluator exists in this source snapshot. Its classical tapered PeSTO
  evaluator does not expose an integer dot-product workload, so DotProd is not
  enabled or claimed.

## Checks completed in this environment

- Source inspection confirmed that the only x86-specific intrinsic was
  `_pext_u64` in `src/bitboard.h`.
- Host build of the BMI2 path and host build of the software-PEXT fallback were
  compiled for local correctness checking.
- Start-position perft depth 5: both paths returned **4,865,609** nodes.
- Kiwipete perft depth 4: both paths returned **4,085,603** nodes.
- AArch64-targeting Clang accepted the NEON population-count intrinsic code.
- Generated AArch64 assembly contained `cnt` and `addv` instructions.
- The Android Makefile target dry-run showed an Android API 24 compiler target,
  PIE linking, 16 KiB page-size linker flags, and static C++ runtime selection.
- GitHub Actions YAML parsed successfully and every inline Bash block passed
  `bash -n`.

## Still pending

- A successful GitHub Actions run using the full Android NDK r27c toolchain.
- Validation of the final Android ELF's AArch64 PIE type, `/system/bin/linker64`
  interpreter, Bionic dependencies, 16 KiB PT_LOAD alignment, and NEON
  disassembly checks.
- Installation and UCI/perft/search testing in DroidFish on an ARM64 device.

The local host perft tests establish parity for the software PEXT lookup logic,
but do not substitute for the full Android cross-build or device runtime test.
