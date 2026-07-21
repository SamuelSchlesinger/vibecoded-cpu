.PHONY: test rust-test rust-lint rtl-test formal z3 equivalence netlist ice40 ecp5 ecp5-shell ecp5-board c256-board-constraints c256-board-constraints-update c256-board-pack c256-board-route-audit c256-board-route c256-board-timing c256-board-bitstream lint clean

BUILD_DIR := build

# Source sets mirror the reviewable RTL composition boundaries.
INTEGRITY_RTL := rtl/c256_integrity.sv rtl/c256_integrity_check.sv \
	rtl/c256_wide_integrity_encode.sv rtl/c256_wide_integrity_check.sv
REGISTER_RTL := $(INTEGRITY_RTL) rtl/c256_wipe_control.sv \
	rtl/c256_protected_register.sv rtl/c256_register_file_select_data.sv \
	rtl/c256_register_file_select_check.sv \
	rtl/c256_register_file_write_logic.sv rtl/c256_register_file.sv
CORE_RTL := $(REGISTER_RTL) rtl/c256_exec.sv rtl/c256_decode.sv \
	rtl/c256_control.sv rtl/c256_core.sv
MACHINE_RTL := $(CORE_RTL) rtl/c256_program_memory.sv \
	rtl/c256_data_memory.sv rtl/c256_machine.sv
MASKED_AND_RTL := rtl/c256_masked_and_comb.sv rtl/c256_masked_and.sv
MASKED_REGISTER_RTL := $(REGISTER_RTL) rtl/c256_masked_register_file.sv
MASKED_REGISTER_CONTROL_FORMAL_RTL := rtl/c256_wipe_control.sv \
	formal/c256_register_file_wipe_contract.sv \
	rtl/c256_masked_register_file.sv \
	formal/c256_masked_register_file_formal.sv
REGISTER_SLOT_FORMAL_RTL := rtl/c256_wipe_control.sv \
	rtl/c256_protected_register.sv formal/c256_register_file_slot_formal.sv
REGISTER_WRITE_FORMAL_RTL := rtl/c256_integrity.sv \
	rtl/c256_wide_integrity_encode.sv \
	rtl/c256_register_file_write_logic.sv \
	formal/c256_register_file_write_logic_formal.sv
MASKED_CORE_RTL := $(MASKED_REGISTER_RTL) rtl/c256_decode.sv \
	rtl/c256_control.sv rtl/c256_masked_decode.sv rtl/c256_masked_exec.sv \
	$(MASKED_AND_RTL) rtl/c256_masked_core_step.sv \
	rtl/c256_masked_core_state.sv rtl/c256_masked_core.sv
MASKED_SHELL_RTL := $(MASKED_CORE_RTL) rtl/c256_byte_assembler.sv \
	rtl/c256_masked_fpga_shell_control.sv \
	rtl/c256_masked_fpga_shell_state.sv \
	rtl/c256_masked_fpga_shell.sv
MASKED_BOARD_RTL := $(MASKED_SHELL_RTL) \
	rtl/c256_board_transport_control.sv \
	rtl/c256_board_transport_state.sv \
	rtl/c256_masked_board_transport.sv

VERILATOR_BUILD_FLAGS := --cc --exe --build \
	-CFLAGS -Wno-unknown-warning-option
VERIFICATION_DEFINES := -DC256_VERIFICATION -DC256_FAULT_INJECTION

