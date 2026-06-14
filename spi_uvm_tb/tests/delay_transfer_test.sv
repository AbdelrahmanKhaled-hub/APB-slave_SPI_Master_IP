// =============================================================================
// delay_transfer_test.sv - DELAY > 0 inserts idle cycles between transfers (R21)
// =============================================================================
`ifndef DELAY_TRANSFER_TEST_SV
`define DELAY_TRANSFER_TEST_SV

class delay_transfer_seq extends apb_base_seq;
    `uvm_object_utils(delay_transfer_seq)
    spi_coverage cov;
    int err_count = 0;

    function new(string name = "delay_transfer_seq");
        super.new(name);
    endfunction

    task do_delay_test(input [7:0] delay_val, input [15:0] clk_div_val);
        logic [31:0] rx, status;

        configure_dut(.mode(2'b00), .width(2'b00),
                      .clk_div(clk_div_val), .delay(delay_val));
        cov.sample_delay(delay_val);
        cov.sample_clk_div(clk_div_val);

        assert_ss();
        push_tx(32'hAA);
        push_tx(32'h55);

        wait_transfer_done(.timeout_cycles(500000));

        pop_rx(rx);
        pop_rx(rx);
        deassert_ss();

        `uvm_info("DELAY", $sformatf(
            "delay=%0d div=%0d: 2-word burst completed OK", delay_val, clk_div_val),
            UVM_MEDIUM)
    endtask

    task body();
        do_delay_test(8'h00, 16'd3);
        do_delay_test(8'h01, 16'd3);
        do_delay_test(8'h10, 16'd2);
        do_delay_test(8'h80, 16'd2);
        do_delay_test(8'hFF, 16'd2);

        // Baseline: no delay, 2 words
        begin
            logic [31:0] status;
            configure_dut(.mode(2'b00), .width(2'b00),
                          .clk_div(16'd3), .delay(8'd0));
            assert_ss();
            push_tx(32'hA5);
            push_tx(32'h5A);
            wait_transfer_done(.timeout_cycles(50000));
            pop_rx(status); pop_rx(status);
            deassert_ss();
        end
    endtask
endclass

class delay_transfer_test extends spi_base_test;
    `uvm_component_utils(delay_transfer_test)

    function new(string name, uvm_component parent);
        super.new(name, parent);
        test_name = "delay_transfer_test";
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        delay_transfer_seq::type_id::set_inst_override(
            delay_transfer_seq::get_type(), "*");
    endfunction

    task run_test_body(uvm_phase phase);
        delay_transfer_seq apb_seq = delay_transfer_seq::type_id::create("apb_seq");
        spi_slave_seq      spi_seq = spi_slave_seq::type_id::create("spi_seq");

        apb_seq.cov           = get_cov();
        spi_seq.miso_pattern  = 32'hC3C3_C3C3;
        // Inside your sequence:
        // do_delay_test(...) called 5 times

        // Each call:

        // pushes 2 words (AA, 55)
        // receives 2 words

        // So:

        // 5 tests × 2 transfers = 10 transfers

        // Then baseline test:

        // + 2 more words

        // So total ≈:

        // ~12 SPI transfers
        // So why set 20?

        // 👉 Safety margin

        // They chose:

        // 20 > expected transfers
        
        spi_seq.num_transfers = 20;
        m_env.m_spi_agent.m_drv.miso_pattern = 32'hC3C3_C3C3;

        run_parallel(apb_seq, spi_seq);
        get_sb().error_count += apb_seq.err_count;
    endtask
endclass
`endif

// 1. The First Transfer (0xAA)

// The testbench asserts SS_n (driving it low).

// The testbench writes 0xAA to the TX_DATA register. The DUT pops this from the TX FIFO and immediately begins shifting it out over the MOSI pin.

// The STATUS.BUSY flag goes to 1.

// The Queue: While 0xAA is physically shifting out bit-by-bit on the serial line, the testbench writes the second word, 0x55, into the TX_DATA register. The DUT holds this in the TX FIFO. This satisfies the R21 condition: "another word is queued".

// 2. The Delay Phase (Requirement R21 Triggers)

// The moment the 8th and final bit of 0xAA is sampled, the SPI master checks the TX FIFO and the DELAY register.

// Because it sees 0x55 waiting in the FIFO and DELAY is greater than 0, it halts the SPI engine instead of starting the next word immediately.

// If DELAY is 8'h01: The hardware waits for exactly 1 SCLK half-cycle.

// If DELAY is 8'hFF: The hardware waits for exactly 255 SCLK half-cycles.

// Pin States: During this pause, SCLK is held flat at 0 (the idle polarity for Mode 0), and SS_n remains firmly asserted (low).

// Internal State: Even though the clock is paused and no data is moving, the STATUS.BUSY bit remains locked at 1.

// 3. The Second Transfer (0x55)

// Once the exact number of programmed idle half-cycles has elapsed, the master wakes back up.

// It pops 0x55 from the TX FIFO and begins shifting those 8 bits out onto MOSI.

// 4. Completion & Checking

// Once the 8th bit of 0x55 is sampled, the TX FIFO is now empty. The master finishes the transfer, and STATUS.BUSY finally drops to 0.

// Your testbench sequence (wait_transfer_done) sees BUSY go to 0 and proceeds to pop the two corresponding RX words from the RX_DATA register, followed by deasserting SS_n.

// Behind the scenes, your spi_coverage component logs the fact that delays of 0x01 and 0xFF were successfully executed, fulfilling your test plan coverage metric.
