set_param project.enableReportConfiguration 0
load_feature core
current_fileset
xsim {tb_systolic_array_sim} -autoloadwcfg -tclbatch {/tmp/opencode/tb_systolic_array.tcl}
