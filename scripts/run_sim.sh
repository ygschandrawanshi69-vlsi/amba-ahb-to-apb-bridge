#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BUILD_DIR="${ROOT_DIR}/sim_build"
mkdir -p "${BUILD_DIR}"
cd "${BUILD_DIR}"

TESTS=("Single_Read" "Single_Write" "Burst_Read" "Burst_Write")

for test in "${TESTS[@]}"; do
    echo "=========================================="
    echo " Running ${test}"
    echo "=========================================="
    iverilog -o "${test}.vvp" -D "${test}" "${ROOT_DIR}/rtl/ahb2apb.v" "${ROOT_DIR}/tb/tb_ahb2apb.v"
    vvp "${test}.vvp"
done

echo "All 4 AMBA AHB-to-APB transfer scenarios completed."
