#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BUILD_DIR="${ROOT_DIR}/sim_build"
mkdir -p "${BUILD_DIR}"
cd "${BUILD_DIR}"

echo "=========================================="
echo " Compiling AMBA3 AHB-to-APB Bridge (SV)"
echo "=========================================="
iverilog -g2012 -Wall -o ahb2apb.vvp \
    "${ROOT_DIR}/rtl/ahb_slave_if.v" \
    "${ROOT_DIR}/rtl/apb_addr_decoder.v" \
    "${ROOT_DIR}/rtl/apb_fsm.v" \
    "${ROOT_DIR}/rtl/ahb2apb.v" \
    "${ROOT_DIR}/tb/apb_slave_bfm.v" \
    "${ROOT_DIR}/tb/tb_ahb2apb.v"

vvp ahb2apb.vvp
