// =============================================================================
// coverage.sv - Functional coverage collector (uvm_subscriber)
// =============================================================================
`ifndef COVERAGE_SV
`define COVERAGE_SV

class spi_coverage extends uvm_subscriber #(spi_seq_item);
    `uvm_component_utils(spi_coverage)

    spi_seq_item txn;

    // ---- APB register coverage (sampled separately via analysis imp) --------
    logic [7:0]  cv_addr;
    logic        cv_write;
    logic [31:0] cv_data;

    // ---- SPI transfer coverage fields ----
    logic [1:0]  cv_mode;
    logic [1:0]  cv_width;
    logic        cv_lsb_first;
    logic [3:0]  cv_ss_n;

    // ---- Config coverage (set by test sequences) ----
    logic [15:0] cv_clk_div;
    logic [7:0]  cv_delay;

    // ---- Interrupt coverage ----
    logic [4:0]  cv_int_stat;
    logic [4:0]  cv_int_en;

    // ---- FIFO occupancy ----
    int cv_tx_count;
    int cv_rx_count;

    // ===== Covergroup: SPI mode x width x bit-order (24 bins + cross) ========
    covergroup cg_spi_config;
        option.per_instance = 1;
        cp_mode : coverpoint cv_mode {
            bins mode0 = {2'b00};
            bins mode1 = {2'b01};
            bins mode2 = {2'b10};
            bins mode3 = {2'b11};
        }
        cp_width : coverpoint cv_width {
            bins w8  = {2'b00};
            bins w16 = {2'b01};
            bins w32 = {2'b10};
        }
        cp_order : coverpoint cv_lsb_first {
            bins msb_first = {1'b0};
            bins lsb_first = {1'b1};
        }
        // 4 modes x 3 widths x 2 orders = 24 required bins
        cx_mode_width_order : cross cp_mode, cp_width, cp_order;
    endgroup

    // ===== Covergroup: CLK_DIV corners =======================================
    covergroup cg_clk_div;
        option.per_instance = 1;
        // f_SCLK = f_PCLK / (2 * (DIV + 1))
        cp_div : coverpoint cv_clk_div {
            bins div0    = {16'h0000};
            bins div1    = {16'h0001};
            bins div2    = {16'h0002};
            bins div3    = {16'h0003};
            bins div255  = {16'h00FF};
            bins div1024 = {16'h0400};
            bins div65535= {16'hFFFF};
            bins div_mid = {[16'h0004:16'h00FE]};
            bins div_large= {[16'h0401:16'hFFFE]};
        }
    endgroup

    // ===== Covergroup: FIFO occupancy ========================================
    covergroup cg_fifo_occ;
        option.per_instance = 1;
        cp_tx : coverpoint cv_tx_count {
            bins tx_empty = {0};
            bins tx_one   = {1};
            bins tx_mid   = {4};
            bins tx_seven = {7};
            bins tx_full  = {8};
        }
        cp_rx : coverpoint cv_rx_count {
            bins rx_empty = {0};
            bins rx_one   = {1};
            bins rx_mid   = {4};
            bins rx_seven = {7};
            bins rx_full  = {8};
        }
    endgroup

    // ===== Covergroup: Interrupts ============================================
    covergroup cg_interrupts;
        option.per_instance = 1;
        // Each of the 5 interrupts: asserted
        cp_tx_empty_irq : coverpoint cv_int_stat[0] { bins set = {1}; }
        cp_rx_full_irq  : coverpoint cv_int_stat[1] { bins set = {1}; }
        cp_tx_ovf_irq   : coverpoint cv_int_stat[2] { bins set = {1}; }
        cp_rx_ovf_irq   : coverpoint cv_int_stat[3] { bins set = {1}; }
        cp_txdone_irq   : coverpoint cv_int_stat[4] { bins set = {1}; }
        // Masked (int_en=0, int_stat=1 -> no IRQ but status set)
        cp_tx_empty_masked : coverpoint (cv_int_stat[0] & ~cv_int_en[0]) { bins masked = {1}; }
        cp_rx_full_masked  : coverpoint (cv_int_stat[1] & ~cv_int_en[1]) { bins masked = {1}; }
        cp_tx_ovf_masked   : coverpoint (cv_int_stat[2] & ~cv_int_en[2]) { bins masked = {1}; }
        cp_rx_ovf_masked   : coverpoint (cv_int_stat[3] & ~cv_int_en[3]) { bins masked = {1}; }
        cp_txdone_masked   : coverpoint (cv_int_stat[4] & ~cv_int_en[4]) { bins masked = {1}; }
    endgroup

    // ===== Covergroup: DELAY =================================================
    covergroup cg_delay;
        option.per_instance = 1;
        cp_delay : coverpoint cv_delay {
            bins delay0    = {8'h00};
            bins delay1    = {8'h01};
            bins delay_large = {[8'h80:8'hFF]};
            bins delay_mid   = {[8'h02:8'h7F]};
        }
    endgroup

    // ===== Covergroup: Loopback ==============================================
    covergroup cg_loopback;
        option.per_instance = 1;
        cp_lb_width : coverpoint cv_width {
            bins lb_w8  = {2'b00};
            bins lb_w16 = {2'b01};
            bins lb_w32 = {2'b10};
        }
    endgroup

    // ===== Covergroup: APB register accesses =================================
    covergroup cg_apb_regs;
        option.per_instance = 1;
        cp_reg : coverpoint cv_addr {
            bins ctrl     = {8'h00};
            bins status   = {8'h04};
            bins tx_data  = {8'h08};
            bins rx_data  = {8'h0C};
            bins clk_div  = {8'h10};
            bins ss_ctrl  = {8'h14};
            bins int_en   = {8'h18};
            bins int_stat = {8'h1C};
            bins delay_r  = {8'h20};
        }
        cp_op : coverpoint cv_write {
            bins wr = {1}; bins rd = {1'b0};
        }
        cx_reg_op : cross cp_reg, cp_op;
    endgroup

    function new(string name, uvm_component parent);
        super.new(name, parent);
        cg_spi_config = new();
        cg_clk_div    = new();
        cg_fifo_occ   = new();
        cg_interrupts = new();
        cg_delay      = new();
        cg_loopback   = new();
        cg_apb_regs   = new();
    endfunction

    // Called automatically by UVM subscriber when SPI transaction arrives
    function void write(spi_seq_item t);
        cv_mode      = t.mode;
        cv_width     = t.width;
        cv_lsb_first = t.lsb_first;
        cv_ss_n      = t.ss_n;
        cg_spi_config.sample();
    endfunction

    // Sampling tasks called by sequences / virtual sequences
    function void sample_apb(logic [7:0] addr, logic write, logic [31:0] data);
        cv_addr  = addr;
        cv_write = write;
        cv_data  = data;
        cg_apb_regs.sample();
    endfunction

    function void sample_clk_div(logic [15:0] div);
        cv_clk_div = div;
        cg_clk_div.sample();
    endfunction

    function void sample_delay(logic [7:0] delay);
        cv_delay = delay;
        cg_delay.sample();
    endfunction

    function void sample_fifo(int tx_cnt, int rx_cnt);
        cv_tx_count = tx_cnt;
        cv_rx_count = rx_cnt;
        cg_fifo_occ.sample();
    endfunction

    function void sample_irq(logic [4:0] int_stat, logic [4:0] int_en);
        cv_int_stat = int_stat;
        cv_int_en   = int_en;
        cg_interrupts.sample();
    endfunction

    function void sample_loopback(logic [1:0] width);
        cv_width = width;
        cg_loopback.sample();
    endfunction

    function void report_phase(uvm_phase phase);
        real func_cov, apb_cov, irq_cov, div_cov;
        func_cov = (cg_spi_config.get_coverage() + cg_fifo_occ.get_coverage() +
                    cg_interrupts.get_coverage() + cg_delay.get_coverage() +
                    cg_loopback.get_coverage()) / 5.0;
        apb_cov  = cg_apb_regs.get_coverage();
        div_cov  = cg_clk_div.get_coverage();

        `uvm_info("COV", $sformatf("SPI config coverage: %.1f%%", cg_spi_config.get_coverage()), UVM_NONE)
        `uvm_info("COV", $sformatf("APB reg coverage: %.1f%%", apb_cov), UVM_NONE)
        `uvm_info("COV", $sformatf("CLK_DIV corners: %.1f%%", div_cov), UVM_NONE)
        `uvm_info("COV", $sformatf("FIFO occupancy: %.1f%%", cg_fifo_occ.get_coverage()), UVM_NONE)
        `uvm_info("COV", $sformatf("Interrupt coverage: %.1f%%", cg_interrupts.get_coverage()), UVM_NONE)
        `uvm_info("COV", $sformatf("Delay coverage: %.1f%%", cg_delay.get_coverage()), UVM_NONE)
        `uvm_info("COV", $sformatf("Loopback coverage: %.1f%%", cg_loopback.get_coverage()), UVM_NONE)
        $display("Functional Coverage: %.1f%%", func_cov);
        $display("Total Coverage: %.1f%%", (func_cov + apb_cov) / 2.0);
    endfunction
endclass

`endif
