# Design and Verification of a 32-bit AMBA AHB-to-APB Bridge

**Author:** Yogesh Chandrawanshi  
**Program:** M.Tech. in VLSI System, National Institute of Technology (NIT) Tiruchirappalli  
**Timeline:** Apr 2025 – Jul 2025  
**GitHub:** [`ygschandrawanshi69-vlsi/amba-ahb-to-apb-bridge`](https://github.com/ygschandrawanshi69-vlsi/amba-ahb-to-apb-bridge)

---

## Overview

This repository contains the synthesizable Verilog RTL implementation and directed verification environment for a **32-bit AMBA 2.0 AHB-Slave to APB-Master Bridge** (`ahb2apb`). The bridge translates pipelined, high-throughput AHB bus transactions into non-pipelined, two-phase APB peripheral accesses while managing wait-state insertion via `HREADY`, address/control buffering for back-to-back pipelined writes, and zero-error `OKAY` response generation (`HRESP = 1'b0`).

---

## Architecture

The bridge comprises three coordinated sub-blocks inside [`rtl/ahb2apb.v`](rtl/ahb2apb.v):

1. **AHB Slave Interface & Valid-Transfer Detector**  
   Evaluates `valid = (HSELAPB == 1'b1) && (HTRANS == 2'b10 || HTRANS == 2'b11)` to qualify `NONSEQ` and `SEQ` transfers, and latches pending address/direction signals (`TMP_HADDR`, `HWrite`) to align the AHB address phase with its delayed data phase.
2. **8-State APB Transfer FSM**  
   Controls setup (`PENABLE = 0`) and enable (`PENABLE = 1`) APB phases, stalls the AHB bus via `HREADY = 0` when necessary, and distinguishes single versus pipelined burst transfers.
3. **APB Master Output & Readback Multiplexer**  
   Drives `PSEL`, `PENABLE`, `PWRITE`, `PADDR[31:0]`, and `PWDATA[31:0]` cleanly onto the peripheral bus and forwards `PRDATA[31:0]` back to `HRDATA[31:0]` during read enable cycles.

![32-bit AMBA AHB-to-APB Bridge Architecture](docs/figures/ahb2apb_architecture.png)

---

## 8-State FSM Control Flow

| State | Encoding | `PSEL` | `PENABLE` | `HREADY` | Role |
| :--- | :---: | :---: | :---: | :---: | :--- |
| `ST_IDLE` | `3'b000` | `0` | `0` | `1` | Idle / reset state; monitors `valid` & `HWRITE` |
| `ST_READ` | `3'b001` | `1` | `0` | `0` | APB read setup phase; drives `PADDR = HADDR` |
| `ST_RENABLE` | `3'b111` | `1` | `1` | `1` | APB read enable phase; returns `HRDATA = PRDATA` |
| `ST_WWAIT` | `3'b010` | `0` | `0` | `1` | Captures `TMP_HADDR` and `HWrite` awaiting AHB `HWDATA` |
| `ST_WRITE` | `3'b011` | `1` | `0` | `0` | Single APB write setup phase using buffered `TMP_HADDR` |
| `ST_WRITEP` | `3'b100` | `1` | `0` | `0` | Pipelined APB write setup while buffering next AHB transfer |
| `ST_WENABLE` | `3'b101` | `1` | `1` | `1` | Final write enable phase with no pending peripheral transfer |
| `ST_WENABLEP` | `3'b110` | `1` | `1` | `1` | Write enable phase transitioning directly to pending burst beat |

![AHB-to-APB 8-State Finite State Machine](docs/figures/ahb2apb_fsm.png)

---

## Repository Structure

```text
amba-ahb-to-apb-bridge/
├── rtl/
│   └── ahb2apb.v                  # Synthesizable AHB-to-APB Bridge RTL
├── tb/
│   └── tb_ahb2apb.v               # Directed testbench (`Single_Read`, `Single_Write`, `Burst_Read`, `Burst_Write`)
├── scripts/
│   └── run_sim.sh                 # Automated Icarus Verilog regression script
├── docs/
│   └── figures/                   # Architecture diagrams, FSM diagram, and GTKWave captures
├── .gitignore
└── README.md
```

---

## Simulation & Verification

All four AMBA transfer scenarios in [`tb/tb_ahb2apb.v`](tb/tb_ahb2apb.v) are selectable via compile-time macros (`-D Single_Read`, `-D Single_Write`, `-D Burst_Read`, `-D Burst_Write`).

### Run Regression (Icarus Verilog)

```bash
chmod +x scripts/run_sim.sh
./scripts/run_sim.sh
```

### Verified Simulation Output (`iverilog 12.0` / `vvp`)

```text
[PASS] Single_Read:  PADDR=0x00000020 HRDATA=0x00000010 HRESP=0
[PASS] Single_Write: PADDR=0x00000000 PWDATA=0x000000ff HRESP=0
[PASS] Burst_Read:   Final Beat PADDR=0x00001100 HRDATA=0xfffffff4
[PASS] Burst_Write:  Final Beat PADDR=0x00001100 PWDATA=0x0000f000
```

### Waveform Captures

**Single Read Transfer**
![Single Read Waveform](docs/figures/sim_single_read.png)

**Single Write Transfer**
![Single Write Waveform](docs/figures/sim_single_write.png)

**Burst Read Transfer**
![Burst Read Waveform](docs/figures/sim_burst_read.png)

**Burst Write Transfer**
![Burst Write Waveform](docs/figures/sim_burst_write.png)
