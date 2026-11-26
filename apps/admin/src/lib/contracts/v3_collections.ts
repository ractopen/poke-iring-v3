export const V3_NAMESPACE = "v3" as const;

export const V3_COLLECTIONS = {
  appConfig: "v3_app_config",
  users: "v3_users",
  sightings: "v3_sightings",
  liveSightings: "v3_live_sightings",
  stories: "v3_stories",
  dexSpecies: "v3_dex_species",
  territories: "v3_territories",
  events: "v3_events",
  questPool: "v3_quest_pool",
  achievementTracks: "v3_achievement_tracks",
  seasons: "v3_seasons",
  moderationFlags: "v3_moderation_flags",
  moderationLogs: "v3_moderation_logs",
} as const;

export const V3_SUBCOLLECTIONS = {
  vaultPhotos: "vault_photos",
  eventWallets: "event_wallets",
  notifications: "notifications",
} as const;

export const V3_STORAGE_ROOT = "v3" as const;

export const V3_STORAGE_PREFIXES = {
  sightings: "v3/sightings",
  stickers: "v3/stickers",
  stories: "v3/stories",
  vault: "v3/vault",
  users: "v3/users",
  events: "v3/events",
} as const;

export interface DexSpeciesSeed {
  id: string;
  dexNumber: number;
  name: string;
  commonName: string;
  coatPattern: string;
  rarity: "common" | "uncommon" | "rare" | "veryRare" | "mythic";
  rarityMultiplier: number;
  description: string;
  habitat: string;
}

export interface TerritorySeed {
  docId: string;
  city: string;
  province: string;
  region: string;
  barangays: string[];
}

export interface QuestSeed {
  id: string;
  title: string;
  description: string;
  category: "daily" | "weekly";
  type:
    | "scanCat"
    | "scanBreed"
    | "boopSightings"
    | "goldenHour"
    | "steps"
    | "arcadeAudit";
  targetValue: number;
  rewardPawPoints: number;
  targetBreed: string | null;
  isActive: boolean;
  weight: number;
}

export interface AchievementRewardTitle {
  id: string;
  name: string;
  description: string;
}

export interface AchievementMilestoneSeed {
  tier: "bronze" | "silver" | "gold" | "platinum";
  targetValue: number;
  rewardPawPoints: number;
  rewardTitle: AchievementRewardTitle | null;
}

export interface AchievementTrackSeed {
  id: string;
  title: string;
  description: string;
  category:
    | "movement"
    | "discovery"
    | "environment"
    | "community"
    | "collection"
    | "mastery";
  unit: string;
  milestones: AchievementMilestoneSeed[];
}

export interface RewardStoreItemSeed {
  id: string;
  name: string;
  description: string;
  category: "border" | "title" | "stickerFrame";
  price: number;
  accentHex?: string;
  assetKey?: string;
}

export interface AppConfigSeed {
  maintenanceMode: boolean;
  maintenanceMessage: string;
  minAppVersion: string;
  doublePointsGlobal: boolean;
  isBroadcastActive: boolean;
  broadcastBanner: string;
  showcaseEnabled: boolean;
  notificationsEnabled: boolean;
  capturePaused: boolean;
  capturePausedMessage: string;
}

export interface CatalogBundle {
  dexSpecies: DexSpeciesSeed[];
  territories: TerritorySeed[];
  questPool: QuestSeed[];
  achievementTracks: AchievementTrackSeed[];
  rewardStoreItems: RewardStoreItemSeed[];
  defaultAppConfig: AppConfigSeed;
}

