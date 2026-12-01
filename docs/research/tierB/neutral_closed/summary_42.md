# Natural History research run: seed 42

- Status: **COMPLETED** (600 of 600 requested days, 10.00 simulated years, 24000 ticks)
- Boundary mode: closed; genetics: neutral; config hash e72fcdbdae8a3d77; revision bc7bff589f (project-thread-u86u32)
- Platform: Linux 24.04, Intel(R) Xeon(R) Processor @ 2.10GHz, 4 cores; engine 4.5.1-stable (official)
- Wall time 2367.7 s; generation 2676 ms; final living 4003; archive records 15828
- Invariant failures: 0
- Capacity-censored: YES: the 4000-animal technical cap blocked births; statistics after the first hit are censored

## Population at the end of each year

| species | founders | y1 | y2 | y3 | y4 | y5 | y6 | y7 | y8 | y9 | y10 |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| gazelle | 200 | 168 | 136 | 145 | 143 | 168 | 212 | 283 | 370 | 462 | 596 |
| zebra | 90 | 108 | 87 | 75 | 62 | 57 | 61 | 64 | 60 | 57 | 55 |
| wildebeest | 120 | 82 | 71 | 46 | 30 | 29 | 30 | 29 | 28 | 24 | 18 |
| buffalo | 50 | 61 | 57 | 54 | 39 | 44 | 34 | 34 | 35 | 32 | 29 |
| warthog | 50 | 69 | 48 | 72 | 70 | 104 | 106 | 122 | 137 | 167 | 204 |
| oryx | 34 | 39 | 25 | 28 | 27 | 23 | 20 | 16 | 18 | 21 | 22 |
| ibex | 34 | 42 | 58 | 70 | 111 | 138 | 206 | 262 | 363 | 514 | 614 |
| hippo | 30 | 38 | 34 | 33 | 40 | 39 | 39 | 42 | 44 | 44 | 44 |
| elephant | 24 | 24 | 33 | 31 | 29 | 28 | 34 | 35 | 35 | 35 | 35 |
| giraffe | 30 | 31 | 39 | 38 | 47 | 39 | 39 | 37 | 38 | 36 | 38 |
| baboon | 44 | 35 | 26 | 28 | 23 | 17 | 18 | 16 | 20 | 18 | 19 |
| colobus | 44 | 46 | 44 | 47 | 44 | 46 | 49 | 53 | 63 | 60 | 76 |
| ostrich | 24 | 45 | 59 | 47 | 59 | 94 | 157 | 278 | 443 | 654 | 878 |
| lion | 18 | 36 | 34 | 24 | 19 | 16 | 9 | 3 | 2 | 2 | 1 |
| leopard | 12 | 9 | 6 | 4 | 3 | 1 | 0 | 0 | 0 | 0 | 0 |
| cheetah | 12 | 19 | 15 | 5 | 1 | 1 | 0 | 0 | 0 | 0 | 0 |
| hyena | 26 | 34 | 48 | 54 | 29 | 29 | 24 | 24 | 21 | 23 | 27 |
| wilddog | 16 | 16 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| jackal | 22 | 23 | 22 | 14 | 16 | 10 | 6 | 3 | 2 | 1 | 0 |
| croc | 32 | 48 | 25 | 40 | 21 | 22 | 20 | 12 | 10 | 7 | 5 |
| monitor | 16 | 11 | 10 | 6 | 2 | 0 | 0 | 0 | 0 | 0 | 0 |
| fish | 300 | 1553 | 1518 | 1887 | 1454 | 1359 | 1230 | 1136 | 901 | 1101 | 1036 |
| catfish | 50 | 52 | 41 | 31 | 24 | 21 | 16 | 13 | 13 | 15 | 16 |
| turtle | 30 | 37 | 42 | 45 | 53 | 65 | 62 | 80 | 84 | 94 | 114 |
| frog | 90 | 36 | 30 | 20 | 13 | 13 | 8 | 0 | 0 | 0 | 0 |
| heron | 30 | 6 | 3 | 1 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| fisheagle | 12 | 20 | 20 | 32 | 32 | 31 | 23 | 19 | 3 | 1 | 1 |
| flamingo | 50 | 66 | 69 | 93 | 88 | 102 | 112 | 107 | 134 | 130 | 151 |
| vulture | 22 | 32 | 26 | 26 | 30 | 27 | 26 | 26 | 21 | 24 | 24 |

## Review flags (spec 3.4 investigation triggers, not pass/fail targets)

- ibex above 4x founders for 2 consecutive years (year 6: 206 vs 34 founders)
- ostrich above 4x founders for 2 consecutive years (year 7: 278 vs 24 founders)
- wilddog below 10% of founders by year 2 (0 of 16)
- fish above 4x founders for 2 consecutive years (year 2: 1518 vs 300 founders)
- Live cap reached (births blocked) - run is capacity-censored

