module fetch_stage(
    input  wire        clk,
    input  wire        rst,

    // Control từ hazard/branch unit
    input  wire        pc_en,          // 1 = advance PC, 0 = stall IF

    // Nhảy / BTB
    input  wire [31:0] pc_jump_addr,
    input  wire        jump_en,
    input  wire [31:0] btb_target_pc,
    input  wire        btb_pc_valid,
    input  wire        btb_pc_predictTaken,

    output wire [31:0] pc              // PC hiện tại (đưa xuống ID/EX)
);
    
    wire [31:0] next_pc;

    // ------------------------
    // PC register
    // ------------------------
    pc pc_inst (
        .clk    (clk),
        .rst    (rst),
        .next_pc(next_pc),
        .pc_en  (pc_en),
        .pc     (pc)
    );

    // ------------------------
    // PC update (branch/jump/BTB)
    // ------------------------
    pc_update pc_update_inst (
        .pc                 (pc),
        .pc_jump_addr       (pc_jump_addr),
        .btb_target_pc      (btb_target_pc),
        .btb_pc_valid       (btb_pc_valid),
        .btb_pc_predictTaken(btb_pc_predictTaken),
        .jump_en            (jump_en),
        .next_pc            (next_pc)
    );


endmodule
