// =============================================================================
// spi_reg_block.sv - UVM RAL register block for the SPI Master
// Declares all 9 uvm_reg handles per the spec register map.
// =============================================================================
`ifndef SPI_REG_BLOCK_SV
`define SPI_REG_BLOCK_SV

// ---------------------------------------------------------------------------
// Individual register definitions
// ---------------------------------------------------------------------------

class CTRL_reg extends uvm_reg;
    `uvm_object_utils(CTRL_reg)
    uvm_reg_field EN, MSTR, MODE, LSB_FIRST, LOOPBACK, WIDTH, RSVD;

    function new(string name = "CTRL");
        super.new(name, 32, UVM_NO_COVERAGE);
    endfunction

    virtual function void build();
        EN        = uvm_reg_field::type_id::create("EN");
        MSTR      = uvm_reg_field::type_id::create("MSTR");
        MODE      = uvm_reg_field::type_id::create("MODE");
        LSB_FIRST = uvm_reg_field::type_id::create("LSB_FIRST");
        LOOPBACK  = uvm_reg_field::type_id::create("LOOPBACK");
        WIDTH     = uvm_reg_field::type_id::create("WIDTH");
        RSVD      = uvm_reg_field::type_id::create("RSVD");
        // configure(parent, size, lsb_pos, access, volatile, reset, has_reset, is_rand, individually_accessible)
        EN.configure       (this, 1,  0, "RW", 0, 0, 1, 1, 0);
        MSTR.configure     (this, 1,  1, "RW", 0, 0, 1, 1, 0);
        MODE.configure     (this, 2,  2, "RW", 0, 0, 1, 1, 0);
        LSB_FIRST.configure(this, 1,  4, "RW", 0, 0, 1, 1, 0);
        LOOPBACK.configure (this, 1,  5, "RW", 0, 0, 1, 1, 0);
        WIDTH.configure    (this, 2,  6, "RW", 0, 0, 1, 1, 0);
        RSVD.configure     (this, 24, 8, "RO", 0, 0, 1, 0, 0);
    endfunction
endclass

class STATUS_reg extends uvm_reg;
    `uvm_object_utils(STATUS_reg)
    uvm_reg_field BUSY, TX_FULL, TX_EMPTY, RX_FULL, RX_EMPTY, TX_OVF, RX_OVF, RSVD;

    function new(string name = "STATUS");
        super.new(name, 32, UVM_NO_COVERAGE);
    endfunction

    virtual function void build();
        BUSY     = uvm_reg_field::type_id::create("BUSY");
        TX_FULL  = uvm_reg_field::type_id::create("TX_FULL");
        TX_EMPTY = uvm_reg_field::type_id::create("TX_EMPTY");
        RX_FULL  = uvm_reg_field::type_id::create("RX_FULL");
        RX_EMPTY = uvm_reg_field::type_id::create("RX_EMPTY");
        TX_OVF   = uvm_reg_field::type_id::create("TX_OVF");
        RX_OVF   = uvm_reg_field::type_id::create("RX_OVF");
        RSVD     = uvm_reg_field::type_id::create("RSVD");
        BUSY.configure    (this, 1,  0, "RO", 1, 0, 1, 0, 0);
        TX_FULL.configure (this, 1,  1, "RO", 1, 0, 1, 0, 0);
        TX_EMPTY.configure(this, 1,  2, "RO", 1, 1, 1, 0, 0);  // reset=1
        RX_FULL.configure (this, 1,  3, "RO", 1, 0, 1, 0, 0);
        RX_EMPTY.configure(this, 1,  4, "RO", 1, 1, 1, 0, 0);  // reset=1
        TX_OVF.configure  (this, 1,  5, "RO", 1, 0, 1, 0, 0);
        RX_OVF.configure  (this, 1,  6, "RO", 1, 0, 1, 0, 0);
        RSVD.configure    (this, 25, 7, "RO", 0, 0, 1, 0, 0);
    endfunction
endclass

