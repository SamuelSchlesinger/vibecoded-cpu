.PHONY: test rust-test rust-lint rtl-test formal z3 lint clean

BUILD_DIR := build
INTEGRITY_RTL := rtl/c256_integrity.sv rtl/c256_integrity_check.sv \
	rtl/c256_wide_integrity_encode.sv rtl/c256_wide_integrity_check.sv
CORE_RTL := $(INTEGRITY_RTL) rtl/c256_exec.sv rtl/c256_decode.sv \
	rtl/c256_control.sv rtl/c256_protected_register.sv \
	rtl/c256_register_file.sv rtl/c256_core.sv
OBJ_DIR := $(BUILD_DIR)/obj_dir
RTL_SIM := $(OBJ_DIR)/Vc256_exec
CORE_OBJ_DIR := $(BUILD_DIR)/core_obj_dir
CORE_SIM := $(CORE_OBJ_DIR)/Vc256_core

test: rust-lint rust-test lint rtl-test formal z3

rust-lint:
	cargo fmt -- --check
	cargo clippy --all-targets -- -D warnings
	python3 -m compileall -q formal tests

rust-test:
	cargo test --all-targets

lint:
	verilator --lint-only --Wall --Wno-fatal --top-module c256_core \
		$(CORE_RTL)

$(RTL_SIM): rtl/c256_exec.sv sim/c256_exec_main.cpp Makefile
	mkdir -p $(BUILD_DIR)
	verilator --cc --exe --build --Mdir $(OBJ_DIR) --top-module c256_exec \
		-CFLAGS -Wno-unknown-warning-option rtl/c256_exec.sv sim/c256_exec_main.cpp

$(CORE_SIM): $(CORE_RTL) sim/c256_core_main.cpp Makefile
	mkdir -p $(BUILD_DIR)
	verilator --cc --exe --build --Mdir $(CORE_OBJ_DIR) --top-module c256_core \
		-DC256_VERIFICATION -DC256_FAULT_INJECTION -CFLAGS -Wno-unknown-warning-option \
		$(CORE_RTL) \
		sim/c256_core_main.cpp

rtl-test: $(RTL_SIM) $(CORE_SIM)
	python3 tests/differential.py $(RTL_SIM)
	python3 tests/core_differential.py $(CORE_SIM)
	python3 tests/integrity_faults.py $(CORE_SIM)

$(BUILD_DIR)/c256_exec.smt2: rtl/c256_exec.sv formal/c256_exec_formal.sv
	mkdir -p $(BUILD_DIR)
	yosys -q -p 'read_verilog -formal -sv $^; prep -top c256_exec_formal; write_smt2 -wires $@'

formal: $(BUILD_DIR)/c256_exec.smt2
	yosys-smtbmc -s z3 -t 1 $(BUILD_DIR)/c256_exec.smt2
	yosys -q -p 'read_verilog -formal -sv rtl/c256_decode.sv formal/c256_decode_formal.sv; prep -top c256_decode_formal; write_smt2 -wires $(BUILD_DIR)/c256_decode.smt2'
	yosys-smtbmc -s z3 -t 1 $(BUILD_DIR)/c256_decode.smt2
	yosys -q -p 'read_verilog -formal -sv rtl/c256_integrity.sv rtl/c256_integrity_check.sv formal/c256_integrity_formal.sv; prep -top c256_integrity_formal; write_smt2 -wires $(BUILD_DIR)/c256_integrity.smt2'
	yosys-smtbmc -s z3 -t 1 $(BUILD_DIR)/c256_integrity.smt2
	yosys -q -p 'read_verilog -formal -sv rtl/c256_control.sv formal/c256_control_formal.sv; prep -top c256_control_formal; write_smt2 -wires $(BUILD_DIR)/c256_control.smt2'
	yosys-smtbmc -s z3 -t 1 $(BUILD_DIR)/c256_control.smt2
	yosys -q -p 'read_verilog -formal -sv rtl/c256_protected_register.sv formal/c256_protected_register_formal.sv; prep -top c256_protected_register_formal; async2sync; clk2fflogic; opt_clean; write_smt2 -wires $(BUILD_DIR)/c256_protected_register.smt2'
	yosys-smtbmc -s z3 -t 12 --presat $(BUILD_DIR)/c256_protected_register.smt2
	yosys-smtbmc -s z3 -i -t 4 --presat $(BUILD_DIR)/c256_protected_register.smt2
	yosys -q -p 'read_verilog -formal -sv formal/c256_exec_contract.sv rtl/c256_decode.sv rtl/c256_control.sv formal/c256_register_file_contract.sv rtl/c256_core.sv formal/c256_core_formal.sv; prep -top c256_core_formal; async2sync; clk2fflogic; opt_clean; write_smt2 -wires $(BUILD_DIR)/c256_core.smt2'
	yosys-smtbmc -s z3 -t 10 --presat $(BUILD_DIR)/c256_core.smt2

z3:
	python3 formal/prove_isa.py
	python3 formal/prove_integrity.py

clean:
	rm -rf $(BUILD_DIR) target
