// =============================================================================
// clk_div_corner_test.sv - DIV corners: 0,1,small,large (R8,R24,R25)
// =============================================================================
`ifndef CLK_DIV_CORNER_TEST_SV
`define CLK_DIV_CORNER_TEST_SV

class clk_div_corner_seq extends apb_base_seq;
    `uvm_object_utils(clk_div_corner_seq)
    spi_coverage cov;
    int err_count = 0;

    function new(string name = "clk_div_corner_seq");
        super.new(name);
    endfunction

    task do_transfer_div(input [15:0] div, input [31:0] tx);
        logic [31:0] status;
        int timeout;
        // larger div → slower SCLK → longer transfer time
        timeout = (div > 16'd1024) ? 100000 : (int'(div) + 1) * 200 + 2000;

        configure_dut(.mode(2'b00), .width(2'b00), .clk_div(div));
        cov.sample_clk_div(div);
        assert_ss();
        push_tx(tx);

        repeat (timeout) begin
            reg_read(OFF_STATUS, status);
            if (!status[0]) break;
        end
        if (status[0]) begin
            err_count++;
            `uvm_error("CLK_DIV", $sformatf(
                "[CHECKER_ERROR] clk_div_timeout DIV=%0d timed out", div))
        end
        pop_rx(status);
        deassert_ss();
        `uvm_info("CLK_DIV", $sformatf("DIV=%0d tx=0x%02h OK", div, tx[7:0]), UVM_MEDIUM)
    endtask

    task body();
        // R24: DIV=0 no divide-by-zero
        do_transfer_div(16'd0,    32'hAA);
        do_transfer_div(16'd1,    32'hBB);
        do_transfer_div(16'd2,    32'hCC);
        do_transfer_div(16'd3,    32'hDD);
        do_transfer_div(16'd255,  32'hEE);
        do_transfer_div(16'd1024, 32'hFF);
        do_transfer_div(16'd2048, 32'h55);

        // R25: mid-transfer CLK_DIV write must not break current transfer
        begin
            logic [31:0] status;
            configure_dut(.mode(2'b00), .width(2'b00), .clk_div(16'd255));
            assert_ss();
            push_tx(32'hA5);
            repeat(10) begin
                reg_read(OFF_STATUS, status);
            end
            // current transfer continues with old clock until completion, 
            // then new clock takes effect for next transfer
            reg_write(OFF_CLK_DIV, 32'h0000_0001);
            repeat(100000) begin
                reg_read(OFF_STATUS, status);
                if (!status[0]) break;
            end
            if (status[0]) begin
                err_count++;
                `uvm_error("CLK_DIV",
                    "[CHECKER_ERROR] mid_xfer_div_change: transfer never completed")
            end
            pop_rx(status);
            deassert_ss();
        end
    endtask
endclass

class clk_div_corner_test extends spi_base_test;
    `uvm_component_utils(clk_div_corner_test)

    function new(string name, uvm_component parent);
        super.new(name, parent);
        test_name = "clk_div_corner_test";
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        clk_div_corner_seq::type_id::set_inst_override(
            clk_div_corner_seq::get_type(), "*");
    endfunction

    task run_test_body(uvm_phase phase);
        clk_div_corner_seq apb_seq = clk_div_corner_seq::type_id::create("apb_seq");
        spi_slave_seq      spi_seq = spi_slave_seq::type_id::create("spi_seq");

        apb_seq.cov           = get_cov();
        spi_seq.miso_pattern  = 32'h5A5A_5A5A;
        // R24 Block: It calls do_transfer_div() 7 times
        // R25 Block: It pushes one word (32'hA5) to the TX FIFO
        // so total all are 8 transfers so 10 is a marginally safe number 

        run_parallel(apb_seq, spi_seq);
        get_sb().error_count += apb_seq.err_count;
    endtask
endclass
`endif
