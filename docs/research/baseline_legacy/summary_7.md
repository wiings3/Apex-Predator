# Natural History research run: seed 7

- Status: **COMPLETED** (600 of 600 requested days, 10.00 simulated years, 24000 ticks)
- Boundary mode: legacy_baseline (only mode in this build); genetics: legacy (3 scalar genes); config hash b348fb100f8d74c7; revision e5a0929921 (project-thread-u86u32)
- Platform: Linux 24.04, Intel(R) Xeon(R) Processor @ 2.10GHz, 4 cores; engine 4.5.1-stable (official)
- Wall time 433.5 s; generation 1451 ms; final living 3000; archive records 16276
- Invariant failures: 0
- Capacity-censored: no

## Population at the end of each year

| species | founders | y1 | y2 | y3 | y4 | y5 | y6 | y7 | y8 | y9 | y10 |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| gazelle | 200 | 172 | 160 | 185 | 236 | 228 | 234 | 258 | 301 | 345 | 405 |
| zebra | 90 | 91 | 77 | 86 | 70 | 69 | 66 | 56 | 64 | 69 | 72 |
| wildebeest | 120 | 100 | 110 | 78 | 85 | 72 | 66 | 49 | 51 | 48 | 47 |
| buffalo | 50 | 49 | 36 | 28 | 28 | 26 | 23 | 22 | 20 | 15 | 13 |
| warthog | 50 | 35 | 29 | 35 | 29 | 24 | 16 | 12 | 14 | 9 | 9 |
| oryx | 34 | 48 | 42 | 46 | 49 | 52 | 55 | 67 | 71 | 78 | 81 |
| ibex | 34 | 50 | 58 | 67 | 94 | 110 | 144 | 187 | 231 | 292 | 209 |
| hippo | 30 | 42 | 41 | 40 | 49 | 53 | 52 | 57 | 63 | 64 | 66 |
| elephant | 24 | 23 | 33 | 34 | 32 | 32 | 36 | 37 | 35 | 38 | 36 |
| giraffe | 30 | 28 | 35 | 32 | 40 | 35 | 27 | 25 | 24 | 24 | 23 |
| baboon | 44 | 33 | 26 | 29 | 25 | 25 | 21 | 22 | 20 | 20 | 17 |
| colobus | 44 | 54 | 50 | 54 | 43 | 42 | 48 | 51 | 58 | 61 | 75 |
| ostrich | 24 | 24 | 32 | 42 | 66 | 58 | 58 | 86 | 119 | 146 | 191 |
| lion | 18 | 29 | 18 | 20 | 11 | 8 | 6 | 10 | 5 | 5 | 12 |
| leopard | 12 | 9 | 5 | 4 | 6 | 2 | 3 | 3 | 4 | 4 | 5 |
| cheetah | 12 | 15 | 2 | 5 | 7 | 7 | 11 | 10 | 8 | 6 | 6 |
| hyena | 26 | 40 | 37 | 32 | 37 | 32 | 42 | 34 | 23 | 17 | 15 |
| wilddog | 16 | 8 | 12 | 5 | 4 | 22 | 0 | 6 | 4 | 8 | 0 |
| jackal | 22 | 29 | 29 | 37 | 36 | 34 | 31 | 25 | 23 | 9 | 11 |
| croc | 32 | 39 | 31 | 26 | 27 | 18 | 20 | 12 | 8 | 6 | 8 |
| monitor | 16 | 10 | 5 | 4 | 8 | 6 | 6 | 4 | 7 | 5 | 4 |
| fish | 300 | 1063 | 1240 | 1303 | 1376 | 1463 | 1492 | 1800 | 1766 | 1723 | 1438 |
| catfish | 50 | 59 | 52 | 42 | 36 | 31 | 32 | 24 | 20 | 13 | 7 |
| turtle | 30 | 11 | 7 | 5 | 5 | 11 | 10 | 8 | 11 | 3 | 9 |
| frog | 90 | 21 | 12 | 19 | 24 | 24 | 10 | 24 | 28 | 3 | 10 |
| heron | 30 | 7 | 4 | 2 | 1 | 1 | 4 | 3 | 5 | 3 | 6 |
| fisheagle | 12 | 20 | 18 | 27 | 24 | 29 | 27 | 27 | 34 | 33 | 48 |
| flamingo | 50 | 61 | 57 | 77 | 71 | 80 | 88 | 83 | 115 | 110 | 147 |
| vulture | 22 | 32 | 31 | 32 | 38 | 30 | 28 | 26 | 28 | 28 | 30 |

## Review flags (spec 3.4 investigation triggers, not pass/fail targets)

- ibex above 4x founders for 2 consecutive years (year 7: 187 vs 34 founders)
- ostrich above 4x founders for 2 consecutive years (year 9: 146 vs 24 founders)
- wilddog: no kills and no carrion eaten in year 3 despite 5 viable breeders
- fish above 4x founders for 2 consecutive years (year 3: 1303 vs 300 founders)

## Last completed year by species

