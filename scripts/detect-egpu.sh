#!/usr/bin/env bash
# detect-egpu.sh — detect the Intel Arc Pro B70 on the Thunderbolt / USB4 bus
set -euo pipefail

echo "============================================================"
echo "  eGPU Detection — Intel Arc Pro B70"
echo "============================================================"

# ── 1. Thunderbolt / USB4 bus ──────────────────────────────────
echo
echo "[1/3] Checking Thunderbolt / USB4 controllers …"
if command -v boltctl &>/dev/null; then
    boltctl list 2>/dev/null || echo "    No devices registered with boltd."
else
    echo "    boltctl not found — install with: sudo apt-get install bolt"
fi

# Check sysfs for Thunderbolt
for tb in /sys/bus/thunderbolt/devices/domain*; do
    if [ -d "$tb" ]; then
        echo "    Found: $tb"
    fi
done

# ── 2. PCI device scan ─────────────────────────────────────────
echo
echo "[2/3] Scanning PCI bus for Intel discrete GPU …"
lspci -nn | grep -i 'VGA\|3D\|Display' | while read -r line; do
    echo "    $line"
    if echo "$line" | grep -qi 'Intel.*Arc\|8086.*56a'; then
        echo "      >>> Intel Arc GPU DETECTED <<<"
    fi
done

# ── 3. Intel GPU tools ─────────────────────────────────────────
echo
echo "[3/3] Querying Intel GPU tools …"
if command -v clinfo &>/dev/null; then
    # Show only Intel platform info
    clinfo -l 2>/dev/null | grep -i intel || echo "    No Intel OpenCL platform found."
fi

if command -v sycl-ls &>/dev/null; then
    sycl-ls 2>/dev/null || echo "    No SYCL devices found."
else
    echo "    sycl-ls not available (install oneAPI basekit)."
fi

echo
echo "============================================================"
echo "  Detection complete. If no Arc GPU shows above:"
echo "   - Check eGPU enclosure power is ON"
echo "   - Check Thunderbolt cable is plugged in"
echo "   - Authorise the device with: boltctl enroll <uuid>"
echo "============================================================"
