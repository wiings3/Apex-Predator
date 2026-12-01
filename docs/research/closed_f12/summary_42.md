# Natural History research run: seed 42

- Status: **COMPLETED** (600 of 600 requested days, 10.00 simulated years, 24000 ticks)
- Boundary mode: closed; genetics: legacy (3 scalar genes); config hash d8e4b82f32f41edd; revision 138ab168c8 (project-thread-u86u32)
- Platform: Linux 24.04, Intel(R) Xeon(R) Processor @ 2.10GHz, 4 cores; engine 4.5.1-stable (official)
- Wall time 1032.4 s; generation 2890 ms; final living 4003; archive records 17688
- Invariant failures: 0
- Capacity-censored: YES: the 4000-animal technical cap blocked births; statistics after the first hit are censored

## Population at the end of each year

| species | founders | y1 | y2 | y3 | y4 | y5 | y6 | y7 | y8 | y9 | y10 |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| gazelle | 200 | 157 | 139 | 138 | 122 | 124 | 128 | 136 | 162 | 198 | 224 |
| zebra | 90 | 101 | 89 | 82 | 76 | 77 | 75 | 66 | 67 | 71 | 69 |
| wildebeest | 120 | 89 | 98 | 78 | 82 | 67 | 70 | 66 | 73 | 65 | 65 |
| buffalo | 50 | 60 | 51 | 55 | 42 | 41 | 34 | 30 | 32 | 27 | 17 |
| warthog | 50 | 64 | 57 | 78 | 88 | 115 | 177 | 179 | 300 | 350 | 478 |
| oryx | 34 | 40 | 35 | 37 | 41 | 36 | 40 | 35 | 42 | 39 | 43 |
| ibex | 34 | 51 | 61 | 61 | 89 | 103 | 149 | 188 | 270 | 359 | 443 |
| hippo | 30 | 44 | 42 | 39 | 50 | 54 | 52 | 57 | 60 | 60 | 61 |
| elephant | 24 | 24 | 33 | 30 | 28 | 27 | 30 | 28 | 27 | 28 | 27 |
| giraffe | 30 | 33 | 41 | 39 | 49 | 47 | 45 | 50 | 53 | 50 | 48 |
| baboon | 44 | 31 | 19 | 16 | 11 | 9 | 8 | 7 | 5 | 4 | 3 |
| colobus | 44 | 52 | 42 | 54 | 58 | 63 | 69 | 67 | 84 | 83 | 100 |
| ostrich | 24 | 52 | 62 | 108 | 147 | 192 | 284 | 468 | 840 | 1151 | 1389 |
| lion | 18 | 15 | 15 | 11 | 11 | 8 | 5 | 3 | 3 | 3 | 2 |
| leopard | 12 | 13 | 9 | 6 | 7 | 4 | 4 | 2 | 1 | 1 | 1 |
| cheetah | 12 | 14 | 8 | 3 | 1 | 1 | 0 | 0 | 0 | 0 | 0 |
| hyena | 26 | 30 | 21 | 20 | 18 | 19 | 16 | 15 | 14 | 7 | 5 |
| wilddog | 16 | 14 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| jackal | 22 | 31 | 53 | 38 | 39 | 43 | 28 | 28 | 21 | 12 | 14 |
| croc | 32 | 41 | 38 | 45 | 32 | 40 | 24 | 19 | 26 | 11 | 9 |
| monitor | 16 | 10 | 5 | 2 | 2 | 0 | 0 | 0 | 0 | 0 | 0 |
| fish | 300 | 1531 | 1607 | 1731 | 1664 | 1561 | 1855 | 1534 | 1528 | 1209 | 712 |
| catfish | 50 | 54 | 45 | 45 | 49 | 62 | 79 | 99 | 124 | 119 | 117 |
| turtle | 30 | 31 | 29 | 40 | 30 | 29 | 40 | 36 | 41 | 40 | 53 |
| frog | 90 | 71 | 5 | 1 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| heron | 30 | 5 | 1 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| fisheagle | 12 | 18 | 17 | 26 | 27 | 36 | 40 | 37 | 54 | 51 | 56 |
| flamingo | 50 | 54 | 51 | 71 | 50 | 38 | 44 | 38 | 47 | 47 | 51 |
| vulture | 22 | 27 | 25 | 24 | 25 | 17 | 19 | 16 | 18 | 17 | 16 |

## Review flags (spec 3.4 investigation triggers, not pass/fail targets)

- warthog above 4x founders for 2 consecutive years (year 9: 350 vs 50 founders)
- ibex above 4x founders for 2 consecutive years (year 7: 188 vs 34 founders)
- ostrich above 4x founders for 2 consecutive years (year 4: 147 vs 24 founders)
- wilddog below 10% of founders by year 2 (0 of 16)
- fish above 4x founders for 2 consecutive years (year 2: 1607 vs 300 founders)
- catfish: no kills and no carrion eaten in year 10 despite 101 viable breeders
- frog below 10% of founders by year 2 (5 of 90)
- heron below 10% of founders by year 2 (1 of 30)
- fisheagle above 4x founders for 2 consecutive years (year 9: 51 vs 12 founders)
- Live cap reached (births blocked) - run is capacity-censored

