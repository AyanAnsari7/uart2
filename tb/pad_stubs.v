// Simulation-only stand-ins for the sky130 pad cells.
module sky130_ef_io__gpiov2_pad (
    inout wire PAD, output wire IN, output wire IN_H, output wire TIE_HI_ESD, output wire TIE_LO_ESD,
    input wire OUT, input wire OE_N, input wire INP_DIS, input wire [2:0] DM,
    input wire HLD_H_N, input wire ENABLE_H, input wire ENABLE_INP_H, input wire ENABLE_VDDA_H,
    input wire ENABLE_VSWITCH_H, input wire ENABLE_VDDIO, input wire IB_MODE_SEL, input wire VTRIP_SEL,
    input wire SLOW, input wire HLD_OVR, input wire ANALOG_EN, input wire ANALOG_SEL, input wire ANALOG_POL);
    assign PAD = OE_N ? 1'bz : OUT;
    assign IN  = INP_DIS ? 1'b0 : PAD;
    assign IN_H = 1'b0, TIE_HI_ESD = 1'b1, TIE_LO_ESD = 1'b0;
endmodule
module sky130_ef_io__vccd_lvc_clamped_pad;  endmodule
module sky130_ef_io__vssd_lvc_clamped_pad;  endmodule
module sky130_ef_io__vddio_hvc_clamped_pad; endmodule
module sky130_ef_io__vssio_hvc_clamped_pad; endmodule
