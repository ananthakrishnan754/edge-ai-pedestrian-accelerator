set_param project.enableReportConfiguration 0
load_feature core
current_fileset
xsim {tb_ctrl_fsm_sim} -autoloadwcfg -tclbatch {/tmp/opencode/tb_ctrl_fsm.tcl}