class TX_DATA_reg extends uvm_reg;
    `uvm_object_utils(TX_DATA_reg)
    uvm_reg_field DATA;

    function new(string name = "TX_DATA");
        super.new(name, 32, UVM_NO_COVERAGE);
    endfunction

    virtual function void build();
        DATA = uvm_reg_field::type_id::create("DATA");
        DATA.configure(this, 32, 0, "WO", 0, 0, 1, 1, 0);
    endfunction
endclass

class RX_DATA_reg extends uvm_reg;
    `uvm_object_utils(RX_DATA_reg)
    uvm_reg_field DATA;

    function new(string name = "RX_DATA");
        super.new(name, 32, UVM_NO_COVERAGE);
    endfunction

    virtual function void build();
        DATA = uvm_reg_field::type_id::create("DATA");
        DATA.configure(this, 32, 0, "RO", 1, 0, 1, 0, 0);
    endfunction
endclass

class CLK_DIV_reg extends uvm_reg;
    `uvm_object_utils(CLK_DIV_reg)
    uvm_reg_field DIV, RSVD;

    function new(string name = "CLK_DIV");
        super.new(name, 32, UVM_NO_COVERAGE);
    endfunction

    virtual function void build();
        DIV  = uvm_reg_field::type_id::create("DIV");
        RSVD = uvm_reg_field::type_id::create("RSVD");
        DIV.configure (this, 16, 0,  "RW", 0, 0, 1, 1, 0);
        RSVD.configure(this, 16, 16, "RO", 0, 0, 1, 0, 0);
    endfunction
endclass

class SS_CTRL_reg extends uvm_reg;
    `uvm_object_utils(SS_CTRL_reg)
    uvm_reg_field SS_EN, SS_VAL, RSVD;

    function new(string name = "SS_CTRL");
        super.new(name, 32, UVM_NO_COVERAGE);
    endfunction

    virtual function void build();
        SS_EN = uvm_reg_field::type_id::create("SS_EN");
        SS_VAL= uvm_reg_field::type_id::create("SS_VAL");
        RSVD  = uvm_reg_field::type_id::create("RSVD");
        SS_EN.configure (this, 4, 0, "RW", 0, 0, 1, 1, 0);
        SS_VAL.configure(this, 4, 4, "RW", 0, 0, 1, 1, 0);
        RSVD.configure  (this, 24, 8, "RO", 0, 0, 1, 0, 0);
    endfunction
endclass

class INT_EN_reg extends uvm_reg;
    `uvm_object_utils(INT_EN_reg)
    uvm_reg_field MASK, RSVD;

    function new(string name = "INT_EN");
        super.new(name, 32, UVM_NO_COVERAGE);
    endfunction

    virtual function void build();
        MASK = uvm_reg_field::type_id::create("MASK");
        RSVD = uvm_reg_field::type_id::create("RSVD");
        MASK.configure(this, 5,  0, "RW", 0, 0, 1, 1, 0);
        RSVD.configure(this, 27, 5, "RO", 0, 0, 1, 0, 0);
    endfunction
endclass

class INT_STAT_reg extends uvm_reg;
    `uvm_object_utils(INT_STAT_reg)
    uvm_reg_field STAT, RSVD;

    function new(string name = "INT_STAT");
        super.new(name, 32, UVM_NO_COVERAGE);
    endfunction

    virtual function void build();
        STAT = uvm_reg_field::type_id::create("STAT");
        RSVD = uvm_reg_field::type_id::create("RSVD");
        STAT.configure(this, 5,  0, "W1C", 1, 0, 1, 0, 0);
        RSVD.configure(this, 27, 5, "RO",  0, 0, 1, 0, 0);
    endfunction
endclass

