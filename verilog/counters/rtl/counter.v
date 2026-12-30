// `default_nettype none

module counter # (
    parameter int WIDTH = 8
    )(
    input logic clk,
    input logic rst_n,
    input logic en,
    input logic up,
    input logic load,
    input logic [WIDTH-1:0] d,
    output logic [WIDTH-1:0] count,
    output logic tc
);

    // if(WIDTH < 1) begin: g_width_check
    //     $error("Counter: WIDTH must be >=1, got %0d", WIDTH);
    // end

    localparam logic [WIDTH-1:0] MAX = '1;

    logic [WIDTH-1:0] count_next;
// always_comb begin
//     count_next = count;
//     load ? count_next = d : en ? (up ? count + 1 : count - 1) : count;
// end
    always_comb begin
        count_next = count;
        if (load)
            count_next = d;
        else if (en)
            count_next = up ? count + 1'b1 : count - 1'b1;
    end

    always_ff@(posedge clk or negedge rst_n) begin
        if(!rst_n) count <= '0;
        else       count <= count_next;
    end

    // assign tc = (count == MAX) && up && en;
    assign tc = en && ((up && (count == MAX)) || (!up && (count == '0)));


endmodule

// `default_nettype wire