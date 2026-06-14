// =============================================================================
// width_coverage_test.sv - Edge cases at 8/16/32-bit width boundaries
// =============================================================================
`ifndef WIDTH_COVERAGE_TEST_SV
`define WIDTH_COVERAGE_TEST_SV

class width_test_seq extends apb_base_seq;
    `uvm_object_utils(width_test_seq)
    spi_coverage cov;
    spi_monitor  spi_mon; 

    function new(string name = "width_test_seq");
        super.new(name);
    endfunction

    // Cleaned up arguments!
    task check_width(input [1:0] width, input [31:0] tx, input lsb_first = 1'b0);
        logic [31:0] rx;
        int nbits = (width==2'b00)?8:(width==2'b01)?16:32;
        logic [31:0] mask = (nbits==32)?32'hFFFF_FFFF:((32'h1<<nbits)-1);

        spi_mon.mon_width     = width;
        spi_mon.mon_lsb_first = lsb_first;

        configure_dut(.mode(2'b00), .width(width), .lsb_first(lsb_first),
                      .loopback(0), .clk_div(16'd2));
        assert_ss();
        push_tx(tx & mask);
        wait_transfer_done();
        pop_rx(rx);
        deassert_ss();

        // Upper bits must be 0 (zero-extended per spec)
        if (nbits < 32 && (rx & ~mask) !== 0) begin
            `uvm_error("WIDTH", $sformatf(
                "[SCOREBOARD_ERROR] Width %0db: upper bits not zero: rx=0x%08h", nbits, rx))
        end
        cov.sample_apb(8'h00, 1'b1, {24'h0, width, 1'b0, lsb_first, 2'b00, 2'b11}); 
        `uvm_info("WIDTH", $sformatf("width=%0db tx=0x%08h rx=0x%08h OK", nbits, tx&mask, rx), UVM_MEDIUM)
    endtask

    task body();
        check_width(2'b00, 32'h0000_00FF, 1'b0); // 8-bit MSB
        check_width(2'b01, 32'h0000_FFFF, 1'b0); // 16-bit MSB
        check_width(2'b10, 32'hFFFF_FFFF, 1'b0); // 32-bit MSB
        check_width(2'b10, 32'h8000_0001, 1'b0); // 32-bit mixed MSB
        check_width(2'b00, 32'h0000_0079, 1'b1); // 8-bit LSB
        check_width(2'b10, 32'hCAFE_BABE, 1'b1); // 32-bit mixed LSB
    endtask
endclass

class width_coverage_test extends spi_base_test;
    `uvm_component_utils(width_coverage_test)

    function new(string name, uvm_component parent);
        super.new(name, parent);
        test_name = "width_coverage_test";
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        // width_test_seq::type_id::set_type_override_by_type(
        //     width_test_seq::get_type(), width_test_seq::get_type());
    endfunction

    task run_test_body(uvm_phase phase);
        width_test_seq apb_seq = width_test_seq::type_id::create("apb_seq");
        spi_slave_seq  spi_seq = spi_slave_seq::type_id::create("spi_seq");

        apb_seq.cov     = get_cov();
        apb_seq.spi_mon = m_env.m_spi_agent.m_mon;

        spi_seq.miso_pattern  = 32'hA5A5_A5A5;
        spi_seq.num_transfers = 6; 

        run_parallel(apb_seq, spi_seq);
    endtask
endclass
`endif