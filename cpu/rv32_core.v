module rv32_core(
    input  wire        clk,
    input  wire        rst,

    // ===== Instruction memory bus (IMEM) =====
    output wire [31:0] instr_addr,   
    input  wire [31:0] instr_rdata,  

    // ===== Data memory / peripheral bus =====
    output wire [3:0]  data_wen,     // byte-enable: 1111=SW, 0011=SH, 0001=SB,...
    output wire [31:0] data_addr,
    output wire [31:0] data_wdata,
    input  wire [31:0] data_rdata,
    output wire pipeline_flush,
    output wire    pipeline_en

  );
  // =========================================================
  //  Internal signal declarations
  // =========================================================

  // EX/IF (branch/jump) signals
  wire [31:0] ex_if_pc_jump_addr;
  wire        ex_if_jump_en;

  // Branch Target Buffer
  wire [31:0] btb_target_pc;
  wire        btb_pc_valid;
  wire        btb_pc_predictTaken;
  wire        btb_update;
  wire [31:0] btb_update_target;

  // Hazard Unit
  wire        if_id_pipeline_flush;
  wire        if_id_pipeline_en;
  wire        id_ex_pipeline_flush;
  wire        id_ex_pipeline_en;
  wire        invalid_inst;
  wire        load_stall;


  // IF/ID
  wire [31:0] if_instruction;
  wire [31:0] id_instruction;
  wire [31:0] if_pc;
  wire [31:0] id_pc;
  wire        id_flush;


  // ID/EX
  wire [31:0] ex_pc;
  wire [31:0] id_op1, ex_op1;
  wire [31:0] id_op2, ex_op2;
  wire [4:0]  id_rs1, ex_rs1;
  wire [4:0]  id_rs2, ex_rs2;
  wire [4:0]  id_wb_rd, ex_wb_rd;
  wire [31:0] id_immediate, ex_immediate;
  wire [6:0]  id_opcode, ex_opcode;
  wire        id_alu_src, ex_alu_src;
  wire [6:0]  id_func7, ex_func7;
  wire [2:0]  id_func3, ex_func3;
  wire        id_mem_write, ex_mem_write;
  wire [2:0]  id_mem_load_type, ex_mem_load_type;
  wire [1:0]  id_mem_store_type, ex_mem_store_type;
  wire        id_wb_load, ex_wb_load;
  wire        id_wb_reg_file, ex_wb_reg_file;
  wire        id_pred_taken, ex_pred_taken;
  wire        ex_forward_pipeline_flush;
  wire        ex_invalid_inst;
  
  // Forwarding
  wire [1:0]  operand_a_cntl;
  wire [1:0]  operand_b_cntl;
  wire [31:0] wb_result;

  // EX/MEM
  wire [4:0]  alu_rd;
  wire        alu_wb;
  wire [31:0] ex_result_int;
  wire [31:0] mem_result;
  wire [31:0] ex_op2_selected;
  wire [31:0] mem_op2_selected;
  wire [4:0]  mem_wb_rd;
  wire        mem_memory_write;
  wire [2:0]  mem_memory_load_type;
  wire [1:0]  mem_memory_store_type;
  wire        mem_wb_load;
  wire        mem_wb_reg_file;
  

  // MEM stage / MEM-WB
  wire [31:0] mem_read_data;
  wire [31:0] mem_calculated_result;
  wire [2:0]  mem_load_type_for_wb;

  wire [31:0] wb_read_data;
  wire [31:0] wb_calculated_result;
  wire [4:0]  wb_rd;
  wire        wb_reg_file_en;
  wire        wb_load;
  wire [2:0]  wb_load_type;


  // =========================================================
  //  FETCH STAGE + BTB
  // =========================================================
  fetch_stage fetch_stage_inst (
                .clk                 (clk),
                .rst                 (rst),
                .pc_en               (pc_en),
                .pc_jump_addr        (ex_if_pc_jump_addr),
                .jump_en             (ex_if_jump_en),
                .btb_target_pc       (btb_target_pc),
                .btb_pc_valid        (btb_pc_valid),
                .btb_pc_predictTaken (btb_pc_predictTaken),
                .pc                  (if_pc)
              );

  // instruction memory interface
  assign instr_addr    = if_pc;
  assign if_instruction = instr_rdata;
  assign pipeline_flush = if_id_pipeline_flush;
  assign pipeline_en    = if_id_pipeline_en;
  // BTB
  btb btb_inst (
        .clk            (clk),
        .rst            (rst),
        .pc             (if_pc),
        .update_pc      (ex_pc),
        .update         (btb_update),
        .update_target  (btb_update_target),
        .mispredicted   (ex_if_jump_en),
        .target_pc      (btb_target_pc),
        .valid          (btb_pc_valid),
        .predictedTaken (btb_pc_predictTaken)
      );

  // =========================================================
  //  IF/ID PIPELINE
  // =========================================================
  if_id_pipeline if_id_pipeline_inst (
                   .clk            (clk),
                   .rst            (rst),
                   .if_flush       (if_id_pipeline_flush),
                   .pipeline_en    (if_id_pipeline_en),
                   .if_pc          (if_pc),
                   .if_instruction (if_instruction),
                   .if_pred_taken  (btb_pc_predictTaken),
                   .id_flush       (id_flush),
                   .id_pc          (id_pc),
                   .id_instruction (id_instruction),
                   .id_pred_taken  (id_pred_taken)
                 );

  // =========================================================
  //  DECODE STAGE
  // =========================================================
  decode_stage decode_stage_inst (
                 .clk              (clk),
                 .rst              (rst),
                 .id_flush         (id_flush),
                 .instruction_in   (id_instruction),
                 .reg_file_wr_en   (wb_reg_file_en),
                 .reg_file_wr_addr (wb_rd),
                 .reg_file_wr_data (wb_result),
                 .op1              (id_op1),
                 .op2              (id_op2),
                 .rs1              (id_rs1),
                 .rs2              (id_rs2),
                 .rd               (id_wb_rd),
                 .immediate        (id_immediate),
                 .opcode           (id_opcode),
                 .alu_src          (id_alu_src),
                 .invalid_inst     (invalid_inst),
                 .func7            (id_func7),
                 .func3            (id_func3),
                 .mem_write        (id_mem_write),
                 .mem_load_type    (id_mem_load_type),
                 .mem_store_type   (id_mem_store_type),
                 .wb_load          (id_wb_load),
                 .wb_reg_file      (id_wb_reg_file)
               );

  // =========================================================
  //  ID/EX PIPELINE
  // =========================================================
  id_ex_pipeline id_ex_pipeline_inst (
                   .clk                      (clk),
                   .rst                      (rst),
                   .pipeline_flush           (id_ex_pipeline_flush),
                   .pipeline_en              (id_ex_pipeline_en),
                   .id_invalid_inst          (!load_stall && invalid_inst && !ex_if_jump_en),
                   .id_pc                    (id_pc),
                   .id_op1                   (id_op1),
                   .id_op2                   (id_op2),
                   .id_immediate             (id_immediate),
                   .id_opcode                (id_opcode),
                   .id_alu_src               (id_alu_src),
                   .id_func7                 (id_func7),
                   .id_func3                 (id_func3),
                   .id_mem_write             (id_mem_write),
                   .id_mem_load_type         (id_mem_load_type),
                   .id_mem_store_type        (id_mem_store_type),
                   .id_wb_load               (id_wb_load),
                   .id_wb_reg_file           (id_wb_reg_file),
                   .id_rs1                   (id_rs1),
                   .id_rs2                   (id_rs2),
                   .id_wb_rd                 (id_wb_rd),
                   .id_pred_taken            (id_pred_taken),
                   .ex_forward_pipeline_flush(ex_forward_pipeline_flush),
                   .ex_invalid_inst          (ex_invalid_inst),
                   .ex_pc                    (ex_pc),
                   .ex_op1                   (ex_op1),
                   .ex_op2                   (ex_op2),
                   .ex_immediate             (ex_immediate),
                   .ex_opcode                (ex_opcode),
                   .ex_alu_src               (ex_alu_src),
                   .ex_func7                 (ex_func7),
                   .ex_func3                 (ex_func3),
                   .ex_mem_write             (ex_mem_write),
                   .ex_mem_load_type         (ex_mem_load_type),
                   .ex_mem_store_type        (ex_mem_store_type),
                   .ex_wb_load               (ex_wb_load),
                   .ex_wb_reg_file           (ex_wb_reg_file),
                   .ex_rs1                   (ex_rs1),
                   .ex_rs2                   (ex_rs2),
                   .ex_wb_rd                 (ex_wb_rd),
                   .ex_pred_taken            (ex_pred_taken)
                 );


  // =========================================================
  //  FORWARDING UNIT
  // =========================================================
  forwarding_unit forwarding_unit_inst (
                    .rs1             (ex_rs1),
                    .rs2             (ex_rs2),
                    .rd_mem          (mem_wb_rd),
                    .rd_wb           (wb_rd),
                    .reg_file_wr_mem (mem_wb_reg_file),
                    .reg_file_wr_wb  (wb_reg_file_en),
                    .operand_a_cntl  (operand_a_cntl),
                    .operand_b_cntl  (operand_b_cntl)
                  );

  // =========================================================
  //  EXECUTE STAGE
  // =========================================================
  execute_stage execute_stage_inst (
                  .pc                      (ex_pc),
                  .op1                     (ex_op1),
                  .op2                     (ex_op2),
                  .pipeline_flush          (ex_forward_pipeline_flush),
                  .immediate               (ex_immediate),
                  .func7                   (ex_func7),
                  .func3                   (ex_func3),
                  .opcode                  (ex_opcode),
                  .ex_alu_src              (ex_alu_src),
                  .predictedTaken          (ex_pred_taken),
                  .invalid_inst            (invalid_inst),
                  .ex_wb_reg_file          (ex_wb_reg_file),
                  .alu_rd                  (ex_wb_rd),
                  .operand_a_forward_cntl  (operand_a_cntl),
                  .operand_b_forward_cntl  (operand_b_cntl),
                  .data_forward_mem        (mem_result),
                  .data_forward_wb         (wb_result),
                  .result                  (ex_result_int),
                  .op2_selected            (ex_op2_selected),
                  .pc_jump_addr            (ex_if_pc_jump_addr),
                  .jump_en                 (ex_if_jump_en),
                  .update_btb              (btb_update),
                  .calc_jump_addr          (btb_update_target),
                  .wb_rd                   (alu_rd),
                  .wb_reg_file             (alu_wb)
                );

  // =========================================================
  //  HAZARD UNIT
  // =========================================================
  hazard_unit hazard_unit_inst (
                .id_rs1               (id_rs1),
                .id_rs2               (id_rs2),
                .opcode               (id_opcode),
                .ex_rd                (ex_wb_rd),
                .ex_load_inst         (ex_wb_load),
                .jump_branch_taken    (ex_if_jump_en),
                .invalid_inst         (invalid_inst),
                .if_id_pipeline_flush (if_id_pipeline_flush),
                .if_id_pipeline_en    (if_id_pipeline_en),
                .id_ex_pipeline_flush (id_ex_pipeline_flush),
                .id_ex_pipeline_en    (id_ex_pipeline_en),
                .pc_en                (pc_en),
                .load_stall           (load_stall)
              );

  // =========================================================
  //  EX/MEM PIPELINE
  // =========================================================
  ex_mem_pipeline ex_mem_pipeline_inst (
                    .clk                  (clk),
                    .rst                  (rst),
                    .ex_result            (ex_result_int),
                    .ex_op2_selected      (ex_op2_selected),
                    .ex_memory_write      (ex_mem_write),
                    .ex_memory_load_type  (ex_mem_load_type),
                    .ex_memory_store_type (ex_mem_store_type),
                    .ex_wb_load           (ex_wb_load),
                    .ex_wb_reg_file       (alu_wb),
                    .ex_wb_rd             (alu_rd),

                    .mem_result           (mem_result),
                    .mem_op2_selected     (mem_op2_selected),
                    .mem_memory_write     (mem_memory_write),
                    .mem_memory_load_type (mem_memory_load_type),
                    .mem_memory_store_type(mem_memory_store_type),
                    .mem_wb_load          (mem_wb_load),
                    .mem_wb_reg_file      (mem_wb_reg_file),
                    .mem_wb_rd            (mem_wb_rd)
                  );

  // =========================================================
  //  MEM STAGE (BUS + store decode)
  // =========================================================
  mem_stage mem_stage_inst (
              .result            (mem_result),
              .op2_data          (mem_op2_selected),
              .mem_write         (mem_memory_write),
              .store_type        (mem_memory_store_type),
              .load_type         (mem_memory_load_type),
              .bus_rdata         (data_rdata),       // đ�?c từ DMEM/periph
              .data_wen          (data_wen),         // wen[3:0] -> đi ra bus
              .data_addr         (data_addr),
              .data_wdata        (data_wdata),
              .read_data         (mem_read_data),    // word raw cho WB
              .calculated_result (mem_calculated_result),
              .mem_load_type_out (mem_load_type_for_wb)
            );

  // =========================================================
  //  MEM/WB PIPELINE
  // =========================================================
  mem_wb_pipeline mem_wb_pipeline_inst (
                    .clk                  (clk),
                    .rst                  (rst),
                    .mem_wb_load          (mem_wb_load),
                    .mem_wb_reg_file      (mem_wb_reg_file),
                    .mem_load_type        (mem_load_type_for_wb),
                    .mem_read_data        (mem_read_data),
                    .mem_calculated_result(mem_calculated_result),
                    .mem_wb_rd            (mem_wb_rd),
                    .wb_load              (wb_load),
                    .wb_reg_file          (wb_reg_file_en),
                    .wb_load_type         (wb_load_type),
                    .wb_read_data         (wb_read_data),
                    .wb_calculated_result (wb_calculated_result),
                    .wb_rd                (wb_rd)
                  );

  // =========================================================
  //  WRITEBACK STAGE
  // =========================================================
  writeback_stage writeback_stage_inst (
                    .wb_load       (wb_load),
                    .wb_load_type  (wb_load_type),
                    .mem_read_data (wb_read_data),
                    .alu_result    (wb_calculated_result),
                    .wb_result     (wb_result)
                  );

endmodule
