# Modular 32-bit AMBA3 AHB-to-APB Bridge

[![RTL Simulation & Lint CI](https://github.com/ygschandrawanshi69-vlsi/amba-ahb-to-apb-bridge/actions/workflows/ci.yml/badge.svg)](https://github.com/ygschandrawanshi69-vlsi/amba-ahb-to-apb-bridge/actions/workflows/ci.yml)

**Author:** Yogesh Chandrawanshi  
**Program:** M.Tech. in VLSI System, National Institute of Technology (NIT) Tiruchirappalli  
**Timeline:** Apr 2025 – Jul 2025  
**Repository:** [`ygschandrawanshi69-vlsi/amba-ahb-to-apb-bridge`](https://github.com/ygschandrawanshi69-vlsi/amba-ahb-to-apb-bridge)

---

## Overview

A modular, latch-free **32-bit AMBA3 AHB-to-APB Bridge** (`ahb2apb`) written in synthesizable Verilog RTL alongside a multi-slave self-checking SystemVerilog verification environment.

The bridge translates pipelined high-speed AHB transfers into two-phase non-pipelined APB3 peripheral accesses while supporting:
- Parameterized multi-slave address decoding (`NUM_SLAVES = 4` default, one-hot `PSEL[NUM_SLAVES-1:0]`)
- APB peripheral wait-state insertion (`PREADY` stalling propagated smoothly back to AHB `HREADY`)
- Peripheral error propagation (`PSLVERR` -> AHB `HRESP`)
- Back-to-back pipelined write bursts (`ST_WRITEP` / `ST_WENABLEP`) and write-immediately-followed-by-read hazard handling (`HREADY = 0` stall insertion before initiating read phase)
- Strict **two-process latch-free FSM design** verified **0 warnings** under `verilator --lint-only -Wall`

---

## Architecture

| Module | File | Responsibility |
| :--- | :--- | :--- |
| `ahb_slave_if` | [`rtl/ahb_slave_if.v`](rtl/ahb_slave_if.v) | Qualifies `NONSEQ`/`SEQ` transfers (`valid_xfer`), pipelines address/control registers (`haddr_reg`, `hwrite_reg`), and drives AHB `HREADY`, `HRESP`, and `HRDATA` |
| `apb_fsm` | [`rtl/apb_fsm.v`](rtl/apb_fsm.v) | Two-process 8-state controller managing setup (`PENABLE=0`) & enable (`PENABLE=1`) APB phases, `PREADY` wait-states, and `PSLVERR` capture |
| `apb_addr_decoder` | [`rtl/apb_addr_decoder.v`](rtl/apb_addr_decoder.v) | Parameterized `NUM_SLAVES` address decoder generating one-hot `PSEL` and muxing `PRDATA`, `PREADY`, and `PSLVERR` |
| `ahb2apb` | [`rtl/ahb2apb.v`](rtl/ahb2apb.v) | Top-level synthesizable wrapper connecting AHB slave, FSM controller, and APB slave bus |
| `apb_slave_bfm` | [`tb/apb_slave_bfm.v`](tb/apb_slave_bfm.v) | 64-word peripheral BFM with configurable wait states (`WAIT_STATES = 2` on Slave 2) and out-of-range `PSLVERR` injection |

![Modular Multi-Slave AMBA3 AHB-to-APB Bridge Architecture](docs/figures/ahb2apb_architecture.png)

---

## 8-State FSM Control Flow

| State | Encoding | Role |
| :--- | :---: | :--- |
| `ST_IDLE` | `3'b000` | Default idle state (`PSEL=0`, `PENABLE=0`, `HREADY=1`) |
| `ST_READ` | `3'b001` | APB read setup (`PSEL=1`, `PWRITE=0`, `PENABLE=0`, `HREADY=0`) |
| `ST_RENABLE` | `3'b111` | APB read enable (`PENABLE=1`); stretches on `!PREADY` and completes with `HREADY=1` |
| `ST_WWAIT` | `3'b010` | Captures write address while waiting for AHB `HWDATA` phase |
| `ST_WRITE` | `3'b011` | Single write setup (`PSEL=1`, `PWRITE=1`, `PENABLE=0`, `HREADY=0`) |
| `ST_WRITEP` | `3'b100` | Pipelined burst write setup while buffering subsequent AHB address phase |
| `ST_WENABLE` | `3'b101` | Write enable phase for non-pipelined tail transfer (`HREADY=PREADY`) |
| `ST_WENABLEP` | `3'b110` | Write enable phase transitioning cleanly to next queued write or stalled read |

![AHB-to-APB 8-State Finite State Machine](docs/figures/ahb2apb_fsm.png)

---

## Verification Suite & Results

[`tb/tb_ahb2apb.v`](tb/tb_ahb2apb.v) executes an automated scoreboard regression against 4 instantiated APB3 slaves (Slave 2 injects 2 `PREADY=0` wait cycles):

1. Directed Single Read & Write across all 4 APB slaves (including Slave 2 `PREADY` stretching)
2. 4-Beat Pipelined Burst Write (`NONSEQ` + `3x SEQ`) with full readback check
3. Back-to-Back Write-followed-by-Read pipeline hazard checks
4. Out-of-range offset error response check (`PSLVERR -> HRESP`)
5. **60 Randomized Mixed Read/Write Transactions** compared against a golden shadow memory

### Run Simulation & Lint Locally

```bash
chmod +x scripts/run_sim.sh
./scripts/run_sim.sh

# Or via Makefile:
make sim
make lint
```

### Verified Output (`iverilog -g2012 -Wall` & `verilator --lint-only -Wall`)

```text
[INFO] Directed Multi-Slave & PREADY Wait-State tests complete (PASS=8, FAIL=0)
[INFO] 4-Beat Pipelined Burst Write + Verify complete (PASS=16, FAIL=0)
[INFO] Write-to-Read Hazard checks complete (PASS=20, FAIL=0)
[INFO] PSLVERR -> HRESP Error Propagation checks complete (PASS=22, FAIL=0)
=================================================================
 Verification Summary: PASS=82, FAIL=0
=================================================================
```

### Multi-Slave Simulation & Protocol Waveforms

![AMBA3 AHB-to-APB Multi-Slave Simulation Waveform](docs/figures/sim_ahb2apb_waveform.png)

<details>
<summary>Baseline Directed Transfer Waveforms (Single Read / Single Write / Burst Read / Burst Write)</summary>

![Single Read](docs/figures/sim_single_read.png)
![Single Write](docs/figures/sim_single_write.png)
![Burst Read](docs/figures/sim_burst_read.png)
![Burst Write](docs/figures/sim_burst_write.png)

</details>
