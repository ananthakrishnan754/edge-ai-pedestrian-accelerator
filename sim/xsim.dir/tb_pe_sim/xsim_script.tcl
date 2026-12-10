set_param project.enableReportConfiguration 0
load_feature core
current_fileset
xsim {tb_pe_sim} -autoloadwcfg -tclbatch {/tmp/opencode/tb_pe.tcl}
