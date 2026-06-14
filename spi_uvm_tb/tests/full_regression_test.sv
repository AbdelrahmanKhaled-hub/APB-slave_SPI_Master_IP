// =============================================================================
// full_regression_test.sv
// Runs all 10 mandatory tests sequentially in ONE vsim invocation.
// A full hardware reset (PRESETn pulse via reset_if) is applied between each
// sub-test so every test starts from an identical clean DUT state.
//
// Reset isolation guarantee:
//   1. APB cleanup: CTRL=0 (flushes FIFOs), SS_CTRL=0, INT_EN=0, W1C INT_STAT
//   2. PRESETn pulsed low for 8 PCLK cycles via reset_if (no 'force' needed)
//   3. Scoreboard error counter reset to 0 before each sub-test
//
// Usage:
//   make regress             <- runs full_regression_test (all 10 in one vsim)
//   make run TEST=sanity_test SEED=1  <- still works for individual tests
// =============================================================================

`ifndef FULL_REGRESSION_TEST_SV
`define FULL_REGRESSION_TEST_SV

// ---------------------------------------------------------------------------
// hw_reset_seq: APB cleanup then PRESETn pulse via reset_if
// ---------------------------------------------------------------------------
class hw_reset_seq extends apb_base_seq;
    `uvm_object_utils(hw_reset_seq)

    // Set by the test before starting this sequence
    virtual reset_if rst_vif;
    virtual apb_if   vif; // ADD THIS LINE!

    function new(string name = "hw_reset_seq");
        super.new(name);
    endfunction

    task body();
        // Step 1: APB cleanup (idles DUT so SVAs don't fire during reset)
        reg_write(8'h14, 32'h0);       // SS_CTRL = 0 (all SS_n deasserted)
        reg_write(8'h00, 32'h0);       // CTRL.EN = 0  (flushes FIFOs per spec R3)
        reg_write(8'h18, 32'h0);       // INT_EN  = 0
        reg_write(8'h1C, 32'h1F);      // INT_STAT W1C clear all sticky bits

        // Step 2: Idle APB bus before asserting reset
        @(vif.cb_master);
        vif.cb_master.psel    <= 0;
        vif.cb_master.penable <= 0;
        @(vif.cb_master);

        // Step 3: Assert PRESETn low via reset_if output port (not 'force')
        rst_vif.presetn = 1'b0;
        repeat(8) @(posedge rst_vif.pclk);  // hold for 8 PCLK cycles
        @(negedge rst_vif.pclk);            // release synchronously on falling edge
        rst_vif.presetn = 1'b1;

        // Step 4: Wait for DUT to stabilise after reset deassertion
        repeat(4) @(vif.cb_master);

        `uvm_info("HW_RST",
            "Hardware reset complete - DUT back at clean reset state", UVM_MEDIUM)
    endtask
endclass


