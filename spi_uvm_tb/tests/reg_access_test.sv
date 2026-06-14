`ifndef REG_ACCESS_TEST_SV
`define REG_ACCESS_TEST_SV

class reg_access_seq extends apb_base_seq;
    `uvm_object_utils(reg_access_seq)
    spi_coverage cov;
    int err_count = 0;

    function new(string name = "reg_access_seq");
        super.new(name);
    endfunction

    task check_reg(input string rname, input [7:0] addr,
                   input [31:0] exp, input [31:0] mask = 32'hFFFF_FFFF);
        logic [31:0] rd;
        reg_read(addr, rd);
        cov.sample_apb(addr, 1'b0, rd);
        if ((rd & mask) !== (exp & mask)) begin
            err_count++;
            `uvm_error("REG_ACCESS", $sformatf(
                "[SCOREBOARD_ERROR] %s: exp=0x%08h got=0x%08h mask=0x%08h",
                rname, exp & mask, rd & mask, mask))
        end else
            `uvm_info("REG_ACCESS", $sformatf("%s OK: 0x%08h", rname, rd), UVM_MEDIUM)
    endtask

    task body();
        logic [31:0] rd;

        // R2: Reset values
        check_reg("CTRL_RST",     OFF_CTRL,    32'h0000_0000);
        check_reg("STATUS_RST",   OFF_STATUS,  32'h0000_0014, 32'h0000_007F);
        check_reg("CLK_DIV_RST",  OFF_CLK_DIV, 32'h0000_0000, 32'h0000_FFFF);
        check_reg("SS_CTRL_RST",  OFF_SS_CTRL, 32'h0000_0000, 32'h0000_00FF);
        check_reg("INT_EN_RST",   OFF_INT_EN,  32'h0000_0000, 32'h0000_001F);
        check_reg("INT_STAT_RST", OFF_INT_STAT,32'h0000_0000, 32'h0000_001F);
        check_reg("DELAY_RST",    OFF_DELAY,   32'h0000_0000, 32'h0000_00FF);

        // R1: Write-read all R/W registers
        reg_write(OFF_CTRL, 32'h0000_00C3);
        cov.sample_apb(OFF_CTRL, 1'b1, 32'h0000_00C3);
        check_reg("CTRL_WR", OFF_CTRL, 32'h0000_00C3, 32'h0000_00FF);
        reg_write(OFF_CTRL, 32'h0);

        reg_write(OFF_CLK_DIV, 32'h0000_ABCD);
        cov.sample_apb(OFF_CLK_DIV, 1'b1, 32'h0000_ABCD);
        check_reg("CLK_DIV_WR", OFF_CLK_DIV, 32'h0000_ABCD, 32'h0000_FFFF);
        reg_write(OFF_CLK_DIV, 32'h0);

        reg_write(OFF_SS_CTRL, 32'h0000_00A5);
        cov.sample_apb(OFF_SS_CTRL, 1'b1, 32'h0000_00A5);
        check_reg("SS_CTRL_WR", OFF_SS_CTRL, 32'h0000_00A5, 32'h0000_00FF);
        reg_write(OFF_SS_CTRL, 32'h0);

        reg_write(OFF_INT_EN, 32'h0000_001F);
        cov.sample_apb(OFF_INT_EN, 1'b1, 32'h0000_001F);
        check_reg("INT_EN_WR", OFF_INT_EN, 32'h0000_001F, 32'h0000_001F);
        reg_write(OFF_INT_EN, 32'h0);

        reg_write(OFF_DELAY, 32'h0000_00FF);
        cov.sample_apb(OFF_DELAY, 1'b1, 32'h0000_00FF);
        check_reg("DELAY_WR", OFF_DELAY, 32'h0000_00FF, 32'h0000_00FF);
        reg_write(OFF_DELAY, 32'h0);

        // ---------------------------------------------------------
        // FORCE THE WO READ (To pass SVA: a_txdata_wo_reads_zero)
        // ---------------------------------------------------------
        reg_read(OFF_TX_DATA, rd);
        if (rd !== 32'h0) begin
            err_count++;
            `uvm_error("REG_ACCESS", $sformatf(
                "[SCOREBOARD_ERROR] TX_DATA read (WO): exp=0 got=0x%08h", rd))
        end else begin
            `uvm_info("REG_ACCESS", "TX_DATA read returned 0 OK", UVM_MEDIUM)
        end

        // R23: Reserved offsets read as 0
        reg_read(8'h24, rd);
        if (rd !== 32'h0) begin
            err_count++;
            `uvm_error("REG_ACCESS", $sformatf(
                "[SCOREBOARD_ERROR] Reserved 0x24: exp=0 got=0x%08h", rd))
        end
        reg_read(8'h28, rd);
        if (rd !== 32'h0) begin
            err_count++;
            `uvm_error("REG_ACCESS", $sformatf(
                "[SCOREBOARD_ERROR] Reserved 0x28: exp=0 got=0x%08h", rd))
        end
    endtask
endclass

class reg_access_test extends spi_base_test;
    `uvm_component_utils(reg_access_test)

    function new(string name, uvm_component parent);
        super.new(name, parent);
        test_name = "reg_access_test";
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        reg_access_seq::type_id::set_inst_override(reg_access_seq::get_type(), "*");
    endfunction

    task run_test_body(uvm_phase phase);
        reg_access_seq seq = reg_access_seq::type_id::create("seq");
        seq.cov = get_cov();
        seq.start(m_env.m_apb_agent.m_seqr);
        get_sb().error_count += seq.err_count;
    endtask
endclass
`endif