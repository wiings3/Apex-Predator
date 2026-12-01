# Natural History research run: seed 42

- Status: **COMPLETED** (600 of 600 requested days, 10.00 simulated years, 24000 ticks)
- Boundary mode: open; genetics: v1; config hash 6a27ae0b11acf772; revision b13a89464d (project-thread-u86u32)
- Platform: Linux 24.04, Intel(R) Xeon(R) Processor @ 2.10GHz, 4 cores; engine 4.5.1-stable (official)
- Wall time 1835.1 s; generation 5510 ms; final living 4003; archive records 18047
- Invariant failures: 0
- Capacity-censored: YES: the 4000-animal technical cap blocked births; statistics after the first hit are censored

## Population at the end of each year

| species | founders | y1 | y2 | y3 | y4 | y5 | y6 | y7 | y8 | y9 | y10 |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| gazelle | 200 | 157 | 162 | 168 | 156 | 170 | 205 | 266 | 344 | 427 | 483 |
| zebra | 90 | 118 | 89 | 97 | 91 | 101 | 102 | 100 | 105 | 100 | 81 |
| wildebeest | 120 | 93 | 89 | 70 | 52 | 48 | 47 | 45 | 48 | 46 | 44 |
| buffalo | 50 | 82 | 55 | 52 | 42 | 38 | 37 | 31 | 27 | 23 | 22 |
| warthog | 50 | 51 | 42 | 68 | 65 | 74 | 70 | 83 | 113 | 122 | 148 |
| oryx | 34 | 34 | 24 | 18 | 15 | 12 | 13 | 15 | 15 | 16 | 15 |
| ibex | 34 | 45 | 49 | 60 | 97 | 106 | 156 | 203 | 269 | 356 | 452 |
| hippo | 30 | 37 | 37 | 37 | 44 | 48 | 47 | 52 | 58 | 53 | 51 |
| elephant | 24 | 23 | 31 | 27 | 26 | 26 | 28 | 29 | 26 | 27 | 27 |
| giraffe | 30 | 30 | 41 | 44 | 51 | 51 | 48 | 43 | 40 | 40 | 37 |
| baboon | 44 | 43 | 34 | 32 | 38 | 36 | 32 | 21 | 21 | 20 | 21 |
| colobus | 44 | 50 | 49 | 55 | 78 | 76 | 98 | 100 | 126 | 115 | 135 |
| ostrich | 24 | 55 | 72 | 103 | 135 | 241 | 369 | 577 | 810 | 1114 | 1248 |
| lion | 18 | 28 | 26 | 25 | 17 | 16 | 11 | 6 | 4 | 4 | 3 |
| leopard | 12 | 9 | 9 | 6 | 5 | 4 | 2 | 2 | 1 | 0 | 0 |
| cheetah | 12 | 13 | 7 | 4 | 5 | 3 | 2 | 0 | 0 | 0 | 0 |
| hyena | 26 | 32 | 18 | 20 | 15 | 20 | 10 | 12 | 13 | 15 | 14 |
| wilddog | 16 | 22 | 6 | 2 | 2 | 1 | 1 | 0 | 0 | 0 | 0 |
| jackal | 22 | 27 | 19 | 21 | 16 | 14 | 5 | 3 | 3 | 1 | 0 |
| croc | 32 | 46 | 26 | 35 | 24 | 32 | 25 | 17 | 29 | 16 | 12 |
| monitor | 16 | 10 | 6 | 7 | 6 | 5 | 3 | 1 | 0 | 0 | 0 |
| fish | 300 | 1535 | 1598 | 1713 | 1704 | 1739 | 1769 | 1995 | 1527 | 1072 | 758 |
| catfish | 50 | 50 | 51 | 41 | 55 | 57 | 48 | 49 | 46 | 43 | 35 |
| turtle | 30 | 34 | 42 | 49 | 49 | 58 | 54 | 65 | 58 | 67 | 69 |
| frog | 90 | 58 | 56 | 82 | 97 | 58 | 89 | 69 | 70 | 62 | 89 |
| heron | 30 | 5 | 1 | 1 | 1 | 1 | 0 | 0 | 0 | 0 | 0 |
| fisheagle | 12 | 21 | 20 | 31 | 32 | 33 | 40 | 39 | 52 | 51 | 52 |
| flamingo | 50 | 66 | 66 | 91 | 89 | 103 | 118 | 122 | 163 | 176 | 177 |
| vulture | 22 | 33 | 34 | 32 | 38 | 37 | 36 | 36 | 32 | 35 | 30 |

## Review flags (spec 3.4 investigation triggers, not pass/fail targets)

- ibex above 4x founders for 2 consecutive years (year 7: 203 vs 34 founders)
- ostrich above 4x founders for 2 consecutive years (year 4: 135 vs 24 founders)
- fish above 4x founders for 2 consecutive years (year 2: 1598 vs 300 founders)
- heron below 10% of founders by year 2 (1 of 30)
- fisheagle above 4x founders for 2 consecutive years (year 9: 51 vs 12 founders)
- Live cap reached (births blocked) - run is capacity-censored

