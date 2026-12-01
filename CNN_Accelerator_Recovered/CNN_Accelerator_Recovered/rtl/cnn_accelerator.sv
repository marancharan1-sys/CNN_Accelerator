module cnn_accelerator #(
    parameter int IMAGE_SIZE  = 4,
    parameter int KERNEL_SIZE = 3,
    parameter int OUTPUT_SIZE = IMAGE_SIZE - KERNEL_SIZE + 1
) (
    input  logic clk,
    input  logic rst,
    input  logic start,
 
    input  logic signed [7:0] image_mem  [0:IMAGE_SIZE*IMAGE_SIZE-1],
    input  logic signed [7:0] weight_mem [0:KERNEL_SIZE*KERNEL_SIZE-1],
 
    output logic signed [31:0] output_mem [0:OUTPUT_SIZE*OUTPUT_SIZE-1],
    output logic busy,
    output logic done
);
 
    typedef enum logic [2:0] {
        S_IDLE,
        S_MAC,
        S_NEXT,
        S_DONE
    } state_t;
 
    state_t state;
 
    integer out_row;
    integer out_col;
    integer kr;
    integer kc;
    integer img_index;
    integer weight_index;
    integer out_index;
 
    logic signed [31:0] accumulator;
    logic signed [15:0] multiply_result;
    logic signed [31:0] next_accumulator;
 
    always_comb begin
        img_index    = (out_row + kr) * IMAGE_SIZE + (out_col + kc);
        weight_index = kr * KERNEL_SIZE + kc;
        out_index    = out_row * OUTPUT_SIZE + out_col;
 
        multiply_result = $signed(image_mem[img_index]) *
                          $signed(weight_mem[weight_index]);
 
        next_accumulator = accumulator + $signed(multiply_result);
    end
 
    always_ff @(posedge clk) begin
        if (rst) begin
            state       <= S_IDLE;
            busy        <= 1'b0;
            done        <= 1'b0;
            accumulator <= 32'sd0;
            out_row     <= 0;
            out_col     <= 0;
            kr          <= 0;
            kc          <= 0;
 
            for (integer i = 0; i < OUTPUT_SIZE*OUTPUT_SIZE; i = i + 1)
                output_mem[i] <= 32'sd0;
        end else begin
            done <= 1'b0;
 
            case (state)
                S_IDLE: begin
                    busy <= 1'b0;
 
                    if (start) begin
                        busy        <= 1'b1;
                        accumulator <= 32'sd0;
                        out_row     <= 0;
                        out_col     <= 0;
                        kr          <= 0;
                        kc          <= 0;
                        state       <= S_MAC;
                    end
                end
 
                S_MAC: begin
                    busy <= 1'b1;
 
                    // Accumulate one multiply operation per clock.
                    if ((kr == KERNEL_SIZE-1) && (kc == KERNEL_SIZE-1)) begin
                        // Include the final product before applying ReLU.
                        if (next_accumulator < 0)
                            output_mem[out_index] <= 32'sd0;
                        else
                            output_mem[out_index] <= next_accumulator;
 
                        state <= S_NEXT;
                    end else begin
                        accumulator <= next_accumulator;
 
                        if (kc == KERNEL_SIZE-1) begin
                            kc <= 0;
                            kr <= kr + 1;
                        end else begin
                            kc <= kc + 1;
                        end
                    end
                end
 
                S_NEXT: begin
                    accumulator <= 32'sd0;
                    kr          <= 0;
                    kc          <= 0;
 
                    if (out_col == OUTPUT_SIZE-1) begin
                        out_col <= 0;
 
                        if (out_row == OUTPUT_SIZE-1) begin
                            state <= S_DONE;
                        end else begin
                            out_row <= out_row + 1;
                            state   <= S_MAC;
                        end
                    end else begin
                        out_col <= out_col + 1;
                        state   <= S_MAC;
                    end
                end
 
                S_DONE: begin
                    busy  <= 1'b0;
                    done  <= 1'b1;
                    state <= S_IDLE;
                end
 
                default: begin
                    state <= S_IDLE;
                    busy  <= 1'b0;
                end
            endcase
        end
    end
 
endmodule
