class DexSpeciesEntry {
  const DexSpeciesEntry({
    required this.id,
    required this.dexNumber,
    required this.name,
    required this.commonName,
    required this.coatPattern,
    required this.rarity,
    required this.rarityMultiplier,
    required this.description,
    required this.habitat,
  });

  final String id;
  final int dexNumber;
  final String name;
  final String commonName;
  final String coatPattern;
  final String rarity;
  final double rarityMultiplier;
  final String description;
  final String habitat;
}

class TerritoryEntry {
  const TerritoryEntry({
    required this.docId,
    required this.city,
    required this.province,
    required this.region,
    required this.barangays,
  });

  final String docId;
  final String city;
  final String province;
  final String region;
  final List<String> barangays;
}

class QuestPoolEntry {
  const QuestPoolEntry({
    required this.id,
    required this.title,
    required this.description,
    required this.category,
    required this.type,
    required this.targetValue,
    required this.rewardPawPoints,
    required this.isActive,
    required this.weight,
    this.targetBreed,
  });

  final String id;
  final String title;
  final String description;
  final String category;
  final String type;
  final int targetValue;
  final int rewardPawPoints;
  final String? targetBreed;
  final bool isActive;
  final int weight;
}

class AchievementTitleReward {
  const AchievementTitleReward({
    required this.id,
    required this.name,
    required this.description,
  });

  final String id;
  final String name;
  final String description;
}

class AchievementMilestone {
  const AchievementMilestone({
    required this.tier,
    required this.targetValue,
    required this.rewardPawPoints,
    this.rewardTitle,
  });

  final String tier;
  final int targetValue;
  final int rewardPawPoints;
  final AchievementTitleReward? rewardTitle;
}

class AchievementTrackEntry {
  const AchievementTrackEntry({
    required this.id,
    required this.title,
    required this.description,
    required this.category,
    required this.unit,
    required this.milestones,
  });

  final String id;
  final String title;
  final String description;
  final String category;
  final String unit;
  final List<AchievementMilestone> milestones;
}

class RewardStoreItem {
  const RewardStoreItem({
    required this.id,
    required this.name,
    required this.description,
    required this.category,
    required this.price,
    this.accentHex,
    this.assetKey,
  });

  final String id;
  final String name;
  final String description;
  final String category;
  final int price;
  final String? accentHex;
  final String? assetKey;
}

class AppConfigSnapshot {
  static const String defaultCapturePausedMessage =
      'Photo capture is temporarily paused by moderators. Exploring and map viewing remain open.';

  const AppConfigSnapshot({
    required this.maintenanceMode,
    required this.minAppVersion,
    required this.doublePointsGlobal,
    required this.isBroadcastActive,
    required this.broadcastBanner,
    this.maintenanceMessage = '',
    this.showcaseEnabled = true,
    this.notificationsEnabled = true,
    this.capturePaused = false,
    this.capturePausedMessage = defaultCapturePausedMessage,
  });

  final bool maintenanceMode;
  final String minAppVersion;
  final bool doublePointsGlobal;
  final bool isBroadcastActive;
  final String broadcastBanner;
  final String maintenanceMessage;
  final bool showcaseEnabled;
  final bool notificationsEnabled;
  final bool capturePaused;
  final String capturePausedMessage;

  factory AppConfigSnapshot.fromMap(Map<String, dynamic>? map) {
    if (map == null) return V3Catalogs.defaultAppConfig;
    final rawCapturePausedMsg =
        (map['capturePausedMessage'] as String?)?.trim() ?? '';
    return AppConfigSnapshot(
      maintenanceMode: map['maintenanceMode'] == true,
      minAppVersion:
          (map['minAppVersion'] as String?)?.trim().isNotEmpty == true
          ? (map['minAppVersion'] as String).trim()
          : V3Catalogs.defaultAppConfig.minAppVersion,
      doublePointsGlobal: map['doublePointsGlobal'] == true,
      isBroadcastActive: map['isBroadcastActive'] == true,
      broadcastBanner: (map['broadcastBanner'] as String?) ?? '',
      maintenanceMessage: (map['maintenanceMessage'] as String?)?.trim() ?? '',
      showcaseEnabled: map['showcaseEnabled'] != false,
      notificationsEnabled: map['notificationsEnabled'] != false,
      capturePaused: map['capturePaused'] == true,
      capturePausedMessage: rawCapturePausedMsg.isNotEmpty
          ? rawCapturePausedMsg
          : defaultCapturePausedMessage,
    );
  }
}

