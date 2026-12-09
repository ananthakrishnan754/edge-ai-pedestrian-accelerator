# D4 — Register Map & Host Interface

**Interface:** AXI4-Lite slave (32-bit), single clock 100 MHz.
**Rules:** config registers always accessible; SRAM-window writes **SLVERR while `busy`**
(D2 §13.4). Addresses are byte offsets; the IP base is assigned at integration.

## 1. Register summary

| Offset | Name | R/W | Width | Function |
|--------|------|-----|-------|----------|
| 0x00 | CTRL | RW | 32 | start, run_mode, conv_mode, layer_sel, abort |
| 0x04 | STATUS | RO | 32 | busy, state, done_irq, loop counters |
| 0x08 | LAYER_CFG0 | RW | 32 | Cout, Cin (low) |
| 0x0C | LAYER_CFG1 | RW | 32 | H, W, relu_en, pool_en, w_ptr, bias_ptr |
| 0x10 | QUANT_M0 | RW | 32 | signed fixed-point multiplier |
| 0x14 | QUANT_SHIFT | RW | 32 | n (shift), out_zp (must be 0) |
| 0x18 | WBUF_ADDR | RW | 32 | weight/init window word address |
| 0x1C | FBUF_ADDR | RW | 32 | feature/input window word address |
| 0x20 | WIN_DATA | RW | 32 | window write data (byte-enables from 0x24) |
| 0x24 | WIN_BE | RW | 32 | window byte enables / write strobe |
| 0x28 | IRQ_EN | RW | 32 | done/tile_done enable |
| 0x2C | IRQ_CLR | W1C | 32 | clear pending IRQ |

## 2. Bit fields

### CTRL (0x00)
| Bits | Name | Meaning |
|------|------|---------|
| 0 | start | 1 = run one frame (self-clearing) |
| 1 | run_mode | 0 = single layer, 1 = full frame |
| 2 | conv_mode | 0 = 3x3 conv, 1 = 1x1/FC |
| [5:3] | layer_sel | active layer 0..3 |
| 6 | abort | 1 = full datapath clear (D2 §7) |

### STATUS (0x04)
| Bits | Name |
|------|------|
| 0 | busy |
| [3:1] | state |
| 4 | done_irq |
| [12:5] | chgroup_cnt |
| [20:13] | y_cnt |
| [28:21] | xtile_cnt |

### LAYER_CFG0 (0x08) / LAYER_CFG1 (0x0C) — 64-bit packed
Cout[6:0], Cin[20:7], H[27:21], W[35:28], relu_en[36], pool_en[37],
bias_ptr[50:38], w_ptr[63:51]  (64-bit **word** addresses; D2 §9).

### QUANT_SHIFT (0x14)
n[5:0], reserved[15:6], out_zp[31:16] (must be 0; symmetric).

## 3. Host protocol
1. `WLOAD` (once at init): write weights/biases into WBUF via WBUF_ADDR + WIN_DATA/WIN_BE.
2. Per frame: write input window into FBUF, set LAYER_CFG/QUANT_*, set CTRL.start.
3. Poll STATUS.busy / wait IRQ; read logits from FBUF (FC: word 0 bytes 0..1; D2 §5.2).
4. Window writes while `busy` -> SLVERR (no corruption).

## 4. Optional 32->64 packing bridge
If the SoC bus is 32-bit and SRAMs 64-bit, `axi_lite_slave` packs two 32-bit beats into one
64-bit word (doubles host load time; PIO still well within frame budget, D2 §12.3).
