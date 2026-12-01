# Natural History research run: seed 31415

- Status: **COMPLETED** (600 of 600 requested days, 10.00 simulated years, 24000 ticks)
- Boundary mode: closed; genetics: legacy (3 scalar genes); config hash d8e4b82f32f41edd; revision 138ab168c8 (project-thread-u86u32)
- Platform: Linux 24.04, Intel(R) Xeon(R) Processor @ 2.10GHz, 4 cores; engine 4.5.1-stable (official)
- Wall time 1109.0 s; generation 3042 ms; final living 4006; archive records 19786
- Invariant failures: 0
- Capacity-censored: YES: the 4000-animal technical cap blocked births; statistics after the first hit are censored

## Population at the end of each year

| species | founders | y1 | y2 | y3 | y4 | y5 | y6 | y7 | y8 | y9 | y10 |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| gazelle | 200 | 151 | 135 | 159 | 195 | 250 | 312 | 410 | 532 | 530 | 517 |
| zebra | 90 | 105 | 87 | 101 | 96 | 95 | 103 | 95 | 106 | 103 | 105 |
| wildebeest | 120 | 91 | 90 | 70 | 73 | 59 | 59 | 48 | 52 | 49 | 41 |
| buffalo | 50 | 63 | 58 | 70 | 66 | 62 | 58 | 57 | 56 | 48 | 43 |
| warthog | 50 | 63 | 60 | 75 | 78 | 93 | 116 | 105 | 122 | 124 | 149 |
| oryx | 34 | 38 | 33 | 34 | 39 | 42 | 42 | 52 | 47 | 42 | 40 |
| ibex | 34 | 53 | 72 | 86 | 124 | 151 | 221 | 285 | 393 | 511 | 607 |
| hippo | 30 | 38 | 38 | 37 | 40 | 40 | 36 | 38 | 43 | 42 | 39 |
| elephant | 24 | 24 | 33 | 31 | 28 | 26 | 34 | 34 | 32 | 30 | 32 |
| giraffe | 30 | 27 | 36 | 33 | 41 | 39 | 37 | 40 | 46 | 44 | 39 |
| baboon | 44 | 31 | 12 | 8 | 7 | 7 | 8 | 5 | 4 | 4 | 4 |
| colobus | 44 | 58 | 54 | 55 | 60 | 65 | 75 | 76 | 93 | 92 | 107 |
| ostrich | 24 | 54 | 76 | 115 | 144 | 216 | 331 | 545 | 763 | 891 | 1046 |
| lion | 18 | 30 | 22 | 16 | 11 | 16 | 16 | 10 | 12 | 9 | 9 |
| leopard | 12 | 7 | 6 | 5 | 1 | 1 | 0 | 0 | 0 | 0 | 0 |
| cheetah | 12 | 9 | 5 | 3 | 1 | 0 | 0 | 0 | 0 | 0 | 0 |
| hyena | 26 | 36 | 23 | 16 | 9 | 9 | 9 | 6 | 3 | 2 | 1 |
| wilddog | 16 | 11 | 6 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| jackal | 22 | 23 | 23 | 10 | 9 | 5 | 5 | 1 | 0 | 0 | 0 |
| croc | 32 | 42 | 33 | 40 | 29 | 27 | 19 | 16 | 12 | 15 | 6 |
| monitor | 16 | 11 | 7 | 4 | 3 | 1 | 0 | 0 | 0 | 0 | 0 |
| fish | 300 | 1976 | 2678 | 2834 | 2754 | 2609 | 2293 | 1925 | 1392 | 1183 | 949 |
| catfish | 50 | 46 | 44 | 37 | 39 | 47 | 61 | 83 | 101 | 91 | 81 |
| turtle | 30 | 31 | 38 | 41 | 44 | 47 | 63 | 72 | 76 | 75 | 74 |
| frog | 90 | 73 | 44 | 15 | 7 | 1 | 0 | 0 | 0 | 0 | 0 |
| heron | 30 | 2 | 1 | 1 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| fisheagle | 12 | 19 | 19 | 29 | 27 | 28 | 32 | 27 | 34 | 33 | 38 |
| flamingo | 50 | 51 | 49 | 50 | 49 | 43 | 50 | 45 | 60 | 59 | 58 |
| vulture | 22 | 28 | 27 | 26 | 27 | 21 | 25 | 24 | 23 | 24 | 21 |

## Review flags (spec 3.4 investigation triggers, not pass/fail targets)

- ibex above 4x founders for 2 consecutive years (year 6: 221 vs 34 founders)
- ostrich above 4x founders for 2 consecutive years (year 4: 144 vs 24 founders)
- fish above 4x founders for 2 consecutive years (year 2: 2678 vs 300 founders)
- heron below 10% of founders by year 1 (2 of 30)
- Live cap reached (births blocked) - run is capacity-censored