class V3Catalogs {
  V3Catalogs._();

  static const AppConfigSnapshot defaultAppConfig = AppConfigSnapshot(
    maintenanceMode: false,
    minAppVersion: '3.0.0',
    doublePointsGlobal: false,
    isBroadcastActive: false,
    broadcastBanner: '',
    maintenanceMessage: 'Poke: Iring is undergoing routine maintenance. Exploring resumes shortly.',
    showcaseEnabled: true,
    notificationsEnabled: true,
    capturePaused: false,
    capturePausedMessage: AppConfigSnapshot.defaultCapturePausedMessage,
  );

  static const List<DexSpeciesEntry> dexSpecies = [
    DexSpeciesEntry(
      id: 'dex_001',
      dexNumber: 1,
      name: 'Domestic Shorthair',
      commonName: 'Classic Tabby Puspin',
      coatPattern: 'Tabby',
      rarity: 'common',
      rarityMultiplier: 1.1,
      description: 'The iconic neighborhood explorer with agile reflexes and stripes suited for island sun.',
      habitat: 'Residential fences, sari-sari store porches',
    ),
    DexSpeciesEntry(
      id: 'dex_002',
      dexNumber: 2,
      name: 'Puspin Calico',
      commonName: 'Tricolor Fortune Cat',
      coatPattern: 'Calico',
      rarity: 'uncommon',
      rarityMultiplier: 1.3,
      description: 'Celebrated for vibrant tri-colored patches believed to bring good fortune to homeowners.',
      habitat: 'Awnings, flowerpots, rooftop edges',
    ),
    DexSpeciesEntry(
      id: 'dex_003',
      dexNumber: 3,
      name: 'Puspin Tortoiseshell',
      commonName: 'Tortie Guardian',
      coatPattern: 'Tortoiseshell',
      rarity: 'uncommon',
      rarityMultiplier: 1.3,
      description: 'Spirited feline with rich mottled amber, gold, and dark patches and bold personality.',
      habitat: 'Garden thickets, mango tree bases',
    ),
    DexSpeciesEntry(
      id: 'dex_004',
      dexNumber: 4,
      name: 'Puspin Tuxedo',
      commonName: 'Dapper Night Patrol',
      coatPattern: 'Tuxedo',
      rarity: 'common',
      rarityMultiplier: 1.1,
      description: 'Crisp black coat with white chest bib and white mittens, always dressed for patrol duty.',
      habitat: 'Sports complexes, barangay halls',
    ),
    DexSpeciesEntry(
      id: 'dex_005',
      dexNumber: 5,
      name: 'Ginger Puspin',
      commonName: 'Marmalade Sunbasker',
      coatPattern: 'Orange Tabby',
      rarity: 'common',
      rarityMultiplier: 1.1,
      description: 'Playful orange feline with a single shared thought and exceptional midday loafing skills.',
      habitat: 'Warm tricycle seats, tin roofs',
    ),
    DexSpeciesEntry(
      id: 'dex_006',
      dexNumber: 6,
      name: 'Midnight Puspin',
      commonName: 'Solid Black Shadow',
      coatPattern: 'Solid Black',
      rarity: 'common',
      rarityMultiplier: 1.1,
      description: 'Sleek ebony coat with gleaming green or copper eyes, master of neighborhood stealth.',
      habitat: 'Quiet alleyways, vehicle shade',
    ),
    DexSpeciesEntry(
      id: 'dex_007',
      dexNumber: 7,
      name: 'Cloud Puspin',
      commonName: 'Solid White Ghost',
      coatPattern: 'Solid White',
      rarity: 'rare',
      rarityMultiplier: 1.6,
      description: 'Striking pure white feline often gifted with heterochromia odd-eyes.',
      habitat: 'Sunlit verandas, tiled doorways',
    ),
    DexSpeciesEntry(
      id: 'dex_008',
      dexNumber: 8,
      name: 'Siamese',
      commonName: 'Wichien Maat Point',
      coatPattern: 'Colorpoint',
      rarity: 'rare',
      rarityMultiplier: 1.6,
      description: 'Elegant ancient breed characterized by vivid blue almond eyes and deep espresso color points.',
      habitat: 'Gated courtyards, quiet balconies',
    ),
    DexSpeciesEntry(
      id: 'dex_009',
      dexNumber: 9,
      name: 'Persian',
      commonName: 'Fluff Monarch',
      coatPattern: 'Longhair Solid',
      rarity: 'veryRare',
      rarityMultiplier: 1.8,
      description: 'Luxurious long coat and calm dignified demeanor, rarely venturing into rough streets.',
      habitat: 'Indoor window perches, manicured lawns',
    ),
    DexSpeciesEntry(
      id: 'dex_010',
      dexNumber: 10,
      name: 'British Shorthair',
      commonName: 'Cheshire Round Loaf',
      coatPattern: 'Solid Blue',
      rarity: 'rare',
      rarityMultiplier: 1.6,
      description: 'Dense plush blue-gray coat and chubby cheeks with distinctive calm curiosity.',
      habitat: 'Cozy cafes, indoor verandas',
    ),
    DexSpeciesEntry(
      id: 'dex_011',
      dexNumber: 11,
      name: 'Bengal',
      commonName: 'Miniature Leopard',
      coatPattern: 'Rosetted',
      rarity: 'mythic',
      rarityMultiplier: 2.0,
      description: 'Exotic wild-patterned coat with rosettes and high energy, an extraordinary neighborhood encounter.',
      habitat: 'Tree branches, secured perimeters',
    ),
    DexSpeciesEntry(
      id: 'dex_012',
      dexNumber: 12,
      name: 'Scottish Fold',
      commonName: 'Owl-Eared Sweetheart',
      coatPattern: 'Folded Tabby',
      rarity: 'veryRare',
      rarityMultiplier: 1.8,
      description: 'Charming forward-folded ears and large expressive owl eyes that capture hearts immediately.',
      habitat: 'Soft cushions, open doorways',
    ),
    DexSpeciesEntry(
      id: 'dex_013',
      dexNumber: 13,
      name: 'Ragdoll',
      commonName: 'Sapphire Ragdoll',
      coatPattern: 'Mitted Point',
      rarity: 'veryRare',
      rarityMultiplier: 1.8,
      description: 'Docile, placid cat known for going limp in gentle arms and piercing sapphire gaze.',
      habitat: 'Quiet living rooms, garden gazebos',
    ),
    DexSpeciesEntry(
      id: 'dex_014',
      dexNumber: 14,
      name: 'Russian Blue',
      commonName: 'Emerald Gaze Blue',
      coatPattern: 'Silvery Slate',
      rarity: 'rare',
      rarityMultiplier: 1.6,
      description: 'Silvery shimmer across a dense double coat accented by vivid emerald green eyes.',
      habitat: 'Quiet shady lanes, high vantage walls',
    ),
    DexSpeciesEntry(
      id: 'dex_015',
      dexNumber: 15,
      name: 'Maine Coon',
      commonName: 'Gentle Island Giant',
      coatPattern: 'Tufted Shag',
      rarity: 'mythic',
      rarityMultiplier: 2.0,
      description: 'Majestic feline with lynx ear tufts, lion ruff mane, and enormous gentle presence.',
      habitat: 'Spacious gardens, sea breeze perches',
    ),
    DexSpeciesEntry(
      id: 'dex_016',
      dexNumber: 16,
      name: 'Sphynx',
      commonName: 'Sunstone Guardian',
      coatPattern: 'Hairless Chamois',
      rarity: 'mythic',
      rarityMultiplier: 2.0,
      description: 'Warm chamois suede-like skin and big bat ears, warmth-seeking companion found in shaded spots.',
      habitat: 'Heated indoor mats, shaded sun spots',
    ),
  ];

