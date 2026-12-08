`timescale 1ns/1ps
// =============================================================
// button_ctrl - synchronizer + debouncer + rising-edge detector
//
// Rhythm-game design choice: "act first, then ignore bounce".
// The FIRST change of a button is accepted immediately (~30 ns latency),
// then that button is locked for LOCKOUT_CYCLES (default 10 ms) so bounce
// is ignored. A classic "wait until stable" debouncer would add 10+ ms
// of lag to every press, which would hurt Perfect/Good timing.
// =============================================================
module debounce_one #(
    parameter LOCKOUT_CYCLES = 1_000_000          // 10 ms @ 100 MHz
)(
    input  wire clk,
    input  wire rst,
    input  wire din_sync,                          // already synchronized
    output reg  level,                             // clean level
    output reg  press                              // 1-clk pulse on 0->1
);
    localparam W = $clog2(LOCKOUT_CYCLES + 1);
    reg [W-1:0] cnt;

    always @(posedge clk) begin
        if (rst) begin
            cnt   <= 0;
            level <= 1'b0;
            press <= 1'b0;
        end else begin
            press <= 1'b0;
            if (cnt != 0) begin
                cnt <= cnt - 1'b1;                 // locked: ignore input
            end else if (din_sync != level) begin
                level <= din_sync;
                press <= din_sync;                 // pulse only on press
                cnt   <= LOCKOUT_CYCLES;
            end
        end
    end
endmodule

module button_ctrl #(
    parameter N              = 5,                  // {C,R,L,D,U}
    parameter LOCKOUT_CYCLES = 1_000_000
)(
    input  wire         clk,
    input  wire         rst,
    input  wire [N-1:0] btn_raw,
    output wire [N-1:0] btn_level,
    output wire [N-1:0] btn_press
);
    // 2-flop synchronizer (buttons are asynchronous to clk)
    reg [N-1:0] s0 = 0, s1 = 0;
    always @(posedge clk) begin
        s0 <= btn_raw;
        s1 <= s0;
    end

    genvar i;
    generate
        for (i = 0; i < N; i = i + 1) begin : g_db
            debounce_one #(.LOCKOUT_CYCLES(LOCKOUT_CYCLES)) u_db (
                .clk(clk), .rst(rst), .din_sync(s1[i]),
                .level(btn_level[i]), .press(btn_press[i])
            );
        end
    endgenerate
endmodule