# Verilated test artifacts.
OBJ_DIR := $(BUILD_DIR)/obj_dir
RTL_SIM := $(OBJ_DIR)/Vc256_exec
CORE_OBJ_DIR := $(BUILD_DIR)/core_obj_dir
CORE_SIM := $(CORE_OBJ_DIR)/Vc256_core
MACHINE_OBJ_DIR := $(BUILD_DIR)/machine_obj_dir
MACHINE_SIM := $(MACHINE_OBJ_DIR)/Vc256_machine
MASKED_OBJ_DIR := $(BUILD_DIR)/masked_obj_dir
MASKED_SIM := $(MASKED_OBJ_DIR)/Vc256_masked_and
MASKED_REGISTER_OBJ_DIR := $(BUILD_DIR)/masked_register_obj_dir
MASKED_REGISTER_SIM := $(MASKED_REGISTER_OBJ_DIR)/Vc256_masked_register_file
MASKED_CORE_OBJ_DIR := $(BUILD_DIR)/masked_core_obj_dir
MASKED_CORE_SIM := $(MASKED_CORE_OBJ_DIR)/Vc256_masked_core
MASKED_SHELL_OBJ_DIR := $(BUILD_DIR)/masked_shell_obj_dir
MASKED_SHELL_SIM := $(MASKED_SHELL_OBJ_DIR)/Vc256_masked_fpga_shell
MASKED_BOARD_OBJ_DIR := $(BUILD_DIR)/masked_board_obj_dir
MASKED_BOARD_SIM := $(MASKED_BOARD_OBJ_DIR)/Vc256_masked_board_transport
MASKED_CORE_NETLIST := $(BUILD_DIR)/c256_masked_core_netlist.json
MASKED_CORE_ICE40_NETLIST := $(BUILD_DIR)/c256_masked_core_ice40_netlist.json
MASKED_CORE_ECP5_NETLIST := $(BUILD_DIR)/c256_masked_core_ecp5_netlist.json
MASKED_SHELL_ECP5_NETLIST := $(BUILD_DIR)/c256_masked_fpga_shell_ecp5_netlist.json
MASKED_BOARD_ECP5_NETLIST := $(BUILD_DIR)/c256_masked_board_transport_ecp5_netlist.json
C256_BOARD_MANIFEST := boards/c256-v0/board.toml
C256_BOARD_PIN_FACTS := boards/c256-v0/selected-package-pins.csv
C256_BOARD_CONSTRAINTS := constraints/c256_v0.lpf
C256_BOARD_PACK_REPORT := $(BUILD_DIR)/c256_masked_board_transport_c256_v0_pack.json
C256_BOARD_ROUTER ?= router2
C256_BOARD_THREADS ?= 8
C256_BOARD_ROUTE_STEM = $(BUILD_DIR)/c256_masked_board_transport_c256_v0_$(C256_BOARD_ROUTER)_seed1
C256_BOARD_ROUTE_STAMP = $(C256_BOARD_ROUTE_STEM).stamp
C256_BOARD_ROUTE_CONFIG = $(C256_BOARD_ROUTE_STEM).config
C256_BOARD_ROUTE_REPORT = $(C256_BOARD_ROUTE_STEM)_report.json
C256_BOARD_ROUTE_JSON = $(C256_BOARD_ROUTE_STEM)_routed.json
C256_BOARD_ROUTE_SDF = $(C256_BOARD_ROUTE_STEM).sdf
C256_BOARD_ROUTE_LOG = $(C256_BOARD_ROUTE_STEM).log
C256_BOARD_PLACED_SVG = $(C256_BOARD_ROUTE_STEM)_placed.svg
C256_BOARD_ROUTED_SVG = $(C256_BOARD_ROUTE_STEM)_routed.svg
C256_BOARD_BITSTREAM = $(C256_BOARD_ROUTE_STEM).bit

test: rust-lint rust-test lint rtl-test formal z3 equivalence netlist ice40 ecp5 ecp5-shell ecp5-board c256-board-constraints c256-board-route-audit

rust-lint:
	cargo fmt -- --check
	cargo clippy --all-targets -- -D warnings
	python3 -m compileall -q formal tests

rust-test:
	cargo test --all-targets

lint:
	verilator --lint-only --Wall --Wno-fatal --top-module c256_machine \
		$(MACHINE_RTL)
	verilator --lint-only --Wall --Wno-fatal --top-module c256_masked_and \
		$(MASKED_AND_RTL)
	verilator --lint-only --Wall --Wno-fatal --top-module c256_masked_register_file \
		$(MASKED_REGISTER_RTL)
	verilator --lint-only --Wall --Wno-fatal --top-module c256_masked_core \
		$(MASKED_CORE_RTL)
	verilator --lint-only --Wall --Wno-fatal --top-module c256_masked_fpga_shell \
		$(MASKED_SHELL_RTL)
	verilator --lint-only --Wall --Wno-fatal --top-module c256_masked_board_transport \
		$(MASKED_BOARD_RTL)

$(RTL_SIM): rtl/c256_exec.sv sim/c256_exec_main.cpp Makefile
	mkdir -p $(BUILD_DIR)
	verilator $(VERILATOR_BUILD_FLAGS) --Mdir $(OBJ_DIR) \
		--top-module c256_exec rtl/c256_exec.sv sim/c256_exec_main.cpp

