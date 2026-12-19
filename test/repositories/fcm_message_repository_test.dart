import 'package:flutter_error_redirect/repositories/fcm_message_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/fcm_record_factory.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('FcmMessageRepository (SharedPreferences fallback)', () {
    final repository = FcmMessageRepository.instance;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      await repository.clear();
    });

    test('insert assigns incrementing ids and getAll returns newest first', () async {
      final first = await repository.insert(buildFcmRecord(title: '[A] One'));
      final second = await repository.insert(buildFcmRecord(title: '[A] Two'));

      expect(second.id, isNot(first.id));
      final all = await repository.getAll();
      expect(all.map((r) => r.title), ['[A] Two', '[A] One']);
    });

    test('deleteByTitle removes only matching records', () async {
      await repository.insert(buildFcmRecord(title: '[A] Keep'));
      await repository.insert(buildFcmRecord(title: '[A] Drop'));
      await repository.insert(buildFcmRecord(title: '[A] Drop'));

      await repository.deleteByTitle('[A] Drop');

      final all = await repository.getAll();
      expect(all.map((r) => r.title), ['[A] Keep']);
    });

    test('deleteByIds removes selected ids and ignores an empty list', () async {
      final a = await repository.insert(buildFcmRecord(title: '[A] One'));
      final b = await repository.insert(buildFcmRecord(title: '[A] Two'));
      await repository.insert(buildFcmRecord(title: '[A] Three'));

      await repository.deleteByIds(const []);
      expect(await repository.getAll(), hasLength(3));

      await repository.deleteByIds([a.id!, b.id!]);
      final remaining = await repository.getAll();
      expect(remaining.map((r) => r.title), ['[A] Three']);
    });

    test('clear removes everything', () async {
      await repository.insert(buildFcmRecord(title: '[A] One'));
      await repository.clear();

      expect(await repository.getAll(), isEmpty);
    });
  });
}
