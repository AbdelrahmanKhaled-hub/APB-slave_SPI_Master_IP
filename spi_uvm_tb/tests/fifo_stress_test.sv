// =============================================================================
// fifo_stress_test.sv - FIFO fill/drain, overflow, back-to-back (R9-R15)
// =============================================================================
`ifndef FIFO_STRESS_TEST_SV
`define FIFO_STRESS_TEST_SV

class fifo_stress_seq extends apb_base_seq;
    `uvm_object_utils(fifo_stress_seq)
    spi_coverage cov;
    int err_count = 0;

    function new(string name = "fifo_stress_seq");
        super.new(name);
    endfunction

    task body();
        logic [31:0] rd, status;
      
       // --- Test 1: Fill TX FIFO to 8 and verify TX_FULL ----
        configure_dut(.mode(2'b00), .width(2'b00), .clk_div(16'd2), .loopback(1'b1));  // loopback to generate RX data without needing an external SPI master
        for (int i = 0; i < 8; i++) begin
            push_tx(32'h0000_0000 + i);
            cov.sample_apb(`TX_DATA, 1'b1, i);
            cov.sample_fifo(i + 1, 0); // Captures tx_one, tx_mid, tx_seven
        end     

        // 9th push -> TX_OVF
        push_tx(32'hDEAD_BEEF);
        reg_read(OFF_STATUS, status);  // read the status register to check the TX_OVF bit
        if (!status[5]) begin // TX_OVF is bit 5 in the status register and should be set after pushing to a full FIFO 
            err_count++;
            `uvm_error("FIFO", "[SCOREBOARD_ERROR] TX_OVF not set after push to full FIFO (R13)")
        end
        reg_read(OFF_INT_STAT, rd);
        cov.sample_irq(rd[4:0], 5'h1F);  
        if (!rd[2]) begin  // also check the interrupt status register to verify that the TX_OVF interrupt bit (bit 2) is set
            err_count++;
            `uvm_error("FIFO", "[SCOREBOARD_ERROR] INT_STAT[TX_OVF] not set (R13)")
        end
        reg_write(OFF_INT_STAT, 32'h001F);  // Clear all interrupts by writing 1's to the INT_STAT bits

        // Drain via 8 SPI transfers
        assert_ss();
        repeat (8) wait_transfer_done(); // wait for 8 transfers to complete (in loopback mode, each transfer will generate one RX entry and consume one TX entry, so after 8 transfers the FIFO should be empty again)
        deassert_ss();

        // RX FIFO has 8 entries now
        reg_read(OFF_STATUS, status);
        cov.sample_fifo(0, 8);
        if (!status[3]) begin  // RX_FULL is bit 3 in the status register and should be set when there are 8 entries in the RX FIFO
            err_count++;
            `uvm_error("FIFO", "[SCOREBOARD_ERROR] RX_FULL not set after 8 receives (R12)")
        end

        // Read 8 RX entries - verify FIFO order
        for (int i = 0; i < 8; i++) begin
            pop_rx(rd);
            cov.sample_apb(OFF_RX_DATA, 1'b0, rd);
            cov.sample_fifo(0, 7 - i);
            if (rd[7:0] !== i[7:0]) begin
                err_count++;
                `uvm_error("FIFO", $sformatf(
                    "[SCOREBOARD_ERROR] FIFO order: exp=%0d got=0x%02h", i, rd[7:0]))
            end
        end

        // RX read when empty -> 0, no OVF (R15)
        pop_rx(rd);
        if (rd !== 32'h0) begin
            err_count++;
            `uvm_error("FIFO", $sformatf(
                "[SCOREBOARD_ERROR] R15: Empty RX read: exp=0 got=0x%08h", rd))
        end
        reg_read(OFF_STATUS, status);
        if (status[6]) begin  // RX_OVF is bit 6 in the status register and should NOT be set when reading from an empty FIFO (it only gets set when pushing to a full FIFO, not when popping from an empty FIFO)
            err_count++;
            `uvm_error("FIFO", "[SCOREBOARD_ERROR] R15: RX_OVF set on empty read (must not be)")
        end

        // Back-to-back transfers
        // test that we can do back-to-back transfers without deasserting SS in between 
        configure_dut(.mode(2'b00), .width(2'b00), .clk_div(16'd2), .loopback(1'b1));  // reconfigure to reset the FIFOs and status
        assert_ss();
        for (int i = 0; i < 4; i++) push_tx(32'hAA + i);  // push 4 entries to TX FIFO
        repeat(4) wait_transfer_done();  // wait for 4 transfers to complete, which will fill the RX FIFO with 4 entries
        deassert_ss();  
        for (int i = 0; i < 4; i++) pop_rx(rd); // pop the 4 RX entries

        cov.sample_fifo(0, 0); // FIFO should be empty at the end of the test
    endtask
endclass

class fifo_stress_test extends spi_base_test;
    `uvm_component_utils(fifo_stress_test)

    function new(string name, uvm_component parent);
        super.new(name, parent);
        test_name = "fifo_stress_test";
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
//        fifo_stress_seq::type_id::set_inst_override(fifo_stress_seq::get_type(), "*");
    endfunction

    task run_test_body(uvm_phase phase);
        fifo_stress_seq apb_seq = fifo_stress_seq::type_id::create("apb_seq");
        spi_slave_seq   spi_seq = spi_slave_seq::type_id::create("spi_seq");

        apb_seq.cov           = get_cov();
        spi_seq.miso_pattern  = 32'h5A5A_5A5A;
//        spi_seq.num_transfers = 20;
        spi_seq.num_transfers = 12;
        m_env.m_spi_agent.m_drv.miso_pattern = 32'h5A5A_5A5A;

        run_parallel(apb_seq, spi_seq);
        get_sb().error_count += apb_seq.err_count;
    endtask
endclass
`endif
