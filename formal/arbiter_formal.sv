// One transition per rising edge. Force one initial reset, then leave all
// external inputs unconstrained, including subsequent reset and ready.
module arbiter_formal #(parameter integer N=4, FAIR=1) (
    input wire clk, reset, ready,
    input wire [N-1:0] req,
    output wire bad, witness
);
    reg started = 0;
    always @(posedge clk) started <= 1;
    wire rst_n = started && !reset;
    wire [N-1:0] grant;
    rr_arbiter #(.N(N)) dut (.*);

    // Clear the least significant one. A nonzero remainder means two or more.
    wire multi = |(grant & (grant - 1'b1));
    localparam integer W = N == 1 ? 1 : $clog2(N);
    wire [N-1:0] overdue;
    for (genvar i=0; i<N; i=i+1) begin : client
        reg [W-1:0] skipped;
        wire limit = skipped == N-1;
        always @(posedge clk) begin
            if (!rst_n || !req[i] || (ready && grant[i]))
                skipped <= 0;
            else if (ready && |grant && !limit)
                skipped <= skipped + 1'b1;
        end
        // At the bound, even an idle output on a ready cycle is a failure.
        assign overdue[i] = rst_n && req[i] && ready && limit && !grant[i];
    end
    assign bad = FAIR ? (|overdue) : multi;
    // Reach the exact bound under full contention, then serve the last port.
    assign witness = rst_n && (&req) && ready && grant[N-1] &&
                     client[N-1].skipped == N-1;
endmodule
