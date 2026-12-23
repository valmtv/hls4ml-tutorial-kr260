# Building the KR260 system in Vivado

In 7a, choose `flow = 'gui'` to wire the system yourself. The notebook pauses after packaging the IP. For an automated build choose `flow = 'tcl'`. Both paths use the same hardware and packaging checks.

[Open the Vivado diagram at full size](../images/kr260-vivado.svg) to read the port names as you wire the design.

![KR260 jet classifier in Vivado IP Integrator](../images/kr260-vivado.svg)

## Wire the design

1. Open Vivado 2026.1 on the build host. Create an RTL project called **kr260** in the exact `project` directory printed by 7a. Clear **Create project subdirectory** so the file is `project/kr260.xpr`. Choose the KR260 SOM 1.1 with the KR260 carrier 1.1 on both connectors.
2. Add the printed `ip_repo` directory under **Settings → IP → Repository**. Create a block design named **system**. Add the Zynq UltraScale+ MPSoC, run block automation with the board preset, and enable the 100 MHz PL0 clock and reset. Enable only the HPM0 LPD master (32 bits) and HPC0 FPD slave for the PL interfaces.
3. Add the HLS IP as **myproject_axi_master_1**. Add two SmartConnect blocks and wire the following interfaces.

| Source | SmartConnect | Destination |
| --- | --- | --- |
| PS `M_AXI_HPM0_LPD` | `control_axi` S00 → M00 | Kernel `s_axi_control` |
| Kernel `m_axi_gmem_in0` and `m_axi_gmem_out0` | `memory_axi` S00 and S01 → M00 | PS `S_AXI_HPC0_FPD` |

4. Connect `pl_clk0` to both PS AXI clocks, both SmartConnect clocks, kernel `ap_clk` and a Processor System Reset block's `slowest_sync_clk`. Connect `pl_resetn0` to `ext_reset_in`, constant 1 to `dcm_locked`, and `peripheral_aresetn` to both SmartConnect resets and kernel `ap_rst_n`.
5. In **Address Editor**, assign addresses. Check both memory ports reach DDR and the CPU can access the kernel control registers. Validate and save the design. Create the HDL wrapper (`system_wrapper`), set it as top and generate the bitstream.
6. Close the project, then continue 7a. The next cell checks timing and exports the overlay.

## Inspect the Tcl build

Open the generated `project/kr260.xpr` and select **IP Integrator → Open Block Design**. Use **Regenerate Layout** to arrange the diagram. In **Open Implemented Design → Device**, inspect where Vivado placed the logic. The Tcl commands in `build_kr260.tcl` reproduce the wiring above.