// ---------------------------------------------------------------------------
// full_regression_test: runs all 10 sub-tests with reset between each
// ---------------------------------------------------------------------------
class full_regression_test extends spi_base_test;
    `uvm_component_utils(full_regression_test)

    int sub_pass = 0;
    int sub_fail = 0;

    // Persistent error baseline - updated after each sub-test
    int cumulative_uvm_errors = 0;

    virtual reset_if rst_vif;

    function new(string name, uvm_component parent);
        super.new(name, parent);
        test_name = "full_regression_test";
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        full_regression_test::type_id::set_inst_override(
            full_regression_test::get_type(), "*");
    endfunction

    function void connect_phase(uvm_phase phase);
        super.connect_phase(phase);
        if (!uvm_config_db #(virtual reset_if)::get(this, "", "rst_vif", rst_vif))
            `uvm_fatal("NO_RST_VIF",
                "full_regression_test: cannot get reset_if from config_db")
    endfunction

    // -----------------------------------------------------------------------
    // run_test_body: sequential sub-test execution
    // -----------------------------------------------------------------------
    task run_test_body(uvm_phase phase);
        run_sub_sanity();         do_hw_reset();
        run_sub_reg_access();     do_hw_reset();
        run_sub_mode_coverage();  do_hw_reset();
        run_sub_width_coverage(); do_hw_reset();
        run_sub_fifo_stress();    do_hw_reset();
        run_sub_interrupt();      do_hw_reset();
        run_sub_clk_div_corner(); do_hw_reset();
        run_sub_loopback();       do_hw_reset();
        run_sub_delay_transfer(); do_hw_reset();
        run_sub_error_injection();
        // No reset after last sub-test
    endtask

    // -----------------------------------------------------------------------
    // Hardware reset between sub-tests
    // -----------------------------------------------------------------------
    task do_hw_reset();
        hw_reset_seq rst_seq;
        rst_seq         = hw_reset_seq::type_id::create("rst_seq");
        rst_seq.rst_vif = rst_vif;

        rst_seq.vif     = m_env.m_apb_agent.m_drv.vif;

        rst_seq.start(m_env.m_apb_agent.m_seqr);

        // Reset scoreboard error counter so each sub-test is judged
        // purely on its own errors (isolation guarantee Layer 3)
        m_env.m_scoreboard.error_count = 0;

        m_env.m_scoreboard.reset_expected_state();
        // Baseline UVM error count at start of next sub-test
        begin
            uvm_report_server svr = uvm_report_server::get_server();
            cumulative_uvm_errors = svr.get_severity_count(UVM_ERROR);
        end

        `uvm_info("FULL_REG",
            "--- DUT reset done; scoreboard cleared; ready for next sub-test ---",
            UVM_NONE)
    endtask

    // -----------------------------------------------------------------------
    // Generic sub-test runner:
    // Forks APB + SPI sequences, reports [TEST_PASSED]/[TEST_FAILED]
    // -----------------------------------------------------------------------
    task run_sub(string tname, apb_base_seq apb_seq, spi_slave_seq spi_seq,
                 int extra_err_count = 0);
        uvm_report_server svr;
        int errs_before, errs_after, total_errs;

        svr         = uvm_report_server::get_server();
        errs_before = cumulative_uvm_errors;

        `uvm_info("FULL_REG", $sformatf(">>> Starting: %s", tname), UVM_NONE)

        run_parallel(apb_seq, spi_seq);

        errs_after  = svr.get_severity_count(UVM_ERROR);
        total_errs  = (errs_after - errs_before)
                    + extra_err_count;

        if (total_errs == 0) begin
            $display("[TEST_PASSED] %s", tname);
            sub_pass++;
        end else begin
            $display("[TEST_FAILED] %s errors=%0d", tname, total_errs);
            sub_fail++;
        end
    endtask

    // -----------------------------------------------------------------------
    // Sub-test: sanity_test
    // -----------------------------------------------------------------------
    task run_sub_sanity();
        sanity_test_seq apb_seq = sanity_test_seq::type_id::create("apb_seq");
        spi_slave_seq   spi_seq = spi_slave_seq::type_id::create("spi_seq");
        apb_seq.cov                            = get_cov();
        spi_seq.miso_pattern                   = 32'hA5A5_A5A5;
        spi_seq.mode                           = 2'b00;
        spi_seq.width                          = 2'b00;
        m_env.m_spi_agent.m_mon.mon_mode       = 2'b00;
        m_env.m_spi_agent.m_mon.mon_width      = 2'b00;
        m_env.m_spi_agent.m_mon.mon_lsb_first  = 1'b0;
        m_env.m_spi_agent.m_drv.miso_pattern   = 32'hA5A5_A5A5;
        run_sub("sanity_test", apb_seq, spi_seq);
    endtask

    // -----------------------------------------------------------------------
    // Sub-test: reg_access_test
    // (APB-only; no SPI transfers so we run the APB seq directly)
    // -----------------------------------------------------------------------
    task run_sub_reg_access();
        reg_access_seq apb_seq = reg_access_seq::type_id::create("apb_seq");
        uvm_report_server svr  = uvm_report_server::get_server();
        int errs_before, total_errs;

        apb_seq.cov  = get_cov();
        errs_before  = cumulative_uvm_errors;

        `uvm_info("FULL_REG", ">>> Starting: reg_access_test", UVM_NONE)
        apb_seq.start(m_env.m_apb_agent.m_seqr);

        total_errs = (svr.get_severity_count(UVM_ERROR) - errs_before)
                   + apb_seq.err_count
                   + m_env.m_scoreboard.error_count;

        if (total_errs == 0) begin
            $display("[TEST_PASSED] reg_access_test"); sub_pass++;
        end else begin
            $display("[TEST_FAILED] reg_access_test errors=%0d", total_errs); sub_fail++;
        end
    endtask

    // -----------------------------------------------------------------------
    // Sub-test: mode_coverage_test
    // -----------------------------------------------------------------------
    task run_sub_mode_coverage();
        mode_sweep_seq apb_seq = mode_sweep_seq::type_id::create("apb_seq");
        spi_slave_seq  spi_seq = spi_slave_seq::type_id::create("spi_seq");
        apb_seq.cov                          = get_cov();
        apb_seq.spi_mon = m_env.m_spi_agent.m_mon;
        spi_seq.miso_pattern                 = 32'hA5A5_A5A5;
        spi_seq.num_transfers                = 24;
        m_env.m_spi_agent.m_drv.miso_pattern = 32'hA5A5_A5A5;
        run_sub("mode_coverage_test", apb_seq, spi_seq);
    endtask

    // -----------------------------------------------------------------------
    // Sub-test: width_coverage_test
    // -----------------------------------------------------------------------
    task run_sub_width_coverage();
        width_test_seq apb_seq = width_test_seq::type_id::create("apb_seq");
        spi_slave_seq  spi_seq = spi_slave_seq::type_id::create("spi_seq");
        apb_seq.cov                          = get_cov();
        apb_seq.spi_mon                      = m_env.m_spi_agent.m_mon;
        spi_seq.miso_pattern                 = 32'hA5A5_A5A5;
        spi_seq.num_transfers                = 10;
        m_env.m_spi_agent.m_drv.miso_pattern = 32'hA5A5_A5A5;
        run_sub("width_coverage_test", apb_seq, spi_seq);
    endtask

    // -----------------------------------------------------------------------
    // Sub-test: fifo_stress_test
    // -----------------------------------------------------------------------
    task run_sub_fifo_stress();
        fifo_stress_seq apb_seq = fifo_stress_seq::type_id::create("apb_seq");
        spi_slave_seq   spi_seq = spi_slave_seq::type_id::create("spi_seq");
        apb_seq.cov                          = get_cov();
        spi_seq.miso_pattern                 = 32'h5A5A_5A5A;
        spi_seq.num_transfers                = 20;
        m_env.m_spi_agent.m_drv.miso_pattern = 32'h5A5A_5A5A;
        run_sub("fifo_stress_test", apb_seq, spi_seq);
    endtask

    // -----------------------------------------------------------------------
    // Sub-test: interrupt_test
    // -----------------------------------------------------------------------
    task run_sub_interrupt();
        interrupt_seq apb_seq = interrupt_seq::type_id::create("apb_seq");
        spi_slave_seq spi_seq = spi_slave_seq::type_id::create("spi_seq");
        apb_seq.cov                          = get_cov();
        apb_seq.spi_vif                      = m_env.m_spi_agent.m_drv.vif;
        spi_seq.miso_pattern                 = 32'hFF00_FF00;
        spi_seq.num_transfers                = 20;
        m_env.m_spi_agent.m_drv.miso_pattern = 32'hFF00_FF00;
        run_sub("interrupt_test", apb_seq, spi_seq);
    endtask

    // -----------------------------------------------------------------------
    // Sub-test: clk_div_corner_test
    // -----------------------------------------------------------------------
    task run_sub_clk_div_corner();
        clk_div_corner_seq apb_seq = clk_div_corner_seq::type_id::create("apb_seq");
        spi_slave_seq      spi_seq = spi_slave_seq::type_id::create("spi_seq");
        apb_seq.cov                          = get_cov();
        spi_seq.miso_pattern                 = 32'h5A5A_5A5A;
        spi_seq.num_transfers                = 10;
        m_env.m_spi_agent.m_drv.miso_pattern = 32'h5A5A_5A5A;
        run_sub("clk_div_corner_test", apb_seq, spi_seq);
    endtask

    // -----------------------------------------------------------------------
    // Sub-test: loopback_test
    // -----------------------------------------------------------------------
    task run_sub_loopback();
        loopback_seq  apb_seq = loopback_seq::type_id::create("apb_seq");
        spi_slave_seq spi_seq = spi_slave_seq::type_id::create("spi_seq");
        apb_seq.cov                          = get_cov();
        spi_seq.miso_pattern                 = 32'hFFFF_FFFF;
        spi_seq.num_transfers                = 15;
        m_env.m_spi_agent.m_drv.miso_pattern = 32'hFFFF_FFFF;
        run_sub("loopback_test", apb_seq, spi_seq);
    endtask

    // -----------------------------------------------------------------------
    // Sub-test: delay_transfer_test
    // -----------------------------------------------------------------------
    task run_sub_delay_transfer();
        delay_transfer_seq apb_seq = delay_transfer_seq::type_id::create("apb_seq");
        spi_slave_seq      spi_seq = spi_slave_seq::type_id::create("spi_seq");
        apb_seq.cov                          = get_cov();
        spi_seq.miso_pattern                 = 32'hC3C3_C3C3;
        spi_seq.num_transfers                = 20;
        m_env.m_spi_agent.m_drv.miso_pattern = 32'hC3C3_C3C3;
        run_sub("delay_transfer_test", apb_seq, spi_seq);
    endtask

    // -----------------------------------------------------------------------
    // Sub-test: error_injection_test
    // -----------------------------------------------------------------------
    task run_sub_error_injection();
        error_inject_seq apb_seq = error_inject_seq::type_id::create("apb_seq");
        spi_slave_seq    spi_seq = spi_slave_seq::type_id::create("spi_seq");
        apb_seq.cov                          = get_cov();
        spi_seq.miso_pattern                 = 32'h3C3C_3C3C;
        spi_seq.num_transfers                = 30;
        m_env.m_spi_agent.m_drv.miso_pattern = 32'h3C3C_3C3C;
        run_sub("error_injection_test", apb_seq, spi_seq,
                apb_seq.err_count); // pass err_count from seq directly
    endtask

    // -----------------------------------------------------------------------
    // Final combined report
    // -----------------------------------------------------------------------
    function void report_phase(uvm_phase phase);
        $display("");
        $display("============================================================");
        $display("  FULL REGRESSION SUMMARY");
        $display("  Sub-tests PASSED : %0d / 10", sub_pass);
        $display("  Sub-tests FAILED : %0d / 10", sub_fail);
        $display("============================================================");
        if (sub_fail == 0)
            $display("[TEST_PASSED] full_regression_test");
        else
            $display("[TEST_FAILED] full_regression_test errors=%0d", sub_fail);
    endfunction

endclass

`endif
