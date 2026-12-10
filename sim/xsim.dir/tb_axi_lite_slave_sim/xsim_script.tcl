set_param project.enableReportConfiguration 0
load_feature core
current_fileset
xsim {tb_axi_lite_slave_sim} -autoloadwcfg -tclbatch {/tmp/opencode/tb_axi_lite_slave.tcl}
