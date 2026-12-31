# Pad-ring SDC, used by both chip wrappers. External timing numbers are assumptions.
create_clock -name clk -period $::env(CLOCK_PERIOD) [get_ports clk_pad]
set_clock_uncertainty 0.25 [get_clocks clk]
if { [info exists ::env(OPENLANE_SDC_IDEAL_CLOCKS)] && $::env(OPENLANE_SDC_IDEAL_CLOCKS) } {
    unset_propagated_clock [all_clocks]
} else {
    set_propagated_clock [all_clocks]
}
set_timing_derate -early 0.95
set_timing_derate -late 1.05
set_max_fanout 10 [current_design]

set ins [all_inputs -no_clocks]
set_input_transition 1.0 $ins
set_input_transition 1.0 [get_ports clk_pad]
set_load 10.0 [all_outputs]

# The host is asynchronous: inputs are synchronised or must be held stable,
# and outputs are not captured by this clock.
set_false_path -from $ins -to [all_registers]
set_false_path -from [all_registers] -to [all_outputs]
# Unclocked pad-to-pad paths (read mux and data bus direction)
set_max_delay 40 -from $ins -to [all_outputs]
