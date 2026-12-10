#!/usr/bin/env python3
"""Parse a VCD and render a timing-diagram PNG (for the report).
Usage: vcd_to_png.py <in.vcd> <out.png> [sig1 sig2 ...]
Signals are matched by full dotted name (scope.name) or by unique suffix."""
import sys, os
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt

def parse_vcd(path):
    scopes=[]; id_name={}; width={}; changes={}; t=0; in_body=False
    for raw in open(path, "r", errors="ignore"):
        line=raw.rstrip("\n")
        if line.startswith("$var"):
            tk=line.split()
            w=int(tk[2]); iid=tk[3]; nm=tk[4]
            full=".".join(scopes+[nm])
            id_name[iid]=full; width[iid]=w; changes[iid]=[]
        elif line.startswith("$scope"):
            scopes.append(line.split()[2])
        elif line.startswith("$upscope"):
            if scopes: scopes.pop()
        elif line.startswith("$enddefinitions"):
            in_body=True
        elif in_body and line:
            if line[0]=="#":
                t=int(line[1:])
            elif line[0] in "bB":
                p=line.split()
                if len(p)>=2 and p[1] in changes:
                    changes[p[1]].append((t,p[0][1:]))
            elif line[0] in "01xXzZ":
                iid=line[1:].strip()
                if iid in changes:
                    changes[iid].append((t,line[0]))
    return id_name,width,changes

def to_num(val, w):
    if val in "xXzZ": return 0
    if len(val)==1: return int(val) if val in "01" else 0
    v=int(val,2) & ((1<<w)-1)
    if w>1 and (v & (1<<(w-1))): v-= (1<<w)
    return v

def find_id(id_name, want):
    for iid,full in id_name.items():
        if full==want:
            return iid
    for iid,full in id_name.items():
        if full.endswith("."+want) or full==want:
            return iid
    return None

def main():
    vcd, out = sys.argv[1], sys.argv[2]
    want = sys.argv[3:] or ["wf_pe.clk","wf_pe.mode","wf_pe.a_in","wf_pe.w_in",
                            "wf_pe.dut.a_reg","wf_pe.dut.acc_reg","wf_pe.dut.acc_out"]
    id_name,width,changes=parse_vcd(vcd)
    sel=[]
    for w in want:
        iid=find_id(id_name,w)
        if iid: sel.append((w,iid,width[iid]))
    if not sel:
        print("no signals matched; available:", list(id_name.values())[:20]); sys.exit(1)

    fig,axes=plt.subplots(len(sel),1,figsize=(14,1.35*len(sel)+1),sharex=True)
    if len(sel)==1: axes=[axes]
    for ax,(name,iid,w) in zip(axes,sel):
        ch=sorted(changes[iid])
        if not ch: continue
        ts=[0]; vs=[to_num(ch[0][1],w)]
        for (tt,val) in ch:
            ts.append(tt); vs.append(to_num(val,w))
        ts_ns=[x/1000.0 for x in ts]
        if w==1:
            ax.step(ts_ns, vs, where="post", color="#1d4ed8", lw=1.6)
            ax.set_ylim(-0.3,1.3); ax.set_yticks([0,1])
        else:
            ax.step(ts_ns, vs, where="post", color="#b45309", lw=1.6)
            # annotate value at each change
            for i,(tt,val) in enumerate(ch):
                yy=to_num(val,w)
                ax.annotate(str(yy),(tt/1000.0,yy),fontsize=6,color="#7c2d12",
                            xytext=(1,4),textcoords="offset points")
        ax.set_ylabel(name.split(".")[-1],fontsize=8,rotation=0,ha="right",va="center")
        ax.grid(True,axis="x",color="#e2e8f0")
        ax.tick_params(labelsize=7)
    axes[-1].set_xlabel("time (ns)")
    fig.suptitle("PE waveform (iverilog VCD): compute taps -> flush -> drain",fontsize=11)
    fig.tight_layout(rect=[0,0,1,0.96])
    os.makedirs(os.path.dirname(out) or ".",exist_ok=True)
    fig.savefig(out,dpi=170,facecolor="white")
    print("wrote",out)

if __name__=="__main__":
    main()