export const DEFAULT_CATALOGS: CatalogBundle = {
  dexSpecies: [
    {
      id: "dex_001",
      dexNumber: 1,
      name: "Domestic Shorthair",
      commonName: "Classic Tabby Puspin",
      coatPattern: "Tabby",
      rarity: "common",
      rarityMultiplier: 1.1,
      description:
        "The iconic neighborhood explorer with agile reflexes and stripes suited for island sun.",
      habitat: "Residential fences, sari-sari store porches",
    },
    {
      id: "dex_002",
      dexNumber: 2,
      name: "Puspin Calico",
      commonName: "Tricolor Fortune Cat",
      coatPattern: "Calico",
      rarity: "uncommon",
      rarityMultiplier: 1.3,
      description:
        "Celebrated for vibrant tri-colored patches believed to bring good fortune to homeowners.",
      habitat: "Awnings, flowerpots, rooftop edges",
    },
    {
      id: "dex_003",
      dexNumber: 3,
      name: "Puspin Tortoiseshell",
      commonName: "Tortie Guardian",
      coatPattern: "Tortoiseshell",
      rarity: "uncommon",
      rarityMultiplier: 1.3,
      description:
        "Spirited feline with rich mottled amber, gold, and dark patches and bold personality.",
      habitat: "Garden thickets, mango tree bases",
    },
    {
      id: "dex_004",
      dexNumber: 4,
      name: "Puspin Tuxedo",
      commonName: "Dapper Night Patrol",
      coatPattern: "Tuxedo",
      rarity: "common",
      rarityMultiplier: 1.1,
      description:
        "Crisp black coat with white chest bib and white mittens, always dressed for patrol duty.",
      habitat: "Sports complexes, barangay halls",
    },
    {
      id: "dex_005",
      dexNumber: 5,
      name: "Ginger Puspin",
      commonName: "Marmalade Sunbasker",
      coatPattern: "Orange Tabby",
      rarity: "common",
      rarityMultiplier: 1.1,
      description:
        "Playful orange feline with a single shared thought and exceptional midday loafing skills.",
      habitat: "Warm tricycle seats, tin roofs",
    },
    {
      id: "dex_006",
      dexNumber: 6,
      name: "Midnight Puspin",
      commonName: "Solid Black Shadow",
      coatPattern: "Solid Black",
      rarity: "common",
      rarityMultiplier: 1.1,
      description:
        "Sleek ebony coat with gleaming green or copper eyes, master of neighborhood stealth.",
      habitat: "Quiet alleyways, vehicle shade",
    },
    {
      id: "dex_007",
      dexNumber: 7,
      name: "Cloud Puspin",
      commonName: "Solid White Ghost",
      coatPattern: "Solid White",
      rarity: "rare",
      rarityMultiplier: 1.6,
      description:
        "Striking pure white feline often gifted with heterochromia odd-eyes.",
      habitat: "Sunlit verandas, tiled doorways",
    },
    {
      id: "dex_008",
      dexNumber: 8,
      name: "Siamese",
      commonName: "Wichien Maat Point",
      coatPattern: "Colorpoint",
      rarity: "rare",
      rarityMultiplier: 1.6,
      description:
        "Elegant ancient breed characterized by vivid blue almond eyes and deep espresso color points.",
      habitat: "Gated courtyards, quiet balconies",
    },
    {
      id: "dex_009",
      dexNumber: 9,
      name: "Persian",
      commonName: "Fluff Monarch",
      coatPattern: "Longhair Solid",
      rarity: "veryRare",
      rarityMultiplier: 1.8,
      description:
        "Luxurious long coat and calm dignified demeanor, rarely venturing into rough streets.",
      habitat: "Indoor window perches, manicured lawns",
    },
    {
      id: "dex_010",
      dexNumber: 10,
      name: "British Shorthair",
      commonName: "Cheshire Round Loaf",
      coatPattern: "Solid Blue",
      rarity: "rare",
      rarityMultiplier: 1.6,
      description:
        "Dense plush blue-gray coat and chubby cheeks with distinctive calm curiosity.",
      habitat: "Cozy cafes, indoor verandas",
    },
    {
      id: "dex_011",
      dexNumber: 11,
      name: "Bengal",
      commonName: "Miniature Leopard",
      coatPattern: "Rosetted",
      rarity: "mythic",
      rarityMultiplier: 2.0,
      description:
        "Exotic wild-patterned coat with rosettes and high energy, an extraordinary neighborhood encounter.",
      habitat: "Tree branches, secured perimeters",
    },
    {
      id: "dex_012",
      dexNumber: 12,
      name: "Scottish Fold",
      commonName: "Owl-Eared Sweetheart",
      coatPattern: "Folded Tabby",
      rarity: "veryRare",
      rarityMultiplier: 1.8,
      description:
        "Charming forward-folded ears and large expressive owl eyes that capture hearts immediately.",
      habitat: "Soft cushions, open doorways",
    },
    {
      id: "dex_013",
      dexNumber: 13,
      name: "Ragdoll",
      commonName: "Sapphire Ragdoll",
      coatPattern: "Mitted Point",
      rarity: "veryRare",
      rarityMultiplier: 1.8,
      description:
        "Docile, placid cat known for going limp in gentle arms and piercing sapphire gaze.",
      habitat: "Quiet living rooms, garden gazebos",
    },
    {
      id: "dex_014",
      dexNumber: 14,
      name: "Russian Blue",
      commonName: "Emerald Gaze Blue",
      coatPattern: "Silvery Slate",
      rarity: "rare",
      rarityMultiplier: 1.6,
      description:
        "Silvery shimmer across a dense double coat accented by vivid emerald green eyes.",
      habitat: "Quiet shady lanes, high vantage walls",
    },
    {
      id: "dex_015",
      dexNumber: 15,
      name: "Maine Coon",
      commonName: "Gentle Island Giant",
      coatPattern: "Tufted Shag",
      rarity: "mythic",
      rarityMultiplier: 2.0,
      description:
        "Majestic feline with lynx ear tufts, lion ruff mane, and enormous gentle presence.",
      habitat: "Spacious gardens, sea breeze perches",
    },
    {
      id: "dex_016",
      dexNumber: 16,
      name: "Sphynx",
      commonName: "Sunstone Guardian",
      coatPattern: "Hairless Chamois",
      rarity: "mythic",
      rarityMultiplier: 2.0,
      description:
        "Warm chamois suede-like skin and big bat ears, warmth-seeking companion found in shaded spots.",
      habitat: "Heated indoor mats, shaded sun spots",
    },
  ],
  territories: [
    {
      docId: "lapu-lapu-city",
      city: "Lapu-Lapu City",
      province: "Cebu",
      region: "Central Visayas",
      barangays: [
        "Bankal",
        "Basak",
        "Buaya",
        "Canjulao",
        "Gun-ob",
        "Ibo",
        "Looc",
        "Mactan",
        "Marigondon",
        "Pajac",
        "Pajo",
        "Poblacion",
        "Pusok",
        "Subabasbas",
      ],
    },
    {
      docId: "cebu-city",
      city: "Cebu City",
      province: "Cebu",
      region: "Central Visayas",
      barangays: [
        "Apas",
        "Banilad",
        "Capitol Site",
        "Guadalupe",
        "Kamputhaw",
        "Kasambagan",
        "Labangon",
        "Lahug",
        "Mabolo",
        "Pardo",
        "Sambag I",
        "Sambag II",
        "Talamban",
      ],
    },
    {
      docId: "mandaue-city",
      city: "Mandaue City",
      province: "Cebu",
      region: "Central Visayas",
      barangays: [
        "Bakilid",
        "Banilad",
        "Cabancalan",
        "Casuntingan",
        "Centro",
        "Guizo",
        "Ibabao-Estancia",
        "Maguikay",
        "Subangdaku",
        "Tipolo",
      ],
    },
    {
      docId: "taguig-city",
      city: "Taguig City",
      province: "Metro Manila",
      region: "National Capital Region",
      barangays: [
        "Central Signal",
        "Fort Bonifacio (BGC)",
        "Pinagsama",
        "Upper Bicutan",
        "Ususan",
        "Western Bicutan",
      ],
    },
    {
      docId: "makati-city",
      city: "Makati City",
      province: "Metro Manila",
      region: "National Capital Region",
      barangays: [
        "Bangkal",
        "Bel-Air",
        "Legazpi Village",
        "Pio del Pilar",
        "Poblacion",
        "San Lorenzo",
      ],
    },
    {
      docId: "quezon-city",
      city: "Quezon City",
      province: "Metro Manila",
      region: "National Capital Region",
      barangays: [
        "Batasan Hills",
        "Commonwealth",
        "Cubao",
        "Diliman",
        "Katipunan",
        "New Manila",
        "Tandang Sora",
      ],
    },
    {
      docId: "manila-city",
      city: "Manila City",
      province: "Metro Manila",
      region: "National Capital Region",
      barangays: [
        "Binondo",
        "Ermita",
        "Intramuros",
        "Malate",
        "Paco",
        "Sampaloc",
        "Santa Cruz",
      ],
    },
    {
      docId: "pasig-city",
      city: "Pasig City",
      province: "Metro Manila",
      region: "National Capital Region",
      barangays: [
        "Caniogan",
        "Kapasigan",
        "Kapitolyo",
        "Maybunga",
        "Oranbo",
        "San Antonio",
        "Ugong",
      ],
    },
    {
      docId: "davao-city",
      city: "Davao City",
      province: "Davao del Sur",
      region: "Davao Region",
      barangays: [
        "Agdao",
        "Buhangin",
        "Matina Crossing",
        "Poblacion",
        "Talomo",
        "Toril",
      ],
    },
    {
      docId: "cagayan-de-oro-city",
      city: "Cagayan de Oro City",
      province: "Misamis Oriental",
      region: "Northern Mindanao",
      barangays: [
        "Carmen",
        "Kauswagan",
        "Lapasan",
        "Macasandig",
        "Nazareth",
        "Poblacion",
      ],
    },
    {
      docId: "iloilo-city",
      city: "Iloilo City",
      province: "Iloilo",
      region: "Western Visayas",
      barangays: [
        "City Proper",
        "Jaro",
        "La Paz",
        "Mandurriao",
        "Molo",
        "Villa Arevalo",
      ],
    },
    {
      docId: "bacolod-city",
      city: "Bacolod City",
      province: "Negros Occidental",
      region: "Western Visayas",
      barangays: [
        "Bata",
        "Mandalagan",
        "Mansilingan",
        "Singcang",
        "Tangub",
        "Villamonte",
      ],
    },
    {
      docId: "baguio-city",
      city: "Baguio City",
      province: "Benguet",
      region: "Cordillera Administrative Region",
      barangays: [
        "Burnham - Legarda",
        "Camp 7",
        "Irisan",
        "Loakan Proper",
        "Mines View",
        "Session Road",
      ],
    },
    {
      docId: "angeles-city",
      city: "Angeles City",
      province: "Pampanga",
      region: "Central Luzon",
      barangays: [
        "Balibago",
        "Cutcut",
        "Malabanas",
        "Pulung Maragul",
        "Sto. Rosario",
      ],
    },
  ],
  questPool: [
    {
      id: "quest_daily_first_snap",
      title: "First Spot of the Day",
      description: "Take and save a photo of 1 live cat today.",
      category: "daily",
      type: "scanCat",
      targetValue: 1,
      rewardPawPoints: 40,
      targetBreed: null,
      isActive: true,
      weight: 10,
    },
    {
      id: "quest_daily_patrol",
      title: "Neighborhood Patrol",
      description: "Spot and pin 2 cats on the live map today.",
      category: "daily",
      type: "scanCat",
      targetValue: 2,
      rewardPawPoints: 60,
      targetBreed: null,
      isActive: true,
      weight: 10,
    },
    {
      id: "quest_daily_golden_hour",
      title: "Golden Hour Snap",
      description: "Spot a cat between 5:00 PM and 7:00 PM.",
      category: "daily",
      type: "goldenHour",
      targetValue: 1,
      rewardPawPoints: 65,
      targetBreed: null,
      isActive: true,
      weight: 9,
    },
    {
      id: "quest_daily_puspin",
      title: "Puspin Discovery",
      description: "Spot and save a Puspin cat.",
      category: "daily",
      type: "scanBreed",
      targetValue: 1,
      rewardPawPoints: 50,
      targetBreed: "Puspin",
      isActive: true,
      weight: 10,
    },
    {
      id: "quest_daily_calico",
      title: "Calico Whispers",
      description: "Spot and save a Calico coat cat.",
      category: "daily",
      type: "scanBreed",
      targetValue: 1,
      rewardPawPoints: 60,
      targetBreed: "Calico",
      isActive: true,
      weight: 8,
    },
    {
      id: "quest_daily_tabby",
      title: "Tabby Tracker",
      description: "Spot and save a Tabby cat.",
      category: "daily",
      type: "scanBreed",
      targetValue: 1,
      rewardPawPoints: 50,
      targetBreed: "Tabby",
      isActive: true,
      weight: 10,
    },
    {
      id: "quest_daily_boop_3",
      title: "Friendly Neighbor",
      description: "Boop 3 neighbor cat pins on the map.",
      category: "daily",
      type: "boopSightings",
      targetValue: 3,
      rewardPawPoints: 40,
      targetBreed: null,
      isActive: true,
      weight: 10,
    },
    {
      id: "quest_daily_boop_5",
      title: "Map Cheerleader",
      description: "Boop 5 neighbor cat pins on the map.",
      category: "daily",
      type: "boopSightings",
      targetValue: 5,
      rewardPawPoints: 60,
      targetBreed: null,
      isActive: true,
      weight: 8,
    },
    {
      id: "quest_daily_steps_1k",
      title: "Morning Cat Walk",
      description: "Walk 1,000 steps while patrolling your barangay.",
      category: "daily",
      type: "steps",
      targetValue: 1000,
      rewardPawPoints: 45,
      targetBreed: null,
      isActive: true,
      weight: 10,
    },
    {
      id: "quest_daily_audit_3",
      title: "Reyal or Pake Judge",
      description: "Audit 3 community sightings in Cat Arcade.",
      category: "daily",
      type: "arcadeAudit",
      targetValue: 3,
      rewardPawPoints: 45,
      targetBreed: null,
      isActive: true,
      weight: 9,
    },
    {
      id: "quest_weekly_hunter",
      title: "Weekly Cat Hunter",
      description: "Spot and save 5 cats this week.",
      category: "weekly",
      type: "scanCat",
      targetValue: 5,
      rewardPawPoints: 200,
      targetBreed: null,
      isActive: true,
      weight: 10,
    },
    {
      id: "quest_weekly_dex_builder",
      title: "Iring-Dex Builder",
      description: "Spot and save 10 cats this week.",
      category: "weekly",
      type: "scanCat",
      targetValue: 10,
      rewardPawPoints: 350,
      targetBreed: null,
      isActive: true,
      weight: 8,
    },
    {
      id: "quest_weekly_boops",
      title: "Community Pillar",
      description: "Boop 10 cat pins on the map this week.",
      category: "weekly",
      type: "boopSightings",
      targetValue: 10,
      rewardPawPoints: 180,
      targetBreed: null,
      isActive: true,
      weight: 9,
    },
    {
      id: "quest_weekly_steps_15k",
      title: "Island Strider",
      description: "Log 15,000 exploration steps this week.",
      category: "weekly",
      type: "steps",
      targetValue: 15000,
      rewardPawPoints: 240,
      targetBreed: null,
      isActive: true,
      weight: 8,
    },
    {
      id: "quest_weekly_audit_15",
      title: "Truth Whiskers",
      description: "Audit 15 community sightings in Reyal or Pake this week.",
      category: "weekly",
      type: "arcadeAudit",
      targetValue: 15,
      rewardPawPoints: 220,
      targetBreed: null,
      isActive: true,
      weight: 8,
    },
  ],
  achievementTracks: [
    {
      id: "track_movement",
      title: "Trail Paws",
      description:
        "Walk steps across your neighborhood and patrol cat territories.",
      category: "movement",
      unit: "steps",
      milestones: [
        {
          tier: "bronze",
          targetValue: 1000,
          rewardPawPoints: 25,
          rewardTitle: null,
        },
        {
          tier: "silver",
          targetValue: 10000,
          rewardPawPoints: 75,
          rewardTitle: {
            id: "title_trekker",
            name: "Trekker",
            description: "Logged 10,000 steps on neighborhood walks.",
          },
        },
        {
          tier: "gold",
          targetValue: 50000,
          rewardPawPoints: 200,
          rewardTitle: {
            id: "title_wanderer",
            name: "Wanderer",
            description: "Logged 50,000 exploration steps.",
          },
        },
        {
          tier: "platinum",
          targetValue: 250000,
          rewardPawPoints: 500,
          rewardTitle: {
            id: "title_marathon_paws",
            name: "Marathon Paws",
            description: "Crossed 250,000 lifetime patrol steps.",
          },
        },
      ],
    },
    {
      id: "track_discovery",
      title: "Feline Spotter",
      description: "Photograph and verify live cats with GPS-locked AI scans.",
      category: "discovery",
      unit: "cats",
      milestones: [
        {
          tier: "bronze",
          targetValue: 1,
          rewardPawPoints: 30,
          rewardTitle: null,
        },
        {
          tier: "silver",
          targetValue: 10,
          rewardPawPoints: 80,
          rewardTitle: {
            id: "title_cat_spotter",
            name: "Cat Spotter",
            description: "Documented 10 live neighborhood cats.",
          },
        },
        {
          tier: "gold",
          targetValue: 50,
          rewardPawPoints: 250,
          rewardTitle: {
            id: "title_puspin_champion",
            name: "Puspin Champion",
            description: "Pinned 50 community felines on the map.",
          },
        },
        {
          tier: "platinum",
          targetValue: 200,
          rewardPawPoints: 750,
          rewardTitle: {
            id: "title_feline_chronicler",
            name: "Feline Chronicler",
            description: "Documented 200 felines across communities.",
          },
        },
      ],
    },
    {
      id: "track_environment",
      title: "Golden Hour Seeker",
      description:
        "Spot roaming felines during dawn, sunset, and night hours.",
      category: "environment",
      unit: "snaps",
      milestones: [
        {
          tier: "bronze",
          targetValue: 1,
          rewardPawPoints: 25,
          rewardTitle: null,
        },
        {
          tier: "silver",
          targetValue: 5,
          rewardPawPoints: 75,
          rewardTitle: {
            id: "title_early_bird",
            name: "Early Bird",
            description: "Captured 5 dawn or twilight cat sightings.",
          },
        },
        {
          tier: "gold",
          targetValue: 20,
          rewardPawPoints: 200,
          rewardTitle: {
            id: "title_sun_chaser",
            name: "Sun Chaser",
            description: "Captured 20 cats in golden hour light.",
          },
        },
        {
          tier: "platinum",
          targetValue: 50,
          rewardPawPoints: 600,
          rewardTitle: {
            id: "title_night_prowler",
            name: "Night Prowler",
            description: "Completed 50 timed atmospheric cat scans.",
          },
        },
      ],
    },
    {
      id: "track_community",
      title: "Neighborhood Booper",
      description: "Boop neighbor cat pins and post 24h community stories.",
      category: "community",
      unit: "boops",
      milestones: [
        {
          tier: "bronze",
          targetValue: 5,
          rewardPawPoints: 20,
          rewardTitle: null,
        },
        {
          tier: "silver",
          targetValue: 25,
          rewardPawPoints: 60,
          rewardTitle: {
            id: "title_boop_enthusiast",
            name: "Boop Enthusiast",
            description: "Shared 25 boops on neighbor sightings.",
          },
        },
        {
          tier: "gold",
          targetValue: 100,
          rewardPawPoints: 180,
          rewardTitle: {
            id: "title_local_celebrity",
            name: "Local Celebrity",
            description: "Reached 100 boops across the community map.",
          },
        },
        {
          tier: "platinum",
          targetValue: 500,
          rewardPawPoints: 500,
          rewardTitle: {
            id: "title_friendly_hand",
            name: "Friendly Hand",
            description: "Sent 500 boops across explorer territories.",
          },
        },
      ],
    },
    {
      id: "track_collection",
      title: "Dex Initiate",
      description:
        "Unlock distinct breeds and coat patterns in the Iring-Dex.",
      category: "collection",
      unit: "breeds",
      milestones: [
        {
          tier: "bronze",
          targetValue: 2,
          rewardPawPoints: 30,
          rewardTitle: null,
        },
        {
          tier: "silver",
          targetValue: 5,
          rewardPawPoints: 100,
          rewardTitle: {
            id: "title_curator",
            name: "Curator",
            description: "Cataloged 5 distinct cat species.",
          },
        },
        {
          tier: "gold",
          targetValue: 10,
          rewardPawPoints: 300,
          rewardTitle: {
            id: "title_zoologist",
            name: "Zoologist",
            description: "Cataloged 10 verified feline species.",
          },
        },
        {
          tier: "platinum",
          targetValue: 16,
          rewardPawPoints: 800,
          rewardTitle: {
            id: "title_dex_master",
            name: "Dex Master",
            description: "Completed all 16 Iring-Dex feline entries.",
          },
        },
      ],
    },
    {
      id: "track_mastery",
      title: "Bounty Hunter",
      description: "Complete Paw Quests and accumulate lifetime Paw Points.",
      category: "mastery",
      unit: "quests",
      milestones: [
        {
          tier: "bronze",
          targetValue: 3,
          rewardPawPoints: 30,
          rewardTitle: null,
        },
        {
          tier: "silver",
          targetValue: 15,
          rewardPawPoints: 90,
          rewardTitle: {
            id: "title_bounty_scout",
            name: "Bounty Scout",
            description: "Claimed 15 Paw Quests.",
          },
        },
        {
          tier: "gold",
          targetValue: 40,
          rewardPawPoints: 260,
          rewardTitle: {
            id: "title_bounty_hunter",
            name: "Bounty Hunter",
            description: "Claimed 40 Paw Quests.",
          },
        },
        {
          tier: "platinum",
          targetValue: 100,
          rewardPawPoints: 700,
          rewardTitle: {
            id: "title_quest_grandmaster",
            name: "Quest Grandmaster",
            description: "Claimed 100 Paw Quests.",
          },
        },
      ],
    },
  ],
  rewardStoreItems: [
    {
      id: "border_calico_sunset",
      name: "Calico Sunset Border",
      description:
        "Warm orange and cream calico showcase frame for your 9-card profile.",
      category: "border",
      price: 120,
      accentHex: "#E06D22",
    },
    {
      id: "border_sakura_blush",
      name: "Sakura Blush Border",
      description: "Soft pink blossom frame for your explorer showcase.",
      category: "border",
      price: 180,
      accentHex: "#E24B76",
    },
    {
      id: "border_golden_whisker",
      name: "Golden Whisker Border",
      description: "Polished amber guild border earned by dedicated spotters.",
      category: "border",
      price: 320,
      accentHex: "#FFB347",
    },
    {
      id: "title_barangay_whisperer",
      name: "Barangay Whisperer",
      description: "Honorary title displayed under your explorer handle.",
      category: "title",
      price: 150,
      accentHex: "#E06D22",
    },
    {
      id: "title_calico_guardian",
      name: "Calico Guardian",
      description: "Protector of neighborhood tri-color fortune cats.",
      category: "title",
      price: 250,
      accentHex: "#D4621A",
    },
    {
      id: "title_sakura_scout",
      name: "Sakura Scout",
      description: "Explorer title paired with pink calico pride.",
      category: "title",
      price: 250,
      accentHex: "#E24B76",
    },
    {
      id: "frame_calico_cutout",
      name: "Calico Die-Cut Frame",
      description:
        "Custom calico paw pattern frame for exported cat stickers.",
      category: "stickerFrame",
      price: 200,
      assetKey: "assets/images/sticker_frame_calico.png",
    },
    {
      id: "frame_sakura_cutout",
      name: "Sakura Petal Frame",
      description: "Pink floral die-cut sticker frame for saved sightings.",
      category: "stickerFrame",
      price: 240,
      assetKey: "assets/images/sticker_frame_sakura.png",
    },
  ],
  defaultAppConfig: {
    maintenanceMode: false,
    maintenanceMessage:
      "Poke: Iring is undergoing routine maintenance. Exploring resumes shortly.",
    minAppVersion: "3.0.0",
    doublePointsGlobal: false,
    isBroadcastActive: false,
    broadcastBanner: "",
    showcaseEnabled: true,
    notificationsEnabled: true,
    capturePaused: false,
    capturePausedMessage:
      "Photo capture is temporarily paused by moderators. Exploring and map viewing remain open.",
  },
};

