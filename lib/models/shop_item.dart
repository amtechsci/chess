enum ShopCategory {
  dailyDeal,
  coinBundle,
  cosmeticPack,
}

class ShopOffer {
  final String id;
  final String title;
  final String subtitle;
  final ShopCategory category;
  final int coinsReward;
  final int gemsReward;
  final int priceCoins;
  final int priceGems;
  final String priceDisplay;
  final String? badgeText;
  final String icon;
  final String? unlockThemeId;
  final String? unlockAvatar;
  final bool isDailyDeal;
  bool isClaimed;

  ShopOffer({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.category,
    this.coinsReward = 0,
    this.gemsReward = 0,
    this.priceCoins = 0,
    this.priceGems = 0,
    required this.priceDisplay,
    this.badgeText,
    required this.icon,
    this.unlockThemeId,
    this.unlockAvatar,
    this.isDailyDeal = false,
    this.isClaimed = false,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'subtitle': subtitle,
      'category': category.index,
      'coinsReward': coinsReward,
      'gemsReward': gemsReward,
      'priceCoins': priceCoins,
      'priceGems': priceGems,
      'priceDisplay': priceDisplay,
      'badgeText': badgeText,
      'icon': icon,
      'unlockThemeId': unlockThemeId,
      'unlockAvatar': unlockAvatar,
      'isDailyDeal': isDailyDeal,
      'isClaimed': isClaimed,
    };
  }

  factory ShopOffer.fromMap(Map<String, dynamic> map) {
    return ShopOffer(
      id: map['id'] ?? '',
      title: map['title'] ?? '',
      subtitle: map['subtitle'] ?? '',
      category: ShopCategory.values[map['category'] ?? 0],
      coinsReward: map['coinsReward'] ?? 0,
      gemsReward: map['gemsReward'] ?? 0,
      priceCoins: map['priceCoins'] ?? 0,
      priceGems: map['priceGems'] ?? 0,
      priceDisplay: map['priceDisplay'] ?? '',
      badgeText: map['badgeText'],
      icon: map['icon'] ?? '🪙',
      unlockThemeId: map['unlockThemeId'],
      unlockAvatar: map['unlockAvatar'],
      isDailyDeal: map['isDailyDeal'] ?? false,
      isClaimed: map['isClaimed'] ?? false,
    );
  }
}
