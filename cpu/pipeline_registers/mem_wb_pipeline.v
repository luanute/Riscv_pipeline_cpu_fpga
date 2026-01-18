// mem_wb_pipeline.v
module mem_wb_pipeline(
    input  wire        clk,
    input  wire        rst,

    input  wire        mem_wb_load,
    input  wire        mem_wb_reg_file,
    input  wire [2:0]  mem_load_type,  
    input  wire [31:0] mem_read_data,
    input  wire [31:0] mem_calculated_result,
    input  wire [4:0]  mem_wb_rd,

    output reg         wb_load,
    output reg         wb_reg_file,
    output reg  [2:0]  wb_load_type,          
    output reg  [31:0] wb_calculated_result,
    output reg  [4:0]  wb_rd,
    output      [31:0] wb_read_data
);

    always @(posedge clk or posedge rst) begin
        if (rst) begin
            wb_load              <= 1'b0;
            wb_reg_file          <= 1'b0;
            wb_calculated_result <= 32'h00000000;
            wb_rd                <= 5'b00000;
            wb_load_type         <= 3'b000;
        end else begin
            wb_load              <= mem_wb_load;
            wb_reg_file          <= mem_wb_reg_file;
            wb_calculated_result <= mem_calculated_result;
            wb_rd                <= mem_wb_rd;
            wb_load_type         <= mem_load_type;
            //wb_read_data <= mem_read_data
        end
    end

    assign wb_read_data = mem_read_data;

endmodule


