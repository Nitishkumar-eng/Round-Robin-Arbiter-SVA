module tb #(parameter int N=4);
    bit clk, rst_n, ready;
    logic [N-1:0] req, grant;
    // xorshift32 reserves bit 31 for ready.
    if (N < 1 || N > 31) begin : invalid_stimulus_width
        initial $fatal(1, "tb: N must be in 1..31, got %0d", N);
    end
    rr_arbiter #(.N(N)) dut(.*);
    rr_sva #(.N(N)) checks(.*);
    always #5 clk = !clk;

    int first, accepted, stalls, idle, wraps, cycles;
    logic [N-1:0] lock, seen;
    integer fd;
    logic [31:0] seed;
    // Independent circular search with an integer cursor.
    task automatic step(input bit reset, input logic [N-1:0] requests, input bit take);
        logic [N-1:0] expected;
        int winner;
        @(negedge clk);
        rst_n = !reset;
        ready = take;
        req = requests | lock;
        expected = reset ? '0 : lock;
        winner = -1;
        for (int j=0; j<N; j++) begin
            if (!reset && expected=='0 && req[(first+j)%N])
                expected[(first+j)%N] = 1;
            if (expected[(first+j)%N]) winner = (first+j)%N;
        end
        @(posedge clk);
        if (cycles < 16 && N==4)
            $fdisplay(fd,"%0d,%b,%b,%b,%b",cycles,rst_n,req,grant,ready);
        cycles++;
        if (grant !== expected)
            $fatal(1,"N=%0d seed=%08x cycle=%0d expected=%b got=%b",N,seed,cycles,expected,grant);
        lock = '0;
        if (reset) first = 0;
        else if (winner < 0) idle++;
        else if (!take) begin lock = expected; stalls++; end
        else begin
            if (winner==N-1) wraps++;
            first = (winner+1)%N;
            accepted++;
            seen |= expected;
        end
    endtask

    initial begin
        logic [31:0] rng;
        // Accumulate statistics across all reset scenarios in this run.
        accepted = 0;
        stalls = 0;
        idle = 0;
        wraps = 0;
        cycles = 0;
        first = 0;
        req = '0;
        if (!$value$plusargs("seed=%h", seed))
            seed = 32'h51f15ead;
        if (seed == 0) $fatal(1, "xorshift32 requires a nonzero seed");
        rng = seed;
        $display("RUN N=%0d seed=%08x", N, seed);
        lock = '0;
        seen = '0;
        if (N==4) begin
            fd=$fopen("build/trace.csv","w");
            $fdisplay(fd,"cycle,rst_n,req,grant,ready");
            if ($test$plusargs("trace")) begin
                $dumpfile("build/rr.vcd");
                $dumpvars(0,tb);
            end
        end
        step(1,0,0);
        repeat (N+1) step(0,'1,1);
        step(0,0,1);
        step(0,'1,0);
        repeat (2) step(0,0,0);
        step(0,'1,1);
        step(0,'1,1);
        step(0,'1,0);
        step(1,'1,1);
        repeat (N) step(0,'1,1);
        for (int i=0;i<10000;i++) begin
            rng ^= rng << 13;
            rng ^= rng >> 17;
            rng ^= rng << 5;
            step(i%997==996,N'(rng),rng[31]);
        end
        step(0,0,1);
        step(0,0,1);
        @(negedge clk);
        if (!(&seen) || wraps==0 || idle==0 || stalls==0) $fatal(1,"coverage missing");
        if (N==4) $fclose(fd);
        $display("PASS N=%0d seed=%08x cycles=%0d accepted=%0d stalls=%0d idle=%0d last_port=%0d",
                 N,seed,cycles,accepted,stalls,idle,wraps);
        $finish;
    end
endmodule
