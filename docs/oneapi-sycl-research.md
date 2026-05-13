# Intel oneAPI & SYCL Runtime on Ubuntu 24.04 (Noble / Tuxedo OS)
# Research Findings — May 2026

## 1. Package Repositories

There are **two separate Intel repositories** to be aware of:

### A. Intel GPU Compute Runtime (drivers, Level Zero, OpenCL)
- **URL:** https://repositories.intel.com/gpu/ubuntu
- **Dist:** `noble unified` (for 24.04)
- **GPG:** https://repositories.intel.com/gpu/intel-graphics.key
- **Provides:** `intel-opencl-icd`, `intel-level-zero-gpu`, `libze1`, `libze-intel-gpu1`

### B. Intel oneAPI Repository (compiler, SYCL runtime, libraries)
- **URL:** https://apt.repos.intel.com/oneapi
- **Dist:** `all main`
- **GPG:** https://apt.repos.intel.com/intel-gpg-keys/GPG-PUB-KEY-INTEL-SW-PRODUCTS.PUB
- **Provides:** `intel-oneapi-compiler-dpcpp-cpp`, `intel-oneapi-compiler-dpcpp-cpp-runtime`, etc.

### C. New Official Intel Graphics PPA (for Ubuntu 24.04/25.10)
- **PPA:** `ppa:kobuk-team/intel-graphics`
- **This is Intel's now-recommended approach** for client GPUs on Ubuntu 24.04
- Provides the same compute/Level Zero packages as the repos.intel.com repo
- Eliminates the need for the separate repos.intel.com GPU repo

## 2. Package Hierarchy (What You Actually Need)

### Minimal Stack for SYCL + Level Zero on Intel Arc GPU:

```
LAYER 1 — Kernel + Hardware Access:
  - linux-headers-$(uname -r)   (already present on Tuxedo OS)
  - The i915 kernel driver (in-tree; no DKMS needed on kernel >= 6.8)
  - User in 'render' group for /dev/dri/renderD* access

LAYER 2 — GPU Compute Runtime (from PPA or repos.intel.com):
  - libze1                        Level Zero loader library
  - intel-opencl-icd              OpenCL ICD for Intel GPU (compute-runtime)
  - libze-intel-gpu1              Intel GPU Level Zero driver
  - intel-level-zero-gpu          Intel Graphics Compute Runtime for Level Zero
  - intel-level-zero-gpu-raytracing  (optional, ray-tracing)
  - level-zero / level-zero-dev   Level Zero loader + dev (for PyTorch)

LAYER 3 — SYCL Compiler & Runtime (from apt.repos.intel.com/oneapi):
  - intel-oneapi-compiler-dpcpp-cpp-runtime   SYCL runtime (minimal)
  - OR intel-oneapi-compiler-dpcpp-cpp         Full compiler + runtime

LAYER 4 — Meta-packages (convenience):
  - intel-basekit-runtime  (lightweight meta-package for runtime only)
  - intel-basekit          (FULL basekit: compiler, MKL, VTune, Advisor, IPP, etc. — 10+ GB)
  - intel-oneapi-toolkit-runtime (newer repackaging, 2026.0+)
```

## 3. The Key Question: Full basekit vs. Minimal Install

### intel-basekit (full) — AVOID THIS
The `intel-basekit` metapackage pulls in:
- intel-oneapi-compiler-dpcpp-cpp (compiler — ~2 GB)
- intel-oneapi-mkl-devel (Math Kernel Library — ~1.5 GB)
- intel-oneapi-vtune (profiler — ~2 GB)
- intel-oneapi-advisor (advisor — ~1.5 GB)
- intel-oneapi-ipp-devel, ippcp-devel (crypto/IPP — ~500 MB)
- intel-oneapi-dal-devel, dnnl-devel, ccl-devel
- intel-oneapi-dpcpp-ct, dpcpp-debugger
- intel-oneapi-python
- And more...
**Estimated total: 10—15 GB**

### intel-basekit-runtime (leaner but still bloated)
The older `intel-basekit-runtime` metapackage pulls:
- intel-oneapi-compiler-dpcpp-cpp-runtime (SYCL runtime — ~500 MB)
- intel-oneapi-dnnl (oneDNN — ~100 MB)
- intel-oneapi-onevpl (video processing — not needed for LLM)

### What You ACTUALLY Need (Minimal):

```bash
# GPU compute stack (from PPA):
sudo apt-get install -y \
    libze1 \
    intel-opencl-icd \
    intel-level-zero-gpu \
    clinfo

# SYCL runtime (from oneAPI repo):
sudo apt-get install -y \
    intel-oneapi-compiler-dpcpp-cpp-runtime

# That's it. ~500-700 MB total.
```

The `intel-oneapi-compiler-dpcpp-cpp-runtime` package provides:
- libsycl.so (SYCL runtime library)
- Level Zero plugin (libpi_level_zero.so)
- OpenCL plugin (libpi_opencl.so)
- sycl-ls tool
- setvars.sh integration

