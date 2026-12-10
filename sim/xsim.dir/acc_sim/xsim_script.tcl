set_param project.enableReportConfiguration 0
load_feature core
current_fileset
xsim {acc_sim} -autoloadwcfg -tclbatch {/tmp/opencode/wave_acc.tcl}
