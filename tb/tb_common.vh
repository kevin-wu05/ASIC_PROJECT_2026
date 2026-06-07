// Common Verilog-2001 testbench utilities.
// Include this file inside each testbench module after declaring:
//   integer errors;
//   integer checks;

task tb_check_true;
    input condition;
    input [1023:0] msg;
    begin
        checks = checks + 1;
        if (!condition) begin
            errors = errors + 1;
            $display("[FAIL] %0s at t=%0t", msg, $time);
        end else begin
            $display("[PASS] %0s", msg);
        end
    end
endtask

task tb_check_eq32;
    input [31:0] actual;
    input [31:0] expected;
    input [1023:0] msg;
    begin
        checks = checks + 1;
        if (actual !== expected) begin
            errors = errors + 1;
            $display("[FAIL] %0s at t=%0t actual=%0d 0x%08h expected=%0d 0x%08h",
                     msg, $time, actual, actual, expected, expected);
        end else begin
            $display("[PASS] %0s", msg);
        end
    end
endtask

task tb_check_eq1;
    input actual;
    input expected;
    input [1023:0] msg;
    begin
        checks = checks + 1;
        if (actual !== expected) begin
            errors = errors + 1;
            $display("[FAIL] %0s at t=%0t actual=%b expected=%b",
                     msg, $time, actual, expected);
        end else begin
            $display("[PASS] %0s", msg);
        end
    end
endtask

task tb_check_eq_vec;
    input [31:0] actual;
    input [31:0] expected;
    input [31:0] mask;
    input [1023:0] msg;
    begin
        checks = checks + 1;
        if ((actual & mask) !== (expected & mask)) begin
            errors = errors + 1;
            $display("[FAIL] %0s at t=%0t actual=0x%08h expected=0x%08h mask=0x%08h",
                     msg, $time, actual, expected, mask);
        end else begin
            $display("[PASS] %0s", msg);
        end
    end
endtask

task tb_check_range32;
    input [31:0] actual;
    input [31:0] min_value;
    input [31:0] max_value;
    input [1023:0] msg;
    begin
        checks = checks + 1;
        if ((actual < min_value) || (actual > max_value)) begin
            errors = errors + 1;
            $display("[FAIL] %0s at t=%0t actual=%0d min=%0d max=%0d",
                     msg, $time, actual, min_value, max_value);
        end else begin
            $display("[PASS] %0s", msg);
        end
    end
endtask

task tb_finish;
    input [1023:0] name;
    begin
        if (errors == 0) begin
            $display("=== %0s PASSED: checks=%0d ===", name, checks);
            $finish;
        end else begin
            $display("=== %0s FAILED: errors=%0d checks=%0d ===", name, errors, checks);
            $finish;
        end
    end
endtask
