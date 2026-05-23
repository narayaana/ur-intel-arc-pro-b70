#!/usr/bin/env bash
# install-prerequisites.sh — install GPU drivers, oneAPI runtime, and Ollama
# Updated May 2026: Uses minimal Intel GPU stack + IPEX-LLM Ollama portable
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"

echo "============================================================"
echo "  UR Intel Arc Pro B70 — Prerequisites Installer"
echo "============================================================"

# ── 1. System packages ─────────────────────────────────────────
echo
echo "[1/5] Updating system and installing base packages …"
sudo apt-get update -y
sudo apt-get install -y \
    curl wget gnupg ca-certificates software-properties-common \
    clinfo hwinfo pciutils \
    linux-headers-"$(uname -r)"

# ── 2. Intel GPU compute runtime (via PPA, recommended for Ubuntu 24.04) ──
echo
echo "[2/5] Adding Intel GPU PPA and installing compute runtime …"
sudo add-apt-repository -y ppa:kobuk-team/intel-graphics
sudo apt-get update -y
sudo apt-get install -y \
    libze1 \
    intel-opencl-icd \
    intel-level-zero-gpu \
    clinfo

# ── 3. Intel oneAPI repository (optional — only needed for conda approach) ──
echo
echo "[3/5] Adding Intel oneAPI repository …"
wget -qO- https://apt.repos.intel.com/intel-gpg-keys/GPG-PUB-KEY-INTEL-SW-PRODUCTS.PUB \
    | sudo gpg --dearmor -o /usr/share/keyrings/intel-sw-products.gpg
echo "deb [signed-by=/usr/share/keyrings/intel-sw-products.gpg] https://apt.repos.intel.com/oneapi all main" \
    | sudo tee /etc/apt/sources.list.d/intel-oneapi.list > /dev/null
sudo apt-get update -y

# ── 4. User permissions for GPU access ─────────────────────────
echo
echo "[4/5] Adding user to render and video groups …"
sudo usermod -aG render "$USER" 2>/dev/null || true
sudo usermod -aG video "$USER" 2>/dev/null || true
echo "    NOTE: You may need to log out and back in for group changes to take effect."
echo "    Or run: newgrp render"

# ── 5. IPEX-LLM Ollama Portable (recommended for Intel GPU) ────
echo
echo "[5/5] Installing IPEX-LLM Ollama portable …"
OLLAMA_PORTABLE_URL="https://github.com/ipex-llm/ipex-llm/releases/tag/v2.3.0-nightly"
OLLAMA_PORTABLE_DIR="$PROJECT_ROOT/tools/ipex-llm-ollama-portable"

if [ -d "$OLLAMA_PORTABLE_DIR" ]; then
    echo "    IPEX-LLM Ollama portable already exists at: $OLLAMA_PORTABLE_DIR"
else
    echo "    Please download the Linux portable tgz from:"
    echo "      $OLLAMA_PORTABLE_URL"
    echo "    Then extract it to: $OLLAMA_PORTABLE_DIR"
    echo ""
    echo "    Quick one-liner (download latest nightly):"
    echo "      mkdir -p $OLLAMA_PORTABLE_DIR"
    echo "      cd $OLLAMA_PORTABLE_DIR"
    echo "      curl -L 'https://github.com/ipex-llm/ipex-llm/releases/download/v2.3.0-nightly/ollama-ipex-llm-2.3.0b20250725-ubuntu.tgz' -o ollama-portable.tgz"
    echo "      tar -xvf ollama-portable.tgz"
    echo "      ./start-ollama.sh"
fi

echo
echo "============================================================"
echo "  Prerequisites complete!"
echo "============================================================"
echo
echo "  Next steps:"
echo "    1. Verify GPU:  clinfo | grep -i 'device name'"
echo "    2. Start Ollama: cd $OLLAMA_PORTABLE_DIR && ./start-ollama.sh"
echo "    3. Pull models:  ./ollama pull qwen3.6:35b"
echo
