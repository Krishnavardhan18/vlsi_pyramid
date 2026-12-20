# Timing constraints. PERIOD comes from the Makefile through the environment.
#
# The ALU has no clock pin, so it is timed against a virtual clock (a clock with
# no port). With zero I/O delay, the whole period is the budget for input -> output.
# In a CPU, the registers before and after the ALU would take part of this budget.
create_clock -name vclk -period $::env(PERIOD)
set_input_delay  0 -clock vclk [all_inputs]
set_output_delay 0 -clock vclk [all_outputs]
