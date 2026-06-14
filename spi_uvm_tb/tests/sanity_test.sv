// =============================================================================
// sanity_test.sv - Mode 0 single byte, MSB-first, verify RX
// =============================================================================
`ifndef SANITY_TEST_SV
`define SANITY_TEST_SV

class sanity_test_seq extends apb_base_seq;                         // extend the base sequence to reuse the APB utility tasks
    `uvm_object_utils(sanity_test_seq)
    spi_coverage cov;

    function new(string name = "sanity_test_seq");
        super.new(name);
    endfunction

    task body();
        logic [31:0] rx_got, status;

        configure_dut(.mode(2'b00), .width(2'b00), .lsb_first(0),   // do reg write for CTRL register and CLK_DIV register with the configuration data
                      .loopback(0), .clk_div(16'd4));               // mode = 0 mean CPOL=0 CPHA=0, width=0 (data is launched at falling edge and sampled at rising edge) means 8-bit transfer, lsb_first=0 means MSB first
        reg_write(OFF_INT_EN, 32'h0000_001F);                       // (addr , write , data) - Enable all interrupts 
        cov.sample_apb(OFF_CTRL,    1'b1, 32'h0000_0003);           // (addr , write , data) do a sample on ctrl register that we wrote 0x3 in it , EN=1, MSTR=1 , MODE=0, LSB_FIRST=0, LOOPBACK=0 WIDTH=0,
        cov.sample_apb(OFF_CLK_DIV, 1'b1, 32'h0000_0004);           // (addr , write , data) clk_div register most 16 is reserved and least 16 is DIV=4.
        cov.sample_clk_div(16'd4);                                  // (div)

        assert_ss(4'b0001);                                         // Assert SS_en=1 before writing first TX_DATA and deassert after last word transmitted 
        push_tx(32'h0000_00A5);         
        cov.sample_apb(OFF_TX_DATA, 1'b1, 32'hA5);  

        wait_transfer_done();                                       // check for status register untill BUYS = 0 and TX_EMPTY=1 to make sure the transfer is done

        reg_read(OFF_STATUS, status);                               // read the status register
        cov.sample_apb(OFF_STATUS, 1'b0, status);                   // sample the status register values read

        pop_rx(rx_got);
        cov.sample_apb(OFF_RX_DATA, 1'b0, rx_got);

        if (rx_got[7:0] !== 8'hA5)
            `uvm_error("SANITY", $sformatf(
                "[SCOREBOARD_ERROR] RX mismatch: exp=0xA5 got=0x%02h", rx_got[7:0]))

        deassert_ss();
        reg_read(OFF_INT_STAT, status);
        cov.sample_apb(OFF_INT_STAT, 1'b0, status);
    endtask
endclass

class sanity_test extends spi_base_test;  // extend the base test class to reuse the environment and utility tasks
    `uvm_component_utils(sanity_test)

    function new(string name, uvm_component parent);
        super.new(name, parent);
        test_name = "sanity_test";
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        // UVM 1.1d factory override syntax
        sanity_test_seq::type_id::set_inst_override(
            sanity_test_seq::get_type(), "*");   // "*" means override all instances of sanity_test_seq with this implementation (in case there are multiple sequences created in the test)
    endfunction

    task run_test_body(uvm_phase phase);
        sanity_test_seq apb_seq = sanity_test_seq::type_id::create("apb_seq");
        spi_slave_seq   spi_seq = spi_slave_seq::type_id::create("spi_seq");

        apb_seq.cov = get_cov();
        spi_seq.miso_pattern  = 32'hA5A5_A5A5;    // what the slave sends back to master (DOUT from slave)
        spi_seq.mode          = 2'b00;         
        spi_seq.width         = 2'b00;
        spi_seq.num_transfers = 1;

        // test configure the agents by writing to monitor 
        m_env.m_spi_agent.m_mon.mon_mode      = 2'b00; 
        m_env.m_spi_agent.m_mon.mon_width     = 2'b00;
        m_env.m_spi_agent.m_mon.mon_lsb_first = 1'b0;
        m_env.m_spi_agent.m_drv.miso_pattern  = 32'hA5A5_A5A5;

        run_parallel(apb_seq, spi_seq);
    endtask
endclass
`endif
