// =============================================================================
// tb_top.sv - UVM testbench top-level module
// Modified to expose PRESETn through reset_if for full_regression_test
// =============================================================================
`timescale 1ns/1ps

import uvm_pkg::*;
`include "uvm_macros.svh"
import spi_pkg::*;
import spi_seq_pkg::*;
import spi_test_pkg::*;

module tb_top;

    // -----------------------------------------------------------------------
    // Clock and reset
    // -----------------------------------------------------------------------
    reg PCLK    = 1'b0;
    //reg PRESETn = 1'b0;
    wire PRESETn;

    always #5 PCLK = ~PCLK;   // 100 MHz

    // -----------------------------------------------------------------------
    // Interfaces
    // -----------------------------------------------------------------------
    apb_if   apb (.pclk(PCLK),   .presetn(PRESETn));
    spi_if   spi (.pclk(PCLK));
    reset_if rst (.pclk(PCLK));

    // Connect reset_if.presetn to PRESETn bidirectionally:
    //   tb_top drives PRESETn initially; the test drives it later via rst.presetn
    //   We use a single continuous assignment from the interface so that
    //   whoever last assigned rst.presetn controls PRESETn.
    assign PRESETn = rst.presetn;

    // -----------------------------------------------------------------------
    // DUT wrapper
    // -----------------------------------------------------------------------
    dut_wrapper u_wrap (.apb(apb), .spi(spi));

    // -----------------------------------------------------------------------
    // SVA bind - regfile assertions
    // -----------------------------------------------------------------------
    bind u_wrap.u_dut.u_regfile spi_sva_regfile u_sva_regfile (
        .PCLK           (PCLK),
        .PRESETn        (PRESETn),
        .PSEL           (PSEL),
        .PENABLE        (PENABLE),
        .PWRITE         (PWRITE),
        .PADDR          (PADDR),
        .PWDATA         (PWDATA),
        .PRDATA         (PRDATA),
        .PREADY         (PREADY),
        .PSLVERR        (PSLVERR),
        .ctrl_en        (ctrl_en),
        .ctrl_mstr      (ctrl_mstr),
        .ctrl_mode      (ctrl_mode),
        .ctrl_lsb_first (ctrl_lsb_first),
        .ctrl_loopback  (ctrl_loopback),
        .ctrl_width     (ctrl_width),
        .clk_div        (clk_div),
        .ss_en          (ss_en),
        .ss_val         (ss_val),
        .int_en         (int_en),
        .int_stat       (int_stat),
        .IRQ            (IRQ),
        .SS_n           (SS_n),
        .tx_wp          (tx_wp),
        .tx_rp          (tx_rp),
        .tx_word        (tx_word),
        .tx_empty       (tx_empty),
        .tx_push_valid  (tx_push_valid),
        .tx_push_data   (tx_push_data),
        .tx_push_accepted(tx_push_accepted),
        .rx_wp          (rx_wp),
        .rx_rp          (rx_rp)
    );

    // -----------------------------------------------------------------------
    // SVA bind - core assertions
    // -----------------------------------------------------------------------
    bind u_wrap.u_dut.u_core spi_sva_core u_sva_core (
        .PCLK        (PCLK),
        .PRESETn     (PRESETn),
        .cfg_en      (cfg_en),
        .cfg_mode    (cfg_mode),
        .SCLK        (SCLK),
        .MOSI        (MOSI),
        .ss_n_drive  (ss_n_drive),
        .busy        (busy),
        .xfer_mode   (xfer_mode),
        .xfer_width  (xfer_width),
        .xfer_div    (xfer_div),
        .half_period (half_period),
        .sclk_cnt    (sclk_cnt),
        .gap_cnt     (gap_cnt),
        .bit_cnt     (bit_cnt),
        .state       (state)
    );

    // -----------------------------------------------------------------------
    // Publish virtual interfaces BEFORE run_test()
    // -----------------------------------------------------------------------
    initial begin
        uvm_config_db #(virtual apb_if)::set(
            null, "uvm_test_top.m_env.m_apb_agent.*", "vif", apb);
        uvm_config_db #(virtual apb_if)::set(
            null, "uvm_test_top.*", "vif", apb);

        uvm_config_db #(virtual spi_if)::set(
            null, "uvm_test_top.m_env.m_spi_agent.*", "spi_vif", spi);
        uvm_config_db #(virtual spi_if)::set(
            null, "uvm_test_top.*", "spi_vif", spi);

        // Publish reset interface so full_regression_test can pulse PRESETn
        uvm_config_db #(virtual reset_if)::set(
            null, "*", "rst_vif", rst);
    end

    // -----------------------------------------------------------------------
    // Initial reset: drive through rst interface so assign picks it up
    // -----------------------------------------------------------------------
    initial begin
        rst.presetn = 1'b0;
        repeat(4) @(posedge PCLK);
        @(negedge PCLK);
        rst.presetn = 1'b1;
    end

    // -----------------------------------------------------------------------
    // Start UVM
    // -----------------------------------------------------------------------
    initial begin
        run_test("sanity_test");
    end

    // -----------------------------------------------------------------------
    // Watchdog - extended for full_regression_test (10 sub-tests)
    // Single test: ~10ms; full regression: ~100ms
    // -----------------------------------------------------------------------
    initial begin
        #200_000_000;  // 200 ms - covers all 10 sub-tests comfortably
        `uvm_fatal("WATCHDOG", "Simulation exceeded 200ms - hung test?")
    end

endmodule
