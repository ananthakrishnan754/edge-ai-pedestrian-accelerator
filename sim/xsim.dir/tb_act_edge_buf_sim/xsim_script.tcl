set_param project.enableReportConfiguration 0
load_feature core
current_fileset
xsim {tb_act_edge_buf_sim} -autoloadwcfg -tclbatch {/tmp/opencode/tb_act_edge_buf.tcl}
