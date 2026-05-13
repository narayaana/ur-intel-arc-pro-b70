SHELL := /bin/bash

.PHONY: all install-prerequisites clean detect-egpu setup-sycl benchmark

## ── Full pipeline ────────────────────────────────────────────────
all: install-prerequisites detect-egpu setup-sycl benchmark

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
