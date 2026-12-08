import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:link_timer/main.dart';

void main() {
  test('URI сохраняет параметры и фрагмент, отклоняет неверный ввод', () {
    const value = 'demo://profile/42?q=a%26b#details';
    expect(destination(' $value ').toString(), value);
    expect(destination('https://example.org/a'), isNotNull);
    for (final raw in [
      '',
      'example.org',
      'https:///bad',
      'two words',
      'file:///local',
    ]) {
      expect(destination(raw), isNull);
    }
  });

  Future<void> start(WidgetTester t, Future<bool> Function(Uri) open) async {
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pumpWidget(LinkTimer(open: open, now: t.binding.clock.now));
    await t.enterText(find.byType(TextFormField).first, 'demo://profile?id=42');
    await t.enterText(find.byType(TextFormField).last, '2');
    await t.tap(find.text('Запустить таймер'));
    await t.pump();
  }

  testWidgets('Переходит один раз после задержки', (t) async {
    final urls = <Uri>[];
    await start(t, (uri) async {
      urls.add(uri);
      return true;
    });
    await t.pump(const Duration(seconds: 1));
    expect(find.text('00:01'), findsOneWidget);
    expect(urls, isEmpty);
    await t.pump(const Duration(seconds: 1));
    await t.pump(const Duration(seconds: 10));
    expect(urls.map((u) => u.toString()), ['demo://profile?id=42']);
    expect(find.text('Ссылка передана системе.'), findsOneWidget);
  });

  testWidgets('Отмена снимает запланированный переход', (t) async {
    var count = 0;
    await start(t, (_) async {
      count++;
      return true;
    });
    await t.tap(find.text('Отменить таймер'));
    await t.pump(const Duration(seconds: 3));
    expect(count, 0);
    expect(find.text('Таймер отменён.'), findsOneWidget);
  });

  testWidgets('Просроченный таймер срабатывает при возврате', (t) async {
    var count = 0;
    await start(t, (_) async {
      count++;
      return true;
    });
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await t.pump(const Duration(seconds: 5));
    expect(count, 0);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pump();
    expect(count, 1);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pump();
    expect(count, 1);
  });

  for (final throws in [true, false]) {
    testWidgets('Неудачный запуск (исключение $throws) разрешает повтор', (
      t,
    ) async {
      await start(t, (_) async {
        if (throws) throw StateError('unavailable');
        return false;
      });
      await t.pump(const Duration(seconds: 2));
      await t.pump();
      expect(find.textContaining('Не удалось открыть ссылку'), findsOneWidget);
      expect(find.text('Запустить таймер'), findsOneWidget);
    });
  }

  testWidgets('По умолчанию через 10 секунд открывается lka://pay', (t) async {
    final opened = <Uri>[];
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pumpWidget(
      LinkTimer(
        now: t.binding.clock.now,
        open: (uri) async {
          opened.add(uri);
          return true;
        },
      ),
    );
    expect(find.text('lka://pay'), findsOneWidget);
    await t.tap(find.text('Запустить таймер'));
    await t.pump(const Duration(seconds: 9));
    expect(opened, isEmpty);
    await t.pump(const Duration(seconds: 1));
    expect(opened, [Uri.parse('lka://pay')]);
  });

  testWidgets('Невалидная форма не запускает таймер', (t) async {
    await t.pumpWidget(const LinkTimer());
    await t.enterText(find.byType(TextFormField).first, '');
    await t.enterText(find.byType(TextFormField).last, '0');
    await t.tap(find.text('Запустить таймер'));
    await t.pump();
    expect(find.textContaining('Введите ссылку со схемой'), findsOneWidget);
    expect(find.text('Введите от 1 до 86 400 секунд'), findsOneWidget);
    expect(find.text('Отменить таймер'), findsNothing);
  });
}