## Last completed year by species

| species | start | end | births | deaths | arrivals | departures | births/female-yr | median age at death (d) | main causes | diet (energy share) |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---|---|
| gazelle | 462 | 596 | 183 | 49 | 0 | 0 | 0.913 | 334.0 | old 44, starvation 3, disease 2 | plants 90%, milk 10% |
| zebra | 57 | 55 | 5 | 7 | 0 | 0 | 0.283 | 498.0 | old 6, starvation 1 | plants 93%, milk 7% |
| wildebeest | 24 | 18 | 3 | 9 | 0 | 0 | 0.232 | 273.474975585938 | starvation 8, disease 1 | plants 92%, milk 8% |
| buffalo | 32 | 29 | 2 | 5 | 0 | 0 | 0.122 | 384.650024414062 | starvation 2, old 2, thirst 1 | plants 93%, milk 7% |
| warthog | 167 | 204 | 63 | 26 | 0 | 0 | 0.958 | 315.0 | old 16, thirst 5, starvation 2 | plants 90%, milk 10% |
| oryx | 21 | 22 | 4 | 3 | 0 | 0 | 0.593 | 444.0 | old 2, predation 1 | plants 92%, milk 8% |
| ibex | 514 | 614 | 155 | 55 | 0 | 0 | 0.843 | 230.099975585938 | starvation 24, old 18, thirst 7 | plants 89%, milk 11% |
| hippo | 44 | 44 | 3 | 3 | 0 | 0 | 0.197 | 954.348937988281 | old 3 | plants 93%, milk 7% |
| elephant | 35 | 35 | 4 | 4 | 0 | 0 | 0.358 | 1259.5869140625 | old 4 | plants 87%, milk 13% |
| giraffe | 36 | 38 | 3 | 1 | 0 | 0 | 0.3 | 689.070587158203 | old 1 | plants 93%, milk 7% |
| baboon | 18 | 19 | 4 | 3 | 0 | 0 | 0.585 | 26.2750244140625 | thirst 2, old 1 | plants 55%, ostrich 23%, milk 15% |
| colobus | 60 | 76 | 18 | 2 | 0 | 0 | 0.828 | 548.0 | old 2 | plants 87%, milk 13% |
| ostrich | 654 | 878 | 298 | 74 | 0 | 0 | 2.122 | 34.0250244140625 | starvation 44, predation 19, thirst 7 | plants 76%, milk 25% |
| lion | 2 | 1 | 0 | 1 | 0 | 0 | 0.0 | 562.0 | old 1 | ostrich 65%, oryx 25%, warthog 8% |
| leopard | 0 | 0 | 0 | 0 | 0 | 0 | - | - |  |  |
| cheetah | 0 | 0 | 0 | 0 | 0 | 0 | - | - |  |  |
| hyena | 23 | 27 | 9 | 5 | 0 | 0 | 1.588 | 271.275024414062 | starvation 4, old 1 | ostrich 61%, milk 15%, buffalo 8% |
| wilddog | 0 | 0 | 0 | 0 | 0 | 0 | - | - |  |  |
| jackal | 1 | 0 | 0 | 1 | 0 | 0 | - | 371.0 | old 1 | plants 68%, zebra 32% |
| croc | 7 | 5 | 0 | 2 | 0 | 0 | 0.0 | 1157.34558105469 | starvation 1, old 1 | fish 74%, turtle 8%, elephant 6% |
| monitor | 0 | 0 | 0 | 0 | 0 | 0 | - | - |  |  |
| fish | 1101 | 1036 | 563 | 628 | 0 | 0 | 2.82 | 63.2249755859375 | starvation 430, predation 126, old 61 | aquatic 100% |
| catfish | 15 | 16 | 2 | 1 | 0 | 0 | 0.533 | 333.0 | old 1 | aquatic 89%, fish 12% |
| turtle | 94 | 114 | 27 | 7 | 0 | 0 | 1.055 | 45.2750244140625 | predation 4, old 3 | aquatic 100% |
| frog | 0 | 0 | 0 | 0 | 0 | 0 | - | - |  |  |
| heron | 0 | 0 | 0 | 0 | 0 | 0 | - | - |  |  |
| fisheagle | 1 | 1 | 0 | 0 | 0 | 0 | 0.0 | - |  | fish 57%, warthog 20%, ostrich 13% |
| flamingo | 130 | 151 | 24 | 3 | 0 | 0 | 0.539 | 872.716857910156 | old 3 | filter 92%, milk 8% |
| vulture | 24 | 24 | 3 | 3 | 0 | 0 | 0.321 | 283.424987792969 | starvation 2, old 1 | ibex 22%, warthog 20%, milk 13% |

