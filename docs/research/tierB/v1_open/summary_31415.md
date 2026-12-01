# Natural History research run: seed 31415

- Status: **COMPLETED** (600 of 600 requested days, 10.00 simulated years, 24000 ticks)
- Boundary mode: open; genetics: v1; config hash 6a27ae0b11acf772; revision b13a89464d (project-thread-u86u32)
- Platform: Linux 24.04, Intel(R) Xeon(R) Processor @ 2.10GHz, 4 cores; engine 4.5.1-stable (official)
- Wall time 1885.4 s; generation 5991 ms; final living 4001; archive records 18772
- Invariant failures: 0
- Capacity-censored: YES: the 4000-animal technical cap blocked births; statistics after the first hit are censored

## Population at the end of each year

| species | founders | y1 | y2 | y3 | y4 | y5 | y6 | y7 | y8 | y9 | y10 |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| gazelle | 200 | 179 | 163 | 188 | 228 | 289 | 349 | 426 | 448 | 453 | 421 |
| zebra | 90 | 100 | 81 | 92 | 86 | 78 | 97 | 75 | 65 | 62 | 56 |
| wildebeest | 120 | 101 | 114 | 119 | 128 | 114 | 116 | 94 | 90 | 86 | 64 |
| buffalo | 50 | 53 | 62 | 77 | 63 | 61 | 65 | 61 | 63 | 56 | 49 |
| warthog | 50 | 74 | 65 | 100 | 120 | 148 | 205 | 234 | 290 | 316 | 318 |
| oryx | 34 | 44 | 47 | 59 | 58 | 71 | 71 | 93 | 92 | 115 | 111 |
| ibex | 34 | 57 | 77 | 88 | 117 | 144 | 203 | 251 | 353 | 411 | 535 |
| hippo | 30 | 40 | 43 | 44 | 55 | 59 | 59 | 66 | 63 | 59 | 58 |
| elephant | 24 | 24 | 33 | 31 | 33 | 30 | 35 | 37 | 33 | 32 | 35 |
| giraffe | 30 | 35 | 46 | 42 | 48 | 48 | 49 | 51 | 57 | 50 | 48 |
| baboon | 44 | 22 | 19 | 20 | 26 | 23 | 26 | 27 | 33 | 27 | 27 |
| colobus | 44 | 75 | 84 | 105 | 116 | 127 | 138 | 140 | 163 | 161 | 182 |
| ostrich | 24 | 49 | 81 | 112 | 169 | 220 | 340 | 411 | 502 | 574 | 647 |
| lion | 18 | 24 | 22 | 18 | 18 | 20 | 19 | 20 | 22 | 31 | 26 |
| leopard | 12 | 6 | 4 | 2 | 0 | 0 | 1 | 1 | 1 | 0 | 0 |
| cheetah | 12 | 15 | 6 | 3 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| hyena | 26 | 21 | 21 | 12 | 10 | 16 | 15 | 12 | 11 | 17 | 14 |
| wilddog | 16 | 12 | 0 | 0 | 2 | 0 | 0 | 0 | 0 | 0 | 0 |
| jackal | 22 | 22 | 18 | 16 | 12 | 14 | 10 | 5 | 4 | 4 | 2 |
| croc | 32 | 45 | 32 | 42 | 27 | 33 | 23 | 19 | 22 | 15 | 18 |
| monitor | 16 | 9 | 4 | 1 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| fish | 300 | 1894 | 2332 | 2520 | 2374 | 2214 | 1824 | 1596 | 1309 | 1159 | 985 |
| catfish | 50 | 38 | 44 | 27 | 31 | 30 | 37 | 39 | 47 | 49 | 54 |
| turtle | 30 | 38 | 39 | 62 | 77 | 87 | 102 | 116 | 122 | 130 | 146 |
| frog | 90 | 60 | 70 | 63 | 73 | 41 | 49 | 60 | 37 | 19 | 23 |
| heron | 30 | 4 | 2 | 1 | 1 | 0 | 0 | 0 | 0 | 0 | 1 |
| fisheagle | 12 | 20 | 20 | 25 | 23 | 19 | 23 | 23 | 25 | 22 | 20 |
| flamingo | 50 | 63 | 58 | 77 | 71 | 79 | 102 | 99 | 110 | 107 | 109 |
| vulture | 22 | 30 | 28 | 30 | 34 | 37 | 42 | 45 | 42 | 45 | 52 |

## Review flags (spec 3.4 investigation triggers, not pass/fail targets)

- warthog above 4x founders for 2 consecutive years (year 7: 234 vs 50 founders)
- ibex above 4x founders for 2 consecutive years (year 6: 203 vs 34 founders)
- ostrich above 4x founders for 2 consecutive years (year 4: 169 vs 24 founders)
- wilddog below 10% of founders by year 2 (0 of 16)
- wilddog: no kills and no carrion eaten in year 4 despite 2 viable breeders
- fish above 4x founders for 2 consecutive years (year 2: 2332 vs 300 founders)
- turtle above 4x founders for 2 consecutive years (year 9: 130 vs 30 founders)
- heron below 10% of founders by year 2 (2 of 30)
- Live cap reached (births blocked) - run is capacity-censored

