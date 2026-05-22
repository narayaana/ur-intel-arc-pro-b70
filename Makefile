SHELL := /bin/bash

.PHONY: all install-prerequisites clean detect-egpu setup-sycl benchmark apply-kernel-fixes

## ── Full pipeline ────────────────────────────────────────────────
all: apply-kernel-fixes install-prerequisites detect-egpu setup-sycl benchmark

## ── Kernel & Stability Fixes ──────────────────────────────────────
apply-kernel-fixes:
	@echo \"==> Applying kernel stability fixes (IOMMU, ASPM, Port PM) …\"
	@sudo sed -i 's/GRUB_CMDLINE_LINUX_DEFAULT=.*/GRUB_CMDLINE_LINUX_DEFAULT=\"quiet splash iommu=soft pci=realloc pcie_port_pm=off thunderbolt.pcie_aspm=0\"/' /etc/default/grub
	@sudo update-grub
	@echo \"    Done. Please reboot if you haven't already.\"

## ── Prerequisites ────────────────────────────────────────────────
install-prerequisites:
	@echo "==> Installing system prerequisites …"
	@bash scripts/install-prerequisites.sh

## ── eGPU detection ───────────────────────────────────────────────
detect-egpu:
	@echo "==> Scanning for Intel Arc Pro B70 …"
	@bash scripts/detect-egpu.sh

## ── SYCL runtime setup ───────────────────────────────────────────
setup-sycl:
	@echo "==> Configuring Ollama with SYCL backend …"
	@bash scripts/setup-sycl.sh

## ── Benchmark ────────────────────────────────────────────────────
benchmark:
	@echo "==> Running benchmarks …"
	@bash scripts/benchmark.sh

## ── Clean ────────────────────────────────────────────────────────
clean:
	@echo "==> Cleaning up …"
	@rm -rf output/downloads output/models
	@echo "    Done."
