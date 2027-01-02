
# COUNTER flow: lint, simulate, synthesize, gate-level simulate.
# Run "make help" in this directory.
#
# Reading guide
#   target: prerequisites     Make runs the recipe only if a prerequisite is
#       recipe                newer than the target file.
#   VAR ?= x                  default, can be overridden: make sim VAR=y
#   $@ = target   $< = first prerequisite   $* = text matched by %
#   .PHONY                    a command name, not a file: always runs
#   .done files               empty "stamp" files recording that a step succeeded

SHELL       := /bin/bash
.SHELLFLAGS := -o pipefail -c
.DELETE_ON_ERROR:

# ---------------- User options ----------------
WIDTH   ?= 8
TEST    ?= all
GUI     ?= 0
WAVES   ?= 0
NTESTS  ?= 20000
SEED    ?= 1
EXH_MAX ?= 8
PART    ?= xc7a35tcpg236-1
PERIOD  ?= 10
WIDTHS  ?= 2 4 8 12 32 64
JOBS    ?= 2

# ---------------- Design ----------------
ROOT     := $(abspath $(dir $(lastword $(MAKEFILE_LIST)))/..)
TOP      := counter
RTL      := $(ROOT)/rtl/*.v
TB_FILE  ?= $(ROOT)/tb/tb_counter.sv
TB_TOP   ?= tb_counter
PASS_STR ?= TEST PASSED
override TB_FILE := $(abspath $(TB_FILE))
# Testcase files, one per test, included by the testbench
TEST_DIR   := $(dir $(TB_FILE))tests
TEST_FILES := $(wildcard $(TEST_DIR)/*.svh)

# Each width has its own directories, so parallel runs do not collide.
WORK  := $(ROOT)/work
SIM   := $(WORK)/sim_w$(WIDTH)
GATE  := $(WORK)/gate_w$(WIDTH)
SYN   := $(WORK)/synth_w$(WIDTH)

XSIM_ARGS := -testplusarg TEST=$(TEST) -testplusarg NTESTS=$(NTESTS) -testplusarg SEED=$(SEED) -testplusarg EXH_MAX=$(EXH_MAX)

.PHONY: help lint sim list-tests waves regress synth synth-sweep gatesim schematic all clean need-display FORCE
.DEFAULT_GOAL := help

help:
	@echo "Usage: make <target> [VAR=value ...]"
	@echo ""
	@echo "  lint         static RTL checks (Verilator)"
	@echo "  sim          run the testbench        GUI=1 opens the waveform window"
	@echo "                                    TEST=name runs one testcase (default: all)"
	@echo "  list-tests   show the testcase names"
	@echo "  waves        reopen waves saved by: make sim WAVES=1"
	@echo "  regress      sim for every width in WIDTHS"
	@echo "  synth        synthesize, write reports and netlist"
	@echo "  synth-sweep  synth for every width in WIDTHS"
	@echo "  gatesim      run the testbench on the synthesized netlist"
	@echo "  schematic    open the synthesized design in Vivado"
	@echo "  all          lint, sim, synth, gatesim for one WIDTH"
	@echo "  clean        delete $(WORK)"
	@echo ""
	@echo "  TEST=$(TEST)  WIDTH=$(WIDTH)  GUI=$(GUI)  WAVES=$(WAVES)  NTESTS=$(NTESTS)  SEED=$(SEED)  EXH_MAX=$(EXH_MAX)"
	@echo "  PART=$(PART)  PERIOD=$(PERIOD) (ns)  WIDTHS='$(WIDTHS)'  JOBS=$(JOBS)"
	@echo "  TB_FILE=$(TB_FILE)"
	@echo "  TB_TOP=$(TB_TOP)  PASS_STR='$(PASS_STR)' (text a passing testbench must print)"

# ---------------- Lint ----------------
# WIDTH (implicit resize) and UNUSED messages are shown but do not fail the run.
lint:
	verilator --lint-only -Wall -Wwarn-WIDTH -Wno-fatal --top-module $(TOP) \
	    -GWIDTH=$(WIDTH) +1800-2017ext+v $(RTL)

# ---------------- Rebuild when options change ----------------
# Make compares file times, not variables. Each .config file holds the options
# and is rewritten only when they differ, which triggers the steps below it.
define write_config
	@mkdir -p $(@D)
	@echo '$(1)' | cmp -s - $@ || echo '$(1)' > $@
endef
$(SIM)/.config: FORCE
	$(call write_config,$(TB_FILE) $(TB_TOP))
$(GATE)/.config: FORCE
	$(call write_config,$(TB_FILE) $(TB_TOP))
$(SYN)/.config: FORCE
	$(call write_config,$(PART) $(PERIOD))

# ---------------- Simulation: compile -> elaborate -> run ----------------
$(SIM)/.done: $(RTL) $(TB_FILE) $(TEST_FILES) $(SIM)/.config
	cd $(SIM) && xvlog -sv -i $(TEST_DIR) $(RTL) $(TB_FILE) -log xvlog.log
	cd $(SIM) && xelab $(TB_TOP) -s snap -generic_top WIDTH=$(WIDTH) -timescale 1ns/1ps -debug typical -log xelab.log
	@touch $@

# xsim exits with 0 even when a test fails, so the log decides pass or fail.
# $(1) = run directory
define run_sim
	@rm -f $(1)/run.log
	@echo 'log_wave -recursive *; run all' > $(1)/waves.tcl
	cd $(1) && xsim snap $(XSIM_ARGS) -log run.log \
	    $(if $(filter 1,$(WAVES)),-wdb waves.wdb -tclbatch waves.tcl,-runall)
	@if grep -qE '^(ERROR|FATAL|Error|Fatal)' $(1)/run.log || ! grep -qF '$(PASS_STR)' $(1)/run.log; then \
	    echo "FAIL: see $(1)/run.log"; exit 1; fi
endef

ifeq ($(GUI),1)
sim: need-display $(SIM)/.done
	@echo 'log_wave -recursive *; catch {add_wave /$(TB_TOP)/*}; run all' > $(SIM)/gui.tcl
	cd $(SIM) && xsim snap -gui $(XSIM_ARGS) -wdb waves.wdb -tclbatch gui.tcl -log gui.log
else
sim: $(SIM)/.done
	$(call run_sim,$(SIM))
endif

list-tests:
	@printf '%s\n' $(patsubst test_%,%,$(basename $(notdir $(TEST_FILES))))

waves: need-display
	@test -f $(SIM)/waves.wdb || { echo "No saved waves. Run: make sim WAVES=1 WIDTH=$(WIDTH)"; exit 1; }
	cd $(SIM) && xsim -gui waves.wdb

# ---------------- Synthesis ----------------
$(SYN)/.done: export RTL_FILES := $(RTL)
$(SYN)/.done: export XDC       := $(ROOT)/synth/*.xdc
$(SYN)/.done: export TOP       := $(TOP)
$(SYN)/.done: export PART      := $(PART)
$(SYN)/.done: export WIDTH     := $(WIDTH)
$(SYN)/.done: export PERIOD    := $(PERIOD)
$(SYN)/.done: $(RTL) $(ROOT)/synth/synth.tcl $(ROOT)/synth/*.xdc $(SYN)/.config
	@rm -f $(SYN)/summary.txt
	cd $(SYN) && vivado -mode batch -nojournal -log synth.log -source $(ROOT)/synth/synth.tcl
	@touch $@

synth: $(SYN)/.done
	@cat $(SYN)/summary.txt
	@echo "Reports: $(SYN)"

schematic: need-display $(SYN)/.done
	cd $(SYN) && echo 'show_schematic [get_cells]' > gui.tcl && \
	    vivado -mode gui -nojournal -nolog $(TOP).dcp -source gui.tcl

# ---------------- Gate-level simulation ----------------
# Same testbench, but the DUT is the netlist. glbl and unisims_ver are
# Xilinx's models of the FPGA cells.
$(GATE)/.done: $(SYN)/.done $(TB_FILE) $(TEST_FILES) $(GATE)/.config
	cd $(GATE) && xvlog -sv -i $(TEST_DIR) -d GATE_SIM $(SYN)/$(TOP)_netlist.v $(TB_FILE) -log xvlog.log
	cd $(GATE) && xelab $(TB_TOP) glbl -L unisims_ver -s snap -generic_top WIDTH=$(WIDTH) \
	    -timescale 1ns/1ps -debug typical -log xelab.log
	@touch $@

gatesim: $(GATE)/.done
	$(call run_sim,$(GATE))

# ---------------- Many widths ----------------
# -k keeps going after a failure so that every width is reported.
.PHONY: $(foreach w,$(WIDTHS),sim-w$(w) synth-w$(w))
$(foreach w,$(WIDTHS),sim-w$(w)): sim-w%:
	@mkdir -p $(WORK)/sim_w$*
	@rm -f $(WORK)/sim_w$*/run.log
	@$(MAKE) --no-print-directory sim WIDTH=$* GUI=0 > $(WORK)/sim_w$*/make.log 2>&1

