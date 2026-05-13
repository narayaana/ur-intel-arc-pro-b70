# UR Intel Arc Pro B70 — eGPU Acceleration for Ollama

Connect an Intel Arc Pro B70 (32 GB) via UT4G-BK7 eGPU enclosure to a TUXEDO
InfinityBook Pro 14 (Gen10 / AMD Ryzen 7 H 255), configure the oneAPI / SYCL
runtime stack, and benchmark Qwen 3.6 35B-family models under Ollama.

## Table of Contents

- [Host Hardware](#host-hardware)
- [eGPU Hardware](#egpu-hardware)
- [Objectives](#objectives)
- [Quick Start](#quick-start)
- [Makefile Targets](#makefile-targets)
- [Workflows](#workflows)
- [References](#references)
- [Output](#output)

## Host Hardware

| Component        | Detail                                      |
| ---------------- | ------------------------------------------- |
| Laptop           | TUXEDO InfinityBook Pro 14 — Gen10           |
| CPU              | AMD Ryzen 7 H 255                            |
| iGPU             | AMD Radeon 780M (12 CU, max 2.7 GHz)        |
| RAM              | 96 GB DDR5 (48 GB allocated to iGPU)         |
| Storage          | 2 TB NVMe                                    |
| OS               | Tuxedo OS (Ubuntu-based)                     |

## eGPU Hardware

| Component        | Detail                                      |
| ---------------- | ------------------------------------------- |
| GPU              | Intel Arc Pro B70 (32 GB)                    |
| Enclosure        | UT4G-BK7                                     |
| PSU              | 700 W                                        |
| Connection       | Thunderbolt / USB4                           |

## Objectives

1. Idempotent scripts to detect, attach, and detach the eGPU.
2. Install and configure the Intel oneAPI / SYCL runtime for Ollama.
3. Benchmark performance with:
   - `qwen3.6:35b-a3b-coding-nvfp4`
   - `qwen3.6:35b` (aliased as `qwen3.6:latest`)

## Quick Start

```bash
# Install system prerequisites (drivers, oneAPI, Ollama)
make install-prerequisites

# Full setup (prereqs → detect eGPU → benchmark)
make all

# Clean up installed artifacts
make clean
```

## Makefile Targets

| Target                  | Description                              |
| ----------------------- | ---------------------------------------- |
| `install-prerequisites` | Drivers, oneAPI runtime, Ollama          |
| `all`                   | Full pipeline: prereqs → setup → bench   |
| `clean`                 | Remove downloaded artifacts              |
| `detect-egpu`           | Scan for the Arc Pro B70 on Thunderbolt  |
| `setup-sycl`            | Configure Ollama with SYCL backend       |
| `benchmark`             | Run standardised model benchmarks        |

## Workflows

See `workflows/` for plain-English recipes:

- `workflows/egpu-attach.md` — step-by-step attach / detach
- `workflows/sycl-setup.md` — oneAPI + SYCL runtime installation
- `workflows/benchmark.md` — benchmark procedure

## References

See `docs/` for research notes, driver matrices, and known pitfalls.

## Output

Benchmark results, logs, and analysis land in `output/`.
