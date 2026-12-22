import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/shop_item.dart';
import 'auth_service.dart';

class ShopService extends ChangeNotifier {
  static final ShopService _instance = ShopService._internal();
  factory ShopService() => _instance;

  final Set<String> _claimedDealsToday = {};
  static const String _shopDealsPrefKey = 'chess_shop_claimed_deals';
  static const String _shopDatePrefKey = 'chess_shop_deals_date';

  ShopService._internal() {
    _initDeals();
  }

  Duration get timeUntilRefresh {
    final now = DateTime.now();
    final tomorrow = DateTime(now.year, now.month, now.day + 1);
    return tomorrow.difference(now);
  }

  String get countdownString {
    final diff = timeUntilRefresh;
    final hours = diff.inHours.toString().padLeft(2, '0');
    final minutes = (diff.inMinutes % 60).toString().padLeft(2, '0');
    final seconds = (diff.inSeconds % 60).toString().padLeft(2, '0');
    return '${hours}h ${minutes}m ${seconds}s';
  }

  Future<void> _initDeals() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final todayStr = DateTime.now().toIso8601String().substring(0, 10);
      final savedDate = prefs.getString(_shopDatePrefKey);

      if (savedDate == todayStr) {
        final list = prefs.getStringList(_shopDealsPrefKey) ?? [];
        _claimedDealsToday.addAll(list);
      } else {
        await prefs.setString(_shopDatePrefKey, todayStr);
        await prefs.setStringList(_shopDealsPrefKey, []);
        _claimedDealsToday.clear();
      }
    } catch (e) {
      debugPrint('[ShopService] Error loading shop deals: $e');
    }
    notifyListeners();
  }

  Future<void> _saveClaimedDeals() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final todayStr = DateTime.now().toIso8601String().substring(0, 10);
      await prefs.setString(_shopDatePrefKey, todayStr);
      await prefs.setStringList(_shopDealsPrefKey, _claimedDealsToday.toList());
    } catch (e) {
      debugPrint('[ShopService] Error saving shop deals: $e');
    }
  }

  List<ShopOffer> get dailyDeals => [
        ShopOffer(
          id: 'deal_daily_free',
          title: 'Daily Free Gift',
          subtitle: '+150 Coins & +30 XP bonus',
          category: ShopCategory.dailyDeal,
          coinsReward: 150,
          priceDisplay: 'FREE',
          badgeText: 'FREE',
          icon: '🎁',
          isDailyDeal: true,
          isClaimed: _claimedDealsToday.contains('deal_daily_free'),
        ),
        ShopOffer(
          id: 'deal_tactician_cache',
          title: "Tactician's Cache",
          subtitle: '500 Coins for only 15 Gems',
          category: ShopCategory.dailyDeal,
          coinsReward: 500,
          priceGems: 15,
          priceDisplay: '💎 15',
          badgeText: '50% OFF',
          icon: '📦',
          isDailyDeal: true,
          isClaimed: _claimedDealsToday.contains('deal_tactician_cache'),
        ),
        ShopOffer(
          id: 'deal_royal_mystery',
          title: 'Royal Fortune Chest',
          subtitle: '1,200 Coins + 25 Gems',
          category: ShopCategory.dailyDeal,
          coinsReward: 1200,
          gemsReward: 25,
          priceCoins: 600,
          priceDisplay: '🪙 600',
          badgeText: 'HOT DEAL',
          icon: '👑',
          isDailyDeal: true,
          isClaimed: _claimedDealsToday.contains('deal_royal_mystery'),
        ),
      ];

  List<ShopOffer> get coinBundles => [
        ShopOffer(
          id: 'bundle_pouch',
          title: 'Pawn Pouch',
          subtitle: '500 Gold Coins',
          category: ShopCategory.coinBundle,
          coinsReward: 500,
          priceGems: 25,
          priceDisplay: '💎 25',
          badgeText: 'STARTER',
          icon: '🪙',
        ),
        ShopOffer(
          id: 'bundle_coffer',
          title: "Knight's Coffer",
          subtitle: '1,200 Gold Coins (+10% Bonus)',
          category: ShopCategory.coinBundle,
          coinsReward: 1200,
          priceGems: 50,
          priceDisplay: '💎 50',
          badgeText: 'POPULAR',
          icon: '💰',
        ),
        ShopOffer(
          id: 'bundle_vault',
          title: "Bishop's Vault",
          subtitle: '2,800 Gold Coins (+20% Bonus)',
          category: ShopCategory.coinBundle,
          coinsReward: 2800,
          priceGems: 100,
          priceDisplay: '💎 100',
          badgeText: 'VALUE',
          icon: '🏛️',
        ),
        ShopOffer(
          id: 'bundle_treasury',
          title: "Queen's Treasury",
          subtitle: '6,500 Gold Coins (+35% Bonus)',
          category: ShopCategory.coinBundle,
          coinsReward: 6500,
          priceGems: 200,
          priceDisplay: '💎 200',
          badgeText: 'BEST VALUE',
          icon: '💎',
        ),
        ShopOffer(
          id: 'bundle_hoard',
          title: "King's Hoard",
          subtitle: '15,000 Gold Coins (+50% Bonus)',
          category: ShopCategory.coinBundle,
          coinsReward: 15000,
          priceGems: 400,
          priceDisplay: '💎 400',
          badgeText: 'LEGENDARY',
          icon: '👑',
        ),
      ];

  List<ShopOffer> get cosmeticPacks => [
        ShopOffer(
          id: 'pack_cyber_neon',
          title: 'Cyber Synth Pack',
          subtitle: 'Cyber Neon Theme + ⚡ Thunder Avatar + 500 Coins',
          category: ShopCategory.cosmeticPack,
          coinsReward: 500,
          priceGems: 60,
          priceDisplay: '💎 60',
          badgeText: 'SPECIAL',
          icon: '⚡',
          unlockThemeId: 'cyber_neon',
          unlockAvatar: '⚡',
        ),
        ShopOffer(
          id: 'pack_royal_dynasty',
          title: 'Imperial Dynasty Pack',
          subtitle: 'Royal Marble Theme + 👑 Crown Avatar + 800 Coins',
          category: ShopCategory.cosmeticPack,
          coinsReward: 800,
          priceGems: 50,
          priceDisplay: '💎 50',
          badgeText: 'EXCLUSIVE',
          icon: '👑',
          unlockThemeId: 'royal_marble',
          unlockAvatar: '👑',
        ),
        ShopOffer(
          id: 'pack_beast_masters',
          title: 'Beast Legends Pack',
          subtitle: '🦁 Lion & 🐉 Dragon Avatars + 1,000 Coins',
          category: ShopCategory.cosmeticPack,
          coinsReward: 1000,
          priceGems: 40,
          priceDisplay: '💎 40',
          badgeText: 'LIMITED',
          icon: '🦁',
          unlockAvatar: '🦁',
        ),
      ];

  Future<bool> purchaseOffer(ShopOffer offer, AuthService auth) async {
    final user = auth.currentUser;

    // Check if daily deal already claimed
    if (offer.isDailyDeal && _claimedDealsToday.contains(offer.id)) {
      return false;
    }

    // With a server account the server checks the price and pays out, and
    // the profile it sends back is what the app shows.
    if (auth.hasServerAccount) {
      final result = await auth.buyShopOffer(offer.id);
      final alreadyTaken = result.code == 'already_claimed';
      if (offer.isDailyDeal && (result.ok || alreadyTaken)) {
        _claimedDealsToday.add(offer.id);
        await _saveClaimedDeals();
        notifyListeners();
      }
      return result.ok;
    }

    // Verify balances
    if (offer.priceGems > 0 && user.gems < offer.priceGems) {
      return false;
    }
    if (offer.priceCoins > 0 && user.coins < offer.priceCoins) {
      return false;
    }

    // Deduct cost
    if (offer.priceGems > 0) {
      await auth.spendGems(offer.priceGems);
    }
    if (offer.priceCoins > 0) {
      await auth.spendCoins(offer.priceCoins);
    }

    // Grant rewards
    if (offer.coinsReward > 0) {
      await auth.addCoins(offer.coinsReward);
    }
    if (offer.gemsReward > 0) {
      await auth.addGems(offer.gemsReward);
    }
    if (offer.unlockThemeId != null) {
      await auth.buyTheme(offer.unlockThemeId!, 0);
      await auth.equipTheme(offer.unlockThemeId!);
    }
    if (offer.unlockAvatar != null) {
      await auth.updateProfile(avatar: offer.unlockAvatar);
    }

    // Mark daily deal as claimed
    if (offer.isDailyDeal) {
      _claimedDealsToday.add(offer.id);
      await _saveClaimedDeals();
    }

    notifyListeners();
    return true;
  }
}