## Last completed year by species

| species | start | end | births | deaths | arrivals | departures | births/female-yr | median age at death (d) | main causes | diet (energy share) |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---|---|
| gazelle | 453 | 421 | 84 | 116 | 0 | 0 | 0.474 | 258.0 | old 62, thirst 20, predation 18 | plants 95%, milk 5% |
| zebra | 62 | 56 | 9 | 15 | 0 | 0 | 0.419 | 423.0 | starvation 5, thirst 4, old 4 | plants 94%, milk 6% |
| wildebeest | 86 | 64 | 2 | 24 | 0 | 0 | 0.066 | 351.849975585938 | starvation 10, thirst 6, old 6 | plants 99%, milk 2% |
| buffalo | 56 | 49 | 4 | 11 | 0 | 0 | 0.187 | 501.0 | old 6, starvation 3, thirst 2 | plants 95%, milk 5% |
| warthog | 316 | 318 | 58 | 56 | 0 | 0 | 0.442 | 260.0 | old 33, thirst 14, disease 4 | plants 95%, milk 5% |
| oryx | 115 | 111 | 9 | 13 | 0 | 0 | 0.243 | 438.0 | old 12, predation 1 | plants 96%, milk 4% |
| ibex | 411 | 535 | 153 | 29 | 0 | 0 | 0.918 | 443.0 | old 24, thirst 3, starvation 1 | plants 87%, milk 13% |
| hippo | 59 | 58 | 6 | 5 | 0 | 2 | 0.327 | 763.777816772461 | old 4, disease 1 | plants 95%, milk 5% |
| elephant | 32 | 35 | 5 | 2 | 0 | 0 | 0.377 | 1362.88031005859 | old 2 | plants 92%, milk 8% |
| giraffe | 50 | 48 | 1 | 3 | 0 | 0 | 0.06 | 682.472969055176 | old 3 | plants 98%, milk 2% |
| baboon | 27 | 27 | 3 | 3 | 0 | 0 | 0.293 | 344.849975585938 | thirst 2, starvation 1 | plants 86%, giraffe 6%, milk 3% |
| colobus | 161 | 182 | 33 | 12 | 0 | 0 | 0.656 | 516.0 | old 12 | plants 90%, milk 10% |
| ostrich | 574 | 647 | 136 | 63 | 0 | 0 | 0.626 | 33.2750244140625 | starvation 20, thirst 19, predation 15 | plants 90%, milk 10% |
| lion | 31 | 26 | 4 | 9 | 0 | 0 | 0.696 | 36.2999877929688 | thirst 6, starvation 2, old 1 | ostrich 31%, gazelle 27%, lion 15% |
| leopard | 0 | 0 | 0 | 0 | 0 | 0 | - | - |  |  |
| cheetah | 0 | 0 | 0 | 0 | 0 | 0 | - | - |  |  |
| hyena | 17 | 14 | 0 | 3 | 0 | 0 | 0.0 | 416.839553833008 | old 2, starvation 1 | warthog 32%, milk 17%, oryx 14% |
| wilddog | 0 | 0 | 0 | 0 | 0 | 0 | - | - |  |  |
| jackal | 4 | 2 | 0 | 2 | 0 | 0 | 0.0 | 318.0 | old 2 | plants 55%, warthog 19%, hyena 8% |
| croc | 15 | 18 | 12 | 9 | 0 | 0 | 2.4 | 41.9000244140625 | starvation 5, predation 4 | fish 36%, milk 29%, croc 25% |
| monitor | 0 | 0 | 0 | 0 | 0 | 0 | - | - |  |  |
| fish | 1159 | 985 | 489 | 663 | 0 | 0 | 1.266 | 123.25 | predation 384, old 228, starvation 45 | aquatic 100% |
| catfish | 49 | 54 | 10 | 5 | 0 | 0 | 0.368 | 282.0 | old 4, disease 1 | aquatic 94%, fish 6% |
| turtle | 130 | 146 | 26 | 10 | 0 | 0 | 0.618 | 81.2750244140625 | predation 6, old 3, disease 1 | aquatic 100% |
| frog | 19 | 23 | 7 | 3 | 0 | 0 | 1.585 | 224.0 | old 3 | insects 100% |
| heron | 0 | 1 | 0 | 0 | 1 | 0 | 0.0 | - |  |  |
| fisheagle | 22 | 20 | 0 | 2 | 0 | 0 | 0.0 | 560.0 | old 2 | fish 69%, gazelle 18%, warthog 5% |
| flamingo | 107 | 109 | 7 | 5 | 0 | 0 | 0.154 | 873.895782470703 | old 5 | filter 98%, milk 3% |
| vulture | 45 | 52 | 8 | 1 | 0 | 0 | 0.419 | 841.08935546875 | old 1 | gazelle 20%, warthog 19%, milk 11% |

