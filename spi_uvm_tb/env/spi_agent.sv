// =============================================================================
// spi_agent.sv - SPI slave-side agent
// =============================================================================
`ifndef SPI_AGENT_SV
`define SPI_AGENT_SV

class spi_agent extends uvm_agent;
    `uvm_component_utils(spi_agent)

    spi_slave_driver m_drv;
    spi_monitor      m_mon;
    uvm_sequencer #(spi_seq_item) m_seqr;

    uvm_analysis_port #(spi_seq_item) ap;

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        ap     = new("ap", this);
        m_drv  = spi_slave_driver::type_id::create("m_drv", this);
        m_mon  = spi_monitor::type_id::create("m_mon", this);
        m_seqr = uvm_sequencer #(spi_seq_item)::type_id::create("m_seqr", this);
    endfunction

    function void connect_phase(uvm_phase phase);
        m_drv.seq_item_port.connect(m_seqr.seq_item_export);
        m_mon.ap.connect(ap);
    endfunction
endclass

`endif