  static const List<TerritoryEntry> territories = [
    TerritoryEntry(
      docId: 'lapu-lapu-city',
      city: 'Lapu-Lapu City',
      province: 'Cebu',
      region: 'Central Visayas',
      barangays: [
        'Bankal',
        'Basak',
        'Buaya',
        'Canjulao',
        'Gun-ob',
        'Ibo',
        'Looc',
        'Mactan',
        'Marigondon',
        'Pajac',
        'Pajo',
        'Poblacion',
        'Pusok',
        'Subabasbas',
      ],
    ),
    TerritoryEntry(
      docId: 'cebu-city',
      city: 'Cebu City',
      province: 'Cebu',
      region: 'Central Visayas',
      barangays: [
        'Apas',
        'Banilad',
        'Capitol Site',
        'Guadalupe',
        'Kamputhaw',
        'Kasambagan',
        'Labangon',
        'Lahug',
        'Mabolo',
        'Pardo',
        'Sambag I',
        'Sambag II',
        'Talamban',
      ],
    ),
    TerritoryEntry(
      docId: 'mandaue-city',
      city: 'Mandaue City',
      province: 'Cebu',
      region: 'Central Visayas',
      barangays: [
        'Bakilid',
        'Banilad',
        'Cabancalan',
        'Casuntingan',
        'Centro',
        'Guizo',
        'Ibabao-Estancia',
        'Maguikay',
        'Subangdaku',
        'Tipolo',
      ],
    ),
    TerritoryEntry(
      docId: 'taguig-city',
      city: 'Taguig City',
      province: 'Metro Manila',
      region: 'National Capital Region',
      barangays: [
        'Central Signal',
        'Fort Bonifacio (BGC)',
        'Pinagsama',
        'Upper Bicutan',
        'Ususan',
        'Western Bicutan',
      ],
    ),
    TerritoryEntry(
      docId: 'makati-city',
      city: 'Makati City',
      province: 'Metro Manila',
      region: 'National Capital Region',
      barangays: [
        'Bangkal',
        'Bel-Air',
        'Legazpi Village',
        'Pio del Pilar',
        'Poblacion',
        'San Lorenzo',
      ],
    ),
    TerritoryEntry(
      docId: 'quezon-city',
      city: 'Quezon City',
      province: 'Metro Manila',
      region: 'National Capital Region',
      barangays: [
        'Batasan Hills',
        'Commonwealth',
        'Cubao',
        'Diliman',
        'Katipunan',
        'New Manila',
        'Tandang Sora',
      ],
    ),
    TerritoryEntry(
      docId: 'manila-city',
      city: 'Manila City',
      province: 'Metro Manila',
      region: 'National Capital Region',
      barangays: [
        'Binondo',
        'Ermita',
        'Intramuros',
        'Malate',
        'Paco',
        'Sampaloc',
        'Santa Cruz',
      ],
    ),
    TerritoryEntry(
      docId: 'pasig-city',
      city: 'Pasig City',
      province: 'Metro Manila',
      region: 'National Capital Region',
      barangays: [
        'Caniogan',
        'Kapasigan',
        'Kapitolyo',
        'Maybunga',
        'Oranbo',
        'San Antonio',
        'Ugong',
      ],
    ),
    TerritoryEntry(
      docId: 'davao-city',
      city: 'Davao City',
      province: 'Davao del Sur',
      region: 'Davao Region',
      barangays: [
        'Agdao',
        'Buhangin',
        'Matina Crossing',
        'Poblacion',
        'Talomo',
        'Toril',
      ],
    ),
    TerritoryEntry(
      docId: 'cagayan-de-oro-city',
      city: 'Cagayan de Oro City',
      province: 'Misamis Oriental',
      region: 'Northern Mindanao',
      barangays: [
        'Carmen',
        'Kauswagan',
        'Lapasan',
        'Macasandig',
        'Nazareth',
        'Poblacion',
      ],
    ),
    TerritoryEntry(
      docId: 'iloilo-city',
      city: 'Iloilo City',
      province: 'Iloilo',
      region: 'Western Visayas',
      barangays: [
        'City Proper',
        'Jaro',
        'La Paz',
        'Mandurriao',
        'Molo',
        'Villa Arevalo',
      ],
    ),
    TerritoryEntry(
      docId: 'bacolod-city',
      city: 'Bacolod City',
      province: 'Negros Occidental',
      region: 'Western Visayas',
      barangays: [
        'Bata',
        'Mandalagan',
        'Mansilingan',
        'Singcang',
        'Tangub',
        'Villamonte',
      ],
    ),
    TerritoryEntry(
      docId: 'baguio-city',
      city: 'Baguio City',
      province: 'Benguet',
      region: 'Cordillera Administrative Region',
      barangays: [
        'Burnham - Legarda',
        'Camp 7',
        'Irisan',
        'Loakan Proper',
        'Mines View',
        'Session Road',
      ],
    ),
    TerritoryEntry(
      docId: 'angeles-city',
      city: 'Angeles City',
      province: 'Pampanga',
      region: 'Central Luzon',
      barangays: [
        'Balibago',
        'Cutcut',
        'Malabanas',
        'Pulung Maragul',
        'Sto. Rosario',
      ],
    ),
  ];