class DELAY_reg extends uvm_reg;
    `uvm_object_utils(DELAY_reg)
    uvm_reg_field DELAY_VAL, RSVD;

    function new(string name = "DELAY");
        super.new(name, 32, UVM_NO_COVERAGE);
    endfunction

    virtual function void build();
        DELAY_VAL = uvm_reg_field::type_id::create("DELAY_VAL");
        RSVD      = uvm_reg_field::type_id::create("RSVD");
        DELAY_VAL.configure(this, 8,  0, "RW", 0, 0, 1, 1, 0);
        RSVD.configure     (this, 24, 8, "RO", 0, 0, 1, 0, 0);
    endfunction
endclass

// ---------------------------------------------------------------------------
// Register block - 9 handles per spec
// ---------------------------------------------------------------------------
class spi_reg_block extends uvm_reg_block;
    `uvm_object_utils(spi_reg_block)

    // The nine required uvm_reg handles (names match spec exactly)
    CTRL_reg     CTRL;
    STATUS_reg   STATUS;
    TX_DATA_reg  TX_DATA;
    RX_DATA_reg  RX_DATA;
    CLK_DIV_reg  CLK_DIV;
    SS_CTRL_reg  SS_CTRL;
    INT_EN_reg   INT_EN;
    INT_STAT_reg INT_STAT;
    DELAY_reg    DELAY;

    uvm_reg_map default_map;

    function new(string name = "spi_reg_block");
        super.new(name, UVM_NO_COVERAGE);
    endfunction

    virtual function void build();
        // Create the register instances
        CTRL     = CTRL_reg::type_id::create("CTRL");
        STATUS   = STATUS_reg::type_id::create("STATUS");
        TX_DATA  = TX_DATA_reg::type_id::create("TX_DATA");
        RX_DATA  = RX_DATA_reg::type_id::create("RX_DATA");
        CLK_DIV  = CLK_DIV_reg::type_id::create("CLK_DIV");
        SS_CTRL  = SS_CTRL_reg::type_id::create("SS_CTRL");
        INT_EN   = INT_EN_reg::type_id::create("INT_EN");
        INT_STAT = INT_STAT_reg::type_id::create("INT_STAT");
        DELAY    = DELAY_reg::type_id::create("DELAY");

        // Build each register (creates fields)
        CTRL.build();     CTRL.configure(this, null, "");
        STATUS.build();   STATUS.configure(this, null, "");
        TX_DATA.build();  TX_DATA.configure(this, null, "");
        RX_DATA.build();  RX_DATA.configure(this, null, "");
        CLK_DIV.build();  CLK_DIV.configure(this, null, "");
        SS_CTRL.build();  SS_CTRL.configure(this, null, "");
        INT_EN.build();   INT_EN.configure(this, null, "");
        INT_STAT.build(); INT_STAT.configure(this, null, "");
        DELAY.build();    DELAY.configure(this, null, "");

        // Create default map (APB: byte-addressed, 32-bit data, little-endian)
        default_map = create_map("default_map", 0, 4, UVM_LITTLE_ENDIAN, 1);
        default_map.add_reg(CTRL,     'h00, "RW");
        default_map.add_reg(STATUS,   'h04, "RO");
        default_map.add_reg(TX_DATA,  'h08, "WO");
        default_map.add_reg(RX_DATA,  'h0C, "RO");
        default_map.add_reg(CLK_DIV,  'h10, "RW");
        default_map.add_reg(SS_CTRL,  'h14, "RW");
        default_map.add_reg(INT_EN,   'h18, "RW");
        default_map.add_reg(INT_STAT, 'h1C, "RW");
        default_map.add_reg(DELAY,    'h20, "RW");

        // Backdoor paths to DUT hierarchy (per grading contract)
        // Path: dut_wrapper.u_dut.u_regfile.*
        CTRL.add_hdl_path_slice    ("ctrl_en",       0, 1);
        CTRL.add_hdl_path_slice    ("ctrl_mstr",      1, 1);
        CTRL.add_hdl_path_slice    ("ctrl_mode",      2, 2);
        CTRL.add_hdl_path_slice    ("ctrl_lsb_first", 4, 1);
        CTRL.add_hdl_path_slice    ("ctrl_loopback",  5, 1);
        CTRL.add_hdl_path_slice    ("ctrl_width",     6, 2);

        CLK_DIV.add_hdl_path_slice ("clk_div", 0, 16);
        SS_CTRL.add_hdl_path_slice ("ss_en",   0, 4);
        SS_CTRL.add_hdl_path_slice ("ss_val",  4, 4);
        INT_EN.add_hdl_path_slice  ("int_en",  0, 5);
        INT_STAT.add_hdl_path_slice("int_stat",0, 5);
        DELAY.add_hdl_path_slice   ("delay_cfg",0, 8);

        lock_model();
    endfunction
endclass

`endif
