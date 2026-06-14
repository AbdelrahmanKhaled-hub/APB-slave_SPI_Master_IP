// =============================================================================
// apb_driver.sv - APB master UVM driver
// =============================================================================
`ifndef APB_DRIVER_SV
`define APB_DRIVER_SV

class apb_driver extends uvm_driver #(apb_seq_item);
    `uvm_component_utils(apb_driver)

    virtual apb_if vif;

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if (!uvm_config_db #(virtual apb_if)::get(this, "", "vif", vif))
            `uvm_fatal("NO_VIF", "apb_driver: no virtual apb_if in config_db")
    endfunction

    task run_phase(uvm_phase phase);
        apb_seq_item req;
        // Idle bus
        vif.cb_master.psel    <= 0;
        vif.cb_master.penable <= 0;
        vif.cb_master.pwrite  <= 0;
        vif.cb_master.paddr   <= 0;
        vif.cb_master.pwdata  <= 0;

        wait(vif.presetn === 1'b1);
        @(vif.cb_master); // Wait one extra clock edge for safety
        
        forever begin
            seq_item_port.get_next_item(req);
            drive_item(req);
            seq_item_port.item_done();
        end
    endtask

    task drive_item(apb_seq_item t);
        // SETUP phase
        @(vif.cb_master);
        vif.cb_master.psel    <= 1;
        vif.cb_master.penable <= 0;
        vif.cb_master.pwrite  <= t.write;
        vif.cb_master.paddr   <= t.addr;
        vif.cb_master.pwdata  <= t.data;
        // ACCESS phase
        @(vif.cb_master);
        vif.cb_master.penable <= 1;
        do @(vif.cb_master); while (!vif.cb_master.pready);
        if (!t.write) t.data = vif.cb_master.prdata;
        // Idle
        vif.cb_master.psel    <= 0;
        vif.cb_master.penable <= 0;
        vif.cb_master.pwrite  <= 0;
    endtask
endclass

`endif
