#!/usr/bin/env python3
"""Render ASIC architecture diagrams: datapath + system context."""
import os
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.patches import FancyBboxPatch

BASE = os.path.dirname(os.path.abspath(__file__))
DIAG = os.path.join(BASE, "diagrams")
os.makedirs(DIAG, exist_ok=True)

DP=("#dbeafe","#1d4ed8"); AC=("#fde68a","#b45309"); MEM=("#dcfce7","#15803d")
CTRL=("#ede9fe","#6d28d9"); IO=("#f1f5f9","#334155"); HOST=("#fce7f3","#be185d")

def box(ax,x,y,w,h,txt,c=DP,fs=10,bold=False):
    fc,ec=c
    ax.add_patch(FancyBboxPatch((x,y),w,h,boxstyle="round,pad=0.25,rounding_size=0.8",
                 lw=1.5,edgecolor=ec,facecolor=fc,zorder=2))
    ax.text(x+w/2,y+h/2,txt,ha="center",va="center",fontsize=fs,
            fontweight=("bold" if bold else "normal"),color="#0f172a",zorder=3)
    return (x,y,w,h)

def arrow(ax,x1,y1,x2,y2,c="#0f172a",ls="-",lw=1.6,label=None,lc=None):
    ax.annotate("",xy=(x2,y2),xytext=(x1,y1),
        arrowprops=dict(arrowstyle="->",lw=lw,color=c,linestyle=ls,shrinkA=0,shrinkB=0),zorder=1)
    if label:
        ax.text((x1+x2)/2,(y1+y2)/2+1.2,label,ha="center",fontsize=8,
                color=(lc or c),style="italic",zorder=4)

# ---------------------------------------------------------------- datapath
def num(ax,x,y,n,c="#0f172a"):
    ax.text(x,y,str(n),ha="center",va="center",fontsize=11,fontweight="bold",
            color="white",zorder=6,
            bbox=dict(boxstyle="circle,pad=0.25",fc=c,ec=c))