$(CORE_SIM): $(CORE_RTL) sim/c256_core_main.cpp Makefile
	mkdir -p $(BUILD_DIR)
	verilator $(VERILATOR_BUILD_FLAGS) --Mdir $(CORE_OBJ_DIR) \
		--top-module c256_core $(VERIFICATION_DEFINES) \
		$(CORE_RTL) sim/c256_core_main.cpp

$(MACHINE_SIM): $(MACHINE_RTL) sim/c256_machine_main.cpp Makefile
	mkdir -p $(BUILD_DIR)
	verilator $(VERILATOR_BUILD_FLAGS) --Mdir $(MACHINE_OBJ_DIR) \
		--top-module c256_machine $(VERIFICATION_DEFINES) \
		$(MACHINE_RTL) sim/c256_machine_main.cpp

$(MASKED_SIM): $(MASKED_AND_RTL) sim/c256_masked_and_main.cpp Makefile
	mkdir -p $(BUILD_DIR)
	verilator $(VERILATOR_BUILD_FLAGS) --Mdir $(MASKED_OBJ_DIR) \
		--top-module c256_masked_and \
		$(MASKED_AND_RTL) sim/c256_masked_and_main.cpp

$(MASKED_REGISTER_SIM): $(MASKED_REGISTER_RTL) \
		sim/c256_masked_register_file_main.cpp Makefile
	mkdir -p $(BUILD_DIR)
	verilator $(VERILATOR_BUILD_FLAGS) --Mdir $(MASKED_REGISTER_OBJ_DIR) \
		--top-module c256_masked_register_file $(VERIFICATION_DEFINES) \
		$(MASKED_REGISTER_RTL) sim/c256_masked_register_file_main.cpp

$(MASKED_CORE_SIM): $(MASKED_CORE_RTL) sim/c256_masked_core_main.cpp Makefile
	mkdir -p $(BUILD_DIR)
	verilator $(VERILATOR_BUILD_FLAGS) --Mdir $(MASKED_CORE_OBJ_DIR) \
		--top-module c256_masked_core $(VERIFICATION_DEFINES) \
		$(MASKED_CORE_RTL) sim/c256_masked_core_main.cpp

$(MASKED_SHELL_SIM): $(MASKED_SHELL_RTL) \
		sim/c256_masked_fpga_shell_main.cpp Makefile
	mkdir -p $(BUILD_DIR)
	verilator $(VERILATOR_BUILD_FLAGS) --Mdir $(MASKED_SHELL_OBJ_DIR) \
		--top-module c256_masked_fpga_shell $(VERIFICATION_DEFINES) \
		$(MASKED_SHELL_RTL) sim/c256_masked_fpga_shell_main.cpp

$(MASKED_BOARD_SIM): $(MASKED_BOARD_RTL) \
		sim/c256_masked_board_transport_main.cpp Makefile
	mkdir -p $(BUILD_DIR)
	verilator $(VERILATOR_BUILD_FLAGS) --Mdir $(MASKED_BOARD_OBJ_DIR) \
		--top-module c256_masked_board_transport $(VERIFICATION_DEFINES) \
		$(MASKED_BOARD_RTL) sim/c256_masked_board_transport_main.cpp

rtl-test: $(RTL_SIM) $(CORE_SIM) $(MACHINE_SIM) $(MASKED_SIM) \
		$(MASKED_REGISTER_SIM) $(MASKED_CORE_SIM) $(MASKED_SHELL_SIM) \
		$(MASKED_BOARD_SIM)
	python3 tests/differential.py $(RTL_SIM)
	python3 tests/core_differential.py $(CORE_SIM)
	python3 tests/integrity_faults.py $(CORE_SIM)
	python3 tests/wipe.py $(CORE_SIM)
	python3 tests/machine.py $(MACHINE_SIM)
	$(MASKED_SIM)
	$(MASKED_REGISTER_SIM)
	$(MASKED_CORE_SIM)
	$(MASKED_SHELL_SIM)
	$(MASKED_BOARD_SIM)

$(BUILD_DIR)/c256_exec.smt2: rtl/c256_exec.sv formal/c256_exec_formal.sv
	mkdir -p $(BUILD_DIR)
	yosys -q -p 'read_verilog -formal -sv $^; prep -top c256_exec_formal; write_smt2 -wires $@'

