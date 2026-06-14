// =============================================================================
// ref_model.sv - Full specification reference model / predictor
// =============================================================================
`ifndef REF_MODEL_SV
`define REF_MODEL_SV

class ref_model extends uvm_component;
    `uvm_component_utils(ref_model)

    // Analysis imports from APB and SPI monitors
    uvm_analysis_imp_apb #(apb_seq_item, ref_model) apb_imp;
    uvm_analysis_imp_spi #(spi_seq_item, ref_model) spi_imp;

    // Analysis port to scoreboard
    uvm_analysis_port #(spi_seq_item)   pred_port;
    uvm_analysis_port #(apb_seq_item)   reg_pred_port;

    // ---- Mirrored register state ----
    logic        ctrl_en, ctrl_mstr, ctrl_lsb_first, ctrl_loopback;
    logic [1:0]  ctrl_mode, ctrl_width;
    logic [15:0] clk_div;
    logic [7:0]  delay_cfg;
    logic [3:0]  ss_en, ss_val;
    logic [4:0]  int_en, int_stat;

    // TX FIFO model
    logic [31:0] tx_fifo[$];
    logic [31:0] rx_fifo[$];


    // Expected register reset values
    localparam [31:0] RST_STATUS = 32'h0000_0014; // BUG FIX: 0x14 (Bit 4 and Bit 2)

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        apb_imp      = new("apb_imp", this);
        spi_imp      = new("spi_imp", this);
        pred_port    = new("pred_port", this);
        reg_pred_port= new("reg_pred_port", this);
        reset_state();
    endfunction

    function void reset_state();
        ctrl_en       = 0; ctrl_mstr     = 0;
        ctrl_mode     = 0; ctrl_lsb_first= 0;
        ctrl_loopback = 0; ctrl_width    = 0;
        clk_div       = 0; delay_cfg     = 0;
        ss_en = 0; ss_val = 0;
        int_en = 0; int_stat = 0;
        tx_fifo.delete(); rx_fifo.delete();
    endfunction

    // APB write handling - mirrors DUT register updates
    function void write_apb(apb_seq_item t);
        if (!t.write) return;  // reads handled separately
        case (t.addr)
            8'h00: begin  // CTRL
                ctrl_width     = t.data[7:6];
                ctrl_loopback  = t.data[5];
                ctrl_lsb_first = t.data[4];
                ctrl_mode      = t.data[3:2];
                ctrl_mstr      = t.data[1];
                if (ctrl_en && !t.data[0]) begin
                    // EN going 0: flush FIFOs
                    tx_fifo.delete(); rx_fifo.delete();
                end
                ctrl_en = t.data[0];
            end
            8'h08: begin  // TX_DATA write
                if (ctrl_en) begin
                    if (tx_fifo.size() < 8) begin
                        logic [31:0] masked;
                        case (ctrl_width)
                            2'b00: masked = {24'b0, t.data[7:0]};
                            2'b01: masked = {16'b0, t.data[15:0]};
                            default: masked = t.data;
                        endcase
                        tx_fifo.push_back(masked);
                    end else begin
                        // TX overflow
                        int_stat[2] = 1'b1;
                    end
                end
            end
            8'h10: clk_div = t.data[15:0];
            8'h14: begin ss_val = t.data[7:4]; ss_en = t.data[3:0]; end
            8'h18: int_en = t.data[4:0];
            8'h1C: begin
                // W1C: clear bits where data=1, but keep bits where event fires same cycle
                int_stat = int_stat & ~t.data[4:0];
            end
            8'h20: delay_cfg = t.data[7:0];
        endcase
    endfunction

    // Called by scoreboard when a SPI transfer completes
    function void write_spi(spi_seq_item t);
        spi_seq_item pred = spi_seq_item::type_id::create("pred");
        logic [31:0] expected_rx;
        int          nbits;

        nbits = t.num_bits;

        // Predict RX: loopback -> MOSI, else MISO captured from slave
        if (ctrl_loopback)
            expected_rx = t.mosi_word;
        else
            expected_rx = t.miso_word;

        // Mask to width
        if (nbits < 32)
            expected_rx &= (32'h1 << nbits) - 1;

        pred.mosi_word = t.mosi_word;
        pred.miso_word = expected_rx;
        pred.mode      = t.mode;
        pred.width     = t.width;
        pred.lsb_first = t.lsb_first;
        pred.num_bits  = t.num_bits;
        pred.ss_n      = t.ss_n;

        pred_port.write(pred);

        // Update RX FIFO model
        if (rx_fifo.size() < 8)
            rx_fifo.push_back(expected_rx);
        else
            int_stat[3] = 1'b1;  // RX overflow

        // TX drain model
        if (tx_fifo.size() > 0)
            void'(tx_fifo.pop_front());

        // TRANSFER_DONE interrupt
        int_stat[4] = 1'b1;
    endfunction

    // UVM analysis write functions (dispatched by port name)
    function void write(apb_seq_item t);
        write_apb(t);
    endfunction

    // Separate task called from scoreboard for SPI transactions
    function void process_spi(spi_seq_item t);
        write_spi(t);
    endfunction

endclass

`endif
