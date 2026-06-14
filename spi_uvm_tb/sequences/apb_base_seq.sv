// =============================================================================
// apb_base_seq.sv - Base APB sequence with register write/read helpers
// UVM 1.1d compatible: uses localparam instead of `define for reg offsets
// =============================================================================
`ifndef APB_BASE_SEQ_SV
`define APB_BASE_SEQ_SV

class apb_base_seq extends uvm_sequence #(apb_seq_item);
    `uvm_object_utils(apb_base_seq)
    `uvm_declare_p_sequencer(uvm_sequencer #(apb_seq_item))

    // Register offsets as localparam (safe inside packages, unlike `define)
    localparam [7:0] OFF_CTRL     = 8'h00;
    localparam [7:0] OFF_STATUS   = 8'h04;
    localparam [7:0] OFF_TX_DATA  = 8'h08;
    localparam [7:0] OFF_RX_DATA  = 8'h0C;
    localparam [7:0] OFF_CLK_DIV  = 8'h10;
    localparam [7:0] OFF_SS_CTRL  = 8'h14;
    localparam [7:0] OFF_INT_EN   = 8'h18;
    localparam [7:0] OFF_INT_STAT = 8'h1C;
    localparam [7:0] OFF_DELAY    = 8'h20;

    function new(string name = "apb_base_seq");
        super.new(name);
    endfunction

    
    // Track 1: Directed (Use this for Sanity/Stress tests)
    task reg_write_directed(input [7:0] addr_in, input [31:0] data_in);
        apb_seq_item t = apb_seq_item::type_id::create("wr");
        start_item(t);
        t.addr  = addr_in;
        t.data  = data_in;
        t.write = 1;
        finish_item(t);
    endtask

    // Track 2: Randomized (Use this for randomized seeds)
    task reg_write_random();
        apb_seq_item t = apb_seq_item::type_id::create("wr");
        start_item(t);
        // NO with block! It uses the constraints from apb_seq_item
        if (!t.randomize()) `uvm_error("RAND", "Randomization failed")
        t.write = 1;
        finish_item(t);
    endtask
    
    // Use this for normal randomized traffic
    task reg_write(input [7:0] addr, input [31:0] data);
        apb_seq_item t = apb_seq_item::type_id::create("wr");
        start_item(t);
        //with { addr == local::addr; }

        // there are TWO addr variables:

        // transaction field t.addr
        // task argument addr

        // local::addr means:

        // use task argument addr
        if (!t.randomize() with { addr == local::addr; data == local::data; write == 1; }) begin
             `uvm_error("RAND", "Randomization failed")
        end
        finish_item(t);
    endtask

    // Use this for Error Injection (bypasses randomization)
    task reg_write_raw(input [7:0] addr, input [31:0] data);
        apb_seq_item t = apb_seq_item::type_id::create("wr");
        start_item(t);
        t.addr  = addr;
        t.data  = data;
        t.write = 1;
        finish_item(t);
    endtask

    task reg_read(input [7:0] addr, output [31:0] data);
        apb_seq_item t = apb_seq_item::type_id::create("rd");
        start_item(t);
        t.addr  = addr;
        t.write = 0;
        t.data  = 0;
        finish_item(t);
        data = t.data;
    endtask


    // Poll STATUS to guarantee the transfer (or burst) is completely finished
    task wait_transfer_done(input int timeout_cycles = 200000);
        logic [31:0] status;
        repeat (timeout_cycles) begin
            reg_read(OFF_STATUS, status);
            // status[2] is TX_EMPTY, status[0] is BUSY
            if (status[2] == 1'b1 && status[0] == 1'b0) return;
        end
        `uvm_error("TIMEOUT", "[CHECKER_ERROR] wait_transfer_done timed out")
    endtask


    // Configure DUT for a transfer
    task configure_dut(
        input [1:0]  mode      = 2'b00,
        input [1:0]  width     = 2'b00,
        input        lsb_first = 1'b0,
        input        loopback  = 1'b0,
        input [15:0] clk_div   = 16'd4,
        input [7:0]  delay     = 8'h0
    );
        logic [31:0] ctrl;
        ctrl = {24'h0, width, loopback, lsb_first, mode, 2'b11}; // EN+MSTR=1
        reg_write(OFF_CTRL,    ctrl);
        reg_write(OFF_CLK_DIV, {16'h0, clk_div});
        reg_write(OFF_DELAY,   {24'h0, delay});

        // ---> BUG FIX: Broadcast new config to the SPI Monitor! <---
        uvm_config_db #(logic[1:0])::set(null, "*m_mon", "mon_mode", mode);
        uvm_config_db #(logic[1:0])::set(null, "*m_mon", "mon_width", width);
        uvm_config_db #(logic)::set(null, "*m_mon", "mon_lsb_first", lsb_first);
    endtask

    task assert_ss(input [3:0] lane = 4'b0001);
        // SS_CTRL[3:0]=ss_en, [7:4]=ss_val; en=1,val=0 drives lane low
        // assign SS_PIN[0] = ss_en[0] ? ss_val[0] : 1'b1;
        reg_write(OFF_SS_CTRL, {4'h0, lane});
    endtask

    task deassert_ss();
        reg_write(OFF_SS_CTRL, 32'h0);
    endtask

    task push_tx(input [31:0] data);
        reg_write(OFF_TX_DATA, data);
    endtask

    task pop_rx(output [31:0] data);
        reg_read(OFF_RX_DATA, data);
    endtask

endclass
`endif

// Mode 0 (CPOL = 0, CPHA = 0)
// Idle State: SCLK idles Low.

// Data Launch: Data is launched on the falling edge of the clock.

// Data Sample: Data is sampled on the rising edge of the clock. (This is the most common SPI mode).

// Mode 1 (CPOL = 0, CPHA = 1)
// Idle State: SCLK idles Low.

// Data Launch: Data is launched on the rising edge of the clock.

// Data Sample: Data is sampled on the falling edge of the clock.

// Mode 2 (CPOL = 1, CPHA = 0)
// Idle State: SCLK idles High.

// Data Launch: Data is launched on the rising edge of the clock.

// Data Sample: Data is sampled on the falling edge of the clock.

// Mode 3 (CPOL = 1, CPHA = 1)
// Idle State: SCLK idles High.

// Data Launch: Data is launched on the falling edge of the clock.

// Data Sample: Data is sampled on the rising edge of the clock.