  static const List<QuestPoolEntry> questPool = [
    QuestPoolEntry(
      id: 'quest_daily_first_snap',
      title: 'First Spot of the Day',
      description: 'Take and save a photo of 1 live cat today.',
      category: 'daily',
      type: 'scanCat',
      targetValue: 1,
      rewardPawPoints: 40,
      isActive: true,
      weight: 10,
    ),
    QuestPoolEntry(
      id: 'quest_daily_patrol',
      title: 'Neighborhood Patrol',
      description: 'Spot and pin 2 cats on the live map today.',
      category: 'daily',
      type: 'scanCat',
      targetValue: 2,
      rewardPawPoints: 60,
      isActive: true,
      weight: 10,
    ),
    QuestPoolEntry(
      id: 'quest_daily_golden_hour',
      title: 'Golden Hour Snap',
      description: 'Spot a cat between 5:00 PM and 7:00 PM.',
      category: 'daily',
      type: 'goldenHour',
      targetValue: 1,
      rewardPawPoints: 65,
      isActive: true,
      weight: 9,
    ),
    QuestPoolEntry(
      id: 'quest_daily_puspin',
      title: 'Puspin Discovery',
      description: 'Spot and save a Puspin cat.',
      category: 'daily',
      type: 'scanBreed',
      targetValue: 1,
      rewardPawPoints: 50,
      targetBreed: 'Puspin',
      isActive: true,
      weight: 10,
    ),
    QuestPoolEntry(
      id: 'quest_daily_calico',
      title: 'Calico Whispers',
      description: 'Spot and save a Calico coat cat.',
      category: 'daily',
      type: 'scanBreed',
      targetValue: 1,
      rewardPawPoints: 60,
      targetBreed: 'Calico',
      isActive: true,
      weight: 8,
    ),
    QuestPoolEntry(
      id: 'quest_daily_tabby',
      title: 'Tabby Tracker',
      description: 'Spot and save a Tabby cat.',
      category: 'daily',
      type: 'scanBreed',
      targetValue: 1,
      rewardPawPoints: 50,
      targetBreed: 'Tabby',
      isActive: true,
      weight: 10,
    ),
    QuestPoolEntry(
      id: 'quest_daily_boop_3',
      title: 'Friendly Neighbor',
      description: 'Boop 3 neighbor cat pins on the map.',
      category: 'daily',
      type: 'boopSightings',
      targetValue: 3,
      rewardPawPoints: 40,
      isActive: true,
      weight: 10,
    ),
    QuestPoolEntry(
      id: 'quest_daily_boop_5',
      title: 'Map Cheerleader',
      description: 'Boop 5 neighbor cat pins on the map.',
      category: 'daily',
      type: 'boopSightings',
      targetValue: 5,
      rewardPawPoints: 60,
      isActive: true,
      weight: 8,
    ),
    QuestPoolEntry(
      id: 'quest_daily_steps_1k',
      title: 'Morning Cat Walk',
      description: 'Walk 1,000 steps while patrolling your barangay.',
      category: 'daily',
      type: 'steps',
      targetValue: 1000,
      rewardPawPoints: 45,
      isActive: true,
      weight: 10,
    ),
    QuestPoolEntry(
      id: 'quest_daily_audit_3',
      title: 'Reyal or Pake Judge',
      description: 'Audit 3 community sightings in Cat Arcade.',
      category: 'daily',
      type: 'arcadeAudit',
      targetValue: 3,
      rewardPawPoints: 45,
      isActive: true,
      weight: 9,
    ),
    QuestPoolEntry(
      id: 'quest_weekly_hunter',
      title: 'Weekly Cat Hunter',
      description: 'Spot and save 5 cats this week.',
      category: 'weekly',
      type: 'scanCat',
      targetValue: 5,
      rewardPawPoints: 200,
      isActive: true,
      weight: 10,
    ),
    QuestPoolEntry(
      id: 'quest_weekly_dex_builder',
      title: 'Iring-Dex Builder',
      description: 'Spot and save 10 cats this week.',
      category: 'weekly',
      type: 'scanCat',
      targetValue: 10,
      rewardPawPoints: 350,
      isActive: true,
      weight: 8,
    ),
    QuestPoolEntry(
      id: 'quest_weekly_boops',
      title: 'Community Pillar',
      description: 'Boop 10 cat pins on the map this week.',
      category: 'weekly',
      type: 'boopSightings',
      targetValue: 10,
      rewardPawPoints: 180,
      isActive: true,
      weight: 9,
    ),
    QuestPoolEntry(
      id: 'quest_weekly_steps_15k',
      title: 'Island Strider',
      description: 'Log 15,000 exploration steps this week.',
      category: 'weekly',
      type: 'steps',
      targetValue: 15000,
      rewardPawPoints: 240,
      isActive: true,
      weight: 8,
    ),
    QuestPoolEntry(
      id: 'quest_weekly_audit_15',
      title: 'Truth Whiskers',
      description: 'Audit 15 community sightings in Reyal or Pake this week.',
      category: 'weekly',
      type: 'arcadeAudit',
      targetValue: 15,
      rewardPawPoints: 220,
      isActive: true,
      weight: 8,
    ),
  ];

