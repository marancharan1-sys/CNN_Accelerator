`timescale 1ns/1ps
 
module tb_cnn_accelerator;
 
    localparam int IMAGE_SIZE  = 4;
    localparam int KERNEL_SIZE = 3;
    localparam int OUTPUT_SIZE = 2;
 
    logic clk;
    logic rst;
    logic start;
 
    logic signed [7:0] image_mem  [0:IMAGE_SIZE*IMAGE_SIZE-1];
    logic signed [7:0] weight_mem [0:KERNEL_SIZE*KERNEL_SIZE-1];
    logic signed [31:0] output_mem [0:OUTPUT_SIZE*OUTPUT_SIZE-1];
    logic busy;
    logic done;
 
    cnn_accelerator #(
        .IMAGE_SIZE(IMAGE_SIZE),
        .KERNEL_SIZE(KERNEL_SIZE),
        .OUTPUT_SIZE(OUTPUT_SIZE)
    ) dut (
        .clk(clk),
        .rst(rst),
        .start(start),
        .image_mem(image_mem),
        .weight_mem(weight_mem),
        .output_mem(output_mem),
        .busy(busy),
        .done(done)
    );
 
    always #5 clk = ~clk;
 
    task automatic clear_memories;
        integer i;
        begin
            for (i = 0; i < IMAGE_SIZE*IMAGE_SIZE; i = i + 1)
                image_mem[i] = 8'sd0;
            for (i = 0; i < KERNEL_SIZE*KERNEL_SIZE; i = i + 1)
                weight_mem[i] = 8'sd0;
        end
    endtask
 
    task automatic calculate_expected;
        output integer e0;
        output integer e1;
        output integer e2;
        output integer e3;
        integer r, c, i, j;
        integer sum;
        integer values [0:3];
        begin
            for (r = 0; r < OUTPUT_SIZE; r = r + 1) begin
                for (c = 0; c < OUTPUT_SIZE; c = c + 1) begin
                    sum = 0;
                    for (i = 0; i < KERNEL_SIZE; i = i + 1) begin
                        for (j = 0; j < KERNEL_SIZE; j = j + 1) begin
                            sum = sum + image_mem[(r+i)*IMAGE_SIZE + (c+j)] *
                                        weight_mem[i*KERNEL_SIZE + j];
                        end
                    end
                    if (sum < 0)
                        sum = 0;
                    values[r*OUTPUT_SIZE+c] = sum;
                end
            end
            e0 = values[0];
            e1 = values[1];
            e2 = values[2];
            e3 = values[3];
        end
    endtask
 
    task automatic start_accelerator;
        begin
            @(negedge clk);
            start = 1'b1;
            @(negedge clk);
            start = 1'b0;
 
            while (!done)
                @(posedge clk);
        end
    endtask
 
    task automatic check_outputs;
        input integer e0;
        input integer e1;
        input integer e2;
        input integer e3;
        integer errors;
        begin
            errors = 0;
 
            $display("  DUT output: [%0d, %0d, %0d, %0d]",
                     output_mem[0], output_mem[1], output_mem[2], output_mem[3]);
            $display("  Expected  : [%0d, %0d, %0d, %0d]", e0, e1, e2, e3);
 
            if (output_mem[0] !== e0) errors = errors + 1;
            if (output_mem[1] !== e1) errors = errors + 1;
            if (output_mem[2] !== e2) errors = errors + 1;
            if (output_mem[3] !== e3) errors = errors + 1;
 
            if (errors == 0)
                $display("  RESULT: PASS\n");
            else begin
                $display("  RESULT: FAIL (%0d mismatches)\n", errors);
                $fatal(1);
            end
        end
    endtask
 
    integer e0, e1, e2, e3;
    integer i;
 
    initial begin
        clk   = 1'b0;
        rst   = 1'b1;
        start = 1'b0;
        clear_memories();
 
        repeat (2) @(posedge clk);
        rst = 1'b0;
 
        // ------------------------------------------------------------
        // TEST 1: Sobel-like vertical edge kernel
        // ------------------------------------------------------------
        $display("====================================================");
        $display("TEST 1: 4x4 image, 3x3 signed convolution + ReLU");
        $display("====================================================");
 
        image_mem[0]  = 1;  image_mem[1]  = 2;  image_mem[2]  = 3;  image_mem[3]  = 4;
        image_mem[4]  = 5;  image_mem[5]  = 6;  image_mem[6]  = 7;  image_mem[7]  = 8;
        image_mem[8]  = 9;  image_mem[9]  = 10; image_mem[10] = 11; image_mem[11] = 12;
        image_mem[12] = 13; image_mem[13] = 14; image_mem[14] = 15; image_mem[15] = 16;
 
        weight_mem[0] = 1;  weight_mem[1] = 0;  weight_mem[2] = -1;
        weight_mem[3] = 1;  weight_mem[4] = 0;  weight_mem[5] = -1;
        weight_mem[6] = 1;  weight_mem[7] = 0;  weight_mem[8] = -1;
 
        calculate_expected(e0, e1, e2, e3);
        start_accelerator();
        check_outputs(e0, e1, e2, e3);
 
        // ------------------------------------------------------------
        // TEST 2: Positive kernel, tests non-negative accumulation
        // ------------------------------------------------------------
        $display("====================================================");
        $display("TEST 2: Positive kernel");
        $display("====================================================");
 
        clear_memories();
 
        image_mem[0]  = 1;  image_mem[1]  = 2;  image_mem[2]  = 3;  image_mem[3]  = 4;
        image_mem[4]  = 5;  image_mem[5]  = 6;  image_mem[6]  = 7;  image_mem[7]  = 8;
        image_mem[8]  = 9;  image_mem[9]  = 10; image_mem[10] = 11; image_mem[11] = 12;
        image_mem[12] = 13; image_mem[13] = 14; image_mem[14] = 15; image_mem[15] = 16;
 
        for (i = 0; i < 9; i = i + 1)
            weight_mem[i] = 1;
 
        calculate_expected(e0, e1, e2, e3);
        start_accelerator();
        check_outputs(e0, e1, e2, e3);
 
        // ------------------------------------------------------------
        // TEST 3: Negative result to exercise ReLU
        // ------------------------------------------------------------
        $display("====================================================");
        $display("TEST 3: Negative convolution result / ReLU");
        $display("====================================================");
 
        clear_memories();
 
        for (i = 0; i < 16; i = i + 1)
            image_mem[i] = 1;
 
        for (i = 0; i < 9; i = i + 1)
            weight_mem[i] = -1;
 
        calculate_expected(e0, e1, e2, e3);
        start_accelerator();
        check_outputs(e0, e1, e2, e3);
 
        $display("====================================================");
        $display("ALL CNN ACCELERATOR TESTS PASSED");
        $display("====================================================");
        $finish;
    end
 
endmodule
