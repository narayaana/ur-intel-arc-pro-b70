# Ollama + Intel SYCL Backend — Research Findings (May 2026)

## 1. Upstream Ollama: No Native Intel GPU Support

Upstream Ollama (github.com/ollama/ollama) does **NOT** include SYCL/Intel GPU
offload. The ollama binary downloaded from ollama.com supports:

- CUDA (NVIDIA GPUs) — built-in
- ROCm (AMD GPUs) — built-in
- Metal (Apple Silicon) — built-in
- CPU fallback — always available

There is **no** Intel Arc / SYCL / oneAPI backend in upstream Ollama. Setting
environment variables alone won't cause the official binary to use an Intel GPU.

## 2. llama.cpp Upstream: SYCL Backend is Active and Maintained

llama.cpp has had an upstream SYCL backend since early 2024. It is actively
maintained (last commits: April 2026). Key facts:

- The SYCL backend lives in the main llama.cpp repo: docs/backend/SYCL.md
- Verified on: Intel Arc A770, Arc B580, Flex 170, Data Center Max 1550,
  Meteor Lake / Arrow Lake / Lunar Lake iGPUs
- Uses Intel oneAPI DPC++ compiler (icx/icpx) for compilation
- Uses Level Zero for GPU access (preferred) or OpenCL as fallback
- Requires Intel oneAPI Base Toolkit or Deep Learning Essentials installed
- Pre-built binaries available for:
  - Windows: llama-b5377-bin-win-sycl-x64.zip
  - Ubuntu 24.04: FP32 and FP16 build packages
- Verified oneAPI versions: 2025.3.3, 2025.2.1, 2025.1, 2024.1
- Features (as of 2026.04): fused MoE, Flash-Attention, reorder optimization
  for Q4_K/Q5_K/Q8_0, multi-GPU support (layer split mode)

Since Ollama wraps llama.cpp under the hood, the llama.cpp SYCL backend is
the *technical foundation* for any Intel GPU acceleration. However, upstream
Ollama has not integrated it.

## 3. IPEX-LLM (Intel): The Practical Path for Ollama + Intel GPU

IPEX-LLM (github.com/intel-analytics/ipex-llm, formerly BigDL-LLM) is Intel's
LLM acceleration library. It provides TWO fully working approaches for running
Ollama on Intel Arc GPUs:

### Approach A: Ollama Portable Zip (SIMPLEST — no install, just download)
- Download a pre-built tgz/zip from IPEX-LLM releases
- Contains: ollama binary with SYCL baked in + oneAPI runtime + start scripts
- Run `./start-ollama.sh` to launch the serve process
- Run `./ollama run <model>` in another terminal
- Everything is self-contained in one folder
- No system-wide package installs needed (GPU drivers still required)
- Verified on: Arc A-Series, Arc B-Series, Core Ultra iGPUs

### Approach B: pip install + conda (more flexible, integrates with system Ollama)
- `conda create -n llm-cpp python=3.11`
- `conda activate llm-cpp`
- `pip install --pre --upgrade ipex-llm[cpp]`
- `init-ollama`  (creates a SYCL-enabled `./ollama` symlink)
- Then run `./ollama serve` with proper env vars
- IPEX-LLM Ollama is consistent with upstream Ollama v0.9.3 (very recent)
- Also provides `init-llama-cpp` for standalone llama.cpp

### Performance notes from IPEX-LLM:
- Can run DeepSeek V3/R1 671B on 1-2 Arc A770/B580 GPUs via FlashMoE
- Verified with 70+ models (Llama, Mistral, Mixtral, Qwen, DeepSeek, Phi, etc.)
- Supports FP8/FP6/FP4/INT4 low-bit quantizations

## 4. Which Approach to Use for This Project?

### RECOMMENDED: IPEX-LLM Ollama Portable Zip
For the user's setup (Tuxedo OS / Ubuntu 24.04 + AMD Ryzen + Intel Arc Pro B70
via Thunderbolt eGPU):

1. Ensure Intel GPU drivers are installed (Level Zero + OpenCL compute runtime)
2. Download the IPEX-LLM Ollama portable tgz from:
   https://github.com/ipex-llm/ipex-llm/releases/tag/v2.3.0-nightly
