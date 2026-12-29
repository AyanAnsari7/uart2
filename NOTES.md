# uart2 run log

| Run | Change | Setup WS (ns) | Slew | Fanout | Verdict |
|---|---|---|---|---|---|
| sky130A_base | none | -0.387 | 207 | 2 | fail |
| sky130A_fix1 | ban clkdlybuf4s* | +0.549 | 356 | 2 | fail |
| sky130A_fix2 | RSZ_CORNERS | +0.549 | 356 | 2 | no effect |
