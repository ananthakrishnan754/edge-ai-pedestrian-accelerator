set_param project.enableReportConfiguration 0
load_feature core
current_fileset
xsim {tb_addr_gen_sim} -autoloadwcfg -tclbatch {/tmp/opencode/tb_addr_gen.tcl}
