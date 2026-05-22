# UR Intel Arc Pro B70 — eGPU Acceleration for Ollama

Connect an Intel Arc Pro B70 (32 GB) via UT4G-BK7 eGPU enclosure to a TUXEDO
InfinityBook Pro 14 (Gen10 / AMD Ryzen 7 H 255), configure the oneAPI / SYCL
runtime stack, and benchmark Qwen 3.6 35B-family models under Ollama.

## Table of Contents

- [Host Hardware](#host-hardware)
- [eGPU Hardware](#egpu-hardware)
- [Objectives](#objectives)
- [Stability Fixes (Tuxedo/AMD Ryzen)](#stability-fixes-tuxedoamd-ryzen)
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

## Stability Fixes (Tuxedo/AMD Ryzen)

To prevent the "Retimer Disconnect" loop (where the eGPU disconnects every 10 seconds), the following configurations were applied:

### BIOS Settings
- **Graphics Aperture Size:** Set to **4G** (to free up PCIe address space).
- **Above 4G Decoding:** Enabled.
- **Re-Size BAR Support:** Enabled.
- **Kernel DMA Protection:** Disabled.

### Kernel Parameters (GRUB)
Added the following to `GRUB_CMDLINE_LINUX_DEFAULT`:
- `iommu=soft`: Bypasses hardware IOMMU blocks for large VRAM mapping.
- `pci=realloc`: Forces kernel to reallocate PCIe resources.
- `pcie_port_pm=off`: Disables PCIe port power management (stops the retimer drop).
- `thunderbolt.pcie_aspm=0`: Disables Thunderbolt ASPM power saving.

### Hardware (UT4G Board)
- **SW1 Switch (Power):** Set to **Position 2 (Force)**. This keeps the ATX PSU permanently powered on, preventing the link from dropping during the Power Delivery (PD) negotiation between the laptop and the enclosure.
- **J1 Header (PCIe Link):** Jumper installed (shorted). This forces **PCIe Gen 3** speeds. USB4/Thunderbolt eGPU links are often unstable at Gen 4 over standard cables, leading to the 10-second "retimer disconnect" loop.

> [!NOTE]
> **Investigative Trial:** On this specific Tuxedo/AMD Ryzen setup, it is suspected that `iommu=soft` and `pcie_port_pm=off` were the primary software "winners," while forcing **Gen 3** was the critical hardware fix. Further testing is planned to isolate the single most impactive setting.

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
