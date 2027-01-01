import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lecture11/data/book_cache.dart';
import 'package:lecture11/data/book_repository.dart';
import 'package:lecture11/data/mock_api.dart';
import 'package:lecture11/pages/book_list_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 和页面用例一样，塞一份假数据集进 MockApi，条数自己定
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

Widget _app(MockApi api) {
  return MaterialApp(
    home: BookListPage(
      repository: BookRepository(api: api, cache: BookCache()),
    ),
  );
}

/// 直接挪滚动位置，比模拟手指拖动稳：
/// 拖动会带惯性动画，动画期间一帧一个滚动通知，容易把后面几页连着拉下来。
Future<void> _jumpTo(WidgetTester tester, double offset) async {
  final controller = tester.widget<ListView>(find.byType(ListView)).controller!;
  controller.jumpTo(offset);
  await tester.pump();
}

Future<void> _jumpToBottom(WidgetTester tester) async {
  final controller = tester.widget<ListView>(find.byType(ListView)).controller!;
  await _jumpTo(tester, controller.position.maxScrollExtent);
}

/// 等一次请求（300~600ms）走完。一次 pump 只推一帧，
/// 这里按 100ms 一帧往前推，推到 1.2 秒足够盖住延迟。
Future<void> _waitRequest(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  testWidgets('触底加载下一页：条数从 10 追加到 20，最后一页出「没有更多了」', (tester) async {
    final api = MockApi(bundle: _FakeBundle(_fakeJson(count: 24)));
    await tester.pumpWidget(_app(api));
    await _waitRequest(tester);

    expect(find.text('已加载 10 / 共 24 条'), findsOneWidget);

    // 第一次触底：请求第 2 页，追加 10 条
    await _jumpToBottom(tester);
    await _waitRequest(tester);
    expect(find.text('已加载 20 / 共 24 条'), findsOneWidget);

    // 第二次触底：第 3 页只剩 4 条，追加完就没有下一页了
    await _jumpToBottom(tester);
    await _waitRequest(tester);
    expect(find.text('已加载 24 / 共 24 条'), findsOneWidget);

    // 再挪到底，底部哨兵变成「没有更多了」
    await _jumpToBottom(tester);
    expect(find.textContaining('没有更多了'), findsOneWidget);
  });

  testWidgets('下拉刷新：回到第一页，多余的条数不会留着', (tester) async {
    final api = MockApi(bundle: _FakeBundle(_fakeJson(count: 24)));
    await tester.pumpWidget(_app(api));
    await _waitRequest(tester);

    await _jumpToBottom(tester);
    await _waitRequest(tester);
    expect(find.text('已加载 20 / 共 24 条'), findsOneWidget);

    // 回到顶部，再往下甩一下把刷新圈拉出来
    await _jumpTo(tester, 0);
    await tester.fling(find.byType(ListView), const Offset(0, 300), 1000);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await _waitRequest(tester);
    await tester.pump(const Duration(milliseconds: 500));

    // 刷新是第一页替换整个列表，不是往后追加
    expect(find.text('已加载 10 / 共 24 条'), findsOneWidget);
  });

  testWidgets('第 2 页 500：底部报错，已经拿到的 10 条不丢', (tester) async {
    final api = MockApi(bundle: _FakeBundle(_fakeJson(count: 24)));
    await tester.pumpWidget(_app(api));
    await _waitRequest(tester);
    expect(find.text('已加载 10 / 共 24 条'), findsOneWidget);

    api.fault = MockFault.serverError; // 第 2 页返回 500
    await _jumpToBottom(tester);
    await _waitRequest(tester);

    expect(find.textContaining('这一页没取到'), findsOneWidget);
    expect(find.textContaining('服务端错误'), findsOneWidget);
    expect(find.text('已加载 10 / 共 24 条'), findsOneWidget);

    // 挪回顶部，第一页的数据还在，没被一次失败清空
    await _jumpTo(tester, 0);
    expect(find.text('测试书1'), findsOneWidget);
  });
}
