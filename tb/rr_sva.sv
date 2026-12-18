module rr_sva #(parameter int N = 4) (
    input logic clk, rst_n, ready,
    input logic [N-1:0] req, grant
);
    a_reset: assert property (@(posedge clk) !rst_n |-> grant == '0);
    a_exclusive: assert property (@(posedge clk) $onehot0(grant));
    a_requested: assert property (@(posedge clk) (grant & ~req) == '0);
    a_work: assert property (@(posedge clk) disable iff (!rst_n)
        (|req) |-> (|grant));
    a_hold: assert property (@(posedge clk) disable iff (!rst_n)
        (|grant) && !ready |=> $stable(grant));

    for (genvar i = 0; i < N; i++) begin : monitor
        int unsigned bypasses;
        always_ff @(posedge clk) begin
            if (!rst_n || !req[i] || (ready && grant[i]))
                bypasses <= 0;
            else if (ready && |grant)
                bypasses <= bypasses + 1;
        end

        // Environment obligation. Other clients may freely change requests.
        a_source: assert property (@(posedge clk) disable iff (!rst_n)
            grant[i] && !ready |=> req[i]);
        // No Nth competing transfer while i continuously requests.
        a_fair: assert property (@(posedge clk) disable iff (!rst_n)
            req[i] && ready && bypasses == N-1 |-> grant[i]);
        a_rotate: assert property (@(posedge clk) disable iff (!rst_n)
            grant[i] && ready |=> (!req[(i+1)%N] || grant[(i+1)%N]));
    end
endmodule
