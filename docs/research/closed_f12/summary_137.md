# Natural History research run: seed 137

- Status: **COMPLETED** (600 of 600 requested days, 10.00 simulated years, 24000 ticks)
- Boundary mode: closed; genetics: legacy (3 scalar genes); config hash d8e4b82f32f41edd; revision 138ab168c8 (project-thread-u86u32)
- Platform: Linux 24.04, Intel(R) Xeon(R) Processor @ 2.10GHz, 4 cores; engine 4.5.1-stable (official)
- Wall time 1101.8 s; generation 3371 ms; final living 4002; archive records 17723
- Invariant failures: 0
- Capacity-censored: YES: the 4000-animal technical cap blocked births; statistics after the first hit are censored

## Population at the end of each year

| species | founders | y1 | y2 | y3 | y4 | y5 | y6 | y7 | y8 | y9 | y10 |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| gazelle | 200 | 174 | 144 | 163 | 192 | 229 | 295 | 393 | 517 | 674 | 741 |
| zebra | 90 | 118 | 96 | 111 | 118 | 106 | 109 | 116 | 126 | 113 | 98 |
| wildebeest | 120 | 85 | 89 | 68 | 71 | 60 | 71 | 65 | 75 | 75 | 78 |
| buffalo | 50 | 51 | 41 | 45 | 32 | 34 | 28 | 26 | 26 | 19 | 15 |
| warthog | 50 | 79 | 58 | 63 | 65 | 84 | 94 | 110 | 145 | 173 | 209 |
| oryx | 34 | 42 | 29 | 34 | 35 | 34 | 38 | 43 | 50 | 55 | 65 |
| ibex | 34 | 47 | 61 | 76 | 95 | 105 | 160 | 207 | 278 | 382 | 450 |
| hippo | 30 | 39 | 40 | 41 | 46 | 47 | 49 | 55 | 57 | 61 | 59 |
| elephant | 24 | 22 | 25 | 20 | 20 | 15 | 15 | 14 | 16 | 16 | 14 |
| giraffe | 30 | 30 | 40 | 40 | 39 | 37 | 36 | 33 | 36 | 35 | 35 |
| baboon | 44 | 25 | 22 | 20 | 21 | 18 | 16 | 14 | 13 | 14 | 12 |
| colobus | 44 | 57 | 54 | 69 | 74 | 78 | 93 | 95 | 123 | 117 | 146 |
| ostrich | 24 | 53 | 67 | 95 | 124 | 155 | 221 | 397 | 648 | 871 | 1054 |
| lion | 18 | 39 | 35 | 20 | 18 | 19 | 7 | 2 | 0 | 0 | 0 |
| leopard | 12 | 9 | 3 | 1 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| cheetah | 12 | 5 | 3 | 2 | 1 | 1 | 1 | 0 | 0 | 0 | 0 |
| hyena | 26 | 32 | 32 | 31 | 24 | 18 | 17 | 16 | 11 | 5 | 3 |
| wilddog | 16 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| jackal | 22 | 25 | 26 | 25 | 20 | 9 | 4 | 2 | 1 | 0 | 0 |
| croc | 32 | 38 | 31 | 53 | 33 | 43 | 31 | 20 | 14 | 11 | 9 |
| monitor | 16 | 20 | 9 | 6 | 4 | 2 | 0 | 0 | 0 | 0 | 0 |
| fish | 300 | 1459 | 1426 | 1412 | 2074 | 1943 | 1736 | 1938 | 1640 | 1168 | 804 |
| catfish | 50 | 50 | 38 | 27 | 16 | 8 | 5 | 3 | 2 | 1 | 1 |
| turtle | 30 | 42 | 40 | 50 | 54 | 55 | 99 | 98 | 111 | 135 | 138 |
| frog | 90 | 73 | 16 | 2 | 1 | 0 | 0 | 0 | 0 | 0 | 0 |
| heron | 30 | 1 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| fisheagle | 12 | 15 | 14 | 21 | 20 | 26 | 30 | 30 | 42 | 42 | 45 |
| flamingo | 50 | 44 | 33 | 41 | 34 | 38 | 41 | 33 | 45 | 28 | 23 |
| vulture | 22 | 21 | 18 | 15 | 16 | 11 | 9 | 9 | 7 | 5 | 3 |

## Review flags (spec 3.4 investigation triggers, not pass/fail targets)

- ibex above 4x founders for 2 consecutive years (year 7: 207 vs 34 founders)
- ostrich above 4x founders for 2 consecutive years (year 5: 155 vs 24 founders)
- wilddog below 10% of founders by year 1 (0 of 16)
- fish above 4x founders for 2 consecutive years (year 2: 1426 vs 300 founders)
- turtle above 4x founders for 2 consecutive years (year 10: 138 vs 30 founders)
- heron below 10% of founders by year 1 (1 of 30)
- Live cap reached (births blocked) - run is capacity-censored

