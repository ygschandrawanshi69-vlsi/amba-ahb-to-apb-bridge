TOP      = tb_ahb2apb
RTL_SRCS = rtl/ahb_slave_if.v rtl/apb_addr_decoder.v rtl/apb_fsm.v rtl/ahb2apb.v
TB_SRCS  = tb/apb_slave_bfm.v tb/tb_ahb2apb.v

.PHONY: all sim lint clean

all: sim

sim:
	@chmod +x scripts/run_sim.sh
	@./scripts/run_sim.sh

lint:
	verilator --lint-only -Wall $(RTL_SRCS) --top-module ahb2apb

clean:
	rm -rf sim_build *.vcd *.vvp