  static const List<AchievementTrackEntry> achievementTracks = [
    AchievementTrackEntry(
      id: 'track_movement',
      title: 'Trail Paws',
      description:
          'Walk steps across your neighborhood and patrol cat territories.',
      category: 'movement',
      unit: 'steps',
      milestones: [
        AchievementMilestone(
          tier: 'bronze',
          targetValue: 1000,
          rewardPawPoints: 25,
        ),
        AchievementMilestone(
          tier: 'silver',
          targetValue: 10000,
          rewardPawPoints: 75,
          rewardTitle: AchievementTitleReward(
            id: 'title_trekker',
            name: 'Trekker',
            description: 'Logged 10,000 steps on neighborhood walks.',
          ),
        ),
        AchievementMilestone(
          tier: 'gold',
          targetValue: 50000,
          rewardPawPoints: 200,
          rewardTitle: AchievementTitleReward(
            id: 'title_wanderer',
            name: 'Wanderer',
            description: 'Logged 50,000 exploration steps.',
          ),
        ),
        AchievementMilestone(
          tier: 'platinum',
          targetValue: 250000,
          rewardPawPoints: 500,
          rewardTitle: AchievementTitleReward(
            id: 'title_marathon_paws',
            name: 'Marathon Paws',
            description: 'Crossed 250,000 lifetime patrol steps.',
          ),
        ),
      ],
    ),
    AchievementTrackEntry(
      id: 'track_discovery',
      title: 'Feline Spotter',
      description: 'Photograph and verify live cats with GPS-locked AI scans.',
      category: 'discovery',
      unit: 'cats',
      milestones: [
        AchievementMilestone(
          tier: 'bronze',
          targetValue: 1,
          rewardPawPoints: 30,
        ),
        AchievementMilestone(
          tier: 'silver',
          targetValue: 10,
          rewardPawPoints: 80,
          rewardTitle: AchievementTitleReward(
            id: 'title_cat_spotter',
            name: 'Cat Spotter',
            description: 'Documented 10 live neighborhood cats.',
          ),
        ),
        AchievementMilestone(
          tier: 'gold',
          targetValue: 50,
          rewardPawPoints: 250,
          rewardTitle: AchievementTitleReward(
            id: 'title_puspin_champion',
            name: 'Puspin Champion',
            description: 'Pinned 50 community felines on the map.',
          ),
        ),
        AchievementMilestone(
          tier: 'platinum',
          targetValue: 200,
          rewardPawPoints: 750,
          rewardTitle: AchievementTitleReward(
            id: 'title_feline_chronicler',
            name: 'Feline Chronicler',
            description: 'Documented 200 felines across communities.',
          ),
        ),
      ],
    ),
    AchievementTrackEntry(
      id: 'track_environment',
      title: 'Golden Hour Seeker',
      description: 'Spot roaming felines during dawn, sunset, and night hours.',
      category: 'environment',
      unit: 'snaps',
      milestones: [
        AchievementMilestone(
          tier: 'bronze',
          targetValue: 1,
          rewardPawPoints: 25,
        ),
        AchievementMilestone(
          tier: 'silver',
          targetValue: 5,
          rewardPawPoints: 75,
          rewardTitle: AchievementTitleReward(
            id: 'title_early_bird',
            name: 'Early Bird',
            description: 'Captured 5 dawn or twilight cat sightings.',
          ),
        ),
        AchievementMilestone(
          tier: 'gold',
          targetValue: 20,
          rewardPawPoints: 200,
          rewardTitle: AchievementTitleReward(
            id: 'title_sun_chaser',
            name: 'Sun Chaser',
            description: 'Captured 20 cats in golden hour light.',
          ),
        ),
        AchievementMilestone(
          tier: 'platinum',
          targetValue: 50,
          rewardPawPoints: 600,
          rewardTitle: AchievementTitleReward(
            id: 'title_night_prowler',
            name: 'Night Prowler',
            description: 'Completed 50 timed atmospheric cat scans.',
          ),
        ),
      ],
    ),
    AchievementTrackEntry(
      id: 'track_community',
      title: 'Neighborhood Booper',
      description: 'Boop neighbor cat pins and post 24h community stories.',
      category: 'community',
      unit: 'boops',
      milestones: [
        AchievementMilestone(
          tier: 'bronze',
          targetValue: 5,
          rewardPawPoints: 20,
        ),
        AchievementMilestone(
          tier: 'silver',
          targetValue: 25,
          rewardPawPoints: 60,
          rewardTitle: AchievementTitleReward(
            id: 'title_boop_enthusiast',
            name: 'Boop Enthusiast',
            description: 'Shared 25 boops on neighbor sightings.',
          ),
        ),
        AchievementMilestone(
          tier: 'gold',
          targetValue: 100,
          rewardPawPoints: 180,
          rewardTitle: AchievementTitleReward(
            id: 'title_local_celebrity',
            name: 'Local Celebrity',
            description: 'Reached 100 boops across the community map.',
          ),
        ),
        AchievementMilestone(
          tier: 'platinum',
          targetValue: 500,
          rewardPawPoints: 500,
          rewardTitle: AchievementTitleReward(
            id: 'title_friendly_hand',
            name: 'Friendly Hand',
            description: 'Sent 500 boops across explorer territories.',
          ),
        ),
      ],
    ),
    AchievementTrackEntry(
      id: 'track_collection',
      title: 'Dex Initiate',
      description: 'Unlock distinct breeds and coat patterns in the Iring-Dex.',
      category: 'collection',
      unit: 'breeds',
      milestones: [
        AchievementMilestone(
          tier: 'bronze',
          targetValue: 2,
          rewardPawPoints: 30,
        ),
        AchievementMilestone(
          tier: 'silver',
          targetValue: 5,
          rewardPawPoints: 100,
          rewardTitle: AchievementTitleReward(
            id: 'title_curator',
            name: 'Curator',
            description: 'Cataloged 5 distinct cat species.',
          ),
        ),
        AchievementMilestone(
          tier: 'gold',
          targetValue: 10,
          rewardPawPoints: 300,
          rewardTitle: AchievementTitleReward(
            id: 'title_zoologist',
            name: 'Zoologist',
            description: 'Cataloged 10 verified feline species.',
          ),
        ),
        AchievementMilestone(
          tier: 'platinum',
          targetValue: 16,
          rewardPawPoints: 800,
          rewardTitle: AchievementTitleReward(
            id: 'title_dex_master',
            name: 'Dex Master',
            description: 'Completed all 16 Iring-Dex feline entries.',
          ),
        ),
      ],
    ),
    AchievementTrackEntry(
      id: 'track_mastery',
      title: 'Bounty Hunter',
      description: 'Complete Paw Quests and accumulate lifetime Paw Points.',
      category: 'mastery',
      unit: 'quests',
      milestones: [
        AchievementMilestone(
          tier: 'bronze',
          targetValue: 3,
          rewardPawPoints: 30,
        ),
        AchievementMilestone(
          tier: 'silver',
          targetValue: 15,
          rewardPawPoints: 90,
          rewardTitle: AchievementTitleReward(
            id: 'title_bounty_scout',
            name: 'Bounty Scout',
            description: 'Claimed 15 Paw Quests.',
          ),
        ),
        AchievementMilestone(
          tier: 'gold',
          targetValue: 40,
          rewardPawPoints: 260,
          rewardTitle: AchievementTitleReward(
            id: 'title_bounty_hunter',
            name: 'Bounty Hunter',
            description: 'Claimed 40 Paw Quests.',
          ),
        ),
        AchievementMilestone(
          tier: 'platinum',
          targetValue: 100,
          rewardPawPoints: 700,
          rewardTitle: AchievementTitleReward(
            id: 'title_quest_grandmaster',
            name: 'Quest Grandmaster',
            description: 'Claimed 100 Paw Quests.',
          ),
        ),
      ],
    ),
  ];

