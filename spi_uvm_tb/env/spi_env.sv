// =============================================================================
// spi_env.sv - Top-level UVM environment (RAL removed)
// =============================================================================
`ifndef SPI_ENV_SV
`define SPI_ENV_SV

class spi_env extends uvm_env;
    `uvm_component_utils(spi_env)

    apb_agent    m_apb_agent;
    spi_agent    m_spi_agent;
    scoreboard   m_scoreboard;
    spi_coverage m_coverage;

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);

        m_apb_agent  = apb_agent::type_id::create("m_apb_agent",  this);
        m_spi_agent  = spi_agent::type_id::create("m_spi_agent",  this);
        m_scoreboard = scoreboard::type_id::create("m_scoreboard", this);
        m_coverage   = spi_coverage::type_id::create("m_coverage", this);

        // Virtual interfaces are set by tb_top via config_db before run_test()
    endfunction

    function void connect_phase(uvm_phase phase);
        // APB monitor -> scoreboard
        m_apb_agent.ap.connect(m_scoreboard.apb_imp);

        // SPI monitor -> scoreboard and coverage
        m_spi_agent.ap.connect(m_scoreboard.spi_imp);
        m_spi_agent.ap.connect(m_coverage.analysis_export);
    endfunction

    function scoreboard   get_scoreboard(); return m_scoreboard; endfunction
    function spi_coverage get_coverage();   return m_coverage;   endfunction

endclass
`endif