export function buildBaselineAppConfig(
  nowIso = new Date().toISOString(),
  catalogs: CatalogBundle = DEFAULT_CATALOGS
) {
  return {
    ...catalogs.defaultAppConfig,
    updatedAt: nowIso,
    updatedBy: "v3 Baseline Seeder",
  };
}

export function buildBaselineActiveSeason(now = new Date()) {
  const startsAt = new Date(now.getTime() - 24 * 3600 * 1000).toISOString();
  const endsAt = new Date(now.getTime() + 30 * 24 * 3600 * 1000).toISOString();
  return {
    id: "season_1",
    number: 1,
    title: "Season 1: Sunshine Strays",
    description:
      "Document sunny street cats and establish neighborhood territory control.",
    startsAt,
    endsAt,
    status: "active",
  };
}

export function buildCalicoStarterEvents(now = new Date()) {
  const nowIso = now.toISOString();
  const festivalStart = new Date(now.getTime() - 12 * 3600 * 1000).toISOString();
  const festivalEnd = new Date(
    now.getTime() + 14 * 24 * 3600 * 1000
  ).toISOString();
  const careStart = new Date(now.getTime() - 24 * 3600 * 1000).toISOString();
  const careEnd = new Date(now.getTime() + 21 * 24 * 3600 * 1000).toISOString();

  return [
    {
      id: "event_calico_dusk_gala",
      title: "Calico Dusk Gala",
      subtitle: "Launch Celebration",
      description:
        "Stroll through your barangay at dusk and dawn to catalog native Puspin coats and earn Marmalade Tokens.",
      eventType: "festival",
      multiplier: 2.0,
      priority: 10,
      startDate: festivalStart,
      endDate: festivalEnd,
      startsAt: festivalStart,
      endsAt: festivalEnd,
      startAt: festivalStart,
      endAt: festivalEnd,
      isActive: true,
      isFeaturedInCarousel: true,
      showPopupOnLaunch: true,
      modalKind: "event",
      infoBullets: [
        "Earn 2.0x Marmalade Tokens on dusk and dawn cat scans.",
        "Pin verified barangay sightings to climb seasonal leaderboards.",
      ],
      ctaLabel: "Explore Now",
      isNonTransactionalInfo: false,
      currencyName: "Marmalade Tokens",
      currencyCode: "MRM",
      bannerColorValue: 0xff241e1a,
      accentColorValue: 0xffe06d22,
      bannerImageUrl: "",
      logoImageUrl: "",
      createdAt: nowIso,
      updatedAt: nowIso,
    },
    {
      id: "event_sakura_sanctuary_drive",
      title: "Sakura Sanctuary Care Drive",
      subtitle: "Community Welfare Initiative",
      description:
        "Partnering with local volunteer feeders to map neighborhood colony cats and support welfare stations.",
      eventType: "partnership",
      partnerName: "Island Rescue Org (IRO)",
      multiplier: 1.5,
      priority: 8,
      startDate: careStart,
      endDate: careEnd,
      startsAt: careStart,
      endsAt: careEnd,
      startAt: careStart,
      endAt: careEnd,
      isActive: true,
      isFeaturedInCarousel: true,
      showPopupOnLaunch: false,
      modalKind: "event",
      infoBullets: [],
      ctaLabel: "Got It",
      isNonTransactionalInfo: false,
      currencyName: "Sakura Stars",
      currencyCode: "STR",
      bannerColorValue: 0xffffe4ee,
      accentColorValue: 0xffe24b76,
      bannerImageUrl: "",
      logoImageUrl: "",
      createdAt: nowIso,
      updatedAt: nowIso,
    },
    {
      id: "event_cat_care_donation_info",
      title: "Community Cat Care & Food Drive Info",
      subtitle: "Informational Guide Only",
      description:
        "Learn how local barangay cat feeding stations coordinate volunteer kibble and fresh water drop-offs in person.",
      eventType: "charity",
      partnerName: "Barangay Stray Care Volunteers",
      multiplier: 1.0,
      priority: 12,
      startDate: careStart,
      endDate: careEnd,
      startsAt: careStart,
      endsAt: careEnd,
      startAt: careStart,
      endAt: careEnd,
      isActive: true,
      isFeaturedInCarousel: false,
      showPopupOnLaunch: true,
      modalKind: "donation_info",
      infoBullets: [
        "Barangay feeding stations accept sealed dry kibble and clean water bowls in person.",
        "Coordinate directly with verified neighborhood cat caretakers at scheduled dusk feeding hours.",
        "Informational notice only: Poke: Iring does not process payments or in-app financial donations.",
      ],
      ctaLabel: "Understood",
      isNonTransactionalInfo: true,
      currencyName: "Care Badges",
      currencyCode: "CARE",
      bannerColorValue: 0xff241e1a,
      accentColorValue: 0xffff8c1a,
      bannerImageUrl: "",
      logoImageUrl: "",
      createdAt: nowIso,
      updatedAt: nowIso,
    },
  ];
}

export function createSeedSightingDefaults() {
  return {
    boopsCount: 0,
    boopedBy: [] as string[],
    verifiedByUsers: [] as string[],
    rejectedByUsers: [] as string[],
    humanUpvotes: 0,
    humanDownvotes: 0,
  };
}

export function createSeedStoryDefaults() {
  return {
    boops: 0,
    boopedBy: [] as string[],
  };
}

export function isTestOrSeedDoc(
  docId: string,
  data: Record<string, unknown>
): boolean {
  const idLower = docId.toLowerCase();
  if (
    idLower.startsWith("seed-") ||
    idLower.startsWith("seed_") ||
    idLower.startsWith("mock-") ||
    idLower.startsWith("mock_") ||
    idLower.startsWith("demo-") ||
    idLower.startsWith("dev-user-")
  ) {
    return true;
  }
  return (
    data.isMock === true || data.isSeed === true || data.isDemo === true
  );
}