### Is intel-oneapi-compiler-dpcpp-cpp-runtime SUFFICIENT? — YES
For running pre-compiled SYCL applications (like a custom Ollama build with SYCL backend), you only need the **runtime** package. The full compiler package (`intel-oneapi-compiler-dpcpp-cpp`) is only needed if you need to **compile** SYCL source code yourself.

## 4. Environment Setup

After installing, you must source the oneAPI environment:

```bash
source /opt/intel/oneapi/setvars.sh --force
```

Key environment variables for Intel GPU:

```bash
export SYCL_DEVICE_FILTER=level_zero:gpu
# Alternative: export SYCL_DEVICE_FILTER=opencl:gpu
export SYCL_PI_LEVEL_ZERO_USE_COPY_ENGINE=1
export ZE_AFFINITY_MASK=0
```

### Multiple GPUs / AMD iGPU coexistence:
If the laptop has both AMD Radeon 780M (iGPU) and Intel Arc Pro B70 (eGPU):
```bash
export SYCL_DEVICE_FILTER=level_zero:gpu  # Only Intel Level Zero GPUs
```
This will exclude the AMD iGPU from SYCL visibility.

Use `sycl-ls` after sourcing setvars.sh to verify devices are visible.

## 5. AMD Host CPU + Intel Discrete GPU Compatibility

### NO KNOWN ISSUES
- The SYCL runtime and Level Zero driver are CPU-architecture-agnostic
- They run on any x86-64 CPU (Intel or AMD)
- The Intel compute-runtime (intel-level-zero-gpu, intel-opencl-icd) compiles and runs fine on AMD Ryzen
- Multiple community reports confirm AMD Ryzen + Intel Arc GPUs work with SYCL
- The i915 kernel driver for Intel GPU is also CPU-independent

### One caveat: SVM (Shared Virtual Memory)
Level Zero SVM requires i915 driver support, which is in-tree and works regardless of host CPU vendor. Some older kernels (< 5.15) had issues but 24.04's kernel 6.8+ is fine.

## 6. Open-Source Intel LLVM / DPC++

The open-source Intel LLVM project (github.com/intel/llvm) provides:
- The Clang/LLVM-based DPC++ compiler (open-source, no license restrictions)
- SYCL runtime libraries
- Can be installed from pre-built binaries or built from source

However, **for just running Ollama with SYCL**, the pre-built `intel-oneapi-compiler-dpcpp-cpp-runtime` from Intel's apt repo is the simplest path. The open-source LLVM is relevant only if:
- You need to compile SYCL code yourself without the proprietary Intel compiler
- You want to avoid the Intel oneAPI repo entirely

## 7. Recommended Installation Sequence for This Project

```bash
# Step 1: Install GPU compute runtime (Intel PPA method, recommended for 24.04)
sudo apt-get update
sudo apt-get install -y software-properties-common
sudo add-apt-repository -y ppa:kobuk-team/intel-graphics
sudo apt-get install -y \
    libze1 libze-intel-gpu1 \
    intel-opencl-icd intel-level-zero-gpu \
    intel-level-zero-gpu-raytracing \
    clinfo

# Step 2: Add Intel oneAPI apt repo
wget -qO- https://apt.repos.intel.com/intel-gpg-keys/GPG-PUB-KEY-INTEL-SW-PRODUCTS.PUB \
    | sudo gpg --dearmor -o /usr/share/keyrings/intel-sw-products.gpg
echo "deb [signed-by=/usr/share/keyrings/intel-sw-products.gpg] https://apt.repos.intel.com/oneapi all main" \
    | sudo tee /etc/apt/sources.list.d/intel-oneapi.list
sudo apt-get update

# Step 3: Install SYCL runtime (minimal)
sudo apt-get install -y intel-oneapi-compiler-dpcpp-cpp-runtime

# Step 4: User permissions
sudo gpasswd -a ${USER} render
newgrp render

# Step 5: Verify
source /opt/intel/oneapi/setvars.sh --force
sycl-ls
clinfo | grep "Device Name"
```

## 8. Notes on Existing Scripts

The existing `scripts/install-prerequisites.sh`:
- Installs BOTH `intel-basekit` AND `intel-level-zero-gpu` — overkill
- The `intel-basekit` package alone would pull in ~10 GB
- The Level Zero GPU packages are duplicated (from both Ubuntu's repo and Intel's)
- Recommends replacing `intel-basekit` with `intel-oneapi-compiler-dpcpp-cpp-runtime`
- The `scripts/setup-sycl.sh` environment setup looks correct

## 9. Ollama-Specific: SYCL Build

Standard Ollama binaries do NOT include SYCL backend by default.
Options:
1. **Build Ollama from source with SYCL enabled** — requires the full compiler
2. **Intel's IPEX-LLM / ollama-xpu fork** — pre-built with SYCL, available at github.com/intel-analytics/ipex-llm
3. **Wait for upstream SYCL support** in ollama

The ipex-llm project provides:
```bash
# Install IPEX-LLM for ollama (Intel GPU)
pip install --pre --upgrade ipex-llm[cpp]
ollama_xpu init  # replaces ollama binary with SYCL-enabled one
```
