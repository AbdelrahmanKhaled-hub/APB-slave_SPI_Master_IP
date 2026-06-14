# =============================================================================
# Makefile - UVM SPI Master Verification Project
# =============================================================================

SIMULATOR   ?= questa
SEED        ?= 0
TEST        ?= sanity_test
WAVES       ?= 0
BONUS_TEST  ?= ral_hw_reset_test

# ---- Paths ------------------------------------------------------------------
PROJ_ROOT   ?= H:/senior2_2nd_term/Randomization_working/final_project_student_team_18
HARNESS     ?= $(PROJ_ROOT)/harness
STUDENT_TB  ?= .

# ---- DUT sources ------------------------------------------------------------
DUT_SRCS    ?= \
  $(PROJ_ROOT)/golden_rtl/spi_core.sv \
  $(PROJ_ROOT)/golden_rtl/apb_regfile.sv \
  $(PROJ_ROOT)/golden_rtl/spi_master.sv

DUT_SRC     ?=
EFF_DUT_SRCS = $(if $(strip $(DUT_SRC)),$(DUT_SRC),$(DUT_SRCS))

# ---- Student source lists ---------------------------------------------------
ENV_SRCS    = $(STUDENT_TB)/env/spi_pkg.sv
SEQ_SRCS    = $(STUDENT_TB)/sequences/spi_seq_pkg.sv
ASSERT_SRCS = $(STUDENT_TB)/assertions/spi_sva.sv
TEST_SRCS   = $(STUDENT_TB)/tests/spi_test_pkg.sv
TB_SRCS     = $(STUDENT_TB)/tb/tb_top.sv

INC_DIRS    = \
  +incdir+$(HARNESS) \
  +incdir+$(STUDENT_TB) \
  +incdir+$(STUDENT_TB)/env \
  +incdir+$(STUDENT_TB)/sequences \
  +incdir+$(STUDENT_TB)/tests \
  +incdir+$(STUDENT_TB)/assertions \
  +incdir+$(STUDENT_TB)/tb

# ---- Regression list (kept for grader compatibility) -----------------------
REGRESSION_TESTS = \
  sanity_test \
  reg_access_test \
  mode_coverage_test \
  width_coverage_test \
  fifo_stress_test \
  interrupt_test \
  clk_div_corner_test \
  loopback_test \
  delay_transfer_test \
  error_injection_test

# 1 seed: all 10 sub-tests run inside one vsim via full_regression_test
REGRESSION_SEEDS ?= 1

VLOG_FLAGS  = -sv -timescale=1ns/1ps +acc=rn +define+SIM $(INC_DIRS) -L mtiUvm
COV_FLAG    = +cover=bcestf

# ---------------------------------------------------------------------------
compile:
	@mkdir -p build
	vlib work
	@echo "--- Compiling DUT with Coverage ---"
	vlog $(VLOG_FLAGS) $(COV_FLAG) $(EFF_DUT_SRCS)
	@echo "--- Compiling TB and Harness without Coverage ---"
	vlog $(VLOG_FLAGS) \
	   $(HARNESS)/apb_if.sv \
	   $(HARNESS)/spi_if.sv \
	   $(STUDENT_TB)/tb/reset_if.sv \
	   $(HARNESS)/dut_wrapper.sv \
	   $(ASSERT_SRCS) \
	   $(ENV_SRCS) \
	   $(SEQ_SRCS) \
	   $(TEST_SRCS) \
	   $(TB_SRCS)

# ---------------------------------------------------------------------------
# Run a single named test (unchanged - used by grader for individual tests)
# ---------------------------------------------------------------------------
run: compile
	vsim -c -coverage -L mtiUvm work.tb_top \
	     -do "coverage save -onexit cov_$(TEST)_$(SEED).ucdb; run -all; quit -f" \
	     +UVM_TESTNAME=$(TEST) +TESTNAME=$(TEST) +SEED=$(SEED) \
	     +UVM_NO_RELNOTES \
	     $(if $(filter 1,$(WAVES)),-wlf waves_$(TEST)_$(SEED).wlf,)

# ---------------------------------------------------------------------------
# run_bonus: grading-contract target for RAL test (stub)
# ---------------------------------------------------------------------------
run_bonus: compile
	vsim -c -L mtiUvm work.tb_top \
	     -do "run -all; quit -f" \
	     +UVM_TESTNAME=$(BONUS_TEST) +TESTNAME=$(BONUS_TEST) \
	     +UVM_NO_RELNOTES +SEED=$(SEED)


# Makefile - Single-Command Regression
SEED_LIST := $(shell seq 1 $(REGRESSION_SEEDS))


regress: compile
	@mkdir -p build
	@echo "=== Starting Full Verification Suite ==="
	@rm -f build/*.ucdb
	
	@echo "--- 1. Running Directed Suite (Baseline) ---"
	vsim -c -coverage -L mtiUvm work.tb_top \
		 -do "coverage save -onexit build/cov_directed.ucdb; run -all; quit -f" \
		 +UVM_TESTNAME=full_regression_test \
		 +UVM_NO_RELNOTES \
		 > build/log_directed.log 2>&1
	
	@echo "--- 2. Running Randomized Stress Suite ($(REGRESSION_SEEDS) Seeds) ---"
	$(foreach i, $(SEED_LIST), \
		echo "Running Seed $(i)..."; \
		vsim -c -coverage -L mtiUvm work.tb_top \
			 -do "coverage save -onexit build/cov_stress_$(i).ucdb; run -all; quit -f" \
			 +UVM_TESTNAME=random_stress_test \
			 -sv_seed $(i) \
			 +RANDOMIZE_DATA=1 \
			 +UVM_NO_RELNOTES \
			 > build/log_stress_$(i).log 2>&1 || true; \
	)
	
	@echo "--- 3. Merging Coverage ---"
	vcover merge -out build/merged.ucdb build/cov_directed.ucdb build/cov_stress_*.ucdb
	
	@echo ""
	@echo "============================================================"
	@echo "                FINAL VERIFICATION REPORT"
	@echo "============================================================"
	
	@echo "[DIRECTED SUITE (FULL REGRESSION)]"
	@# Extract only the test pass/fail lines from the directed log
	@grep -E "\[TEST_PASSED\]|\[TEST_FAILED\]" build/log_directed.log || true
	
	@echo ""
	@echo "[RANDOM STRESS SUITE]"
	@# Extract pass/fail status from all stress seeds
	@grep -E "\[TEST_PASSED\]|\[TEST_FAILED\]" build/log_stress_*.log || true
	
	@echo ""
	@echo "[UVM REPORT SUMMARY]"
	@# Grab the UVM summary from the directed log only to keep the terminal clean
	@sed -n '/--- UVM Report Summary ---/,/Note: \$$finish/p' build/log_directed.log || true
	@echo "============================================================"

# ---------------------------------------------------------------------------
cov:
	@if [ -f build/merged.ucdb ]; then \
	    vcover report -details build/merged.ucdb > coverage_report.txt ; \
	    echo "Coverage report written to coverage_report.txt" ; \
	    grep -E "Total Coverage:|Functional Coverage:" coverage_report.txt | tail -2 ; \
	else \
	    echo "No merged.ucdb - run 'make regress' first" ; exit 1 ; \
	fi

# ---------------------------------------------------------------------------
clean:
	rm -rf work build *.wlf *.vstf *.ucdb transcript coverage_report.txt

.PHONY: compile run run_bonus regress cov clean
