// =============================================================================
// spi_monitor.sv - SPI-side monitor; reconstructs MOSI/MISO per transfer
// =============================================================================
`ifndef SPI_MONITOR_SV
`define SPI_MONITOR_SV

class spi_monitor extends uvm_monitor;
    `uvm_component_utils(spi_monitor)

    virtual spi_if vif;
    uvm_analysis_port #(spi_seq_item) ap;

    // Config from test - updated via config_db
    logic [1:0]  mon_mode      = 2'b00;
    logic [1:0]  mon_width     = 2'b00;
    logic        mon_lsb_first = 1'b0;

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        ap = new("ap", this);
        if (!uvm_config_db #(virtual spi_if)::get(this, "", "spi_vif", vif))
            `uvm_fatal("NO_VIF", "spi_monitor: no virtual spi_if in config_db")
    endfunction


task run_phase(uvm_phase phase);
        forever begin
            spi_seq_item txn;
            logic cpol, cpha;
            int   nbits;
            logic [31:0] mosi_w, miso_w;

            // 1. Wait for SS assertion (start of transfer)
            @(vif.cb_mon);
            while (vif.cb_mon.ss_n == 4'hF) @(vif.cb_mon);

            // 2. Fetch the correct config for this transfer!
            void'(uvm_config_db #(logic[1:0])::get(this, "", "mon_mode", mon_mode));
            void'(uvm_config_db #(logic[1:0])::get(this, "", "mon_width", mon_width));
            void'(uvm_config_db #(logic)::get(this, "", "mon_lsb_first", mon_lsb_first));

            txn           = spi_seq_item::type_id::create("spi_txn");
            txn.mode      = mon_mode;
            txn.width     = mon_width;
            txn.lsb_first = mon_lsb_first;
            txn.ss_n      = vif.cb_mon.ss_n;
            txn.num_bits  = (mon_width == 2'b00) ? 8 : (mon_width == 2'b01) ? 16 : 32;

            cpol  = mon_mode[1];
            cpha  = mon_mode[0];
            nbits = txn.num_bits;

            mosi_w = '0;
            miso_w = '0;

            // 3. Use a fork to protect against the monitor "lapping" the APB sequence
            fork
                begin : capture_thread
                    for (int i = 0; i < nbits; i++) begin
                        int bit_pos;
                        
                        // Wait for the sample edge
                        if (cpol == 1'b0 && cpha == 1'b0) @(posedge vif.sclk);  // Mode 0
                        else if (cpol == 1'b0 && cpha == 1'b1) @(negedge vif.sclk); // Mode 1
                        else if (cpol == 1'b1 && cpha == 1'b0) @(negedge vif.sclk); // Mode 2
                        else                                    @(posedge vif.sclk); // Mode 3

                        if (mon_lsb_first) bit_pos = i;
                        else               bit_pos = nbits - 1 - i;

                        mosi_w[bit_pos] = vif.mosi;
                        miso_w[bit_pos] = vif.miso;
                    end

                    txn.mosi_word = mosi_w & ((nbits == 32) ? 32'hFFFF_FFFF : ((32'h1 << nbits) - 1));
                    txn.miso_word = miso_w & ((nbits == 32) ? 32'hFFFF_FFFF : ((32'h1 << nbits) - 1));

                    ap.write(txn);
                    `uvm_info("SPI_MON", txn.convert2string(), UVM_MEDIUM)
                    
                    // Small buffer to let hardware S_FINISH complete before next word
                    @(vif.cb_mon);
                end
                begin : idle_abort_thread
                    // If SS_n goes high, the transfer is definitively over!
                    // This instantly kills the capture_thread if it wrongfully lapped the sequence.
                    wait(vif.ss_n === 4'hF);
                end
            join_any
            disable fork;
        end
    endtask
endclass

`endif