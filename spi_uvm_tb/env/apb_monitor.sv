// =============================================================================
// apb_monitor.sv - APB bus monitor
// =============================================================================
`ifndef APB_MONITOR_SV
`define APB_MONITOR_SV

class apb_monitor extends uvm_monitor;
    `uvm_component_utils(apb_monitor)

    virtual apb_if vif;
    uvm_analysis_port #(apb_seq_item) ap;

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        ap = new("ap", this);
        if (!uvm_config_db #(virtual apb_if)::get(this, "", "vif", vif))
            `uvm_fatal("NO_VIF", "apb_monitor: no virtual apb_if in config_db")
    endfunction

    task run_phase(uvm_phase phase);
        apb_seq_item txn;
        forever begin
            // Wait for SETUP (psel=1, penable=0)
            @(vif.cb_monitor);
            if (vif.cb_monitor.psel && !vif.cb_monitor.penable) begin
                txn = apb_seq_item::type_id::create("mon_txn");
                txn.addr  = vif.cb_monitor.paddr;
                txn.write = vif.cb_monitor.pwrite;
                txn.data  = vif.cb_monitor.pwdata;
                // Wait for ACCESS
                @(vif.cb_monitor);
                if (vif.cb_monitor.psel && vif.cb_monitor.penable) begin
                    if (!txn.write)
                        txn.data = vif.cb_monitor.prdata;
                    ap.write(txn);
                    `uvm_info("APB_MON", txn.convert2string(), UVM_HIGH)
                end
            end
        end
    endtask
endclass

`endif
