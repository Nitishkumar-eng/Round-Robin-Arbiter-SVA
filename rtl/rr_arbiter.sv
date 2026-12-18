// One transfer per ready cycle. A selected requester must hold until accepted.
module rr_arbiter #(parameter int N = 4) (
    input logic clk, rst_n, ready,
    input logic [N-1:0] req,
    output logic [N-1:0] grant
);
    logic [N-1:0] mask, held, eligible, candidates;
    assign eligible = req & mask;
    assign candidates = (|eligible) ? eligible : req;

    // Isolate the lowest set bit. Fall back to all requests on wrap.
    assign grant = !rst_n ? '0 : (|held) ? held :
                   candidates & (~candidates + 1'b1);

    always_ff @(posedge clk) begin
        if (!rst_n) begin
            held <= '0;
            mask <= '1;
        end else begin
            held <= ready ? '0 : grant;
            // Keep only the positions strictly above the accepted winner.
            if (ready && |grant)
                mask <= ~(grant | (grant - 1'b1));
        end
    end
    // A zero-width packed vector would silently become [-1:0].
    if (N < 1) begin : invalid_port_count
        initial $fatal(1, "rr_arbiter: N must be positive, got %0d", N);
    end
endmodule
