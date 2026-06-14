// =============================================================================
// reset_if.sv - Simple interface exposing PRESETn as a writable signal.
// Used by full_regression_test to pulse hardware reset between sub-tests
// without needing 'force', which is illegal through virtual interfaces.
// =============================================================================
`ifndef RESET_IF_SV
`define RESET_IF_SV

interface reset_if (input logic pclk);
    logic presetn;   // driven by tb_top initially, then by test via this intf

    // Clocking block so sequences can @(rst.cb) synchronise to PCLK
    clocking cb @(posedge pclk);
        default input #1step output #0;
        output presetn;
    endclocking

    modport tb   (output presetn, input pclk);        // tb_top drives initial reset
    modport test (clocking cb, input pclk, output presetn); // test drives resets
endinterface

`endif
