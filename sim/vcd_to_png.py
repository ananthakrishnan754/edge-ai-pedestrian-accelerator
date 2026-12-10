#!/usr/bin/env python3
"""VCD -> PNG. Keeps ALL declared names (handles iverilog id reuse).
Usage: vcd_to_png.py in.vcd out.png [signal_full_names...]"""
import sys, os
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt

def parse(vcd):
    scopes=[]; entries=[]; chg={}; t=0; body=False
    for raw in open(vcd,"r",errors="ignore"):
        s=raw.rstrip("\n")
        if s.startswith("$var"):
            tk=s.split()
            if len(tk)<5: continue
            w=int(tk[2]); iid=tk[3]; nm=tk[4]
            full=".".join(scopes+[nm]); entries.append((full,iid,w)); chg.setdefault(iid,[])
        elif s.startswith("$scope"): scopes.append(s.split()[2])
        elif s.startswith("$upscope"):
            if scopes: scopes.pop()
        elif s.startswith("$enddefinitions"): body=True
        elif body and s:
            if s[0]=="#": t=int(s[1:])
            elif s[0] in "bB":
                p=s.split()
                if len(p)>=2 and p[1] in chg: chg[p[1]].append((t,p[0][1:]))
            elif s[0] in "01xXzZ":
                iid=s[1:].strip()
                if iid in chg: chg[iid].append((t,s[0]))
    return entries,chg

def fnum(val,w):
    if val in "xXzZ": return 0
    if len(val)==1: return int(val) if val in "01" else 0
    v=int(val,2)&((1<<w)-1)
    if w>1 and (v&(1<<(w-1))): v-=(1<<w)
    return v

def hexof(val,w):
    if val in "xXzZ": return "x"
    h=f"{int(val,2):x}"; return h[-8:] if len(h)>8 else h

def find(entries,w):
    for full,iid,ww in entries:
        if full==w: return iid,ww
    for full,iid,ww in entries:
        if full.endswith("."+w) or full==w: return iid,ww
    return None

def main():
    vcd,out=sys.argv[1],sys.argv[2]; want=sys.argv[3:]
    entries,chg=parse(vcd)
    sel=[]
    for w in want:
        r=find(entries,w)
        if r: sel.append((w,r[0],r[1]))
    if not sel:
        print("no match among:", [e[0] for e in entries][:20]); sys.exit(1)
    fig,axes=plt.subplots(len(sel),1,figsize=(15,1.2*len(sel)+1.2),sharex=True)
    if len(sel)==1: axes=[axes]
    tmax=1
    for ax,(name,iid,w) in zip(axes,sel):
        ch=sorted(chg[iid])
        if ch: tmax=max(tmax,ch[-1][0])
        ax.set_ylabel(name.split(".")[-1],fontsize=8,rotation=0,ha="right",va="center")
        ax.tick_params(labelsize=7); ax.grid(True,axis="x",color="#e2e8f0")
        if not ch: continue
        n=len(ch)
        if w==1:
            ts=[0]; vs=[fnum(ch[0][1],1)]
            for tt,v in ch: ts.append(tt); vs.append(fnum(v,1))
            ax.step([x/1000 for x in ts],vs,where="post",color="#1d4ed8",lw=1.4)
            ax.set_ylim(-0.3,1.3); ax.set_yticks([0,1])
        elif w<=8:
            ts=[0]; vs=[fnum(ch[0][1],w)]
            for tt,v in ch: ts.append(tt); vs.append(fnum(v,w))
            ax.step([x/1000 for x in ts],vs,where="post",color="#b45309",lw=1.4)
            if n<=60:
                for tt,v in ch:
                    ax.annotate(str(fnum(v,w)),(tt/1000,fnum(v,w)),fontsize=5.5,
                                color="#7c2d12",xytext=(1,3),textcoords="offset points")
        else:
            for i,(tt,v) in enumerate(ch):
                nxt=ch[i+1][0] if i+1<n else tmax
                ax.plot([tt/1000,nxt/1000],[0.5,0.5],color="#b45309",lw=2)
                ax.plot([tt/1000,tt/1000],[0.15,0.85],color="#b45309",lw=1)
                if n<=12:
                    ax.text(tt/1000+0.5,0.95,hexof(v,w),fontsize=5,color="#7c2d12",rotation=90,va="top")
            ax.set_ylim(0,1.1); ax.set_yticks([])
    axes[-1].set_xlabel("time (ns)")
    fig.suptitle(os.path.basename(out).replace("wave_","").replace(".png","")+" — simulation waveform",fontsize=11)
    fig.tight_layout(rect=[0,0,1,0.96])
    os.makedirs(os.path.dirname(out) or ".",exist_ok=True)
    fig.savefig(out,dpi=160,facecolor="white"); print("wrote",out)

if __name__=="__main__":
    main()
