# Natural History research run: seed 7

- Status: **COMPLETED** (600 of 600 requested days, 10.00 simulated years, 24000 ticks)
- Boundary mode: closed; genetics: neutral; config hash e72fcdbdae8a3d77; revision bc7bff589f (project-thread-u86u32)
- Platform: Linux 24.04, Intel(R) Xeon(R) Processor @ 2.10GHz, 4 cores; engine 4.5.1-stable (official)
- Wall time 2291.4 s; generation 3434 ms; final living 4000; archive records 13073
- Invariant failures: 0
- Capacity-censored: YES: the 4000-animal technical cap blocked births; statistics after the first hit are censored

## Population at the end of each year

| species | founders | y1 | y2 | y3 | y4 | y5 | y6 | y7 | y8 | y9 | y10 |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| gazelle | 200 | 143 | 117 | 103 | 119 | 135 | 155 | 196 | 252 | 326 | 398 |
| zebra | 90 | 107 | 93 | 97 | 85 | 69 | 65 | 51 | 52 | 47 | 38 |
| wildebeest | 120 | 87 | 88 | 78 | 90 | 83 | 88 | 81 | 81 | 75 | 58 |
| buffalo | 50 | 52 | 45 | 39 | 33 | 33 | 23 | 18 | 15 | 12 | 11 |
| warthog | 50 | 65 | 55 | 74 | 81 | 113 | 160 | 193 | 290 | 368 | 385 |
| oryx | 34 | 38 | 32 | 35 | 37 | 38 | 39 | 39 | 46 | 49 | 57 |
| ibex | 34 | 56 | 83 | 93 | 122 | 149 | 204 | 260 | 339 | 458 | 540 |
| hippo | 30 | 43 | 41 | 39 | 47 | 44 | 41 | 44 | 44 | 41 | 40 |
| elephant | 24 | 24 | 34 | 35 | 31 | 32 | 32 | 30 | 28 | 22 | 21 |
| giraffe | 30 | 32 | 40 | 39 | 42 | 43 | 46 | 46 | 49 | 48 | 48 |
| baboon | 44 | 47 | 38 | 38 | 37 | 30 | 30 | 28 | 32 | 27 | 26 |
| colobus | 44 | 57 | 51 | 61 | 61 | 68 | 73 | 73 | 80 | 79 | 95 |
| ostrich | 24 | 58 | 72 | 93 | 112 | 155 | 231 | 362 | 616 | 913 | 1188 |
| lion | 18 | 27 | 21 | 20 | 15 | 19 | 16 | 18 | 23 | 23 | 12 |
| leopard | 12 | 7 | 3 | 2 | 1 | 0 | 0 | 0 | 0 | 0 | 0 |
| cheetah | 12 | 19 | 16 | 7 | 2 | 2 | 0 | 0 | 0 | 0 | 0 |
| hyena | 26 | 25 | 26 | 20 | 18 | 10 | 8 | 5 | 2 | 2 | 2 |
| wilddog | 16 | 13 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| jackal | 22 | 33 | 32 | 28 | 13 | 11 | 8 | 5 | 1 | 0 | 0 |
| croc | 32 | 46 | 26 | 30 | 26 | 30 | 22 | 12 | 12 | 13 | 12 |
| monitor | 16 | 13 | 7 | 4 | 1 | 1 | 0 | 0 | 0 | 0 | 0 |
| fish | 300 | 780 | 809 | 683 | 788 | 935 | 841 | 909 | 980 | 1046 | 689 |
| catfish | 50 | 53 | 54 | 39 | 47 | 60 | 69 | 56 | 55 | 68 | 39 |
| turtle | 30 | 39 | 31 | 32 | 33 | 31 | 29 | 27 | 27 | 24 | 21 |
| frog | 90 | 79 | 64 | 131 | 107 | 102 | 117 | 109 | 105 | 141 | 99 |
| heron | 30 | 5 | 4 | 2 | 1 | 1 | 1 | 0 | 0 | 0 | 0 |
| fisheagle | 12 | 20 | 15 | 15 | 14 | 6 | 6 | 5 | 5 | 4 | 4 |
| flamingo | 50 | 70 | 72 | 89 | 99 | 96 | 133 | 137 | 187 | 200 | 199 |
| vulture | 22 | 26 | 21 | 23 | 21 | 19 | 19 | 16 | 18 | 17 | 18 |

## Review flags (spec 3.4 investigation triggers, not pass/fail targets)

- warthog above 4x founders for 2 consecutive years (year 9: 368 vs 50 founders)
- ibex above 4x founders for 2 consecutive years (year 6: 204 vs 34 founders)
- ostrich above 4x founders for 2 consecutive years (year 5: 155 vs 24 founders)
- wilddog below 10% of founders by year 2 (0 of 16)
- catfish: no kills and no carrion eaten in year 4 despite 19 viable breeders
- Live cap reached (births blocked) - run is capacity-censored

