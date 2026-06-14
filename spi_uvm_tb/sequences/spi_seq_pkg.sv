// =============================================================================
// spi_seq_pkg.sv - Sequence package
// =============================================================================
`ifndef SPI_SEQ_PKG_SV
`define SPI_SEQ_PKG_SV

package spi_seq_pkg;
    import uvm_pkg::*;
    `include "uvm_macros.svh"
    import spi_pkg::*;

    `include "apb_base_seq.sv"
    `include "spi_slave_seq.sv"

endpackage

`endif
