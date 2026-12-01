# Natural History research run: seed 137

- Status: **COMPLETED** (600 of 600 requested days, 10.00 simulated years, 24000 ticks)
- Boundary mode: legacy_baseline (only mode in this build); genetics: legacy (3 scalar genes); config hash b348fb100f8d74c7; revision e5a0929921 (project-thread-u86u32)
- Platform: Linux 24.04, Intel(R) Xeon(R) Processor @ 2.10GHz, 4 cores; engine 4.5.1-stable (official)
- Wall time 423.8 s; generation 1567 ms; final living 3551; archive records 16781
- Invariant failures: 0
- Capacity-censored: no

## Population at the end of each year

| species | founders | y1 | y2 | y3 | y4 | y5 | y6 | y7 | y8 | y9 | y10 |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| gazelle | 200 | 159 | 116 | 114 | 117 | 120 | 138 | 152 | 181 | 229 | 283 |
| zebra | 90 | 119 | 96 | 101 | 108 | 109 | 117 | 115 | 128 | 111 | 119 |
| wildebeest | 120 | 70 | 73 | 62 | 76 | 61 | 72 | 63 | 66 | 60 | 62 |
| buffalo | 50 | 56 | 34 | 43 | 34 | 35 | 28 | 29 | 29 | 31 | 29 |
| warthog | 50 | 76 | 68 | 84 | 76 | 86 | 91 | 126 | 150 | 184 | 261 |
| oryx | 34 | 45 | 38 | 45 | 41 | 48 | 25 | 27 | 30 | 30 | 34 |
| ibex | 34 | 44 | 53 | 59 | 79 | 85 | 122 | 149 | 201 | 270 | 350 |
| hippo | 30 | 38 | 40 | 41 | 48 | 50 | 53 | 53 | 60 | 63 | 68 |
| elephant | 24 | 20 | 19 | 18 | 17 | 13 | 15 | 14 | 12 | 10 | 8 |
| giraffe | 30 | 30 | 37 | 37 | 41 | 41 | 39 | 33 | 34 | 32 | 30 |
| baboon | 44 | 26 | 22 | 19 | 17 | 15 | 15 | 13 | 16 | 12 | 10 |
| colobus | 44 | 63 | 53 | 66 | 64 | 70 | 82 | 81 | 102 | 100 | 120 |
| ostrich | 24 | 42 | 60 | 78 | 92 | 108 | 148 | 234 | 290 | 520 | 746 |
| lion | 18 | 35 | 35 | 27 | 20 | 16 | 16 | 17 | 7 | 5 | 8 |
| leopard | 12 | 7 | 5 | 2 | 3 | 3 | 3 | 1 | 4 | 4 | 5 |
| cheetah | 12 | 9 | 10 | 2 | 1 | 5 | 2 | 1 | 4 | 1 | 3 |
| hyena | 26 | 31 | 35 | 16 | 8 | 6 | 9 | 8 | 8 | 15 | 12 |
| wilddog | 16 | 6 | 1 | 5 | 2 | 14 | 0 | 7 | 1 | 10 | 7 |
| jackal | 22 | 27 | 25 | 27 | 14 | 12 | 11 | 11 | 21 | 12 | 5 |
| croc | 32 | 33 | 37 | 29 | 32 | 28 | 23 | 20 | 15 | 12 | 12 |
| monitor | 16 | 9 | 5 | 5 | 2 | 2 | 5 | 4 | 9 | 8 | 7 |
| fish | 300 | 1506 | 1579 | 1719 | 1750 | 1604 | 1322 | 1381 | 1032 | 1214 | 1264 |
| catfish | 50 | 48 | 44 | 22 | 10 | 6 | 10 | 6 | 7 | 12 | 17 |
| turtle | 30 | 15 | 9 | 7 | 6 | 5 | 8 | 13 | 4 | 7 | 5 |
| frog | 90 | 40 | 40 | 78 | 50 | 23 | 29 | 21 | 46 | 52 | 39 |
| heron | 30 | 6 | 4 | 10 | 7 | 1 | 5 | 7 | 0 | 2 | 2 |
| fisheagle | 12 | 17 | 17 | 23 | 29 | 35 | 35 | 19 | 13 | 13 | 13 |
| flamingo | 50 | 45 | 32 | 34 | 28 | 31 | 21 | 17 | 21 | 20 | 25 |
| vulture | 22 | 23 | 21 | 19 | 18 | 15 | 15 | 13 | 10 | 8 | 7 |

## Review flags (spec 3.4 investigation triggers, not pass/fail targets)

- ibex above 4x founders for 2 consecutive years (year 8: 201 vs 34 founders)
- ostrich above 4x founders for 2 consecutive years (year 6: 148 vs 24 founders)
- wilddog below 10% of founders by year 2 (1 of 16)
- fish above 4x founders for 2 consecutive years (year 2: 1579 vs 300 founders)
- catfish: no kills and no carrion eaten in year 9 despite 7 viable breeders

## Last completed year by species