## Last completed year by species

| species | start | end | births | deaths | arrivals | departures | births/female-yr | median age at death (d) | main causes | diet (energy share) |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---|---|
| gazelle | 427 | 483 | 96 | 40 | 0 | 0 | 0.512 | 341.0 | old 37, disease 2, predation 1 | plants 94%, milk 6% |
| zebra | 100 | 81 | 14 | 15 | 0 | 18 | 0.39 | 442.964218139648 | old 12, thirst 2, disease 1 | plants 92%, milk 8% |
| wildebeest | 46 | 44 | 2 | 3 | 0 | 1 | 0.176 | 524.040107727051 | old 3 | plants 98%, milk 2% |
| buffalo | 23 | 22 | 2 | 3 | 0 | 0 | 0.216 | 537.0 | old 3 | plants 94%, milk 6% |
| warthog | 122 | 148 | 40 | 14 | 0 | 0 | 0.755 | 281.0 | old 8, predation 3, disease 2 | plants 92%, milk 9% |
| oryx | 16 | 15 | 2 | 3 | 0 | 0 | 0.296 | 390.977325439453 | old 3 | plants 94%, milk 6% |
| ibex | 356 | 452 | 109 | 13 | 0 | 0 | 0.828 | 372.0 | old 9, disease 3, thirst 1 | plants 89%, milk 11% |
| hippo | 53 | 51 | 3 | 5 | 0 | 0 | 0.187 | 956.64306640625 | old 5 | plants 96%, milk 4% |
| elephant | 27 | 27 | 1 | 1 | 0 | 0 | 0.102 | 989.945526123047 | old 1 | plants 93%, milk 7% |
| giraffe | 40 | 37 | 1 | 4 | 0 | 0 | 0.075 | 645.630661010742 | old 4 | plants 98%, milk 3% |
| baboon | 20 | 21 | 2 | 1 | 0 | 0 | 0.238 | 790.677627563477 | old 1 | plants 81%, milk 11%, ibex 3% |
| colobus | 115 | 135 | 31 | 10 | 0 | 1 | 0.785 | 515.0 | old 10 | plants 89%, milk 11% |
| ostrich | 1114 | 1248 | 175 | 45 | 4 | 0 | 0.489 | 30.2249755859375 | starvation 16, predation 11, thirst 10 | plants 92%, milk 9% |
| lion | 4 | 3 | 0 | 1 | 0 | 0 | 0.0 | 244.174987792969 | thirst 1 | ostrich 71%, zebra 13%, oryx 11% |
| leopard | 0 | 0 | 0 | 0 | 0 | 0 | - | - |  |  |
| cheetah | 0 | 0 | 0 | 0 | 0 | 0 | - | - |  |  |
| hyena | 15 | 14 | 1 | 7 | 5 | 0 | 0.164 | 187.25 | starvation 7 | zebra 31%, warthog 30%, ostrich 21% |
| wilddog | 0 | 0 | 0 | 0 | 0 | 0 | - | - |  |  |
| jackal | 1 | 0 | 0 | 1 | 0 | 0 | 0.0 | 447.0 | old 1 | warthog 100% |
| croc | 16 | 12 | 0 | 4 | 0 | 0 | 0.0 | 44.1500244140625 | starvation 3, predation 1 | fish 53%, catfish 16%, gazelle 6% |
| monitor | 0 | 0 | 0 | 0 | 0 | 0 | - | - |  |  |
| fish | 1072 | 758 | 352 | 666 | 0 | 0 | 1.136 | 91.2000122070312 | predation 500, old 131, starvation 20 | aquatic 100% |
| catfish | 43 | 35 | 6 | 14 | 0 | 0 | 0.649 | 350.0 | old 9, predation 4, disease 1 | aquatic 93%, fish 7% |
| turtle | 67 | 69 | 5 | 3 | 0 | 0 | 0.2 | 20.0999755859375 | predation 2, old 1 | aquatic 100% |
| frog | 62 | 89 | 48 | 21 | 0 | 0 | 2.095 | 174.0 | old 13, starvation 8 | insects 100% |
| heron | 0 | 0 | 0 | 0 | 0 | 0 | - | - |  |  |
| fisheagle | 51 | 52 | 4 | 3 | 0 | 0 | 0.238 | 302.950012207031 | starvation 3 | fish 46%, ostrich 35%, croc 8% |
| flamingo | 176 | 177 | 5 | 4 | 0 | 0 | 0.066 | 753.120635986328 | old 3, disease 1 | filter 98%, milk 3% |
| vulture | 35 | 30 | 2 | 7 | 0 | 0 | 0.163 | 224.325012207031 | starvation 6, old 1 | gazelle 24%, ostrich 15%, ibex 12% |

