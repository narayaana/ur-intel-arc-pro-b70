SHELL := /bin/bash

.PHONY: all install-prerequisites clean detect-egpu setup-sycl benchmark apply-kernel-fixes serve-intel-ollama

## ── Variables ──────────────────────────────────────────────────────
PORTABLE_DIR := tools/ipex-llm-ollama-portable

## ── Full pipeline ────────────────────────────────────────────────
all: apply-kernel-fixes install-prerequisites detect-egpu setup-sycl benchmark

## ── Serving ──────────────────────────────────────────────────────
serve-intel-ollama:
	@echo "==> Starting IPEX-LLM Ollama service on port 11435 …"
	@cd $(PORTABLE_DIR) && bash start-intel-ollama.sh

## ── Kernel & Stability Fixes ──────────────────────────────────────
apply-kernel-fixes:
	@echo "==> Forcing 32GB PCIe window (hpmemsize=32G) …"
	@sudo sed -i 's/GRUB_CMDLINE_LINUX_DEFAULT=.*/GRUB_CMDLINE_LINUX_DEFAULT="quiet splash iommu=soft swiotlb=524288 pci=realloc,hpmemsize=32G pcie_port_pm=off thunderbolt.pcie_aspm=0 xe.force_probe=e223 xe.max_vfs=0"/' /etc/default/grub
	@sudo update-grub
	@echo "    Done. Please REBOOT and try without any other devices."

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