formal: $(BUILD_DIR)/c256_exec.smt2
	yosys -q -p 'read_verilog -formal -sv rtl/c256_byte_assembler.sv formal/c256_byte_assembler_formal.sv; prep -top c256_byte_assembler_formal; async2sync; clk2fflogic; opt_clean; write_smt2 -wires $(BUILD_DIR)/c256_byte_assembler.smt2'
	yosys-smtbmc -s z3 -t 12 --presat $(BUILD_DIR)/c256_byte_assembler.smt2
	yosys-smtbmc -s z3 -i -t 4 --presat $(BUILD_DIR)/c256_byte_assembler.smt2
	python3 tests/byte_assembler_formal_mutation.py
	yosys -q -p 'read_verilog -formal -sv formal/c256_masked_core_shell_contract.sv rtl/c256_byte_assembler.sv rtl/c256_masked_fpga_shell_control.sv rtl/c256_masked_fpga_shell_state.sv rtl/c256_masked_fpga_shell.sv formal/c256_masked_fpga_shell_formal.sv; prep -top c256_masked_fpga_shell_formal; async2sync; clk2fflogic; opt_clean; write_smt2 -wires $(BUILD_DIR)/c256_masked_fpga_shell.smt2'
	yosys-smtbmc -s z3 -t 12 --presat $(BUILD_DIR)/c256_masked_fpga_shell.smt2
	yosys-smtbmc -s z3 -i -t 4 --presat $(BUILD_DIR)/c256_masked_fpga_shell.smt2
	yosys -q -p 'read_verilog -formal -sv formal/c256_masked_fpga_shell_board_contract.sv rtl/c256_board_transport_control.sv rtl/c256_board_transport_state.sv rtl/c256_masked_board_transport.sv formal/c256_masked_board_transport_formal.sv; prep -top c256_masked_board_transport_formal; async2sync; clk2fflogic; opt_clean; write_smt2 -wires $(BUILD_DIR)/c256_masked_board_transport.smt2'
	yosys-smtbmc -s z3 -t 12 --presat $(BUILD_DIR)/c256_masked_board_transport.smt2
	yosys-smtbmc -s z3 -i -t 4 --presat $(BUILD_DIR)/c256_masked_board_transport.smt2
	python3 tests/board_transport_formal_mutation.py
	yosys-smtbmc -s z3 -t 1 $(BUILD_DIR)/c256_exec.smt2
	yosys -q -p 'read_verilog -formal -sv rtl/c256_decode.sv formal/c256_decode_formal.sv; prep -top c256_decode_formal; write_smt2 -wires $(BUILD_DIR)/c256_decode.smt2'
	yosys-smtbmc -s z3 -t 1 $(BUILD_DIR)/c256_decode.smt2
	yosys -q -p 'read_verilog -formal -sv rtl/c256_integrity.sv rtl/c256_integrity_check.sv formal/c256_integrity_formal.sv; prep -top c256_integrity_formal; write_smt2 -wires $(BUILD_DIR)/c256_integrity.smt2'
	yosys-smtbmc -s z3 -t 1 $(BUILD_DIR)/c256_integrity.smt2
	yosys -q -p 'read_verilog -formal -sv rtl/c256_control.sv formal/c256_control_formal.sv; prep -top c256_control_formal; write_smt2 -wires $(BUILD_DIR)/c256_control.smt2'
	yosys-smtbmc -s z3 -t 1 $(BUILD_DIR)/c256_control.smt2
	yosys -q -p 'read_verilog -formal -sv rtl/c256_masked_and_comb.sv formal/c256_masked_and_comb_formal.sv; prep -top c256_masked_and_comb_formal; write_smt2 -wires $(BUILD_DIR)/c256_masked_and_comb.smt2'
	yosys-smtbmc -s z3 -t 1 $(BUILD_DIR)/c256_masked_and_comb.smt2
	yosys -q -p 'read_verilog -formal -sv $(MASKED_AND_RTL) formal/c256_masked_and_formal.sv; prep -top c256_masked_and_formal; async2sync; clk2fflogic; opt_clean; write_smt2 -wires $(BUILD_DIR)/c256_masked_and.smt2'
	yosys-smtbmc -s z3 -t 8 --presat $(BUILD_DIR)/c256_masked_and.smt2
	yosys -q -p 'read_verilog -formal -sv rtl/c256_masked_exec.sv formal/c256_masked_exec_formal.sv; prep -top c256_masked_exec_formal; write_smt2 -wires $(BUILD_DIR)/c256_masked_exec.smt2'
	yosys-smtbmc -s z3 -t 1 $(BUILD_DIR)/c256_masked_exec.smt2
	yosys -q -p 'read_verilog -formal -sv rtl/c256_decode.sv rtl/c256_masked_decode.sv formal/c256_masked_decode_formal.sv; prep -top c256_masked_decode_formal; write_smt2 -wires $(BUILD_DIR)/c256_masked_decode.smt2'
	yosys-smtbmc -s z3 -t 1 $(BUILD_DIR)/c256_masked_decode.smt2
	yosys -q -p 'read_verilog -formal -sv formal/c256_masked_register_file_contract.sv formal/c256_masked_and_contract.sv rtl/c256_decode.sv rtl/c256_control.sv rtl/c256_masked_decode.sv rtl/c256_masked_exec.sv rtl/c256_masked_core_step.sv rtl/c256_masked_core_state.sv rtl/c256_masked_core.sv formal/c256_masked_core_formal.sv; prep -top c256_masked_core_formal; async2sync; clk2fflogic; opt_clean; write_smt2 -wires $(BUILD_DIR)/c256_masked_core.smt2'
	yosys-smtbmc -s z3 -t 12 --presat $(BUILD_DIR)/c256_masked_core.smt2
	yosys -q -p 'read_verilog -formal -sv rtl/c256_wipe_control.sv formal/c256_wipe_control_formal.sv; prep -top c256_wipe_control_formal; async2sync; clk2fflogic; opt_clean; write_smt2 -wires $(BUILD_DIR)/c256_wipe_control.smt2'
	yosys-smtbmc -s z3 -t 12 --presat $(BUILD_DIR)/c256_wipe_control.smt2
	yosys-smtbmc -s z3 -i -t 4 --presat $(BUILD_DIR)/c256_wipe_control.smt2
	yosys -q -p 'read_verilog -formal -sv rtl/c256_wipe_control.sv formal/c256_wipe_control_formal.sv; chparam -set ADDR_WIDTH 8 c256_wipe_control_formal; prep -top c256_wipe_control_formal; async2sync; clk2fflogic; opt_clean; write_smt2 -wires $(BUILD_DIR)/c256_wipe_control_8.smt2'
	yosys-smtbmc -s z3 -t 12 --presat $(BUILD_DIR)/c256_wipe_control_8.smt2
	yosys-smtbmc -s z3 -i -t 4 --presat $(BUILD_DIR)/c256_wipe_control_8.smt2
	yosys -q -p 'read_verilog -formal -sv rtl/c256_protected_register.sv formal/c256_protected_register_formal.sv; prep -top c256_protected_register_formal; async2sync; clk2fflogic; opt_clean; write_smt2 -wires $(BUILD_DIR)/c256_protected_register.smt2'
	yosys-smtbmc -s z3 -t 12 --presat $(BUILD_DIR)/c256_protected_register.smt2
	yosys-smtbmc -s z3 -i -t 4 --presat $(BUILD_DIR)/c256_protected_register.smt2
	yosys -q -p 'read_verilog -formal -sv $(REGISTER_WRITE_FORMAL_RTL); prep -top c256_register_file_write_logic_formal; write_smt2 -wires $(BUILD_DIR)/c256_register_file_write_logic.smt2'
	yosys-smtbmc -s z3 -t 1 $(BUILD_DIR)/c256_register_file_write_logic.smt2
	yosys -q -p 'read_verilog -formal -sv $(REGISTER_SLOT_FORMAL_RTL); prep -top c256_register_file_slot_formal; async2sync; clk2fflogic; opt_clean; write_smt2 -wires $(BUILD_DIR)/c256_register_file_slot.smt2'
	yosys-smtbmc -s z3 -t 12 --presat $(BUILD_DIR)/c256_register_file_slot.smt2
	yosys-smtbmc -s z3 -i -t 4 --presat $(BUILD_DIR)/c256_register_file_slot.smt2
	yosys -q -p 'read_verilog -formal -DC256_VERIFICATION -sv $(MASKED_REGISTER_CONTROL_FORMAL_RTL); prep -top c256_masked_register_file_formal; async2sync; clk2fflogic; opt_clean; write_smt2 -wires $(BUILD_DIR)/c256_masked_register_file.smt2'
	yosys-smtbmc -s z3 -t 12 --presat $(BUILD_DIR)/c256_masked_register_file.smt2
	yosys-smtbmc -s z3 -i -t 4 --presat $(BUILD_DIR)/c256_masked_register_file.smt2
	python3 tests/masked_register_formal_mutation.py
	yosys -q -p 'read_verilog -formal -sv formal/c256_wide_integrity_contract.sv rtl/c256_wipe_control.sv rtl/c256_data_memory.sv formal/c256_data_memory_formal.sv; prep -top c256_data_memory_formal; async2sync; clk2fflogic; opt_clean; write_smt2 -wires $(BUILD_DIR)/c256_data_memory.smt2'
	yosys-smtbmc -s z3 -t 6 --presat $(BUILD_DIR)/c256_data_memory.smt2
	yosys -q -p 'read_verilog -formal -sv formal/c256_exec_contract.sv rtl/c256_decode.sv rtl/c256_control.sv formal/c256_register_file_contract.sv rtl/c256_core.sv formal/c256_core_formal.sv; prep -top c256_core_formal; async2sync; clk2fflogic; opt_clean; write_smt2 -wires $(BUILD_DIR)/c256_core.smt2'
	yosys-smtbmc -s z3 -t 10 --presat $(BUILD_DIR)/c256_core.smt2

