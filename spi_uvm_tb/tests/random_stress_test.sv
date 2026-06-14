`ifndef RANDOM_STRESS_TEST_SV
`define RANDOM_STRESS_TEST_SV

class random_stress_seq extends apb_base_seq;
    `uvm_object_utils(random_stress_seq)
    
    // THE MISSING DECLARATION: Must be a class property!
    spi_coverage cov; 
    
    task body();
        // 1. The Guardrails: Configure a stable, fast baseline
        reg_write_directed(8'h10, 32'h0000_0004); // CLK_DIV = 4 (Fast enough to finish)
        reg_write_directed(8'h14, 32'h0000_0001); // SS_CTRL = 1 (Select the slave)
        reg_write_directed(8'h00, 32'h0000_0003); // CTRL: EN=1, MSTR=1 (Turn it on)
        
        // 2. The Fuzzing Loop
        repeat (200) begin
            apb_seq_item t = apb_seq_item::type_id::create("wr");
            start_item(t);
            // Constrain the randomizer to hit the FIFO, Interrupts, and Delays
            if (!t.randomize() with { 
                addr inside {8'h08, 8'h18, 8'h20}; 
                write == 1; 
            }) `uvm_error("RAND", "Randomization failed")
            finish_item(t);
            
            // Tell the coverage model what just happened!
            if (cov != null) begin
                cov.sample_apb(t.addr, t.write, t.data);
            end
            
            // Wait between 500ns and 5000ns to let the SPI core process the data
            #( $urandom_range(500, 5000) * 1ns ); 
        end
        
        // 3. Drain Time
        `uvm_info("STRESS", "Finished APB writes. Waiting for SPI to drain...", UVM_MEDIUM)
        #(100000 * 1ns); 
    endtask
endclass

class random_stress_test extends spi_base_test;
    `uvm_component_utils(random_stress_test)

    virtual reset_if rst_vif;

    function void connect_phase(uvm_phase phase);
        super.connect_phase(phase);
        if (!uvm_config_db #(virtual reset_if)::get(this, "", "rst_vif", rst_vif))
            `uvm_fatal("NO_RST_VIF", "random_stress_test: cannot get reset_if from config_db")
    endfunction

    function new(string name, uvm_component parent);
        super.new(name, parent);
        test_name = "random_stress_test";
    endfunction

    task run_test_body(uvm_phase phase);
        hw_reset_seq      rst_seq = hw_reset_seq::type_id::create("rst_seq"); 
        random_stress_seq apb_seq = random_stress_seq::type_id::create("apb_seq");
        spi_slave_seq     spi_seq = spi_slave_seq::type_id::create("spi_seq");

        // Link the test's coverage model to the sequence
        apb_seq.cov = get_cov();

        rst_seq.rst_vif = rst_vif; 
        rst_seq.vif     = m_env.m_apb_agent.m_drv.vif;
        
        rst_seq.start(m_env.m_apb_agent.m_seqr);
        m_env.m_scoreboard.reset_expected_state();

        // Give the Monitor its glasses!
        m_env.m_spi_agent.m_mon.mon_mode      = 2'b00;
        m_env.m_spi_agent.m_mon.mon_width     = 2'b00;
        m_env.m_spi_agent.m_mon.mon_lsb_first = 1'b0;

        spi_seq.miso_pattern  = 32'hDEAD_BEEF;
        spi_seq.num_transfers = 500; 
        m_env.m_spi_agent.m_drv.miso_pattern = 32'hDEAD_BEEF;

        run_parallel(apb_seq, spi_seq);
    endtask
endclass
`endif