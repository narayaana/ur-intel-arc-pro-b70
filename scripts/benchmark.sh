#!/usr/bin/env bash
# benchmark.sh — pull and benchmark Qwen 3.6 35B models
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"
OUTPUT_DIR="$PROJECT_ROOT/output/benchmarks"
TIMESTAMP="$(date +%Y-%m-%d_%H%M%S)"
mkdir -p "$OUTPUT_DIR"

echo "============================================================"
echo "  Qwen 3.6 35B — Benchmark Suite"
echo "============================================================"

MODELS=(
    "qwen3.6:35b-a3b-coding-nvfp4"
    "qwen3.6:latest"
)

BENCHMARK_PROMPT="Explain the concept of backpropagation in neural networks in detail, covering the mathematical derivation, the chain rule, and common pitfalls like vanishing gradients. Be thorough."

for MODEL in "${MODELS[@]}"; do
    LOGFILE="$OUTPUT_DIR/${MODEL//[:.\/]/_}_${TIMESTAMP}.log"
    echo
    echo "── Benchmarking: $MODEL ──────────────────────────────────"
    echo "    Log: $LOGFILE"

    {
        echo "Model: $MODEL"
        echo "Timestamp: $(date -Iseconds)"
        echo "Host: $(hostname)"
        echo "Kernel: $(uname -r)"
        echo "---"

        echo ">>> Pulling model …"
        ollama pull "$MODEL"

        echo ">>> Warm-up run …"
        ollama run "$MODEL" "Hello, respond with OK." 2>&1 || true

        echo ">>> Benchmark run …"
        echo "Prompt: $BENCHMARK_PROMPT"
        echo "---"

        # Timed run with verbose stats if available
        if ollama run "$MODEL" --verbose "$BENCHMARK_PROMPT" 2>&1; then
            :
        else
            # Fallback without --verbose
            /usr/bin/time -v ollama run "$MODEL" "$BENCHMARK_PROMPT" 2>&1
        fi
    } | tee "$LOGFILE"

    echo "    Done: $(wc -l < "$LOGFILE") lines logged."
done

echo
echo "============================================================"
echo "  Benchmarks complete!"
echo "  Results: $OUTPUT_DIR"
echo "============================================================"
