// =============================================================================
// spi_slave_driver.sv - SPI slave-side driver: drives MISO, all 4 modes
// =============================================================================
`ifndef SPI_SLAVE_DRIVER_SV
`define SPI_SLAVE_DRIVER_SV

class spi_slave_driver extends uvm_driver #(spi_seq_item);
    `uvm_component_utils(spi_slave_driver)

    virtual spi_if vif;

    // MISO pattern to return per transfer (configured by tests)
    logic [31:0] miso_pattern = 32'hA5A5_A5A5;

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if (!uvm_config_db #(virtual spi_if)::get(this, "", "spi_vif", vif))
            `uvm_fatal("NO_VIF", "spi_slave_driver: no virtual spi_if in config_db")
    endfunction

    task run_phase(uvm_phase phase);
        vif.cb_slave.miso <= 1'b0;
        forever begin
            spi_seq_item req;
            seq_item_port.get_next_item(req);
            drive_miso(req);
            seq_item_port.item_done();
        end
    endtask

    // Drive MISO with miso_pattern bits on the launch edge for the given mode
    // The SPI slave launches MISO on the opposite edge from where master samples.
    // Mode 0 (CPOL=0,CPHA=0): master samples rising -> slave launches on falling
    // Mode 1 (CPOL=0,CPHA=1): master samples falling -> slave launches on rising
    // Mode 2 (CPOL=1,CPHA=0): master samples falling -> slave launches on rising
    // Mode 3 (CPOL=1,CPHA=1): master samples rising -> slave launches on falling
    task drive_miso(spi_seq_item req);
        logic cpol;
        logic cpha;
        int   nbits;
        int   bit_idx;

        cpol  = req.mode[1];
        cpha  = req.mode[0];
        nbits = req.num_bits;

        // Wait for SS assertion
        @(vif.cb_slave);
        while (vif.ss_n == 4'hF) @(vif.cb_slave);

        // Pre-load first MISO bit (CPHA=0: present before first SCLK edge)
        if (!cpha) begin
            bit_idx = req.lsb_first ? 0 : (nbits - 1);
            vif.cb_slave.miso <= req.lsb_first ?
                                  miso_pattern[bit_idx] :
                                  miso_pattern[bit_idx];
        end

        for (int i = 0; i < nbits; i++) begin
            // Which bit to drive next
            if (req.lsb_first)
                bit_idx = i;
            else
                bit_idx = nbits - 1 - i;

            // Wait for the launch edge (where slave changes MISO)
            if (cpol == cpha) begin
                // Mode 0 (00) and Mode 3 (11): launch on falling SCLK
                @(negedge vif.sclk);
            end else begin
                // Mode 1 (01) and Mode 2 (10): launch on rising SCLK
                @(posedge vif.sclk);
            end
            // For CPHA=0 the bit is already loaded; update for next
            if (cpha || i < nbits-1) begin
                int next_idx;
                if (req.lsb_first) next_idx = i + 1;
                else               next_idx = nbits - 2 - i;
                if (i < nbits - 1)
                    vif.cb_slave.miso <= miso_pattern[next_idx];
            end
        end

        // Deassert after transfer
        @(vif.cb_slave);
        vif.cb_slave.miso <= 1'b0;
    endtask
endclass

`endif
