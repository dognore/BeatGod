`timescale 1ns/1ps
// =============================================================
// beep_gen - short square-wave beeps on the Nexys A7 mono audio jack
// trig_hi -> 1 kHz beep (hit / menu),   volume VOL_HI
// trig_lo -> 500 Hz beep (beat / reject), volume VOL_LO
// If both fire on the same cycle, the high beep wins.
//
// VOLUME: while the tone is "high", the pin is pulsed with an 8-bit PWM
// (~390 kHz, far above hearing). The board's audio low-pass filter averages
// it, so duty = loudness: 255 = full, 128 = about half, 40 = quiet.
//
// AUD_PWM is driven open-drain ('0' or 'Z'); the board pulls it up.
// AUD_SD = 1 enables the audio amplifier.
// =============================================================
module beep_gen #(
    parameter CLK_HZ = 100_000_000,
    parameter DUR_MS = 60,                      // max ~335 ms with 25-bit counter
    parameter VOL_HI = 128,                     // 0..255
    parameter VOL_LO = 40                       // 0..255
)(
    input  wire clk,
    input  wire rst,
    input  wire trig_hi,
    input  wire trig_lo,
    output wire aud_pwm,
    output wire aud_sd
);
    localparam [16:0] HALF_HI = CLK_HZ / (2 * 1000);   // 50,000
    localparam [16:0] HALF_LO = CLK_HZ / (2 * 500);    // 100,000
    localparam [24:0] DUR     = (CLK_HZ / 1000) * DUR_MS;

    reg [24:0] dur_cnt;
    reg [16:0] tone_cnt;
    reg [16:0] half;
    reg [7:0]  vol;
    reg        sq;
    reg [7:0]  pwm_cnt;

    always @(posedge clk) begin
        pwm_cnt <= pwm_cnt + 1'b1;
        if (rst) begin
            dur_cnt  <= 0;
            tone_cnt <= 0;
            half     <= HALF_HI;
            vol      <= VOL_HI;
            sq       <= 1'b0;
            pwm_cnt  <= 0;
        end else if (trig_hi || trig_lo) begin
            dur_cnt  <= DUR;
            half     <= trig_hi ? HALF_HI : HALF_LO;
            vol      <= trig_hi ? VOL_HI  : VOL_LO;
            tone_cnt <= 0;
            sq       <= 1'b1;
        end else if (dur_cnt != 0) begin
            dur_cnt <= dur_cnt - 1'b1;
            if (tone_cnt >= half - 1'b1) begin
                tone_cnt <= 0;
                sq       <= ~sq;
            end else begin
                tone_cnt <= tone_cnt + 1'b1;
            end
        end else begin
            sq <= 1'b0;
        end
    end

    // tone high -> PWM at `vol` duty; tone low -> 0
    wire on = sq && (pwm_cnt < vol);
    assign aud_pwm = on ? 1'bz : 1'b0;
    assign aud_sd  = 1'b1;
endmodule
