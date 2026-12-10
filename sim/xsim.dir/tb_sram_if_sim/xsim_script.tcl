set_param project.enableReportConfiguration 0
load_feature core
current_fileset
xsim {tb_sram_if_sim} -autoloadwcfg -tclbatch {/tmp/opencode/tb_sram_if.tcl}
