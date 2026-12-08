`timescale 1ns/1ps
// =============================================================
// beat_gen - the rhythm clock
// While run=1: beat_tick pulses once per beat; phase counts clock
// cycles since the last beat (the Timing Detector in M3 will use it).
// run=0 holds phase at 0, so every Boss Turn starts on a clean grid.
// =============================================================
module beat_gen #(
    parameter CLK_HZ     = 100_000_000,
    parameter BPM_NORMAL = 100,
    parameter BPM_HARD   = 140
)(
    input  wire        clk,
    input  wire        rst,
    input  wire        run,
    input  wire        hard,
    output reg         beat_tick,
    output reg  [25:0] phase,
    output wire [25:0] period
);
    // Divide BEFORE multiplying: CLK_HZ*60 = 6e9 overflows 32-bit math.
    localparam [25:0] P_NORMAL = (CLK_HZ / BPM_NORMAL) * 60;   // 60,000,000
    localparam [25:0] P_HARD   = (CLK_HZ / BPM_HARD)   * 60;   // 42,857,100

    assign period = hard ? P_HARD : P_NORMAL;

    always @(posedge clk) begin
        beat_tick <= 1'b0;
        if (rst || !run) begin
            phase <= 0;
        end else if (phase >= period - 1'b1) begin
            phase     <= 0;
            beat_tick <= 1'b1;
        end else begin
            phase <= phase + 1'b1;
        end
    end
endmodule