## Last completed year by species

| species | start | end | births | deaths | arrivals | departures | births/female-yr | median age at death (d) | main causes | diet (energy share) |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---|---|
| gazelle | 530 | 517 | 84 | 97 | 0 | 0 | 0.343 | 275.0 | old 60, thirst 12, predation 11 | plants 95%, milk 5% |
| zebra | 103 | 105 | 13 | 11 | 0 | 0 | 0.294 | 345.0 | old 6, thirst 4, starvation 1 | plants 94%, milk 6% |
| wildebeest | 49 | 41 | 2 | 10 | 0 | 0 | 0.103 | 449.0 | old 5, starvation 4, predation 1 | plants 98%, milk 2% |
| buffalo | 48 | 43 | 2 | 7 | 0 | 0 | 0.112 | 503.325012207031 | starvation 5, old 2 | plants 94%, milk 6% |
| warthog | 124 | 149 | 34 | 9 | 0 | 0 | 0.614 | 340.0 | old 9 | plants 92%, milk 8% |
| oryx | 42 | 40 | 5 | 7 | 0 | 0 | 0.355 | 449.0 | old 6, predation 1 | plants 95%, milk 6% |
| ibex | 511 | 607 | 127 | 31 | 0 | 0 | 0.633 | 355.0 | old 19, thirst 6, disease 4 | plants 90%, milk 10% |
| hippo | 42 | 39 | 2 | 5 | 0 | 0 | 0.145 | 880.99755859375 | old 5 | plants 95%, milk 5% |
| elephant | 30 | 32 | 5 | 3 | 0 | 0 | 0.414 | 1042.3166809082 | old 3 | plants 91%, milk 9% |
| giraffe | 44 | 39 | 0 | 5 | 0 | 0 | 0.0 | 739.212860107422 | old 5 | plants 98%, milk 2% |
| baboon | 4 | 4 | 0 | 0 | 0 | 0 | 0.0 | - |  | plants 97%, hippo 3% |
| colobus | 92 | 107 | 17 | 2 | 0 | 0 | 0.513 | 539.0 | old 2 | plants 93%, milk 7% |
| ostrich | 891 | 1046 | 178 | 23 | 0 | 0 | 0.497 | 30.75 | thirst 11, starvation 4, disease 4 | plants 90%, milk 10% |
| lion | 9 | 9 | 1 | 1 | 0 | 0 | 0.632 | 389.075012207031 | thirst 1 | gazelle 35%, zebra 15%, oryx 14% |
| leopard | 0 | 0 | 0 | 0 | 0 | 0 | - | - |  |  |
| cheetah | 0 | 0 | 0 | 0 | 0 | 0 | - | - |  |  |
| hyena | 2 | 1 | 0 | 1 | 0 | 0 | - | 524.0 | old 1 | ostrich 84%, buffalo 16% |
| wilddog | 0 | 0 | 0 | 0 | 0 | 0 | - | - |  |  |
| jackal | 0 | 0 | 0 | 0 | 0 | 0 | - | - |  |  |
| croc | 15 | 6 | 0 | 9 | 0 | 0 | 0.0 | 45.3499755859375 | starvation 7, old 2 | fish 58%, gazelle 24%, catfish 5% |
| monitor | 0 | 0 | 0 | 0 | 0 | 0 | - | - |  |  |
| fish | 1183 | 949 | 461 | 695 | 0 | 0 | 1.114 | 136.924987792969 | predation 385, old 293, disease 11 | aquatic 100% |
| catfish | 91 | 81 | 6 | 16 | 0 | 0 | 0.151 | 290.0 | old 15, predation 1 | aquatic 98%, fish 2% |
| turtle | 75 | 74 | 0 | 1 | 0 | 0 | 0.0 | 965.173156738281 | old 1 | aquatic 100% |
| frog | 0 | 0 | 0 | 0 | 0 | 0 | - | - |  |  |
| heron | 0 | 0 | 0 | 0 | 0 | 0 | - | - |  |  |
| fisheagle | 33 | 38 | 8 | 3 | 0 | 0 | 0.768 | 415.0 | old 3 | fish 63%, gazelle 11%, croc 7% |
| flamingo | 59 | 58 | 4 | 5 | 0 | 0 | 0.134 | 757.253784179688 | old 4, disease 1 | filter 97%, milk 3% |
| vulture | 24 | 21 | 1 | 4 | 0 | 0 | 0.231 | 975.84716796875 | old 4 | gazelle 24%, ibex 23%, zebra 9% |

