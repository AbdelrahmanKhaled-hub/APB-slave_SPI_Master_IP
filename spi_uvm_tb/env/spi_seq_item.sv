// =============================================================================
// spi_seq_item.sv - SPI transaction item (one complete word transfer)
// =============================================================================
`ifndef SPI_SEQ_ITEM_SV
`define SPI_SEQ_ITEM_SV

class spi_seq_item extends uvm_sequence_item;
    `uvm_object_utils(spi_seq_item)

    // Captured at transfer completion by SPI monitor
    logic [31:0] mosi_word;   // bits seen on MOSI
    logic [31:0] miso_word;   // bits driven on MISO
    logic [1:0]  mode;        // {CPOL, CPHA} captured
    logic [1:0]  width;       // 00=8, 01=16, 10=32
    logic        lsb_first;
    logic [3:0]  ss_n;        // SS_n during transfer
    int          num_bits;    // actual bit count (8/16/32)

    function new(string name = "spi_seq_item");
        super.new(name);
    endfunction

    function string convert2string();
        return $sformatf("SPI mode=%0d w=%0d lsb=%0b mosi=0x%08h miso=0x%08h ss=%04b",
                         mode, num_bits, lsb_first, mosi_word, miso_word, ss_n);
    endfunction
endclass

`endif
