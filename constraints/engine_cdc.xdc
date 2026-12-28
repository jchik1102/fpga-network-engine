# Vivado timing constraints of the engine with a separate packet clock.
create_clock -name clk -period 20.000 [get_ports clk]
create_clock -name clk_pkt -period 8.000 [get_ports clk_pkt]
set_max_delay -datapath_only -from [get_clocks clk_pkt] -to [get_clocks clk] 8.000
set_max_delay -datapath_only -from [get_clocks clk] -to [get_clocks clk_pkt] 8.000
set_bus_skew -from [get_cells crossing/w_gray_reg*] -to [get_cells crossing/w_sync1_reg*] 8.000
set_bus_skew -from [get_cells crossing/r_gray_reg*] -to [get_cells crossing/r_sync1_reg*] 8.000