3. Extract and run `./start-ollama.sh`
4. Use `./ollama pull qwen3.6:35b` etc.

This is zero-conf: no conda, no pip, no oneAPI shenanigans. The portable zip
bundles its own oneAPI runtime.

### ALTERNATIVE: Build llama.cpp SYCL from source
If you want full control:
- Install oneAPI Deep Learning Essentials (smaller than full basekit)
- Source setvars.sh
- cmake -B build -DGGML_SYCL=ON -DCMAKE_C_COMPILER=icx -DCMAKE_CXX_COMPILER=icpx
- cmake --build build --config Release -j
- Run llama-cli, llama-server, etc. directly (bypass Ollama)

### NOT RECOMMENDED: Building Ollama from source with SYCL
Ollama's build system does not have a SYCL target. You'd need to manually
patch Ollama to use llama.cpp's SYCL backend, which is essentially what
IPEX-LLM has already done.

## 5. Concrete Installation Steps (Approach A: Portable Zip)

```bash
# Step 1: Install GPU drivers (one-time)
sudo apt-get update
sudo apt-get install -y software-properties-common
sudo add-apt-repository -y ppa:kobuk-team/intel-graphics
sudo apt-get install -y \
    libze1 intel-opencl-icd intel-level-zero-gpu clinfo

# Step 2: User permissions (one-time)
sudo usermod -aG render $USER
sudo usermod -aG video $USER
# Log out and back in, or: newgrp render

# Step 3: Verify GPU visible
clinfo | grep -i "device name"
# Should show: Intel(R) Arc(TM) Pro B70 Graphics

# Step 4: Download and run IPEX-LLM Ollama portable
# Go to: https://github.com/ipex-llm/ipex-llm/releases/tag/v2.3.0-nightly
# Download the Linux/Ubuntu tgz file
tar -xvf ipex-llm-ollama-portable-*.tgz
cd ipex-llm-ollama-portable-*
./start-ollama.sh &

# Step 5: Pull models and run
./ollama pull qwen3.6:35b
./ollama run qwen3.6:35b
```

## 6. Concrete Installation Steps (Approach B: pip + conda)

```bash
# Step 1: Install GPU drivers (same as above)

# Step 2: Create conda env + install IPEX-LLM
conda create -n llm-cpp python=3.11 -y
conda activate llm-cpp
pip install --pre --upgrade ipex-llm[cpp]

# Step 3: Initialize ollama
init-ollama

# Step 4: Source oneAPI + start serve
source /opt/intel/oneapi/setvars.sh
export OLLAMA_NUM_GPU=999
export ZES_ENABLE_SYSMAN=1
export SYCL_PI_LEVEL_ZERO_USE_IMMEDIATE_COMMANDLISTS=1
./ollama serve

# Step 5: In another terminal, pull/run models
conda activate llm-cpp
./ollama pull qwen3.6:35b
```

Note: Approach B requires oneAPI installed on the system. Approach A does not.

## 7. Key Environment Variables (SYCL Runtime)

```
SYCL_DEVICE_FILTER=level_zero:gpu    # Use Level Zero GPUs only
ONEAPI_DEVICE_SELECTOR=level_zero:0  # Select specific GPU
OLLAMA_NUM_GPU=999                   # Offload all layers to GPU
ZES_ENABLE_SYSMAN=1                  # Enable sysman for GPU monitoring
SYCL_PI_LEVEL_ZERO_USE_IMMEDIATE_COMMANDLISTS=1  # Performance opt
SYCL_CACHE_DIR=/tmp/sycl-cache       # Cache compiled SYCL kernels
```

## 8. Summary

| Question | Answer |
|----------|--------|
| Does upstream Ollama support Intel GPU? | **No** |
| Does llama.cpp have SYCL backend? | **Yes**, actively maintained, supports Arc B580 |
| Does IPEX-LLM provide Ollama with SYCL? | **Yes** — two paths: portable zip (easiest) or conda+pip |
| Which approach for this project? | **IPEX-LLM Ollama Portable Zip** — zero-dependency, self-contained |
| Package needed (portable zip) | Nothing except GPU drivers (`intel-level-zero-gpu`, `libze1`) |
| Package needed (conda) | `ipex-llm[cpp]` via pip into a conda env, + oneAPI on host |
