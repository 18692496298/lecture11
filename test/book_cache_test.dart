import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lecture11/data/book_cache.dart';
import 'package:lecture11/data/book_repository.dart';
import 'package:lecture11/data/mock_api.dart';
import 'package:lecture11/pages/book_list_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeBundle extends CachingAssetBundle {
  _FakeBundle(this.json);

  final String json;

  @override
  Future<ByteData> load(String key) async {
    return ByteData.view(Uint8List.fromList(utf8.encode(json)).buffer);
  }
}

String _fakeJson({int count = 24}) {
  final items = [
    for (var i = 1; i <= count; i++)
      '{"id":$i,"title":"测试书$i","author":"作者$i","category":"测试",'
          '"year":2020,"rating":8.0,"brief":"第$i 条的简介"}',
  ];
  return '{"items":[${items.join(',')}]}';
}

/// 上一次成功时留在本地的缓存（两条「旧书」）
String _cachedPayload({int count = 2}) {
  final items = [
    for (var i = 1; i <= count; i++)
      '{"id":$i,"title":"旧书$i","author":"旧作者","category":"缓存",'
          '"year":2020,"rating":7.0,"brief":"缓存里的第 $i 条"}',
  ];
  return jsonEncode(<String, dynamic>{
    'savedAt': DateTime(2027, 1, 1, 8, 30).toIso8601String(),
    'items': items.map(jsonDecode).toList(),
  });
}

Widget _app(MockApi api, BookCache cache) {
  return MaterialApp(
    home: BookListPage(
      repository: BookRepository(api: api, cache: cache),
    ),
  );
}

/// 等一次请求（300~600ms）走完
Future<void> _waitRequest(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  testWidgets('请求失败时缓存不被覆盖，界面还是上次那份数据', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      BookCache.storageKey: _cachedPayload(),
    });
    final cache = BookCache();

    // 网络是断的
    final api = MockApi(fault: MockFault.offline, bundle: _FakeBundle(_fakeJson()));
    await tester.pumpWidget(_app(api, cache));
    await tester.pump();
    await tester.pump();

    // 缓存先把界面撑起来，并且老实标「来自缓存」
    expect(find.text('旧书1'), findsOneWidget);
    expect(find.textContaining('来自缓存'), findsOneWidget);

    // 网络失败之后，列表还在，缓存里的东西一条都没变
    await _waitRequest(tester);
    expect(find.text('旧书1'), findsOneWidget);
    expect(find.textContaining('来自缓存'), findsOneWidget);

    final saved = await cache.read();
    expect(saved, isNotNull);
    expect(saved!.items.length, 2);
    expect(saved.items.first.title, '旧书1');
    expect(saved.savedAt, DateTime(2027, 1, 1, 8, 30));
  });

  testWidgets('请求成功才写缓存，而且只缓存首屏这一页', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final cache = BookCache();
    final api = MockApi(bundle: _FakeBundle(_fakeJson(count: 24)));

    await tester.pumpWidget(_app(api, cache));
    await _waitRequest(tester);

    final saved = await cache.read();
    expect(saved, isNotNull);
    expect(saved!.items.length, 10); // 一页 10 条
    expect(saved.items.first.title, '测试书1');
  });

  testWidgets('先旧后新：先「来自缓存」，网络回来换成「来自网络」', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      BookCache.storageKey: _cachedPayload(),
    });
    final cache = BookCache();
    final api = MockApi(bundle: _FakeBundle(_fakeJson(count: 24)));

    await tester.pumpWidget(_app(api, cache));
    await tester.pump();
    await tester.pump();
    expect(find.textContaining('来自缓存'), findsOneWidget);
    expect(find.text('旧书1'), findsOneWidget);

    await _waitRequest(tester);

    // 网络覆盖缓存：旧数据消失，来源标注也跟着换
    expect(find.textContaining('来自网络'), findsOneWidget);
    expect(find.textContaining('来自缓存'), findsNothing);
    expect(find.text('旧书1'), findsNothing);
    expect(find.text('测试书1'), findsOneWidget);

    // 覆盖之后缓存里存的是新数据
    final saved = await cache.read();
    expect(saved!.items.first.title, '测试书1');
  });
}
