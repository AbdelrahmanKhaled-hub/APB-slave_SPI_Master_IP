// =============================================================================
// apb_seq_item.sv - APB transaction sequence item
// =============================================================================
`ifndef APB_SEQ_ITEM_SV
`define APB_SEQ_ITEM_SV

class apb_seq_item extends uvm_sequence_item;
    `uvm_object_utils(apb_seq_item)

    // Register offsets
    localparam [7:0] CTRL     = 8'h00;
    localparam [7:0] STATUS   = 8'h04;
    localparam [7:0] TX_DATA  = 8'h08;
    localparam [7:0] RX_DATA  = 8'h0C;
    localparam [7:0] CLK_DIV  = 8'h10;
    localparam [7:0] SS_CTRL  = 8'h14;
    localparam [7:0] INT_EN   = 8'h18;
    localparam [7:0] INT_STAT = 8'h1C;
    localparam [7:0] DELAY    = 8'h20;

    rand logic [7:0]  addr;
    rand logic [31:0] data;
    rand logic        write;  // 1=write, 0=read


    // Constrain addr to valid register space by default
    constraint c_addr_valid {
        addr dist {
            CTRL     := 10,
            STATUS   := 10,
            TX_DATA  := 10,
            RX_DATA  := 10,
            CLK_DIV  := 10,
            SS_CTRL  := 10,
            INT_EN   := 10,
            INT_STAT := 10,
            DELAY    := 10,
            [8'h24 : 8'hFC] := 30
        };
    }

    function new(string name = "apb_seq_item");
        super.new(name);
    endfunction

    function string convert2string();
        return $sformatf("APB %s addr=0x%02h data=0x%08h",
                         write ? "WR" : "RD", addr, data);
    endfunction

    function void do_copy(uvm_object rhs);
        apb_seq_item rhs_;
        super.do_copy(rhs);
        if (!$cast(rhs_, rhs)) return;
        addr  = rhs_.addr;
        data  = rhs_.data;
        write = rhs_.write;
    endfunction
endclass

`endif