  static const List<RewardStoreItem> rewardStoreItems = [
    RewardStoreItem(
      id: 'border_calico_sunset',
      name: 'Calico Sunset Border',
      description: 'Warm orange and cream calico showcase frame for your 9-card profile.',
      category: 'border',
      price: 120,
      accentHex: '#FF7A1A',
    ),
    RewardStoreItem(
      id: 'border_sakura_blush',
      name: 'Sakura Blush Border',
      description: 'Soft pink blossom frame for your explorer showcase.',
      category: 'border',
      price: 180,
      accentHex: '#FF5488',
    ),
    RewardStoreItem(
      id: 'border_golden_whisker',
      name: 'Golden Whisker Border',
      description: 'Polished amber guild border earned by dedicated spotters.',
      category: 'border',
      price: 320,
      accentHex: '#FFB347',
    ),
    RewardStoreItem(
      id: 'title_barangay_whisperer',
      name: 'Barangay Whisperer',
      description: 'Honorary title displayed under your explorer handle.',
      category: 'title',
      price: 150,
      accentHex: '#FF7A1A',
    ),
    RewardStoreItem(
      id: 'title_calico_guardian',
      name: 'Calico Guardian',
      description: 'Protector of neighborhood tri-color fortune cats.',
      category: 'title',
      price: 250,
      accentHex: '#E06208',
    ),
    RewardStoreItem(
      id: 'title_sakura_scout',
      name: 'Sakura Scout',
      description: 'Explorer title paired with pink calico pride.',
      category: 'title',
      price: 250,
      accentHex: '#FF5488',
    ),
    RewardStoreItem(
      id: 'frame_calico_cutout',
      name: 'Calico Die-Cut Frame',
      description: 'Custom calico paw pattern frame for exported cat stickers.',
      category: 'stickerFrame',
      price: 200,
      assetKey: 'assets/images/sticker_frame_calico.png',
    ),
    RewardStoreItem(
      id: 'frame_sakura_cutout',
      name: 'Sakura Petal Frame',
      description: 'Pink floral die-cut sticker frame for saved sightings.',
      category: 'stickerFrame',
      price: 240,
      assetKey: 'assets/images/sticker_frame_sakura.png',
    ),
  ];
}