| species | start | end | births | deaths | arrivals | departures | births/female-yr | median age at death (d) | main causes | diet (energy share) |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---|---|
| gazelle | 229 | 283 | 87 | 33 | 0 | 0 | 0.935 | 323.0 | old 26, disease 4, predation 3 | plants 90%, milk 10% |
| zebra | 111 | 119 | 26 | 18 | 0 | 0 | 0.588 | 264.025024414062 | thirst 9, old 6, predation 2 | plants 92%, milk 9% |
| wildebeest | 60 | 62 | 17 | 15 | 0 | 0 | 0.611 | 39.375 | predation 7, old 7, thirst 1 | plants 90%, milk 10% |
| buffalo | 31 | 29 | 2 | 4 | 0 | 0 | 0.178 | 511.0 | starvation 2, old 2 | plants 91%, milk 10% |
| warthog | 184 | 261 | 92 | 15 | 0 | 0 | 1.225 | 354.0 | old 12, thirst 3 | plants 88%, milk 12% |
| oryx | 30 | 34 | 8 | 4 | 0 | 0 | 0.676 | 480.0 | old 4 | plants 90%, milk 10% |
| ibex | 270 | 350 | 94 | 14 | 0 | 0 | 0.98 | 435.0 | old 10, thirst 2, disease 2 | plants 88%, milk 12% |
| hippo | 63 | 68 | 7 | 2 | 0 | 0 | 0.318 | 971.228637695312 | old 2 | plants 90%, milk 10% |
| elephant | 10 | 8 | 0 | 2 | 0 | 0 | 0.0 | 1200.83544921875 | predation 2 | plants 100% |
| giraffe | 32 | 30 | 2 | 4 | 0 | 0 | 0.212 | 368.0 | old 2, predation 1, disease 1 | plants 94%, milk 6% |
| baboon | 12 | 10 | 1 | 3 | 0 | 0 | 0.571 | 644.33642578125 | old 3 | plants 86%, baboon 8%, milk 5% |
| colobus | 100 | 120 | 27 | 7 | 0 | 0 | 0.857 | 608.550556182861 | old 7 | plants 88%, milk 12% |
| ostrich | 520 | 746 | 277 | 51 | 0 | 0 | 2.274 | 27.9249877929688 | thirst 21, starvation 20, disease 5 | plants 76%, milk 24% |
| lion | 5 | 8 | 2 | 3 | 4 | 0 | 0.615 | 311.674987792969 | starvation 2, thirst 1 | elephant 46%, ostrich 23%, milk 11% |
| leopard | 4 | 5 | 2 | 1 | 0 | 0 | 2.0 | 120.349975585938 | starvation 1 | milk 27%, oryx 21%, ostrich 21% |
| cheetah | 1 | 3 | 0 | 2 | 4 | 0 | 0.0 | 210.833679199219 | starvation 2 | wildebeest 100% |
| hyena | 15 | 12 | 2 | 5 | 0 | 0 | 0.667 | 62.9000244140625 | starvation 3, thirst 2 | zebra 57%, milk 19%, hyena 13% |
| wilddog | 10 | 7 | 0 | 15 | 12 | 0 | 0.0 | 151.884216308594 | starvation 10, orphaned 5 | gazelle 58%, wildebeest 42% |
| jackal | 12 | 5 | 3 | 10 | 0 | 0 | 4.0 | 93.3250122070312 | starvation 7, orphaned 2, predation 1 | jackal 40%, plants 39%, elephant 17% |
| croc | 12 | 12 | 4 | 4 | 0 | 0 | 0.941 | 1072.22903442383 | predation 2, old 2 | fish 44%, croc 13%, milk 12% |
| monitor | 8 | 7 | 3 | 4 | 0 | 0 | 1.0 | 132.974975585938 | starvation 4 | zebra 38%, monitor 37%, wilddog 18% |
| fish | 1214 | 1264 | 804 | 754 | 0 | 0 | 3.798 | 40.875 | starvation 442, predation 240, old 58 | aquatic 100% |
| catfish | 12 | 17 | 5 | 0 | 0 | 0 | 1.0 | - |  | aquatic 100% |
| turtle | 7 | 5 | 0 | 4 | 2 | 0 | 0.0 | 299.931671142578 | predation 2, starvation 2 | aquatic 100% |
| frog | 52 | 39 | 5 | 18 | 0 | 0 | 0.293 | 124.0 | old 9, starvation 8, disease 1 | insects 100% |
| heron | 2 | 2 | 0 | 8 | 8 | 0 | 0.0 | 165.088500976562 | starvation 8 |  |
| fisheagle | 13 | 13 | 0 | 0 | 0 | 0 | 0.0 | - |  | fish 45%, ostrich 27%, lion 11% |
| flamingo | 20 | 25 | 7 | 2 | 0 | 0 | 1.05 | 451.200012207031 | predation 2 | filter 84%, milk 16% |
| vulture | 8 | 7 | 0 | 1 | 0 | 0 | 0.0 | 977.782287597656 | old 1 | warthog 11%, zebra 11%, gazelle 10% |

