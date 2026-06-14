// =============================================================================
// spi_pkg.sv - Main UVM environment package (RAL removed)
// =============================================================================
`ifndef SPI_PKG_SV
`define SPI_PKG_SV

package spi_pkg;
    import uvm_pkg::*;
    `include "uvm_macros.svh"

    // Declare analysis imp tags before any class that uses them
    `uvm_analysis_imp_decl(_apb)
    `uvm_analysis_imp_decl(_spi)

    // Sequence items
    `include "env/apb_seq_item.sv"
    `include "env/spi_seq_item.sv"

    // APB agent components
    `include "env/apb_driver.sv"
    `include "env/apb_monitor.sv"
    `include "env/apb_agent.sv"

    // SPI agent components
    `include "env/spi_slave_driver.sv"
    `include "env/spi_monitor.sv"
    `include "env/spi_agent.sv"

    // Environment infrastructure
    `include "env/scoreboard.sv"
    `include "env/coverage.sv"
    `include "env/spi_env.sv"

endpackage

`endif
