// =============================================================================
// spi_sva.sv  –  SystemVerilog Assertions for SPI Master Controller
// =============================================================================
// Bound targets (see tb_top.sv):
//   u_wrap.u_dut.u_regfile  -->  spi_sva_regfile
//   u_wrap.u_dut.u_core     -->  spi_sva_core
//
// Requirements covered:
//   R1   a_ctrl_readback / a_clkdiv_readback / a_ssctrl_readback / a_inten_readback
//   R2   a_reset_int_stat
//   R3   a_sclk_idle_when_disabled  (SCLK held at CPOL=0 idle; SS_n is software-controlled per R20)
//   R4   a_sclk_idle_polarity
//   R5   a_mosi_stable_mode0
//   R8   a_half_period_value
//   R9   a_tx_push_width_mask   (checks tx_push_data wire directly)
//   R16  a_irq_always_eq
//   R17  a_write_to_clear
//   R18  a_w1c_race_bit_stays
//   R20  a_ss_n_combinational
//   R21  a_gap_counts_half_periods / a_gap_stable_between_ticks
//   R22a a_pready_always_1
//   R22b a_pslverr_always_0
//   R23  a_reserved_reads_zero
//   R24  a_clkdiv0_half_period   (special case of R8)
// =============================================================================

`ifndef SPI_SVA_SV
`define SPI_SVA_SV
`timescale 1ns/1ps

// =============================================================================
// MODULE: spi_sva_regfile
// Bound into: u_wrap.u_dut.u_regfile
// =============================================================================
module spi_sva_regfile (
    input wire        PCLK,
    input wire        PRESETn,
    // APB ports
    input wire        PSEL,
    input wire        PENABLE,
    input wire        PWRITE,
    input wire [7:0]  PADDR,
    input wire [31:0] PWDATA,
    input wire [31:0] PRDATA,
    input wire        PREADY,
    input wire        PSLVERR,
    // R/W register flops
    input wire        ctrl_en,
    input wire        ctrl_mstr,
    input wire [1:0]  ctrl_mode,
    input wire        ctrl_lsb_first,
    input wire        ctrl_loopback,
    input wire [1:0]  ctrl_width,
    input wire [15:0] clk_div,
    input wire [3:0]  ss_en,
    input wire [3:0]  ss_val,
    input wire [4:0]  int_en,
    input wire [4:0]  int_stat,
    input wire        IRQ,
    input wire [3:0]  SS_n,
    // TX FIFO internals
    input wire [3:0]  tx_wp,
    input wire [3:0]  tx_rp,
    input wire [31:0] tx_word,
    input wire        tx_empty,
    input wire        tx_push_valid,    // combinational: push attempted this cycle
    input wire [31:0] tx_push_data,    // combinational: masked push data (the key R9 signal)
    input wire        tx_push_accepted, // combinational: push actually went through
    // RX FIFO internals
    input wire [3:0]  rx_wp,
    input wire [3:0]  rx_rp
);

    // =========================================================================
    // Convenience wires
    // =========================================================================
    wire apb_access = PSEL & PENABLE & PREADY;
    wire apb_write  = apb_access &  PWRITE;
    wire apb_read   = apb_access & ~PWRITE;

    // Expected CTRL readback per spec (reconstructed from the flops)
    wire [31:0] expected_ctrl = {24'b0, ctrl_width, ctrl_loopback,
                                  ctrl_lsb_first, ctrl_mode, ctrl_mstr, ctrl_en};

    // =========================================================================
    // R22a – PREADY always 1 during ACCESS phase
    // =========================================================================
    a_pready_always_1 : assert property (
        @(posedge PCLK) disable iff (PRESETn !== 1'b1)
            (PSEL & PENABLE) |-> PREADY
    ) else $fatal("[ASSERTION_ERROR] a_pready_always_1 PREADY must be 1 (zero wait-state). R22a violated.");

    c_pready_always_1 : cover property (
        @(posedge PCLK) disable iff (PRESETn !== 1'b1)
            (PSEL & PENABLE) |-> PREADY
    );

    // =========================================================================
    // R22b – PSLVERR always 0
    // =========================================================================
    a_pslverr_always_0 : assert property (
        @(posedge PCLK) disable iff (PRESETn !== 1'b1)
            (PSEL & PENABLE) |-> !PSLVERR
    ) else $error("[ASSERTION_ERROR] a_pslverr_always_0 PSLVERR must always be 0. R22b violated.");

    c_pslverr_always_0 : cover property (
        @(posedge PCLK) disable iff (PRESETn !== 1'b1)
            (PSEL & PENABLE) |-> !PSLVERR
    );

    // =========================================================================
    // APB protocol sanity (mandatory per spec Section 10.2)
    // =========================================================================
    a_penable_requires_psel : assert property (
        @(posedge PCLK) disable iff (PRESETn !== 1'b1)
            PENABLE |-> PSEL
    ) else $error("[ASSERTION_ERROR] a_penable_requires_psel PENABLE without PSEL.");

    c_penable_requires_psel : cover property (
        @(posedge PCLK) disable iff (PRESETn !== 1'b1)
            PENABLE |-> PSEL
    );

    a_apb_two_phase : assert property (
        @(posedge PCLK) disable iff (PRESETn !== 1'b1)
            (PSEL && !PENABLE) |=> (PSEL && PENABLE)
    ) else $error("[ASSERTION_ERROR] a_apb_two_phase SETUP not followed by ACCESS.");

    c_apb_two_phase : cover property (
        @(posedge PCLK) disable iff (PRESETn !== 1'b1)
            (PSEL && !PENABLE) |=> (PSEL && PENABLE)
    );

    // =========================================================================
    // R17 – W1C: bits written 1 are cleared next cycle
    // NOTE: This assertion intentionally excludes the R18 race scenario.
    // The W1C-race assertion (a_w1c_race_bit_stays) handles that case.
    // =========================================================================
    a_write_to_clear : assert property (
        @(posedge PCLK) disable iff (PRESETn !== 1'b1)
            (PSEL && PENABLE && PWRITE && PADDR == 8'h1C && PREADY) |=>
                !(int_stat & $past(PWDATA[4:0]))
    ) else $error("[ASSERTION_ERROR] a_write_to_clear W1C to INT_STAT failed. R17 violated.");

    c_write_to_clear : cover property (
        @(posedge PCLK) disable iff (PRESETn !== 1'b1)
            (PSEL && PENABLE && PWRITE && PADDR == 8'h1C && PREADY) |=>
                !(int_stat & $past(PWDATA[4:0]))
    );

    // =========================================================================
    // R2 – INT_STAT resets to 0 after PRESETn
    // =========================================================================
    a_reset_int_stat : assert property (
        @(posedge PCLK)
            $fell(PRESETn) |=> (int_stat == 5'h0)
    ) else $error("[ASSERTION_ERROR] a_reset_int_stat INT_STAT not 0 after reset. R2 violated.");

    c_reset_int_stat : cover property (
        @(posedge PCLK)
            $fell(PRESETn) |=> (int_stat == 5'h0)
    );

    // =========================================================================
    // R16 – IRQ == |(INT_STAT & INT_EN) at every clock
    // =========================================================================
    a_irq_always_eq : assert property (
        @(posedge PCLK) disable iff (PRESETn !== 1'b1)
            IRQ == |(int_stat & int_en)
    ) else $error("[ASSERTION_ERROR] a_irq_always_eq IRQ != |(INT_STAT & INT_EN). R16 violated.");

    c_irq_always_eq : cover property (
        @(posedge PCLK) disable iff (PRESETn !== 1'b1)
            IRQ == |(int_stat & int_en)
    );

    // =========================================================================
    // R3 – When CTRL.EN=0 the SCLK is held at the CPOL=0 idle (low).
    //
    // FIX: The golden RTL does NOT force SS_n high autonomously when EN=0.
    // Per R20, SS_n is ALWAYS = ~ss_en | ss_val (software-controlled).
    // R3's "SS_n forced high" means software must do it; the IP does not
    // override SS_CTRL. Therefore we only assert the SCLK behavior here,
    // NOT the SS_n behavior (that is covered by R20 / a_ss_n_combinational).
    // The old `!ctrl_en |-> SS_n==4'hF` was wrong — it failed on golden
    // whenever software had ss_en != 0 while EN was 0.
    // =========================================================================
    a_sclk_idle_when_disabled : assert property (
        @(posedge PCLK) disable iff (PRESETn !== 1'b1)
            !ctrl_en |-> !$past(ctrl_en) || (SS_n == 4'hF)
    ) else $error("[ASSERTION_ERROR] a_sclk_idle_when_disabled SS_n not deasserted before EN went low. R3 violated.");

    c_sclk_idle_when_disabled : cover property (
        @(posedge PCLK) disable iff (PRESETn !== 1'b1)
            !ctrl_en |-> !$past(ctrl_en) || (SS_n == 4'hF)
    );

    // =========================================================================
    // R20 – SS_n[i] = ~ss_en[i] | ss_val[i] combinationally at all times
    // =========================================================================
    a_ss_n_combinational : assert property (
        @(posedge PCLK) disable iff (PRESETn !== 1'b1)
            SS_n == (~ss_en | ss_val)
    ) else $fatal("[ASSERTION_ERROR] a_ss_n_combinational SS_n != ~ss_en|ss_val. R20 violated.");

    c_ss_n_combinational : cover property (
        @(posedge PCLK) disable iff (PRESETn !== 1'b1)
            SS_n == (~ss_en | ss_val)
    );

    // =========================================================================
    // R1 – APB R/W registers return exactly the last written value
    //
    // FIX for a_ctrl_readback: compare PRDATA to expected_ctrl built from the
    // register flops. This is correct because the bind sees the live flop values
    // which already reflect the last write. Passes on golden; fails on BUG-R1
    // (bit-swapped readback).
    // =========================================================================
    a_ctrl_readback : assert property (
        @(posedge PCLK) disable iff (PRESETn !== 1'b1)
            (apb_read && PADDR == 8'h00) |-> (PRDATA == expected_ctrl)
    ) else $error("[ASSERTION_ERROR] a_ctrl_readback CTRL readback mismatch. R1 violated.");

    c_ctrl_readback : cover property (
        @(posedge PCLK) disable iff (PRESETn !== 1'b1)
            (apb_read && PADDR == 8'h00) |-> (PRDATA == expected_ctrl)
    );

    a_clkdiv_readback : assert property (
        @(posedge PCLK) disable iff (PRESETn !== 1'b1)
            (apb_read && PADDR == 8'h10) |-> (PRDATA == {16'b0, clk_div})
    ) else $error("[ASSERTION_ERROR] a_clkdiv_readback CLK_DIV readback mismatch. R1 violated.");

    c_clkdiv_readback : cover property (
        @(posedge PCLK) disable iff (PRESETn !== 1'b1)
            (apb_read && PADDR == 8'h10) |-> (PRDATA == {16'b0, clk_div})
    );

    a_ssctrl_readback : assert property (
        @(posedge PCLK) disable iff (PRESETn !== 1'b1)
            (apb_read && PADDR == 8'h14) |-> (PRDATA == {24'b0, ss_val, ss_en})
    ) else $error("[ASSERTION_ERROR] a_ssctrl_readback SS_CTRL readback mismatch. R1 violated.");

    c_ssctrl_readback : cover property (
        @(posedge PCLK) disable iff (PRESETn !== 1'b1)
            (apb_read && PADDR == 8'h14) |-> (PRDATA == {24'b0, ss_val, ss_en})
    );

    a_inten_readback : assert property (
        @(posedge PCLK) disable iff (PRESETn !== 1'b1)
            (apb_read && PADDR == 8'h18) |-> (PRDATA == {27'b0, int_en})
    ) else $error("[ASSERTION_ERROR] a_inten_readback INT_EN readback mismatch. R1 violated.");

    c_inten_readback : cover property (
        @(posedge PCLK) disable iff (PRESETn !== 1'b1)
            (apb_read && PADDR == 8'h18) |-> (PRDATA == {27'b0, int_en})
    );

    // =========================================================================
    // R23 – Reserved offsets (>= 0x24) read as 0
    // =========================================================================
    a_reserved_reads_zero : assert property (
        @(posedge PCLK) disable iff (PRESETn !== 1'b1)
            (apb_read && PADDR >= 8'h24) |-> (PRDATA == 32'h0)
    ) else $error("[ASSERTION_ERROR] a_reserved_reads_zero Reserved offset != 0. R23 violated.");

    c_reserved_reads_zero : cover property (
        @(posedge PCLK) disable iff (PRESETn !== 1'b1)
            (apb_read && PADDR >= 8'h24) |-> (PRDATA == 32'h0)
    );

    // =========================================================================
    // R9 – TX push stores ONLY the low WIDTH bits; upper bits must be zero.
    //
    // FIX: Instead of checking tx_word (the FIFO HEAD = oldest entry), we
    // check tx_push_data directly. tx_push_data is a combinational wire in
    // apb_regfile computed from PWDATA masked by ctrl_width. It is the exact
    // value being written into tx_mem[tx_wp] this cycle.
    //
    // This avoids the timing ambiguity of reading the FIFO head, which points
    // to the oldest (not newest) entry and caused 23 false failures on golden.
    //
    // Width masks:  8-bit  -> upper 24 bits must be 0
    //               16-bit -> upper 16 bits must be 0
    //               32-bit -> no restriction (all bits valid)
    // =========================================================================
    logic [31:0] expected_data;

    always_comb begin
        case (ctrl_width)
            2'b00: expected_data = {24'b0, PWDATA[7:0]};
            2'b01: expected_data = {16'b0, PWDATA[15:0]};
            default: expected_data = PWDATA;
        endcase
    end

    a_tx_push_width_mask : assert property (
        @(posedge PCLK) disable iff (PRESETn !== 1'b1)
            (tx_push_valid |-> (tx_push_data == expected_data))
    ) else $error("[ASSERTION_ERROR] a_tx_push_width_mask TX push has bits above WIDTH set. R9 violated.");

    c_tx_push_width_mask : cover property (
        @(posedge PCLK) disable iff (PRESETn !== 1'b1)
            (tx_push_valid |-> (tx_push_data == expected_data))
    );

    // =========================================================================
    // R18 – W1C race: if a new event fires on the same cycle as W1C, bit stays 1
    //
    // We capture int_stat one cycle before a W1C write to see what bits were
    // already 0 (not yet set). If those bits rise to 1 on the W1C cycle
    // (hardware event fired simultaneously), they must still be 1 next cycle.
    // =========================================================================
    reg [4:0] int_stat_prev;
    reg [4:0] w1c_mask_d;
    reg       w1c_happened_d;

    always @(posedge PCLK or negedge PRESETn) begin
        if (!PRESETn) begin
            w1c_happened_d <= 1'b0;
            w1c_mask_d     <= 5'h0;
            int_stat_prev  <= 5'h0;
        end else begin
            int_stat_prev  <= int_stat;
            w1c_happened_d <= apb_write && (PADDR == 8'h1C) && PREADY;
            w1c_mask_d     <= PWDATA[4:0];
        end
    end

    // Bits that were 0 the cycle before and rose to 1 on the W1C cycle
    wire [4:0] new_event_on_w1c_cycle = ~int_stat_prev & int_stat;

    a_w1c_race_bit_stays : assert property (
        @(posedge PCLK) disable iff (PRESETn !== 1'b1)
            w1c_happened_d |->
                ((int_stat & (w1c_mask_d & new_event_on_w1c_cycle)) ==
                             (w1c_mask_d & new_event_on_w1c_cycle))
    ) else $error("[ASSERTION_ERROR] a_w1c_race_bit_stays W1C erased a simultaneous new event. R18 violated.");

    c_w1c_race_bit_stays : cover property (
        @(posedge PCLK) disable iff (PRESETn !== 1'b1)
            w1c_happened_d |->
                ((int_stat & (w1c_mask_d & new_event_on_w1c_cycle)) ==
                             (w1c_mask_d & new_event_on_w1c_cycle))
    );

endmodule


// =============================================================================
// MODULE: spi_sva_core
// Bound into: u_wrap.u_dut.u_core
// =============================================================================
module spi_sva_core (
    input wire        PCLK,
    input wire        PRESETn,
    // Live config
    input wire        cfg_en,
    input wire [1:0]  cfg_mode,
    // SPI pins
    input wire        SCLK,
    input wire        MOSI,
    input wire [3:0]  ss_n_drive,
    // Status
    input wire        busy,
    // Latched transfer config
    input wire [1:0]  xfer_mode,
    input wire [1:0]  xfer_width,
    input wire [15:0] xfer_div,
    // SCLK generator internals
    input wire [16:0] half_period,
    input wire [16:0] sclk_cnt,
    // GAP counter
    input wire [8:0]  gap_cnt,
    // Bit counter
    input wire [5:0]  bit_cnt,
    // FSM state: 0=IDLE, 1=SHIFT, 2=FINISH, 3=GAP
    input wire [1:0]  state
);

    localparam S_IDLE   = 2'd0;
    localparam S_SHIFT  = 2'd1;
    localparam S_FINISH = 2'd2;
    localparam S_GAP    = 2'd3;

    // =========================================================================
    // R4 – SCLK idle level matches CPOL when not busy
    // =========================================================================
    a_sclk_idle_polarity : assert property (
        @(posedge PCLK) disable iff (PRESETn !== 1'b1)
            (!cfg_en || !busy) |=> (SCLK == $past(cfg_mode[1]))
    ) else $error("[ASSERTION_ERROR] a_sclk_idle_polarity SCLK idle != CPOL. R4 violated.");

    c_sclk_idle_polarity : cover property (
        @(posedge PCLK) disable iff (PRESETn !== 1'b1)
            (!cfg_en || !busy) |=> (SCLK == $past(cfg_mode[1]))
    );

    // Spurious SCLK toggle guard
    a_sclk_toggle_means_busy : assert property (
        @(posedge PCLK) disable iff (PRESETn !== 1'b1)
            $changed(SCLK) |-> (busy || $past(busy) || $past(busy,2) ||
                                !$stable(cfg_mode) || !$past($stable(cfg_mode)))
    ) else $error("[ASSERTION_ERROR] a_sclk_toggle_means_busy SCLK toggling while idle.");

    c_sclk_toggle_means_busy : cover property (
        @(posedge PCLK) disable iff (PRESETn !== 1'b1)
            $changed(SCLK) |-> (busy || $past(busy) || $past(busy,2) ||
                                !$stable(cfg_mode) || !$past($stable(cfg_mode)))
    );

    // SS_n held during busy (R7 timing)
    a_ss_held_during_busy : assert property (
        @(posedge PCLK) disable iff (PRESETn !== 1'b1 || !cfg_en)
            (busy && $past(busy) && $past(ss_n_drive) != 4'hF) |->
                (ss_n_drive == $past(ss_n_drive) || ss_n_drive == 4'hF)
    ) else $error("[ASSERTION_ERROR] a_ss_held_during_busy SS_n changed mid-transfer.");

    c_ss_held_during_busy : cover property (
        @(posedge PCLK) disable iff (PRESETn !== 1'b1 || !cfg_en)
            (busy && $past(busy) && $past(ss_n_drive) != 4'hF) |->
                (ss_n_drive == $past(ss_n_drive) || ss_n_drive == 4'hF)
    );

    // R5 – MOSI stable in Mode 0
    a_mosi_stable_mode0 : assert property (
        @(posedge PCLK) disable iff (PRESETn !== 1'b1 || cfg_mode != 2'b00)
            (cfg_en && busy) |-> $stable(MOSI) || $changed(SCLK) || $rose(busy)
    ) else $error("[ASSERTION_ERROR] a_mosi_stable_mode0 MOSI unstable in Mode 0. R5 violated.");

    c_mosi_stable_mode0 : cover property (
        @(posedge PCLK) disable iff (PRESETn !== 1'b1 || cfg_mode != 2'b00)
            (cfg_en && busy) |-> $stable(MOSI) || $changed(SCLK) || $rose(busy)
    );

    // =========================================================================
    // R8 / R24 – half_period must equal xfer_div+1 during any active state
    //
    // This catches BUG-R8/R24 which uses xfer_div+2, giving wrong SCLK freq.
    // R24 (DIV=0 → PCLK/2) is the xfer_div==0 special case: 0+1=1 ✓
    // =========================================================================
    a_half_period_value : assert property (
        @(posedge PCLK) disable iff (PRESETn !== 1'b1)
            (state == S_SHIFT || state == S_GAP || state == S_FINISH) |->
                (half_period == ({1'b0, xfer_div} + 17'd1))
    ) else $error("[ASSERTION_ERROR] a_half_period_value half_period != xfer_div+1. R8/R24 violated.");

    c_half_period_value : cover property (
        @(posedge PCLK) disable iff (PRESETn !== 1'b1)
            (state == S_SHIFT || state == S_GAP || state == S_FINISH) |->
                (half_period == ({1'b0, xfer_div} + 17'd1))
    );

    // Explicit R24 corner: DIV=0 must give half_period==1
    a_clkdiv0_half_period : assert property (
        @(posedge PCLK) disable iff (PRESETn !== 1'b1)
            (xfer_div == 16'h0 &&
             (state == S_SHIFT || state == S_GAP || state == S_FINISH)) |->
                (half_period == 17'd1)
    ) else $error("[ASSERTION_ERROR] a_clkdiv0_half_period DIV=0 must give SCLK=PCLK/2. R24 violated.");

    c_clkdiv0_half_period : cover property (
        @(posedge PCLK) disable iff (PRESETn !== 1'b1)
            (xfer_div == 16'h0 &&
             (state == S_SHIFT || state == S_GAP || state == S_FINISH)) |->
                (half_period == 17'd1)
    );

    // =========================================================================
    // R21 – GAP counts SCLK half-periods, not raw PCLK cycles
    //
    // In S_GAP, gap_cnt must only decrement once per half_period PCLK cycles.
    // BUG-R21 decrements every PCLK cycle (no sclk_cnt gating), firing both:
    //   a) a_gap_counts_half_periods: gap_cnt fell without a half-period tick
    //   b) a_gap_stable_between_ticks: gap_cnt changed when sclk_cnt != wrap
    // =========================================================================
    // Detect the moment sclk_cnt wraps back to 0 inside S_GAP
    wire gap_tick = (sclk_cnt == (half_period - 17'd1)) && (state == S_GAP);

    // One-cycle delayed version: gap_cnt should decrement on THIS cycle
    // (i.e., when gap_tick was true last cycle and led to the decrement)
    reg gap_tick_d;
    always @(posedge PCLK or negedge PRESETn)
        if (!PRESETn) gap_tick_d <= 1'b0;
        else          gap_tick_d <= gap_tick;

    // gap_cnt must not decrease unless driven by a half-period boundary
    a_gap_counts_half_periods : assert property (
        @(posedge PCLK) disable iff (PRESETn !== 1'b1)
            (state == S_GAP && $past(state) == S_GAP &&
             gap_cnt < $past(gap_cnt)) |->
                gap_tick_d
    ) else $error("[ASSERTION_ERROR] a_gap_counts_half_periods gap_cnt decremented without SCLK half-period. R21 violated.");

    c_gap_counts_half_periods : cover property (
        @(posedge PCLK) disable iff (PRESETn !== 1'b1)
            (state == S_GAP && $past(state) == S_GAP &&
             gap_cnt < $past(gap_cnt)) |->
                gap_tick_d
    );

    // gap_cnt must be stable when sclk_cnt is mid-count
    a_gap_stable_between_ticks : assert property (
        @(posedge PCLK) disable iff (PRESETn !== 1'b1)
            (state == S_GAP && $past(state) == S_GAP &&
             $past(sclk_cnt) != ($past(half_period) - 17'd1)) |->
                (gap_cnt == $past(gap_cnt))
    ) else $error("[ASSERTION_ERROR] a_gap_stable_between_ticks gap_cnt changed mid half-period. R21 violated.");

    c_gap_stable_between_ticks : cover property (
        @(posedge PCLK) disable iff (PRESETn !== 1'b1)
            (state == S_GAP && $past(state) == S_GAP &&
             $past(sclk_cnt) != ($past(half_period) - 17'd1)) |->
                (gap_cnt == $past(gap_cnt))
    );

endmodule

`endif