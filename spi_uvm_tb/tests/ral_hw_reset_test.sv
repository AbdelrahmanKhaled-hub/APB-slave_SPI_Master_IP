// =============================================================================
// ral_hw_reset_test.sv - RAL bonus not attempted; grading-contract stub.
// Grading Interface Contract Section 6 / run_bonus:
//   "Students who do not attempt the RAL bonus SHOULD keep a stub test under
//    that name that prints [TEST_SKIPPED] ral_hw_reset_test; the grader's RAL
//    detector then counts zero for the bonus and the rest of the rubric is
//    unaffected."
// =============================================================================
`ifndef RAL_HW_RESET_TEST_SV
`define RAL_HW_RESET_TEST_SV

class ral_hw_reset_test extends spi_base_test;
    `uvm_component_utils(ral_hw_reset_test)

    function new(string name, uvm_component parent);
        super.new(name, parent);
        test_name = "ral_hw_reset_test";
    endfunction

    virtual task run_test_body(uvm_phase phase);
        $display("[TEST_SKIPPED] ral_hw_reset_test");
    endtask

    // Override report_phase: the SKIPPED line already printed above is the
    // only output the grader expects; suppress the normal PASSED/FAILED banner.
    function void report_phase(uvm_phase phase);
    endfunction
endclass
`endif
