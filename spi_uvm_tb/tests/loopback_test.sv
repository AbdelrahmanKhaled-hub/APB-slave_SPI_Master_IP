// =============================================================================
// loopback_test.sv - LOOPBACK=1: RX must equal TX for all widths (R19)
// =============================================================================
`ifndef LOOPBACK_TEST_SV
`define LOOPBACK_TEST_SV

class loopback_seq extends apb_base_seq;
    `uvm_object_utils(loopback_seq)
    spi_coverage cov;
    int err_count = 0;

    function new(string name = "loopback_seq");
        super.new(name);
    endfunction

    task check_loopback(input [1:0] width, input [31:0] tx);
        logic [31:0] rx;
        logic [31:0] mask;
        int          nbits;

        nbits = (width==2'b00) ? 8 : (width==2'b01) ? 16 : 32;
        mask  = (nbits==32) ? 32'hFFFF_FFFF : ((32'h1<<nbits)-1);  // create a mask with nbits 1's, e.g. for 8 bits mask=0xFF, for 16 bits mask=0xFFFF

        configure_dut(.mode(2'b00), .width(width), .loopback(1'b1),   // now we put loopback
                      .clk_div(16'd3));
        cov.sample_loopback(width);
        assert_ss();
        push_tx(tx & mask);
        wait_transfer_done();
        pop_rx(rx);
        deassert_ss();

        if ((rx & mask) !== (tx & mask)) begin   // check if received data matches transmitted data (after masking to the correct width)
            err_count++;
            `uvm_error("LOOPBACK", $sformatf(
                "[SCOREBOARD_ERROR] Loopback %0db: tx=0x%08h rx=0x%08h",
                nbits, tx & mask, rx & mask))
        end else
            `uvm_info("LOOPBACK", $sformatf(
                "Loopback %0db: tx=rx=0x%08h OK", nbits, tx & mask), UVM_MEDIUM)
    endtask

    task body();
        check_loopback(2'b00, 32'hA5);    // 8-bit loopback test with 0xA5
        check_loopback(2'b00, 32'h00);    // 8-bit loopback test with 0x00
        check_loopback(2'b00, 32'hFF);    // 8-bit loopback test with 0xFF
        check_loopback(2'b01, 32'h1234);   // 16-bit loopback test with 0x1234
        check_loopback(2'b01, 32'hFFFF);    // 16-bit loopback test with 0xFFFF
        check_loopback(2'b10, 32'hDEAD_BEEF); // 32-bit loopback test with 0xDEAD_BEEF
        check_loopback(2'b10, 32'hFFFF_FFFF); // 32-bit loopback test with 0xFFFF_FFFF
        check_loopback(2'b10, 32'h0000_0000); // 32-bit loopback test with 0x0000_0000

        // External MISO ignored in loopback mode
        begin
            logic [31:0] rx;
            configure_dut(.mode(2'b00), .width(2'b00), .loopback(1'b1),
                          .clk_div(16'd3));
            assert_ss();
            push_tx(32'h5A);
            wait_transfer_done();
            pop_rx(rx);
            deassert_ss();
            if (rx[7:0] !== 8'h5A) begin
                err_count++;
                `uvm_error("LOOPBACK", $sformatf(
                    "[SCOREBOARD_ERROR] Loopback ignores MISO: tx=0x5A rx=0x%02h",
                    rx[7:0]))
            end
        end
    endtask
endclass

class loopback_test extends spi_base_test;
    `uvm_component_utils(loopback_test)

    function new(string name, uvm_component parent);
        super.new(name, parent);
        test_name = "loopback_test";
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        loopback_seq::type_id::set_inst_override(loopback_seq::get_type(), "*");
    endfunction

    task run_test_body(uvm_phase phase);
        loopback_seq  apb_seq = loopback_seq::type_id::create("apb_seq");
        spi_slave_seq spi_seq = spi_slave_seq::type_id::create("spi_seq");

        apb_seq.cov           = get_cov();
        // In loopback mode, MISO is ignored and RX should equal TX, so we can set the MISO pattern to all 1's to verify that it doesn't affect the loopback results
        spi_seq.miso_pattern  = 32'hFFFF_FFFF;  
        spi_seq.num_transfers = 15;
        m_env.m_spi_agent.m_drv.miso_pattern = 32'hFFFF_FFFF; // set the MISO pattern in the monitor as well, just in case

        run_parallel(apb_seq, spi_seq);
        get_sb().error_count += apb_seq.err_count;
    endtask
endclass
`endif
