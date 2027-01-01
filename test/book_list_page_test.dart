import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lecture11/data/book_cache.dart';
import 'package:lecture11/data/book_repository.dart';
import 'package:lecture11/data/mock_api.dart';
import 'package:lecture11/pages/book_list_page.dart';
import 'package:lecture11/widgets/book_tile.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 测试里不去读真 assets，塞一份结构一样的假数据集进 MockApi，
/// 条数和字段都能自己定，跑起来也不依赖文件 IO。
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

/// 页面现在要的是仓库（接口 + 缓存），这里给个内存版的缓存和假数据集
Widget _app(MockApi api) {
  return MaterialApp(
    home: BookListPage(
      repository: BookRepository(api: api, cache: BookCache()),
    ),
  );
}

void main() {
  setUp(() {
    // 每个用例都从一个空缓存开始，缓存的效果另有用例专门测
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  testWidgets('三态切换：加载中 → 断网错误 → 关掉故障重试成功', (tester) async {
    final api = MockApi(fault: MockFault.offline, bundle: _FakeBundle(_fakeJson()));

    await tester.pumpWidget(_app(api));

    // 第一帧：请求还没回来，必须是 loading，不能是一片空白
    expect(find.text('正在加载…'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    // 模拟 300~600ms 的延迟走完，这时应该进错误态
    await tester.pump(const Duration(milliseconds: 800));
    expect(find.text('网络断开'), findsOneWidget);
    expect(find.textContaining('连不上服务器'), findsOneWidget);
    expect(find.byType(BookTile), findsNothing);

    // 把故障关掉再点重试：应该先回到 loading，然后出列表
    api.fault = MockFault.none;
    await tester.tap(find.text('重试'));
    await tester.pump();
    expect(find.text('正在加载…'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 800));
    await tester.pump();
    // ListView.builder 只建可见的那几行，所以按标题断言，不数 widget 个数
    expect(find.byType(BookTile), findsWidgets);
    expect(find.text('测试书1'), findsOneWidget);
  });

  testWidgets('请求成功但没数据 → 空态，不是错误态', (tester) async {
    final api = MockApi(fault: MockFault.emptyResult, bundle: _FakeBundle(_fakeJson()));

    await tester.pumpWidget(_app(api));
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pump();

    expect(find.text('暂时没有数据'), findsOneWidget);
    expect(find.text('重试'), findsNothing);
  });

  testWidgets('404 归到「服务端错误」这一类，而且把状态码提示出来', (tester) async {
    final api = MockApi(fault: MockFault.notFound, bundle: _FakeBundle(_fakeJson()));

    await tester.pumpWidget(_app(api));
    await tester.pump(const Duration(milliseconds: 800));

    expect(find.text('服务端错误'), findsOneWidget);
    expect(find.textContaining('404'), findsOneWidget);
  });
}