| species | start | end | births | deaths | arrivals | departures | births/female-yr | median age at death (d) | main causes | diet (energy share) |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---|---|
| gazelle | 345 | 405 | 135 | 75 | 0 | 0 | 0.926 | 272.0 | predation 32, old 31, starvation 7 | plants 90%, milk 10% |
| zebra | 69 | 72 | 14 | 11 | 0 | 0 | 0.522 | 419.5 | old 6, thirst 4, disease 1 | plants 90%, milk 10% |
| wildebeest | 48 | 47 | 9 | 10 | 0 | 0 | 0.435 | 339.0 | old 5, predation 2, starvation 2 | plants 91%, milk 9% |
| buffalo | 15 | 13 | 2 | 4 | 0 | 0 | 0.3 | 641.692680358887 | old 4 | plants 96%, milk 4% |
| warthog | 9 | 9 | 4 | 4 | 0 | 0 | 1.333 | 406.75 | predation 2, old 1, disease 1 | plants 88%, milk 13% |
| oryx | 78 | 81 | 16 | 13 | 0 | 0 | 0.542 | 362.0 | starvation 6, old 5, predation 1 | plants 91%, milk 9% |
| ibex | 292 | 209 | 58 | 141 | 0 | 0 | 0.74 | 140.099975585938 | starvation 104, orphaned 14, thirst 13 | plants 93%, milk 7% |
| hippo | 64 | 66 | 8 | 6 | 0 | 0 | 0.372 | 817.459259033203 | old 6 | plants 91%, milk 9% |
| elephant | 38 | 36 | 2 | 4 | 0 | 0 | 0.218 | 1032.33642578125 | starvation 2, old 1, disease 1 | plants 88%, milk 12% |
| giraffe | 24 | 23 | 1 | 2 | 0 | 0 | 0.094 | 852.60546875 | old 2 | plants 93%, milk 7% |
| baboon | 20 | 17 | 0 | 3 | 0 | 0 | 0.0 | 448.0 | old 2, thirst 1 | plants 92%, buffalo 3%, croc 1% |
| colobus | 61 | 75 | 18 | 4 | 0 | 0 | 0.797 | 619.748573303223 | old 4 | plants 88%, milk 13% |
| ostrich | 146 | 191 | 88 | 43 | 0 | 0 | 2.764 | 31.4249877929688 | predation 23, thirst 9, starvation 8 | plants 80%, milk 20% |
| lion | 5 | 12 | 8 | 7 | 6 | 0 | 3.2 | 230.997772216797 | thirst 5, starvation 2 | ostrich 49%, milk 33%, lion 8% |
| leopard | 4 | 5 | 1 | 0 | 0 | 0 | 0.364 | - |  | ibex 88%, milk 12% |
| cheetah | 6 | 6 | 0 | 0 | 0 | 0 | 0.0 | - |  | gazelle 51%, ostrich 49% |
| hyena | 17 | 15 | 2 | 4 | 0 | 0 | 0.421 | 218.900024414062 | starvation 4 | gazelle 46%, elephant 15%, hyena 12% |
| wilddog | 8 | 0 | 0 | 14 | 6 | 0 | 0.0 | 160.212005615234 | starvation 12, thirst 2 | warthog 59%, oryx 41% |
| jackal | 9 | 11 | 3 | 1 | 0 | 0 | 1.44 | 291.0 | old 1 | plants 56%, ibex 21%, wildebeest 9% |
| croc | 6 | 8 | 3 | 3 | 2 | 0 | 0.837 | 0.1500244140625 | predation 3 | fish 63%, wildebeest 14%, croc 11% |
| monitor | 5 | 4 | 1 | 4 | 2 | 0 | 0.545 | 159.668212890625 | starvation 3, old 1 | ostrich 33%, monitor 31%, lion 20% |
| fish | 1723 | 1438 | 982 | 1267 | 0 | 0 | 3.627 | 40.0250244140625 | starvation 699, predation 470, old 86 | aquatic 100% |
| catfish | 13 | 7 | 0 | 6 | 0 | 0 | 0.0 | 419.0 | old 5, stranded 1 | aquatic 91%, fish 10% |
| turtle | 3 | 9 | 3 | 3 | 6 | 0 | 1.714 | 472.64794921875 | starvation 2, old 1 | aquatic 100% |
| frog | 3 | 10 | 5 | 4 | 6 | 0 | 8.571 | 79.5157470703125 | predation 4 | insects 100% |
| heron | 3 | 6 | 4 | 5 | 4 | 0 | 4.364 | 158.556213378906 | starvation 5 | fish 61%, milk 29%, croc 8% |
| fisheagle | 33 | 48 | 15 | 0 | 0 | 0 | 0.874 | - |  | fish 43%, milk 16%, oryx 10% |
| flamingo | 110 | 147 | 41 | 4 | 0 | 0 | 0.925 | 963.407806396484 | old 4 | filter 91%, milk 9% |
| vulture | 28 | 30 | 4 | 2 | 0 | 0 | 0.667 | 934.257385253906 | starvation 1, old 1 | gazelle 22%, oryx 12%, milk 9% |

