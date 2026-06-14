// =============================================================================
// error_injection_test.sv - TX OVF, RX empty, illegal width, reserved (R13-R15,R23)
// =============================================================================
`ifndef ERROR_INJECTION_TEST_SV
`define ERROR_INJECTION_TEST_SV

class error_inject_seq extends apb_base_seq;
    `uvm_object_utils(error_inject_seq)
    spi_coverage cov;
    int err_count = 0;

    function new(string name = "error_inject_seq");
        super.new(name);
    endfunction

    task body();
        logic [31:0] rd, status;

        // Test 1: TX write when FIFO full (R13)
        reg_write(OFF_INT_STAT, 32'h001F);
        reg_write(OFF_INT_EN,   32'h001F);
        configure_dut(.mode(2'b00), .width(2'b00), .clk_div(16'd2));
        for (int i = 0; i < 8; i++) push_tx(32'hAA + i);
        push_tx(32'hFF);  // 9th -> overflow
        reg_read(OFF_STATUS, status);
        if (!status[5]) begin
            err_count++;
            `uvm_error("ERR_INJ",
                "[SCOREBOARD_ERROR] TX_OVF not set after write to full TX FIFO (R13)")
        end else
            `uvm_info("ERR_INJ", "R13 TX_OVF: PASS", UVM_MEDIUM)
        reg_read(OFF_INT_STAT, rd);
        cov.sample_irq(rd[4:0], 5'h1F);
        if (!rd[2]) begin
            err_count++;
            `uvm_error("ERR_INJ", "[SCOREBOARD_ERROR] INT_STAT[TX_OVF] not set (R13)")
        end
        assert_ss(); repeat(8) wait_transfer_done(); deassert_ss();
        for (int i=0;i<8;i++) pop_rx(rd);
        reg_write(OFF_INT_STAT, 32'h001F);

        // Test 2: RX read when empty -> 0, no OVF (R15)
        reg_write(OFF_CTRL, 32'h0);
        reg_write(OFF_CTRL, 32'h0000_0003);
        pop_rx(rd);
        if (rd !== 32'h0) begin
            err_count++;
            `uvm_error("ERR_INJ", $sformatf(
                "[SCOREBOARD_ERROR] R15: Empty RX read: exp=0 got=0x%08h", rd))
        end else
            `uvm_info("ERR_INJ", "R15 Empty RX read=0: PASS", UVM_MEDIUM)
        reg_read(OFF_STATUS, status);
        if (status[6]) begin
            err_count++;
            `uvm_error("ERR_INJ",
                "[SCOREBOARD_ERROR] R15: RX_OVF set on empty read (must not be)")
        end else
            `uvm_info("ERR_INJ", "R15 RX_OVF not set on empty read: PASS", UVM_MEDIUM)

        // Test 3: Illegal WIDTH=2'b11
        reg_write(OFF_CTRL, 32'h0000_00C3);
        reg_read(OFF_CTRL, rd);
        if (rd[7:6] !== 2'b11) begin
            err_count++;
            `uvm_error("ERR_INJ", $sformatf(
                "[SCOREBOARD_ERROR] Illegal WIDTH: CTRL readback wrong got=0x%02h", rd[7:6]))
        end else
            `uvm_info("ERR_INJ", "Illegal WIDTH=11 stored in CTRL: PASS", UVM_MEDIUM)
        reg_write(OFF_CTRL, 32'h0);

        // Test 4: Reserved offsets read as 0 (R23)
        reg_write_raw(8'h24, 32'hDEAD_BEEF);
        reg_read(8'h24, rd);
        if (rd !== 32'h0) begin
            err_count++;
            `uvm_error("ERR_INJ", $sformatf(
                "[SCOREBOARD_ERROR] R23: Reserved 0x24 = 0x%08h (exp 0)", rd))
        end
        reg_write_raw(8'h30, 32'hCAFE_BABE);
        reg_read(8'h30, rd);
        if (rd !== 32'h0) begin
            err_count++;
            `uvm_error("ERR_INJ", $sformatf(
                "[SCOREBOARD_ERROR] R23: Reserved 0x30 = 0x%08h (exp 0)", rd))
        end
        `uvm_info("ERR_INJ", "R23 Reserved offsets: PASS", UVM_MEDIUM)

        // Test 5: TX write while EN=0 silently ignored
        reg_write(OFF_CTRL, 32'h0);
        push_tx(32'hAA);
        reg_write(OFF_CTRL, 32'h0000_0003);
        reg_read(OFF_STATUS, status);
        if (!status[2]) begin
            err_count++;
            `uvm_error("ERR_INJ",
                "[SCOREBOARD_ERROR] TX write when EN=0 was NOT ignored (TX_EMPTY=0)")
        end else
            `uvm_info("ERR_INJ", "TX write when EN=0 ignored: PASS", UVM_MEDIUM)

        // Test 6: RX overflow (R14)
        configure_dut(.mode(2'b00), .width(2'b00), .clk_div(16'd2));
        reg_write(OFF_INT_STAT, 32'h001F);
        assert_ss();
        for (int i = 0; i < 8; i++) push_tx(32'hBB);
        repeat(8) wait_transfer_done();
        push_tx(32'hCC);
        wait_transfer_done();
        deassert_ss();
        reg_read(OFF_STATUS, status);
        if (!status[6]) begin
            err_count++;
            `uvm_error("ERR_INJ",
                "[SCOREBOARD_ERROR] R14: RX_OVF not set after xfer to full RX FIFO")
        end else
            `uvm_info("ERR_INJ", "R14 RX_OVF: PASS", UVM_MEDIUM)
        reg_read(OFF_INT_STAT, rd);
        cov.sample_irq(rd[4:0], 5'h1F);
        if (!rd[3]) begin
            err_count++;
            `uvm_error("ERR_INJ", "[SCOREBOARD_ERROR] R14: INT_STAT[RX_OVF] not set")
        end
        for (int i=0;i<8;i++) pop_rx(rd);
        reg_write(OFF_INT_STAT, 32'h001F);
        reg_write(OFF_CTRL, 32'h0);
    endtask
endclass

class error_injection_test extends spi_base_test;
    `uvm_component_utils(error_injection_test)

    function new(string name, uvm_component parent);
        super.new(name, parent);
        test_name = "error_injection_test";
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        error_inject_seq::type_id::set_inst_override(
            error_inject_seq::get_type(), "*");
    endfunction

    task run_test_body(uvm_phase phase);
        error_inject_seq apb_seq = error_inject_seq::type_id::create("apb_seq");
        spi_slave_seq    spi_seq = spi_slave_seq::type_id::create("spi_seq");

        apb_seq.cov           = get_cov();
        spi_seq.miso_pattern  = 32'h3C3C_3C3C;
        spi_seq.num_transfers = 30;
        m_env.m_spi_agent.m_drv.miso_pattern = 32'h3C3C_3C3C;

        run_parallel(apb_seq, spi_seq);
        get_sb().error_count += apb_seq.err_count;
    endtask
endclass
`endif