$(foreach w,$(WIDTHS),synth-w$(w)): synth-w%:
	@mkdir -p $(WORK)/synth_w$*
	@$(MAKE) --no-print-directory synth WIDTH=$* > $(WORK)/synth_w$*/make.log 2>&1

regress:
	@$(MAKE) --no-print-directory -k -j$(JOBS) $(foreach w,$(WIDTHS),sim-w$(w)); rc=$$?; \
	echo "==== Regression ===="; \
	for w in $(WIDTHS); do \
	    grep -hE '^TEST (PASSED|FAILED)' $(WORK)/sim_w$$w/run.log 2>/dev/null \
	        || echo "NO RESULT WIDTH=$$w, see $(WORK)/sim_w$$w/make.log"; \
	done; exit $$rc

synth-sweep:
	@$(MAKE) --no-print-directory -k -j$(JOBS) $(foreach w,$(WIDTHS),synth-w$(w)); rc=$$?; \
	echo "==== Synthesis ($(PART)) ===="; \
	for w in $(WIDTHS); do \
	    cat $(WORK)/synth_w$$w/summary.txt 2>/dev/null \
	        || echo "NO RESULT WIDTH=$$w, see $(WORK)/synth_w$$w/make.log"; \
	done; exit $$rc

# ---------------- Misc ----------------
all:
	$(MAKE) lint
	$(MAKE) sim GUI=0
	$(MAKE) synth
	$(MAKE) gatesim

need-display:
	@test -n "$$DISPLAY" || { echo "No display. Connect with 'ssh -X' or use a remote desktop, then retry."; exit 1; }

clean:
	rm -rf $(WORK)
