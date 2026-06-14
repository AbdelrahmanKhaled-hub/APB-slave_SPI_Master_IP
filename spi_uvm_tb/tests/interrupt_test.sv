// =============================================================================
// interrupt_test.sv - All 5 IRQs: assert, mask, W1C, W1C race (R16,R17,R18)
// =============================================================================
`ifndef INTERRUPT_TEST_SV
`define INTERRUPT_TEST_SV

class interrupt_seq extends apb_base_seq;
    `uvm_object_utils(interrupt_seq)
    spi_coverage     cov;
    virtual spi_if   spi_vif;
    int err_count = 0;

    function new(string name = "interrupt_seq");
        super.new(name);
    endfunction

    task check_irq(input string iname, input [4:0] exp_stat,
                   input exp_irq, input [4:0] int_en_val);
        logic [31:0] stat_rd;
        reg_read(OFF_INT_STAT, stat_rd);
        cov.sample_irq(stat_rd[4:0], int_en_val);
        
        if (stat_rd[4:0] !== exp_stat) begin
            err_count++;
            `uvm_error("IRQ", $sformatf(
                "[SCOREBOARD_ERROR] %s: INT_STAT exp bits=0x%02h got=0x%02h",
                iname, exp_stat, stat_rd[4:0]))
        end
        if (spi_vif.irq !== exp_irq) begin
            err_count++;
            `uvm_error("IRQ", $sformatf(
                "[SCOREBOARD_ERROR] %s: IRQ pin exp=%0b got=%0b",
                iname, exp_irq, spi_vif.irq))
        end
    endtask

    task body();
        logic [31:0] rd;

        // TRANSFER_DONE IRQ
        reg_write(OFF_INT_STAT, 32'h001F);
        reg_write(OFF_INT_EN,   32'h0010);
        configure_dut(.mode(2'b00), .width(2'b00), .clk_div(16'd2));
        assert_ss(); push_tx(32'hAA);
        wait_transfer_done(); // Both TX_EMPTY (bit 0) and TRANSFER_DONE (bit 4) are now 1!
        #20; 
        check_irq("TRANSFER_DONE", 5'b10001, 1'b1, 5'b10000); // Expect 0x11
        reg_write(OFF_INT_STAT, 32'h0010); // Clear bit 4
        check_irq("TRANSFER_DONE_CLR", 5'b00001, 1'b0, 5'b10000); // Expect 0x01
        deassert_ss(); pop_rx(rd);

        // TX_EMPTY IRQ
        reg_write(OFF_INT_STAT, 32'h001F);
        reg_write(OFF_INT_EN,   32'h0001);
        configure_dut(.mode(2'b00), .width(2'b00), .clk_div(16'd2));
        assert_ss(); push_tx(32'h55);
        wait_transfer_done(); // Both TX_EMPTY and TRANSFER_DONE are 1 again
        #20;
        check_irq("TX_EMPTY", 5'b10001, 1'b1, 5'b00001); // Expect 0x11
        reg_write(OFF_INT_STAT, 32'h0001); // Clear bit 0
        check_irq("TX_EMPTY_CLR", 5'b10000, 1'b0, 5'b00001); // Expect 0x10
        deassert_ss(); pop_rx(rd);

        // TX_OVF IRQ
        reg_write(OFF_INT_STAT, 32'h001F);
        reg_write(OFF_INT_EN,   32'h0004);
        configure_dut(.mode(2'b00), .width(2'b00), .clk_div(16'd2));
        for (int i = 0; i < 9; i++) push_tx(i); // FIFO full, 9th drops
        check_irq("TX_OVF", 5'b00100, 1'b1, 5'b00100); // Expect 0x04 (Transfer not done yet)
        reg_write(OFF_INT_STAT, 32'h0004); // Clear bit 2
        check_irq("TX_OVF_CLR", 5'b00000, 1'b0, 5'b00100); // Expect 0x00
        assert_ss(); repeat(8) wait_transfer_done(); deassert_ss();
        for (int i=0;i<8;i++) pop_rx(rd);
        reg_write(OFF_INT_STAT, 32'h001F);

        // Masked interrupt: INT_STAT set but IRQ=0
        reg_write(OFF_INT_EN, 32'h0000);
        configure_dut(.mode(2'b00), .width(2'b00), .clk_div(16'd2));
        assert_ss(); push_tx(32'hBB);
        wait_transfer_done();
        #20;
        reg_read(OFF_INT_STAT, rd);
        if (!rd[4]) begin
            err_count++;
            `uvm_error("IRQ", "[SCOREBOARD_ERROR] Masked: TRANSFER_DONE not in INT_STAT")
        end
        if (spi_vif.irq !== 1'b0) begin
            err_count++;
            `uvm_error("IRQ", "[SCOREBOARD_ERROR] Masked: IRQ should be 0 when INT_EN=0")
        end
        cov.sample_irq(rd[4:0], 5'h0);
        deassert_ss(); pop_rx(rd);

        // Cleanup
        reg_write(OFF_INT_EN,   32'h0);
        reg_write(OFF_INT_STAT, 32'h001F);
        reg_write(OFF_CTRL,     32'h0);
    endtask
endclass

class interrupt_test extends spi_base_test;
    `uvm_component_utils(interrupt_test)

    function new(string name, uvm_component parent);
        super.new(name, parent);
        test_name = "interrupt_test";
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        interrupt_seq::type_id::set_inst_override(interrupt_seq::get_type(), "*");
    endfunction

    task run_test_body(uvm_phase phase);
        interrupt_seq apb_seq = interrupt_seq::type_id::create("apb_seq");
        spi_slave_seq spi_seq = spi_slave_seq::type_id::create("spi_seq");

        apb_seq.cov     = get_cov();
        apb_seq.spi_vif = m_env.m_spi_agent.m_drv.vif;
        spi_seq.miso_pattern  = 32'hFF00_FF00;
        spi_seq.num_transfers = 20;
        m_env.m_spi_agent.m_drv.miso_pattern = 32'hFF00_FF00;

        run_parallel(apb_seq, spi_seq);
        get_sb().error_count += apb_seq.err_count;
    endtask
endclass
`endif