z3:
	python3 formal/prove_isa.py
	python3 formal/prove_integrity.py
	python3 formal/prove_masked_and_probing.py

equivalence:
	python3 tests/synth_equivalence.py

$(MASKED_CORE_NETLIST): $(MASKED_CORE_RTL) Makefile
	mkdir -p $(BUILD_DIR)
	yosys -q -p 'read_verilog -sv $(MASKED_CORE_RTL); synth -top c256_masked_core -flatten; check -assert; write_json $@'

netlist: $(MASKED_CORE_NETLIST)
	python3 formal/check_netlist_separation.py $(MASKED_CORE_NETLIST)
	python3 tests/netlist_separation.py $(MASKED_CORE_NETLIST)

$(MASKED_CORE_ICE40_NETLIST): $(MASKED_CORE_RTL) Makefile
	mkdir -p $(BUILD_DIR)
	yosys -q -p 'read_verilog -sv $(MASKED_CORE_RTL); synth_ice40 -top c256_masked_core -json $@; check -assert'

ice40: $(MASKED_CORE_ICE40_NETLIST)
	python3 formal/check_netlist_separation.py --technology ice40 $(MASKED_CORE_ICE40_NETLIST)
	python3 tests/netlist_separation.py --technology ice40 $(MASKED_CORE_ICE40_NETLIST)

