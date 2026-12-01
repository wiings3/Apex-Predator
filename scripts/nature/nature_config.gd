class_name NatureConfig
extends Resource
## Natural History Sandbox: world, climate and time settings (resources/nature/nature.tres).
## Every value here is a provisional design default, not a playtested number.

@export_group("World")
## Logical tile grid. Any size works; chunks and coarse grids derive from it.
@export var world_w: int = 256
@export var world_h: int = 256
@export var generation_version: int = 1

@export_group("Time")
## Fixed simulation ticks per real second at 1x.
@export var ticks_per_second: int = 10
@export var ticks_per_day: int = 40
@export var days_per_year: int = 60

@export_group("Terrain")
@export var mountain_share: float = 0.07     # highest share of the map that is bare rock / peaks
@export var highland_share: float = 0.18     # highest share that counts as highlands (incl. peaks)
@export var lake_min_depth: float = 0.018    # filled depression depth that holds a lake
@export var lake_min_area: int = 24          # tiles; smaller depressions stay dry
## flow accumulation (tiles x mean rainfall) that makes a channel
@export var river_threshold: float = 200.0
@export var big_river_mult: float = 5.0      # x threshold: permanent, wider river
@export var huge_river_mult: float = 16.0    # x threshold: widest, deep river

@export_group("Climate")
@export var season_amplitude: float = 0.85   # rain = mean * (1 + a * cos(season phase))
@export var rain_year_sd: float = 0.30       # year-to-year rainfall anomaly (fraction)
@export var rain_year_persist: float = 0.45  # anomaly carried into the next year
@export var weather_sd: float = 0.35         # regional day-to-day weather variation
@export var drought_threshold: float = 0.65  # 60-day regional rain below this x normal = drought
@export var lightning_per_dry_day: float = 0.35

@export_group("Hydrology")
@export var baseflow_days: float = 45.0      # groundwater memory feeding rivers in the dry season
@export var quickflow_days: float = 4.0
@export var baseflow_share: float = 0.6
@export var lake_days: float = 22.0          # lake level time constant
@export var lake_supply: float = 1.15        # inflow ratio that keeps a lake full

@export_group("Vegetation")
@export var grass_growth: float = 0.09       # per day, logistic
@export var grass_seed: float = 0.004        # per day regrowth floor from seed bank
@export var grass_wilt: float = 0.05         # per day loss above carrying capacity
@export var tree_growth: float = 0.006       # per day toward the moisture target
@export var tree_dieback: float = 0.02       # per day when soil stays below wilting
@export var veg_slice_days: float = 4.0      # every tile's vegetation updates once per this many days

@export_group("Animals")
## upper bound on simultaneous living animals (performance guard). Reaching it is
## reported as an event; births are not silently dropped (see NatureSim.max_animals_note).
@export var max_animals: int = 4000
@export var think_interval: int = 5          # ticks between decisions per animal (staggered)
@export var start_density: float = 1.0       # multiplier on species founder counts

@export_group("Genetics")
## "v1": nine functional diploid loci (size, speed, drought, fertility, longevity,
## aggression, awareness, camouflage, metabolism). "neutral": alleles are inherited
## and mutate exactly the same way but are not expressed (every multiplier 1.0), the
## comparison configuration for measuring selection. See docs/NATURE_GENETICS.md.
@export_enum("v1", "neutral") var genetics_version: String = "v1"
@export var gene_founder_sd: float = 0.06       # founder / immigrant allele SD around 1.0
@export var gene_mutation_p: float = 0.05       # per inherited allele
@export var gene_mutation_sd: float = 0.04
@export var gene_min: float = 0.6
@export var gene_max: float = 1.5
@export var color_allele_freq: float = 0.02     # founder frequency of each recessive colour allele
@export var color_mutation_p: float = 0.0001    # per transmission (toggles the allele)

@export_group("Boundary")
## How the map edge exchanges animals with the wider land (fixed at world creation).
## "closed" (proposed product default): no animals enter or leave; extinction is final.
## "open": finite external reservoirs per species and edge (NatureBoundary).
## "legacy_baseline": DEVELOPER COMPARISON ONLY - the old "scarce species get immigrants"
## rescue rule (below 20% of founders, 6% daily chance). Not a production mode.
@export_enum("closed", "open", "legacy_baseline") var boundary_mode: String = "closed"
@export var open_entry_p: float = 0.02         # daily entry chance x habitat quality x source pressure
@export var open_recruit_rate: float = 0.10    # per season, x N x (1 - N/K) x edge climate
@export var open_mortality_rate: float = 0.03  # per season, x N
@export var open_capacity_mult: float = 2.0    # reservoir K = this x initial count
@export var open_seed_frac: float = 0.5        # reservoir seed = founders x this, split over eligible edges
