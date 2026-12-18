read_liberty build/cells.lib
read_verilog $::env(NET)
link_design rr_arbiter
create_clock -name core -period 2.0 [get_ports clk]
set inputs [get_ports {ready rst_n req*}]
set_input_delay -clock core 0.2 $inputs
set_input_transition 0.05 $inputs
set_output_delay -clock core 0.2 [all_outputs]
set_load 5.0 [all_outputs]
set_clock_uncertainty 0.05 [get_clocks core]
check_setup -verbose
set regs [all_registers]
foreach {label source dest} [list IN_REG $inputs $regs REG_REG $regs $regs IN_OUT $inputs [all_outputs] REG_OUT $regs [all_outputs]] {
    puts "CLASS $label"
    report_checks -path_delay max -from $source -to $dest -fields {slew capacitance} -digits 4
}
exit