## Last completed year by species

| species | start | end | births | deaths | arrivals | departures | births/female-yr | median age at death (d) | main causes | diet (energy share) |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---|---|
| gazelle | 198 | 224 | 59 | 33 | 0 | 0 | 0.738 | 252.0 | old 17, predation 13, disease 2 | plants 92%, milk 8% |
| zebra | 71 | 69 | 7 | 9 | 0 | 0 | 0.22 | 32.2999877929688 | thirst 4, old 3, predation 1 | plants 95%, milk 5% |
| wildebeest | 65 | 65 | 8 | 8 | 0 | 0 | 0.294 | 491.0 | old 8 | plants 95%, milk 5% |
| buffalo | 27 | 17 | 3 | 13 | 0 | 0 | 0.414 | 371.375 | starvation 9, old 4 | plants 94%, milk 7% |
| warthog | 350 | 478 | 158 | 30 | 0 | 0 | 1.08 | 325.0 | old 24, disease 4, starvation 1 | plants 89%, milk 11% |
| oryx | 39 | 43 | 12 | 8 | 0 | 0 | 0.852 | 341.0 | old 5, predation 2, disease 1 | plants 90%, milk 10% |
| ibex | 359 | 443 | 104 | 20 | 0 | 0 | 0.833 | 424.0 | old 16, disease 4 | plants 88%, milk 12% |
| hippo | 60 | 61 | 5 | 4 | 0 | 0 | 0.226 | 822.818008422852 | old 4 | plants 93%, milk 7% |
| elephant | 28 | 27 | 2 | 3 | 0 | 0 | 0.25 | 1053.13525390625 | old 3 | plants 90%, milk 10% |
| giraffe | 50 | 48 | 3 | 5 | 0 | 0 | 0.175 | 642.47244644165 | old 5 | plants 98%, milk 2% |
| baboon | 4 | 3 | 0 | 1 | 0 | 0 | 0.0 | 272.0 | disease 1 | plants 72%, zebra 15%, baboon 8% |
| colobus | 83 | 100 | 21 | 4 | 0 | 0 | 0.8 | 546.0 | old 4 | plants 89%, milk 11% |
| ostrich | 1151 | 1389 | 268 | 30 | 0 | 0 | 0.819 | 31.5999755859375 | starvation 8, thirst 8, predation 5 | plants 88%, milk 12% |
| lion | 3 | 2 | 0 | 1 | 0 | 0 | 0.0 | 572.925809860229 | old 1 | gazelle 51%, ibex 31%, hyena 18% |
| leopard | 1 | 1 | 0 | 0 | 0 | 0 | 0.0 | - |  | ostrich 57%, zebra 43% |
| cheetah | 0 | 0 | 0 | 0 | 0 | 0 | - | - |  |  |
| hyena | 7 | 5 | 0 | 2 | 0 | 0 | 0.0 | 440.25 | starvation 2 | ibex 28%, ostrich 24%, oryx 23% |
| wilddog | 0 | 0 | 0 | 0 | 0 | 0 | - | - |  |  |
| jackal | 12 | 14 | 6 | 4 | 0 | 0 | 1.6 | 68.6749877929688 | starvation 4 | plants 55%, gazelle 16%, milk 13% |
| croc | 11 | 9 | 0 | 2 | 0 | 0 | 0.0 | 1134.8125 | starvation 1, old 1 | fish 52%, buffalo 11%, catfish 8% |
| monitor | 0 | 0 | 0 | 0 | 0 | 0 | - | - |  |  |
| fish | 1209 | 712 | 334 | 831 | 0 | 0 | 1.268 | 51.625 | predation 523, starvation 203, old 87 | aquatic 100% |
| catfish | 119 | 117 | 14 | 16 | 0 | 0 | 0.285 | 266.0 | old 8, starvation 4, predation 2 | aquatic 100% |
| turtle | 40 | 53 | 14 | 1 | 0 | 0 | 1.031 | 1264.12652587891 | old 1 | aquatic 100% |
| frog | 0 | 0 | 0 | 0 | 0 | 0 | - | - |  |  |
| heron | 0 | 0 | 0 | 0 | 0 | 0 | - | - |  |  |
| fisheagle | 51 | 56 | 12 | 7 | 0 | 0 | 0.613 | 568.625 | starvation 5, old 2 | fish 59%, ostrich 16%, zebra 8% |
| flamingo | 47 | 51 | 5 | 1 | 0 | 0 | 0.222 | 995.265563964844 | old 1 | filter 95%, milk 5% |
| vulture | 17 | 16 | 2 | 3 | 0 | 0 | 0.364 | 814.486968994141 | old 2, starvation 1 | ostrich 23%, gazelle 18%, warthog 10% |