$(MASKED_CORE_ECP5_NETLIST): $(MASKED_CORE_RTL) Makefile
	mkdir -p $(BUILD_DIR)
	yosys -q -p 'read_verilog -sv $(MASKED_CORE_RTL); synth_ecp5 -noabc9 -nowidelut -top c256_masked_core -json $@; check -assert'

ecp5: $(MASKED_CORE_ECP5_NETLIST)
	python3 formal/check_netlist_separation.py --technology ecp5 $(MASKED_CORE_ECP5_NETLIST)
	python3 tests/netlist_separation.py --technology ecp5 $(MASKED_CORE_ECP5_NETLIST)
	python3 formal/check_ecp5_planning.py $(MASKED_CORE_ECP5_NETLIST)
	python3 tests/ecp5_planning.py $(MASKED_CORE_ECP5_NETLIST)

$(MASKED_SHELL_ECP5_NETLIST): $(MASKED_SHELL_RTL) Makefile
	mkdir -p $(BUILD_DIR)
	yosys -q -p 'read_verilog -sv $(MASKED_SHELL_RTL); synth_ecp5 -noabc9 -nowidelut -top c256_masked_fpga_shell -json $@; check -assert'

ecp5-shell: $(MASKED_SHELL_ECP5_NETLIST)
	python3 formal/check_netlist_separation.py --technology ecp5 --top c256_masked_fpga_shell $(MASKED_SHELL_ECP5_NETLIST)
	python3 tests/netlist_separation.py --technology ecp5 --top c256_masked_fpga_shell $(MASKED_SHELL_ECP5_NETLIST)
	python3 formal/check_ecp5_planning.py --top c256_masked_fpga_shell $(MASKED_SHELL_ECP5_NETLIST)
	python3 tests/ecp5_planning.py --top c256_masked_fpga_shell $(MASKED_SHELL_ECP5_NETLIST)