## Last completed year by species

| species | start | end | births | deaths | arrivals | departures | births/female-yr | median age at death (d) | main causes | diet (energy share) |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---|---|
| gazelle | 326 | 398 | 109 | 37 | 0 | 0 | 0.778 | 328.0 | old 34, disease 2, starvation 1 | plants 91%, milk 9% |
| zebra | 47 | 38 | 7 | 16 | 0 | 0 | 0.447 | 373.724975585938 | thirst 12, old 3, starvation 1 | plants 95%, milk 5% |
| wildebeest | 75 | 58 | 3 | 20 | 0 | 0 | 0.1 | 334.525024414062 | starvation 10, old 7, predation 1 | plants 98%, milk 2% |
| buffalo | 12 | 11 | 1 | 2 | 0 | 0 | 0.5 | 518.0 | old 2 | plants 97%, milk 3% |
| warthog | 368 | 385 | 118 | 101 | 0 | 0 | 0.773 | 221.0 | starvation 40, old 34, thirst 19 | plants 92%, milk 9% |
| oryx | 49 | 57 | 14 | 6 | 0 | 0 | 0.824 | 493.0 | old 6 | plants 89%, milk 11% |
| ibex | 458 | 540 | 130 | 48 | 0 | 0 | 0.849 | 283.0 | thirst 20, old 19, starvation 5 | plants 89%, milk 11% |
| hippo | 41 | 40 | 2 | 3 | 0 | 0 | 0.212 | 810.021347045898 | old 3 | plants 96%, milk 4% |
| elephant | 22 | 21 | 1 | 2 | 0 | 0 | 0.19 | 788.465805053711 | starvation 2 | plants 92%, milk 8% |
| giraffe | 48 | 48 | 2 | 2 | 0 | 0 | 0.127 | 816.800201416016 | old 2 | plants 95%, milk 5% |
| baboon | 27 | 26 | 4 | 5 | 0 | 0 | 0.282 | 530.0 | old 3, starvation 1, thirst 1 | plants 65%, ostrich 13%, milk 7% |
| colobus | 79 | 95 | 20 | 4 | 0 | 0 | 0.743 | 531.0 | old 4 | plants 88%, milk 12% |
| ostrich | 913 | 1188 | 314 | 39 | 0 | 0 | 1.427 | 36.4249877929688 | thirst 13, starvation 9, predation 7 | plants 80%, milk 20% |
| lion | 23 | 12 | 2 | 13 | 0 | 0 | 0.387 | 176.450012207031 | starvation 7, thirst 5, old 1 | warthog 31%, lion 20%, ostrich 18% |
| leopard | 0 | 0 | 0 | 0 | 0 | 0 | - | - |  |  |
| cheetah | 0 | 0 | 0 | 0 | 0 | 0 | - | - |  |  |
| hyena | 2 | 2 | 0 | 0 | 0 | 0 | 0.0 | - |  | ostrich 63%, oryx 37% |
| wilddog | 0 | 0 | 0 | 0 | 0 | 0 | - | - |  |  |
| jackal | 0 | 0 | 0 | 0 | 0 | 0 | - | - |  |  |
| croc | 13 | 12 | 7 | 8 | 0 | 0 | 2.333 | 44.25 | starvation 6, predation 2 | fish 30%, milk 27%, croc 25% |
| monitor | 0 | 0 | 0 | 0 | 0 | 0 | - | - |  |  |
| fish | 1046 | 689 | 193 | 550 | 0 | 0 | 1.002 | 71.0499877929688 | starvation 374, predation 109, old 53 | aquatic 100% |
| catfish | 68 | 39 | 1 | 30 | 0 | 0 | 0.055 | 236.700012207031 | starvation 26, old 4 | aquatic 98%, fish 2% |
| turtle | 24 | 21 | 0 | 3 | 0 | 0 | 0.0 | 1247.70092773438 | old 3 | aquatic 100% |
| frog | 141 | 99 | 22 | 64 | 0 | 0 | 0.774 | 36.5999755859375 | starvation 48, old 15, disease 1 | insects 100% |
| heron | 0 | 0 | 0 | 0 | 0 | 0 | - | - |  |  |
| fisheagle | 4 | 4 | 0 | 0 | 0 | 0 | 0.0 | - |  | warthog 38%, fish 33%, croc 15% |
| flamingo | 200 | 199 | 4 | 5 | 0 | 0 | 0.047 | 899.572814941406 | old 4, disease 1 | filter 99%, milk 1% |
| vulture | 17 | 18 | 1 | 0 | 0 | 0 | 0.261 | 998.304840087891 |  | gazelle 25%, warthog 23%, milk 12% |