def datapath():
    fig,ax=plt.subplots(figsize=(17,10)); ax.set_xlim(0,150); ax.set_ylim(0,100); ax.axis("off")
    ax.text(75,96,"acc_top — accelerator micro-architecture (arrow-by-arrow)",ha="center",
            fontsize=14,fontweight="bold")

    y,h=64,14
    mem=box(ax,20,y,18,h,"IMEM / WMEM\n(behavioral SRAM)",MEM,9)
    gat=box(ax,44,y,18,h,"operand gather\n(addr_gen +\nact_edge_buf)",DP,9)
    arr=box(ax,66,y,20,h,"systolic_array\n8x8 PE  (INT8 MAC)",AC,10,bold=True)
    post=box(ax,90,y,19,h,"post_unit\nrequant + ReLU\n+ saturate",AC,9)
    om=box(ax,113,y,16,h,"OMEM\n(int8 out)",MEM,9)

    a=arrow(ax,mem[0]+mem[2],y+h/2,gat[0],y+h/2); num(ax,(mem[0]+mem[2]+gat[0])/2,y+h/2+2.5,1)
    a=arrow(ax,gat[0]+gat[2],y+h/2,arr[0],y+h/2); num(ax,(gat[0]+gat[2]+arr[0])/2,y+h/2+2.5,2)
    a=arrow(ax,arr[0]+arr[2],y+h/2,post[0],y+h/2); num(ax,(arr[0]+arr[2]+post[0])/2,y+h/2+2.5,3)
    a=arrow(ax,post[0]+post[2],y+h/2,om[0],y+h/2); num(ax,(post[0]+post[2]+om[0])/2,y+h/2+2.5,4)

    ctl=box(ax,44,42,65,10,"ctrl_fsm  (loop sequencer: layer/g/y/x0/tap, mode)",CTRL,9,bold=True)
    for x in (53,76,99):
        arrow(ax,x,52,x,64,c="#6d28d9",ls="--",lw=1.2)
    num(ax,58,58,5,c="#6d28d9")

    axi=box(ax,2,y,15,h,"axi_lite_slave\n(host cfg +\nmem window)",HOST,8.5,bold=True)
    arrow(ax,axi[0]+axi[2],y+4,mem[0],y+4,c="#be185d",ls="--",lw=1.2); num(ax,18.5,y+6.5,6,c="#be185d")
    arrow(ax,axi[0]+axi[2]/2,42,axi[0]+axi[2]/2,42,c="#be185d",ls="--",lw=1.0)
    arrow(ax,axi[0]+axi[2]/2,42,18.5,42,c="#be185d",ls="--",lw=1.0)
    arrow(ax,18.5,42,18.5,52,c="#be185d",ls="--",lw=1.0); num(ax,18.5,47,7,c="#be185d")

    legend=[
        "1  IMEM/WMEM -> operand gather : one activation/weight word read",
        "2  operand gather -> systolic_array : act[0:7] and wgt[0:7] for tap k",
        "3  systolic_array -> post_unit : 8 partial sums drained (one x-row)",
        "4  post_unit -> OMEM : 8 requantized/ReLU int8 bytes written",
        "5  ctrl_fsm -> gather/array/post (dashed) : addresses, enables, mode",
        "6  axi_lite_slave -> IMEM/WMEM (dashed) : host load window (WBUF/FBUF)",
        "7  axi_lite_slave <-> ctrl_fsm (dashed) : config / start / status / irq",
    ]
    ax.text(75,34,"Arrow-by-arrow",ha="center",fontsize=10,fontweight="bold")
    for i,t in enumerate(legend):
        ax.text(26,29-i*3.2,t,ha="left",fontsize=8.2,color="#334155",family="monospace")
    ax.text(75,4.5,"solid = data path · dashed = control/config · all boxes inside the ASIC (GF180)",
            ha="center",fontsize=9,color="#334155",style="italic")

    fig.savefig(os.path.join(DIAG,"asic_accel.png"),dpi=190,bbox_inches="tight",facecolor="white")
    plt.close(fig)

# ---------------------------------------------------------------- system
def system():
    fig,ax=plt.subplots(figsize=(17,6)); ax.set_xlim(0,150); ax.set_ylim(0,60); ax.axis("off")
    ax.text(75,55,"System context (ASIC boundary dashed)",ha="center",fontsize=13,fontweight="bold")
    y,h=26,14
    cam=box(ax,2,y,16,h,"Camera /\nVideo",IO,9)
    pre=box(ax,22,y,20,h,"Pre-process\nRGB/YUV, resize",DP,9)
    ax.add_patch(FancyBboxPatch((46,y-3),34,h+6,boxstyle="round,pad=0.3,rounding_size=1",
                 lw=2,edgecolor="#0f172a",facecolor="#fffbeb",linestyle=(0,(5,3)),zorder=0))
    acc=box(ax,50,y+1,26,h-2,"acc_top\nCNN accelerator ASIC",AC,9.5,bold=True)
    post=box(ax,84,y,20,h,"Post-process\nNMS / decode\n(host CPU)",HOST,8.5)
    out=box(ax,108,y,16,h,"Output /\nDisplay",IO,9)
    host=box(ax,60,y-13,22,8,"Host CPU  (AXI4-Lite)",HOST,8.5,bold=True)

    for a,b in ((cam,pre),(pre,acc),(acc,post),(post,out)):
        arrow(ax,a[0]+a[2],y+h/2,b[0],y+h/2)
    arrow(ax,host[0]+host[2]/2,y,acc[0]+acc[2]/2,y-1,c="#be185d",ls="--",lw=1.3)
    ax.text(52,20,"config / data / irq",ha="center",fontsize=7.5,color="#be185d",style="italic")
    fig.savefig(os.path.join(DIAG,"asic_system.png"),dpi=190,bbox_inches="tight",facecolor="white")
    plt.close(fig)

if __name__=="__main__":
    datapath(); system()
    print("wrote diagrams to", DIAG)
