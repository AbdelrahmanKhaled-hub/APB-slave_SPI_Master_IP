// =============================================================================
// apb_reg_adapter.sv - Translates uvm_reg_bus_op <-> apb_seq_item
// =============================================================================
`ifndef APB_REG_ADAPTER_SV
`define APB_REG_ADAPTER_SV

class apb_reg_adapter extends uvm_reg_adapter;
    `uvm_object_utils(apb_reg_adapter)

    function new(string name = "apb_reg_adapter");
        super.new(name);
        supports_byte_enable = 0;
        provides_responses   = 0;
    endfunction

    function uvm_sequence_item reg2bus(const ref uvm_reg_bus_op rw);
        apb_seq_item apb = apb_seq_item::type_id::create("apb");
        apb.addr  = rw.addr[7:0];
        apb.write = (rw.kind == UVM_WRITE);
        apb.data  = rw.data;
        return apb;
    endfunction

    function void bus2reg(uvm_sequence_item bus_item, ref uvm_reg_bus_op rw);
        apb_seq_item apb;
        if (!$cast(apb, bus_item))
            `uvm_fatal("CAST", "apb_reg_adapter: cannot cast to apb_seq_item")
        rw.kind   = apb.write ? UVM_WRITE : UVM_READ;
        rw.addr   = apb.addr;
        rw.data   = apb.data;
        rw.status = UVM_IS_OK;
    endfunction
endclass

`endif
