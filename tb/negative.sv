// Present incorrect traces to the checker alone, without the scoreboard.
module negative;
    bit clk, rst_n, ready;
    bit [3:0] req, grant;
    rr_sva #(.N(4)) checks(.*);
    always #5 clk = !clk;
    initial begin
        @(negedge clk);
        rst_n = 1;
        ready = 1;
        req = '1;
        grant = 3;
        if ($test$plusargs("hold")) begin
            ready = 0;
            grant = 1;
            @(negedge clk);
            grant = 2;
        end else if ($test$plusargs("fair")) begin
            // Starve client 2 while client 1 is inactive.
            req = 4'b0101;
            grant = 1;
            repeat (4) @(negedge clk);
        end
        repeat (2) @(negedge clk);
        $finish;
    end
endmodule
