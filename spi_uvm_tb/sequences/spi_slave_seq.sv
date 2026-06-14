// =============================================================================
// spi_slave_seq.sv - SPI slave-side sequence (drives MISO per transfer)
// =============================================================================
`ifndef SPI_SLAVE_SEQ_SV
`define SPI_SLAVE_SEQ_SV

class spi_slave_seq extends uvm_sequence #(spi_seq_item);
    `uvm_object_utils(spi_slave_seq)
    `uvm_declare_p_sequencer(uvm_sequencer #(spi_seq_item))

    // Configuration for the slave
    logic [31:0] miso_pattern = 32'hA5A5_A5A5;
    logic [1:0]  mode         = 2'b00;
    logic [1:0]  width        = 2'b00;
    logic        lsb_first    = 1'b0;
    int          num_transfers = 1;

    function new(string name = "spi_slave_seq");
        super.new(name);
    endfunction
    // “Reactive agent” (IMPORTANT — not official term)

    // This is an informal industry term, not a UVM class type.

    // 👉 Meaning:

    // An agent that responds to DUT behavior instead of just sending stimulus

    // DUT sends SCLK → slave reacts → drives MISO
    
    task body();
        repeat (num_transfers) begin
            spi_seq_item t = spi_seq_item::type_id::create("spi_t");
            start_item(t);
            t.mode      = mode;
            t.width     = width;
            t.lsb_first = lsb_first;
            t.miso_word = miso_pattern;
            t.num_bits  = (width == 2'b00) ? 8 :
                          (width == 2'b01) ? 16 : 32;
            finish_item(t);
        end
    endtask
endclass

`endif