## Last completed year by species

| species | start | end | births | deaths | arrivals | departures | births/female-yr | median age at death (d) | main causes | diet (energy share) |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---|---|
| gazelle | 674 | 741 | 151 | 84 | 0 | 0 | 0.493 | 324.0 | old 60, starvation 13, predation 4 | plants 94%, milk 6% |
| zebra | 113 | 98 | 19 | 34 | 0 | 0 | 0.437 | 350.0 | starvation 15, old 12, thirst 7 | plants 92%, milk 8% |
| wildebeest | 75 | 78 | 8 | 5 | 0 | 0 | 0.226 | 475.0 | old 5 | plants 95%, milk 5% |
| buffalo | 19 | 15 | 0 | 4 | 0 | 0 | 0.0 | 374.974975585938 | old 2, starvation 1, thirst 1 | plants 97%, milk 4% |
| warthog | 173 | 209 | 57 | 21 | 0 | 0 | 0.629 | 297.0 | old 15, thirst 6 | plants 91%, milk 9% |
| oryx | 55 | 65 | 15 | 5 | 0 | 0 | 0.655 | 520.0 | old 5 | plants 91%, milk 9% |
| ibex | 382 | 450 | 96 | 28 | 0 | 0 | 0.659 | 318.0 | old 14, thirst 10, starvation 2 | plants 90%, milk 10% |
| hippo | 61 | 59 | 3 | 5 | 0 | 0 | 0.172 | 942.610778808594 | old 5 | plants 93%, milk 7% |
| elephant | 16 | 14 | 0 | 2 | 0 | 0 | 0.0 | 1252.93041992188 | old 2 | plants 100% |
| giraffe | 35 | 35 | 3 | 3 | 0 | 0 | 0.216 | 531.0 | old 2, disease 1 | plants 94%, milk 6% |
| baboon | 14 | 12 | 0 | 2 | 0 | 0 | 0.0 | 630.136833190918 | old 2 | plants 87%, milk 8%, baboon 4% |
| colobus | 117 | 146 | 34 | 5 | 0 | 0 | 0.808 | 531.0 | old 5 | plants 87%, milk 13% |
| ostrich | 871 | 1054 | 244 | 61 | 0 | 0 | 0.974 | 31.4249877929688 | starvation 29, thirst 25, disease 4 | plants 88%, milk 12% |
| lion | 0 | 0 | 0 | 0 | 0 | 0 | - | - |  |  |
| leopard | 0 | 0 | 0 | 0 | 0 | 0 | - | - |  |  |
| cheetah | 0 | 0 | 0 | 0 | 0 | 0 | - | - |  |  |
| hyena | 5 | 3 | 0 | 2 | 0 | 0 | 0.0 | 581.0 | old 2 | gazelle 34%, warthog 29%, zebra 24% |
| wilddog | 0 | 0 | 0 | 0 | 0 | 0 | - | - |  |  |
| jackal | 0 | 0 | 0 | 0 | 0 | 0 | - | - |  |  |
| croc | 11 | 9 | 0 | 2 | 0 | 0 | 0.0 | 1202.70886230469 | starvation 2 | fish 71%, gazelle 15%, ostrich 7% |
| monitor | 0 | 0 | 0 | 0 | 0 | 0 | - | - |  |  |
| fish | 1168 | 804 | 331 | 695 | 0 | 0 | 1.052 | 76.4500122070312 | predation 458, old 128, starvation 96 | aquatic 100% |
| catfish | 1 | 1 | 0 | 0 | 0 | 0 | 0.0 | - |  | aquatic 100% |
| turtle | 135 | 138 | 4 | 1 | 0 | 0 | 0.173 | 71.4500122070312 | predation 1 | aquatic 100% |
| frog | 0 | 0 | 0 | 0 | 0 | 0 | - | - |  |  |
| heron | 0 | 0 | 0 | 0 | 0 | 0 | - | - |  |  |
| fisheagle | 42 | 45 | 8 | 5 | 0 | 0 | 0.416 | 291.625 | starvation 5 | fish 50%, gazelle 23%, warthog 7% |
| flamingo | 28 | 23 | 3 | 8 | 0 | 0 | 0.248 | 287.150024414062 | predation 8 | filter 97%, milk 3% |
| vulture | 5 | 3 | 0 | 2 | 0 | 0 | 0.0 | 1030.13516235352 | starvation 1, old 1 | gazelle 67%, elephant 7%, croc 7% |

