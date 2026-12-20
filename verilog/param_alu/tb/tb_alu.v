module alu #(parameter int WIDTH = 8) (
    input logic [WIDTH-1:0] a,
    input logic [WIDTH-1:0] b,
    input logic [3:0] op,
    output logic [WIDTH-1:0] y,
    output logic Z, N, C, V
);

if (WIDTH < 2) begin: 
    g_width_check
    $error("ALU: WIDTH must be >= 2, got %0d", WIDTH);
end

localparam int SB = $clog2(WIDTH);

localparam logic[3:0] OP_ADD = 4'b0000;
localparam logic[3:0] OP_SUB = 4'b0001;
localparam logic[3:0] OP_AND = 4'b0010;
localparam logic[3:0] OP_OR  = 4'b0011;
localparam logic[3:0] OP_XOR = 4'b0100;
localparam logic[3:0] OP_SLL = 4'b0101;
localparam logic[3:0] OP_SRL = 4'b0110;
localparam logic[3:0] OP_SRA = 4'b0111;
localparam logic[3:0] OP_SLT = 4'b1000;  //set less than (signed)
localparam logic[3:0] OP_SLTU = 4'b1001; //set less than (unsigned)

logic sub_mode, is_arth;

assign sub_mode = (op == OP_SUB) || (op == OP_SLT) || (op == OP_SLTU);
assign is_arth = (op == OP_ADD) || (op == OP_SUB);

//ADD, SUB operation
logic [WIDTH-1:0] b_eff, sum;
logic             cout, ovf;
assign b_eff = sub_mode ? ~b : b;
assign {cout, sum} = a + b_eff + sub_mode;
assign ovf = (a[WIDTH-1] == b_eff[WIDTH-1]) && (sum[WIDTH-1] != a[WIDTH-1]);

//Compare operation
logic slt, sltu;

assign slt = (a[WIDTH-1] != b[WIDTH-1]) ? a[WIDTH-1] : sum[WIDTH-1];
assign sltu = ~cout;

//shifter operation

logic[SB-1:0] shamt;
logic fill, too_big;
logic [WIDTH-1:0] sll_res, sr_res;
logic [WIDTH:0] sr_ext;

assign shamt = b[SB-1:0];
assign fill = (op == OP_SRA) ? a[WIDTH-1] : 1'b0;
assign too_big = (shamt >= WIDTH);
assign sll_res = too_big ? '0 : a << shamt;
assign sr_ext = $signed({fill, a}) >>> shamt;
// assign sr_res = too_big ? {WIDTH{fill}} : (op == OP_SRL) ? a >> shamt : $signed({fill, a}) >>> shamt;
assign sr_res  = too_big ? {WIDTH{fill}} : sr_ext[WIDTH-1:0];
always_comb begin
    y = '0;
    case (op)
        OP_ADD:  y = sum;
        OP_SUB:  y = sum;
        OP_AND:  y = a & b;
        OP_OR:   y = a | b;
        OP_XOR:  y = a ^ b;
        OP_SLL:  y = sll_res;
        OP_SRL:  y = sr_res;
        OP_SRA:  y = sr_res;
        OP_SLT:  y = {WIDTH{1'b0}} | slt;
        OP_SLTU: y = {WIDTH{1'b0}} | sltu;
        default: y = '0;
    endcase
end
assign Z = (y == '0);
assign N = y[WIDTH-1];
assign C = is_arth & cout;
assign V = is_arth & ovf;

endmodule

