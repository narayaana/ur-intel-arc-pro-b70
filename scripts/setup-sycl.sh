#!/usr/bin/env bash
# setup-sycl.sh — configure and launch IPEX-LLM Ollama with SYCL backend
# As of May 2026, upstream Ollama does NOT support Intel GPUs natively.
# IPEX-LLM provides a pre-built SYCL-enabled Ollama (portable or conda).
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"
OLLAMA_PORTABLE_DIR="$PROJECT_ROOT/tools/ipex-llm-ollama-portable"

echo "============================================================"
echo "  SYCL Runtime Setup for Ollama (Intel Arc GPU)"
echo "============================================================"

# ── 1. Check GPU visibility ────────────────────────────────────
echo
echo "[1/4] Checking Intel GPU visibility …"
if command -v clinfo &>/dev/null; then
    GPU_COUNT=$(clinfo -l 2>/dev/null | grep -c "Intel.*GPU\|Arc" || true)
    if [ "$GPU_COUNT" -gt 0 ]; then
        echo "    Found $GPU_COUNT Intel GPU(s):"
        clinfo -l | grep -i "intel.*gpu\|arc" || true
    else
        echo "    WARNING: No Intel GPU detected by clinfo."
        echo "    Ensure the eGPU is connected and drivers are installed."
        echo "    Run 'make install-prerequisites' first."
    fi
else
    echo "    clinfo not found. Run 'make install-prerequisites' first."
fi

# ── 2. Check for IPEX-LLM portable ─────────────────────────────
echo
echo "[2/4] Checking IPEX-LLM Ollama portable …"
if [ -f "$OLLAMA_PORTABLE_DIR/start-ollama.sh" ]; then
    echo "    Found at: $OLLAMA_PORTABLE_DIR"
    OLLAMA_BIN="$OLLAMA_PORTABLE_DIR/ollama"
elif [ -f "$OLLAMA_PORTABLE_DIR/bin/ollama" ]; then
    echo "    Found at: $OLLAMA_PORTABLE_DIR/bin/"
    OLLAMA_BIN="$OLLAMA_PORTABLE_DIR/bin/ollama"
else
    echo "    Not found."
    echo ""
    echo "    The IPEX-LLM Ollama portable zip is the recommended way to run"
    echo "    Ollama on Intel Arc GPUs. It bundles a SYCL-enabled ollama binary"
    echo "    with all oneAPI dependencies — no system installs beyond GPU drivers."
    echo ""
    echo "    Download from:"
    echo "      https://github.com/ipex-llm/ipex-llm/releases/tag/v2.3.0-nightly"
    echo ""
    echo "    Quick setup:"
    echo "      mkdir -p $OLLAMA_PORTABLE_DIR"
    echo "      cd $OLLAMA_PORTABLE_DIR"
    echo "      curl -L 'https://github.com/ipex-llm/ipex-llm/releases/download/v2.3.0-nightly/ollama-portable-ubuntu.tgz' -o ollama-portable.tgz"
    echo "      tar -xvf ollama-portable.tgz"

    # Check for conda approach as fallback
    if conda env list 2>/dev/null | grep -q llm-cpp; then
        echo ""
        echo "    Conda env 'llm-cpp' found. If IPEX-LLM was installed there:"
        echo "      conda activate llm-cpp"
        echo "      init-ollama  # creates ./ollama symlink"
    fi

    OLLAMA_BIN=""
fi

# ── 3. Start or check Ollama serve ─────────────────────────────
echo
echo "[3/4] Ollama serve status …"
if [ -n "$OLLAMA_BIN" ] && [ -x "$OLLAMA_BIN" ]; then
    # Check if already running
    if curl -s http://localhost:11434/api/tags &>/dev/null; then
        echo "    Ollama serve is already running on port 11434."
    else
        echo "    Launching Ollama serve with Intel GPU …"
        cd "$(dirname "$OLLAMA_BIN")"
        export ZES_ENABLE_SYSMAN=1
        export OLLAMA_NUM_GPU=999
        "$OLLAMA_BIN" serve &
        sleep 3
        if curl -s http://localhost:11434/api/tags &>/dev/null; then
            echo "    Ollama serve started successfully."
        else
            echo "    WARNING: Ollama serve may not have started. Check with 'ps aux | grep ollama'."
        fi
    fi
else
    echo "    SKIPPED — no IPEX-LLM ollama binary found."
fi

# ── 4. Environment variables ────────────────────────────────────
echo
echo "[4/4] SYCL environment variables …"
SYCL_ENV_FILE="$HOME/.ollama-sycl-env"

cat > "$SYCL_ENV_FILE" << 'EOF'
# Intel Arc GPU offload for IPEX-LLM Ollama
# Source this file before launching ollama serve:
#   source ~/.ollama-sycl-env

# Offload all model layers to GPU
export OLLAMA_NUM_GPU=999

# Enable sysman for GPU telemetry
export ZES_ENABLE_SYSMAN=1

# Immediate command lists (usually faster, test on/off)
export SYCL_PI_LEVEL_ZERO_USE_IMMEDIATE_COMMANDLISTS=1

# If you have multiple Intel GPUs, select specific one:
# export ONEAPI_DEVICE_SELECTOR=level_zero:0

# Avoid proxy interference with local ollama
export no_proxy=localhost,127.0.0.1

# Listen on all interfaces (optional)
export OLLAMA_HOST=0.0.0.0:11434

# Increase context length (optional, default 2048)
# export OLLAMA_NUM_CTX=8192
EOF

echo "    Written: $SYCL_ENV_FILE"
echo
echo "============================================================"
echo "  SYCL setup complete!"
echo "============================================================"
echo
echo "  To run Ollama with Intel Arc GPU:"
echo "    source ~/.ollama-sycl-env"
echo "    cd $OLLAMA_PORTABLE_DIR && ./start-ollama.sh"
echo
echo "  Then in another terminal:"
echo "    cd $OLLAMA_PORTABLE_DIR"
echo "    ./ollama run qwen3.6:35b"
echo
