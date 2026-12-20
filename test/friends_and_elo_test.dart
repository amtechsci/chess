import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:chess_app/models/elo_division.dart';
import 'package:chess_app/services/friends_service.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Elo Divisions Tests', () {
    test('Correctly maps ELO ratings to requested Divisions', () {
      expect(EloDivision.getDivision(200).name, 'Club Hall');
      expect(EloDivision.getDivision(500).name, 'Tactical Pavilion');
      expect(EloDivision.getDivision(1000).name, 'Master’s Salon');
      expect(EloDivision.getDivision(1300).name, 'Grandmaster Citadel');
      expect(EloDivision.getDivision(1800).name, 'Obsidian Sanctuary');
    });

    test('Calculates tier division progress accurately', () {
      // 200 in Club Hall (0-400) -> 0.5
      expect(EloDivision.getProgress(200), closeTo(0.5, 0.01));
      // 600 in Tactical Pavilion (400-800) -> 0.5
      expect(EloDivision.getProgress(600), closeTo(0.5, 0.01));
    });
  });

  group('FriendsService Tests', () {
    test('Provides initial friends with online statuses', () async {
      final service = FriendsService();
      // Allow async load
      await Future.delayed(const Duration(milliseconds: 50));
      expect(service.allFriends.length, greaterThanOrEqualTo(5));
      expect(service.onlineFriends.length, greaterThanOrEqualTo(2));
      expect(service.activeFriends.any((f) => f.name == 'VanguardHero_277'), isTrue);
    });

    test('Adds new friend and toggles favorite', () async {
      final service = FriendsService();
      await Future.delayed(const Duration(milliseconds: 50));

      final success = await service.addFriend(name: 'MagnusSparringPartner', rating: 1550);
      expect(success, isTrue);
      expect(service.isFriend('MagnusSparringPartner'), isTrue);

      final added = service.allFriends.firstWhere((f) => f.name == 'MagnusSparringPartner');
      expect(added.divisionName, 'Grandmaster Citadel');

      await service.toggleFavorite(added.id);
      final favorited = service.allFriends.firstWhere((f) => f.id == added.id);
      expect(favorited.isFavorite, isTrue);

      await service.removeFriend(added.id);
      expect(service.isFriend('MagnusSparringPartner'), isFalse);
    });
  });
}