$(MASKED_BOARD_ECP5_NETLIST): $(MASKED_BOARD_RTL) Makefile
	mkdir -p $(BUILD_DIR)
	yosys -q -p 'read_verilog -sv $(MASKED_BOARD_RTL); synth_ecp5 -noabc9 -nowidelut -top c256_masked_board_transport -json $@; check -assert'

ecp5-board: $(MASKED_BOARD_ECP5_NETLIST)
	python3 formal/check_netlist_separation.py --technology ecp5 --top c256_masked_board_transport $(MASKED_BOARD_ECP5_NETLIST)
	python3 tests/netlist_separation.py --technology ecp5 --top c256_masked_board_transport $(MASKED_BOARD_ECP5_NETLIST)
	python3 formal/check_ecp5_planning.py --top c256_masked_board_transport $(MASKED_BOARD_ECP5_NETLIST)
	python3 tests/ecp5_planning.py --top c256_masked_board_transport $(MASKED_BOARD_ECP5_NETLIST)

c256-board-constraints: $(C256_BOARD_MANIFEST) $(C256_BOARD_PIN_FACTS) \
		$(C256_BOARD_CONSTRAINTS) formal/check_c256_board.py tests/c256_board.py
	python3 formal/check_c256_board.py $(C256_BOARD_MANIFEST) \
		$(C256_BOARD_PIN_FACTS) --check $(C256_BOARD_CONSTRAINTS)
	python3 tests/c256_board.py

c256-board-constraints-update: $(C256_BOARD_MANIFEST) $(C256_BOARD_PIN_FACTS) \
		formal/check_c256_board.py
	python3 formal/check_c256_board.py $(C256_BOARD_MANIFEST) \
		$(C256_BOARD_PIN_FACTS) --emit $(C256_BOARD_CONSTRAINTS)

$(C256_BOARD_PACK_REPORT): $(MASKED_BOARD_ECP5_NETLIST) \
		$(C256_BOARD_CONSTRAINTS) formal/check_c256_board_route.py Makefile
	nextpnr-ecp5 --85k --package CABGA381 --speed 6 \
		--json $(MASKED_BOARD_ECP5_NETLIST) --lpf $(C256_BOARD_CONSTRAINTS) \
		--freq 25 --seed 1 --pack-only --report $@
	python3 formal/check_c256_board_route.py --pack-only $@

c256-board-pack: c256-board-constraints $(C256_BOARD_PACK_REPORT)

c256-board-route-audit: formal/check_c256_board_route.py tests/c256_board_route.py
	python3 tests/c256_board_route.py

$(C256_BOARD_ROUTE_STAMP): $(MASKED_BOARD_ECP5_NETLIST) \
		$(C256_BOARD_CONSTRAINTS) formal/check_c256_board_route.py Makefile
	mkdir -p $(BUILD_DIR)
	nextpnr-ecp5 --85k --package CABGA381 --speed 6 \
		--json $(MASKED_BOARD_ECP5_NETLIST) --lpf $(C256_BOARD_CONSTRAINTS) \
		--freq 25 --seed 1 --threads $(C256_BOARD_THREADS) \
		--router $(C256_BOARD_ROUTER) --timing-allow-fail \
		--textcfg $(C256_BOARD_ROUTE_CONFIG) --report $(C256_BOARD_ROUTE_REPORT) \
		--write $(C256_BOARD_ROUTE_JSON) --sdf $(C256_BOARD_ROUTE_SDF) \
		--placed-svg $(C256_BOARD_PLACED_SVG) \
		--routed-svg $(C256_BOARD_ROUTED_SVG) --log $(C256_BOARD_ROUTE_LOG)
	python3 formal/check_c256_board_route.py $(C256_BOARD_ROUTE_REPORT)
	test -s $(C256_BOARD_ROUTE_CONFIG)
	test -s $(C256_BOARD_ROUTE_JSON)
	test -s $(C256_BOARD_ROUTE_SDF)
	touch $@

c256-board-route: c256-board-constraints c256-board-route-audit $(C256_BOARD_ROUTE_STAMP)

c256-board-timing: c256-board-route
	python3 formal/check_c256_board_route.py --require-fmax $(C256_BOARD_ROUTE_REPORT)

c256-board-bitstream: c256-board-timing
	ecppack --compress --freq 62 $(C256_BOARD_ROUTE_CONFIG) $(C256_BOARD_BITSTREAM)
	test -s $(C256_BOARD_BITSTREAM)

clean:
	rm -rf $(BUILD_DIR) target
