// writeback_stage.v
module writeback_stage (
    input  wire        wb_load,        // 1 = load, 0 = dÃ¹ng alu_result
    input  wire [2:0]  wb_load_type,   // LB/LH/LW/LBU/LHU
    input  wire [31:0] mem_read_data,  // word tá»« DMEM
    input  wire [31:0] alu_result,     // ALU result (cÅ©ng chÃ­nh lÃ  Ä‘á»‹a chá»‰)
    output wire  [31:0] wb_result       // dá»¯ liá»‡u cuá»‘i ghi vÃ o register file
);
    wire [1:0] byte_offset = alu_result[1:0];

    reg [31:0] load_extended;

    always @(*) begin
        load_extended = mem_read_data;

        if (wb_load) begin
            case (wb_load_type)
                3'b000: begin // LB - sign-extend byte
                    case (byte_offset)
                        2'b00: load_extended = {{24{mem_read_data[7]}},  mem_read_data[7:0]};
                        2'b01: load_extended = {{24{mem_read_data[15]}}, mem_read_data[15:8]};
                        2'b10: load_extended = {{24{mem_read_data[23]}}, mem_read_data[23:16]};
                        2'b11: load_extended = {{24{mem_read_data[31]}}, mem_read_data[31:24]};
                    endcase
                end

                3'b001: begin // LH - sign-extend halfword
                    case (byte_offset[1]) // chá»‰ cáº§n bit 1 Ä‘á»ƒ chï¿½?n half 16-bit
                        1'b0: load_extended = {{16{mem_read_data[15]}}, mem_read_data[15:0]};
                        1'b1: load_extended = {{16{mem_read_data[31]}}, mem_read_data[31:16]};
                    endcase
                end

                3'b010: begin // LW - full word
                    load_extended = mem_read_data;
                end

                3'b011: begin // LBU - zero-extend byte
                    case (byte_offset)
                        2'b00: load_extended = {24'h0, mem_read_data[7:0]};
                        2'b01: load_extended = {24'h0, mem_read_data[15:8]};
                        2'b10: load_extended = {24'h0, mem_read_data[23:16]};
                        2'b11: load_extended = {24'h0, mem_read_data[31:24]};
                    endcase
                end

                3'b100: begin // LHU - zero-extend halfword
                    case (byte_offset[1])
                        1'b0: load_extended = {16'h0, mem_read_data[15:0]};
                        1'b1: load_extended = {16'h0, mem_read_data[31:16]};
                    endcase
                end

                default: begin
                    load_extended = mem_read_data;
                end
            endcase
        end
    end

    assign wb_result = wb_load? load_extended : alu_result;

endmodule
