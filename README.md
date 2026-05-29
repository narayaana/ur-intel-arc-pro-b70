# UR Intel Arc Pro B70 — eGPU Acceleration for Ollama

Connect an Intel Arc Pro B70 (32 GB) via UT4G-BK7 eGPU enclosure to a TUXEDO
InfinityBook Pro 14 (Gen10 / AMD Ryzen 7 H 255), configure the oneAPI / SYCL
runtime stack, and benchmark Qwen 3.6 35B-family models under Ollama.

## Table of Contents

- [⚠️ Critical: Cold Boot Required](#-critical-cold-boot-required)
- [Host Hardware](#host-hardware)
- [eGPU Hardware](#egpu-hardware)
- [Objectives](#objectives)
- [Software Stack](#software-stack)
- [Stability Fixes (Tuxedo/AMD Ryzen)](#stability-fixes-tuxedoamd-ryzen)
- [Quick Start](#quick-start)
- [Makefile Targets](#makefile-targets)
- [Workflows](#workflows)
- [References](#references)
- [Output](#output)

## ⚠️ Critical: Cold Boot Required

> [!IMPORTANT]
> **Never use `reboot` on this laptop while the eGPU is connected.** Always do a full
> `sudo shutdown -h now` followed by a power-cycle of the UT4G-BK7 enclosure.

### Symptom
After a warm reboot, the 32 GB VRAM window vanishes from `lspci`:

```
$ sudo lspci -v -d 8086:e223
0a:00.0 VGA compatible controller: Intel Corporation Battlemage G31
        Memory at c5000000 (64-bit, prefetchable) [size=16M]   ← only this line
        # the "[size=32G]" line is gone
```

> [!NOTE]
> **How to identify your card.** All commands below address the card by
> **vendor:device ID** — stable across reboots, port changes, and reseating —
> not by PCI BDF (`0a:00.0` in this example), which can shift.
>
> Find the ID for any GPU on your system:
>
> ```bash
> lspci -nn | grep -iE 'vga|3d|display'
> # Example output line:
> #   0a:00.0 VGA compatible controller [0300]: Intel Corporation \
> #           Battlemage G31 [Intel Graphics] [8086:e223] (rev ...)
> #                                            ^^^^^^^^^^^
> #                                            vendor:device
> ```
>
> The bracketed `[vvvv:dddd]` at the end is what you want: `vvvv` =
> vendor (Intel = `8086`, AMD = `1002`, NVIDIA = `10de`), `dddd` = device.
>
> This README uses **`8086:e223`** because that's the Battlemage G31 in *this*
> setup. A different Arc Pro variant, a future Intel GPU, or any non-Intel card
> will have a different device ID — swap it in the commands below.
> The Battlemage display engine is on a separate function (e.g. `[8086:e224]`)
> and is usually irrelevant for compute workloads.

`xe` then refuses to bind (`[drm] Failed to resize BAR2 to 32768M (-EBUSY)`,
`[drm] *ERROR* pci resource is not valid`), no `/dev/dri/card*` is created for
the Arc Pro, and the eGPU is **unusable for compute**.

### Root cause
The GPU's SR-IOV PF controller state persists across warm reboots. Once stuck
in "SR-IOV PF Active", the kernel reserves a 32 GB aggregate VF BAR that
collides with the PF's 32 GB BAR 2; the PF BAR is then dropped. Verified by
journal comparison: three consecutive cold-boot sessions had it working; the
first warm reboot (13 seconds between shutdown and next boot) broke it; the
next full power-cycle restored it.

### Fix / recovery procedure

1. `sudo shutdown -h now` — full halt, not `reboot`
2. Switch off the **UT4G-BK7 enclosure** at its power switch (or unplug it from mains)
3. Wait **30 seconds** for capacitors to discharge and the SR-IOV controller to reset
4. Power the eGPU back on **first**; wait for it to come up (fan steady, LEDs steady)
5. Power on the laptop

### Verify

```bash
# Resolve the Arc Pro's PCI address dynamically (BDF can shift across boots).
# Always use the vendor:device ID 8086:e223 (Intel : Battlemage G31).
ARC_BDF=$(lspci -D -d 8086:e223 | awk '{print $1}')
echo "Arc Pro at: ${ARC_BDF:-NOT FOUND}"

# 1. PCI BARs — second memory line must show size=32G
sudo lspci -v -d 8086:e223

# 2. Driver bound — must resolve to .../drivers/xe
readlink /sys/bus/pci/devices/${ARC_BDF}/driver

# 3. DRM device nodes — must show card0 + renderD128 (Arc) AND card1 + renderD129 (Radeon)
ls -l /dev/dri/

# 4. (Optional) OpenCL view — clinfo should list "Intel(R) Graphics [0xe223]"
clinfo -l 2>/dev/null
```

Expected good state for steps 1–3 (the leading `0a:00.0` BDF will vary):

```
$ sudo lspci -v -d 8086:e223
0a:00.0 VGA compatible controller: Intel Corporation Battlemage G31
        Memory at 7000000000 (64-bit, prefetchable) [size=16M]
        Memory at 6800000000 (64-bit, prefetchable) [size=32G]   ← this is the key line
        ...
        Kernel driver in use: xe

$ readlink /sys/bus/pci/devices/${ARC_BDF}/driver
../../../../../../../../bus/pci/drivers/xe

$ ls -l /dev/dri/
crw-rw---- 1 root video    226,   0 ... card0           ← Arc Pro
crw-rw---- 1 root video    226,   1 ... card1           ← Radeon 780M iGPU
crw-rw---- 1 root render   226, 128 ... renderD128      ← Arc Pro compute
crw-rw---- 1 root render   226, 129 ... renderD129      ← Radeon compute
```

If `ARC_BDF` comes back empty, the eGPU isn't detected at all — check the
cable, enclosure power, and J1/SW1 hardware switches (see
[Stability Fixes](#stability-fixes-tuxedoamd-ryzen)).
If `/dev/dri/` is missing `card0` / `renderD128`, the Arc Pro is present but
the BAR is broken — re-do the cold-boot procedure above.

Detailed diagnostic timeline and dmesg evidence:
[`docs/2026-05-23-bar2-sriov-fix-plan.md`](docs/2026-05-23-bar2-sriov-fix-plan.md).

## What works today / what doesn't (2026-05-24 status)

| Backend | Port | Status | Notes |
|---|---|---|---|
| **IPEX-LLM portable Ollama** (`tools/ipex-llm-ollama-portable/`) | 11435 | ✅ **works** for supported architectures | `qwen2.5-coder:latest` confirmed end-to-end on Arc Pro. Last build dated 2025-07-25, no newer official release — doesn't know `qwen35moe`. |
| System Ollama (`/usr/local/bin/ollama serve`) | 11434 | ✅ works | CPU only, no SYCL env. Default `ollama` CLI hits this port — use `OLLAMA_HOST=127.0.0.1:11435` to target the IPEX-LLM one. |
| **Upstream llama.cpp + SYCL** (`../llama.cpp/tuxedo-arc/`) | 11436 | ✅ **works** (2026-05-24, fixed via community env tweak) | `qwen2.5-coder` running at ~75 tok/s generation on Arc Pro via SYCL. Fix was 1-line: drop `SYCL_CACHE_PERSISTENT=1` from start-server.sh + add `UR_L0_ENABLE_RELAXED_ALLOCATION_LIMITS=1`. Battlemage is finicky; full recipe in [`../llama.cpp/tuxedo-arc/README.md`](../llama.cpp/tuxedo-arc/README.md). |
| **Upstream llama.cpp + Vulkan** (`../llama.cpp/tuxedo-arc/`, `BACKEND=vulkan`) | 11436 | ✅ **works** (2026-05-24) | Built alongside SYCL via `make install-vulkan-deps build-vulkan`. **Wins prompt processing (~43% faster at 512-tok), loses token generation (~48% slower)** vs SYCL on Qwen 3.6 35B MoE. Net: SYCL stays the daily default for chat-style; use Vulkan ad-hoc for long-context-short-reply workloads. Note: Vulkan enumerates the AMD iGPU first as `Vulkan0`; Arc Pro is `Vulkan1` (script handles it). |
| Same binary on CPU (`--n-gpu-layers 0 --device none`) | any | ✅ works | Useful for sanity-checking model-file issues (no GPU dependency). |

### Models tested

| Model | IPEX-LLM (11435) | Upstream llama.cpp SYCL (11436) |
|---|---|---|
| `qwen2.5-coder:latest` | ✅ inference returns text | ✅ 75 tok/s generation (after env fix, 2026-05-24) |
| `qwen3.6:latest` (35B MoE) | ❌ `unknown model architecture: 'qwen35moe'` (build too old) | ✅ **48 tok/s generation** via Unsloth GGUF (`make -C ../llama.cpp/tuxedo-arc download-qwen3.6-35b`); Ollama-pulled blob has a `dimension_sections` schema mismatch, the Unsloth one is fine |
| `gemma4:31b` (text + vision; **no audio**) | not tested | ✅ text + vision via Unsloth GGUF + `mmproj-F16.gguf` (`make download-gemma4-31b`); text 50.5 pp / 12.9 tg t/s; vision parses shapes correctly; **audio rejected** by design — see note below |
| `aya-expanse:latest` (`command-r`) | ❌ SYCL XMX SDP kernel assertion | not retested |

> [!IMPORTANT]
> **`gemma4:31b` is NOT audio-capable, despite what the Ollama model list may suggest.**
> Google's official model card for `google/gemma-4-31b-it` lists modalities as
> **text + image only** (*"Audio Encoder Parameters: No Audio"*). Audio support in
> the gemma4 family ships **only** in the smaller `E2B` (2.3 B effective) and `E4B`
> (4.5 B effective) variants. Sending an `input_audio` payload to a llama.cpp
> server loaded with the 31B mmproj returns
> `"audio input is not supported - hint: ... you may need to provide the mmproj"`
> — there is **no** audio mmproj for 31B because the model architecture has no
> audio cross-attention slots. For audio + heavy tasking in one model on this
> hardware: look at Qwen2.5-Omni-7B or wait for Nemotron-Omni
> ([llama.cpp PR #22520](https://github.com/ggml-org/llama.cpp/pull/22520),
> draft). Verified 2026-05-29 against
> [the model card](https://huggingface.co/google/gemma-4-31b-it) and
> [the Unsloth GGUF repo file listing](https://huggingface.co/unsloth/gemma-4-31B-it-GGUF/tree/main)
> (only `mmproj-{BF16,F16,F32}.gguf` published — precision-only variants, all vision).

### Bottom line

- **Day-to-day inference works** via IPEX-LLM portable on port 11435 (for
  architectures it knows — Qwen 2.5, Llama, Mistral) OR via upstream
  llama.cpp + SYCL on port 11436 (now stable after the community env fix).
- **Cutting-edge architectures** like `qwen35moe` (Qwen 3.6 35B) work on
  the upstream SYCL path once you have a properly-converted GGUF — the
  Ollama registry's blob has a metadata mismatch, but other sources
  (Hugging Face official Qwen GGUFs) should work.
- **Cold-boot rule** still applies for every restart with the eGPU connected.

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

## Software Stack

This project leverages the modern Intel AI software ecosystem to enable Battlemage acceleration on Linux:

### oneAPI Base Toolkit / SYCL
The foundational programming model for Intel GPUs. **SYCL** is an open-standard C++ based language that serves as the equivalent to NVIDIA's CUDA, allowing Ollama to dispatch compute kernels to the Arc Pro B70.

### IPEX-LLM
Short for **Intel Extension for PyTorch** (optimized for Large Language Models). It provides the critical low-level kernel optimizations and quantization support (FP16, INT4, FP4) needed to run 35B+ parameter models efficiently on consumer and pro Intel GPUs.

### Level Zero (L0)
A low-level, high-performance interface to the GPU hardware. It acts as the modern successor to OpenCL for compute-intensive tasks, providing lower overhead and better control over the `xe` driver.

### The `xe` Kernel Driver
The next-generation Linux kernel driver specifically designed for the Xe-HPG (Arc) and Xe2-HPG (Battlemage) architectures. It replaces the older `i915` driver and is essential for stable USB4/eGPU connectivity and high-speed memory management.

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
