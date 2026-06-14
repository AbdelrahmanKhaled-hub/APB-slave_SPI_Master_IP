// =============================================================================
// spi_test_pkg.sv
// =============================================================================
`ifndef SPI_TEST_PKG_SV
`define SPI_TEST_PKG_SV

package spi_test_pkg;
    import uvm_pkg::*;
    `include "uvm_macros.svh"
    import spi_pkg::*;
    import spi_seq_pkg::*;

    // APB register offset macros - defined once here for all tests
    `define CTRL     8'h00
    `define STATUS   8'h04
    `define TX_DATA  8'h08
    `define RX_DATA  8'h0C
    `define CLK_DIV  8'h10
    `define SS_CTRL  8'h14
    `define INT_EN   8'h18
    `define INT_STAT 8'h1C
    `define DELAY    8'h20

    `include "spi_base_test.sv"
    `include "sanity_test.sv"
    `include "reg_access_test.sv"
    `include "mode_coverage_test.sv"
    `include "width_coverage_test.sv"
    `include "fifo_stress_test.sv"
    `include "interrupt_test.sv"
    `include "clk_div_corner_test.sv"
    `include "loopback_test.sv"
    `include "delay_transfer_test.sv"
    `include "error_injection_test.sv"
    `include "ral_hw_reset_test.sv"
    `include "full_regression_test.sv"
    `include "random_stress_test.sv"

endpackage

`endif
