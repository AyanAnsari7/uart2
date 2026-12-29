# uart2 run log

## Design
- Top: uart | PDK: sky130A | Clock: 10 ns
- Signoff: setup, hold, slew, cap, fanout, DRC, LVS, antenna all clean
- Numbers per run: see RESULTS.md (../tools/runtable.py)

## Run details (newest last; copy a block for each new run)

### sky130A_base
- **Change:** none
- **Result:** setup -0.387 ns (fails); slew 207; fanout 2

### sky130A_fix1
- **Change:** banned sky130_fd_sc_hd__clkdlybuf4s*
- **Result:** setup +0.549 ns; slew 207 -> 356; fanout 2

### sky130A_fix2
- **Change:** added RSZ_CORNERS
- **Result:** no effect; the list appears to match the default corners

### sky130A_fix3 (2026-12-29)
- **Problem:** 356 slew violations, from buf_1 cells driving up to 10 loads
- **Root cause:** buf_1 is too weak for that load in the slow corner
- **Change:** also banned sky130_fd_sc_hd__buf_1 (clkdlybuf4s* stays banned)
- **Prediction:**
- **Result:** slew 356 -> 154; setup +0.549 -> -0.575 ns (fails); hold +0.105; fanout 2; area 15781 -> 16189 um2
- **Lesson:**
- **Next:** find the worst setup path in pathview and see which cells add the delay
- **Commit:**

### sky130A_fix4 (2026-12-29)
- **Problem:** fix3 failed setup (-0.575 ns), with 154 slew and 2 fanout violations
- **Root cause:** delay cells (dlygate) used as buffers
- **Change:** also banned sky130_fd_sc_hd__dlygate* and dlymetal*
- **Prediction:** setup | hold ___ | slew ___ | area ___
- **Result:** setup +0.702 | hold +0.106 | slew 0 | fanout 1 | area ___
- **Lesson:** 
- **Next:** 
- **Commit:**

## Open items before tape-out
- [ ] Own SDC (rxd false path, real I/O delays)
- [ ] Gate-level simulation
- [ ] Equivalence check
- [ ] IR drop with real power source locations
- [ ] Explain 2 floating nets and 12 unannotated nets
- [ ] Record tool and PDK versions
