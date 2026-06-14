// =============================================================================
// mode_coverage_test.sv - All 4 modes x {MSB,LSB} x {8,16,32} = 24 combos
// =============================================================================
`ifndef MODE_COVERAGE_TEST_SV
`define MODE_COVERAGE_TEST_SV

class mode_sweep_seq extends apb_base_seq;
    `uvm_object_utils(mode_sweep_seq)
    spi_coverage cov;
    spi_monitor  spi_mon;

    function new(string name = "mode_sweep_seq");
        super.new(name);
    endfunction

    // Removed the extra 'cv' argument, using class property 'cov' directly
    task do_one(input [1:0] mode, input [1:0] width, input lsb_first,
                input [31:0] tx_pattern);
        logic [31:0] rx;
        int nbits = (width==2'b00)?8:(width==2'b01)?16:32;
        logic [31:0] mask = (nbits==32)?32'hFFFF_FFFF:((32'h1<<nbits)-1);

        spi_mon.mon_mode      = mode;
        spi_mon.mon_width     = width;
        spi_mon.mon_lsb_first = lsb_first;

        configure_dut(.mode(mode), .width(width), .lsb_first(lsb_first),
                      .clk_div(16'd2));
        assert_ss();
        push_tx(tx_pattern & mask);

        wait_transfer_done();
        pop_rx(rx);
        deassert_ss();

        cov.sample_apb(8'h00, 1'b1, {24'h0, width, 1'b0, lsb_first, mode, 2'b11});
    endtask

    task body();
        int idx = 0;
        reg_write(8'h18, 32'h0000_001F);
        for (int mode = 0; mode < 4; mode++) begin
            for (int width = 0; width < 3; width++) begin
                for (int lsb = 0; lsb < 2; lsb++) begin
                    logic [31:0] pat = 32'hDEAD_BEEF ^ (idx << 8);
                    do_one(mode[1:0], width[1:0], lsb[0], pat);
                    idx++;
                end
            end
        end
    endtask
endclass

class mode_coverage_test extends spi_base_test;
    `uvm_component_utils(mode_coverage_test)

    function new(string name, uvm_component parent);
        super.new(name, parent);
        test_name = "mode_coverage_test";
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        // mode_sweep_seq::type_id::set_type_override_by_type(
        //     mode_sweep_seq::get_type(), mode_sweep_seq::get_type());
    endfunction

    task run_test_body(uvm_phase phase);
        mode_sweep_seq apb_seq = mode_sweep_seq::type_id::create("apb_seq");
        spi_slave_seq  spi_seq = spi_slave_seq::type_id::create("spi_seq");

        apb_seq.cov     = get_cov();
        apb_seq.spi_mon = m_env.m_spi_agent.m_mon;

        spi_seq.miso_pattern  = 32'hA5A5_A5A5;
        spi_seq.num_transfers = 24; 

        run_parallel(apb_seq, spi_seq);
    endtask
endclass
`endif