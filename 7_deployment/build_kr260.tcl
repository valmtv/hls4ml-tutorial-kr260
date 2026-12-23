if {$argc != 2} {
    error "Usage: vivado -mode batch -source build_kr260.tcl -tclargs BUILD_DIR auto|finish"
}
set build_dir [file normalize [lindex $argv 0]]
# The GUI and automatic routes share the same implementation checks and export.
if {[lindex $argv 1] eq "finish"} {
    open_project [file join $build_dir project kr260.xpr]
    if {[get_property BOARD_PART [current_project]] ne "xilinx.com:kr260_som:part0:1.1"} {
        error "Select the KR260 SOM 1.1 board preset in the manual project"
    }
} else {
    set device xck26-sfvc784-2LV-c
    set board xilinx.com:kr260_som:part0:1.1
    if {[llength [get_board_parts -quiet $board]] != 1} {
        error "The KR260 SOM board definition $board is missing"
    }

    create_project kr260 [file join $build_dir project] -part $device
    set_property board_part $board [current_project]
    set_property board_connections {
        som240_1_connector xilinx.com:kr260_carrier:som240_1_connector:1.1
        som240_2_connector xilinx.com:kr260_carrier:som240_2_connector:1.1
    } [current_project]
    set_property ip_repo_paths [list [file join $build_dir ip_repo]] [current_project]
    update_ip_catalog

    set accelerator [get_ipdefs -quiet -all *:hls:myproject_axi_master:1.0]
    if {[llength $accelerator] != 1} {
        error "Expected one myproject_axi_master:1.0 IP definition, found: $accelerator"
    }

    proc require_interface {cell name} {
        foreach pin [get_bd_intf_pins -quiet "$cell/*"] {
            if {[string equal -nocase [file tail [get_property NAME $pin]] $name]} {
                return $pin
            }
        }
        error "Missing AXI interface $cell/$name"
    }

    # IP Integrator: add the processing system and run block automation.
    create_bd_design system
    set ps [create_bd_cell -type ip -vlnv xilinx.com:ip:zynq_ultra_ps_e:3.5 zynq_ultra_ps_e_0]
    apply_bd_automation -rule xilinx.com:bd_rule:zynq_ultra_ps_e -config {apply_board_preset 1} $ps
    # Only the LPD master is wired to the accelerator's control bus.
    set_property -dict [list \
        CONFIG.PSU__USE__M_AXI_GP0 0 \
        CONFIG.PSU__USE__M_AXI_GP1 0 \
        CONFIG.PSU__USE__M_AXI_GP2 1 \
        CONFIG.PSU__MAXIGP2__DATA_WIDTH 32 \
        CONFIG.PSU__USE__S_AXI_GP0 1 \
        CONFIG.PSU__FPGA_PL0_ENABLE 1 \
        CONFIG.PSU__USE__FABRIC__RST 1 \
        CONFIG.PSU__CRL_APB__PL0_REF_CTRL__FREQMHZ 100 \
    ] $ps

    set kernel [create_bd_cell -type ip -vlnv $accelerator myproject_axi_master_1]
    set control [create_bd_cell -type ip -vlnv xilinx.com:ip:smartconnect:1.0 control_axi]
    set memory [create_bd_cell -type ip -vlnv xilinx.com:ip:smartconnect:1.0 memory_axi]
    set_property -dict {CONFIG.NUM_SI 1 CONFIG.NUM_MI 1} $control
    set_property -dict {CONFIG.NUM_SI 2 CONFIG.NUM_MI 1} $memory

    # One control path from the CPU and two data paths to shared DDR.
    connect_bd_intf_net [get_bd_intf_pins $ps/M_AXI_HPM0_LPD] [get_bd_intf_pins $control/S00_AXI]
    connect_bd_intf_net [get_bd_intf_pins $control/M00_AXI] [require_interface $kernel s_axi_control]
    connect_bd_intf_net [require_interface $kernel m_axi_gmem_in0] [get_bd_intf_pins $memory/S00_AXI]
    connect_bd_intf_net [require_interface $kernel m_axi_gmem_out0] [get_bd_intf_pins $memory/S01_AXI]
    connect_bd_intf_net [get_bd_intf_pins $memory/M00_AXI] [get_bd_intf_pins $ps/S_AXI_HPC0_FPD]

    # All AXI endpoints share the PS clock and a synchronized active-low reset.
    set reset [create_bd_cell -type ip -vlnv xilinx.com:ip:proc_sys_reset:5.0 reset_100mhz]
    set locked [create_bd_cell -type inline_hdl -vlnv xilinx.com:inline_hdl:ilconstant:1.0 clock_locked]
    set_property CONFIG.CONST_VAL 1 $locked
    connect_bd_net [get_bd_pins $locked/dout] [get_bd_pins $reset/dcm_locked]
    connect_bd_net [get_bd_pins $ps/pl_resetn0] [get_bd_pins $reset/ext_reset_in]
    connect_bd_net [get_bd_pins $ps/pl_clk0] [get_bd_pins $ps/maxihpm0_lpd_aclk] \
        [get_bd_pins $ps/saxihpc0_fpd_aclk] [get_bd_pins $control/aclk] \
        [get_bd_pins $memory/aclk] [get_bd_pins $reset/slowest_sync_clk] [get_bd_pins $kernel/ap_clk]
    connect_bd_net [get_bd_pins $reset/peripheral_aresetn] \
        [get_bd_pins $control/aresetn] [get_bd_pins $memory/aresetn] [get_bd_pins $kernel/ap_rst_n]

    assign_bd_address
    validate_bd_design
    save_bd_design
    set bd [get_files system.bd]
    generate_target all $bd
    add_files -norecurse [make_wrapper -files $bd -top]
    set_property top system_wrapper [current_fileset]
    update_compile_order -fileset sources_1

    launch_runs impl_1 -to_step write_bitstream -jobs 4
    wait_on_run impl_1
}
if {![string match "write_bitstream Complete*" [get_property STATUS [get_runs impl_1]]]} {
    error "Vivado implementation failed: [get_property STATUS [get_runs impl_1]]"
}

open_run impl_1
report_timing_summary -file [file join $build_dir timing.rpt]
report_utilization -file [file join $build_dir utilization.rpt]
foreach delay_type {max min} {
    set worst_path [get_timing_paths -quiet -delay_type $delay_type -max_paths 1]
    if {[llength $worst_path] != 1 || [get_property SLACK $worst_path] < 0} {
        error "No passing ${delay_type} timing result. Inspect timing.rpt before deploying"
    }
}

set output [file join $build_dir overlay]
file mkdir $output
set bitstream [file join [get_property DIRECTORY [get_runs impl_1]] system_wrapper.bit]
set hwh [file join $build_dir project kr260.gen sources_1 bd system hw_handoff system.hwh]
foreach artifact [list $bitstream $hwh] {
    if {![file isfile $artifact] || [file size $artifact] == 0} {
        error "Missing Vivado output $artifact"
    }
}
file copy -force $bitstream [file join $output system.bit]
file copy -force $hwh [file join $output system.hwh]
