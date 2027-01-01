import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/services.dart' show AssetBundle, rootBundle;

import '../models/book.dart';
import '../models/book_page.dart';
import 'api_failure.dart';

/// 人为造故障的开关：答辩时切一下就能演三态和各类错误，
/// 不用真的去拔网线或者关路由器。
enum MockFault {
  none('正常'),
  offline('断网'),
  timeout('超时'),
  serverError('第 2 页 500'),
  notFound('第 1 页 404'),
  emptyResult('返回空列表');

  const MockFault(this.label);

  final String label;
}

/// 假的接口。数据是课程统一模拟数据集（assets/mock/books.json），
/// 延迟 300~600ms 假装在走网络，按 [fault] 可以返回不同的失败。
class MockApi {
  MockApi({
    AssetBundle? bundle,
    this.fault = MockFault.none,
    this.pageSize = 10,
  }) : _bundle = bundle;

  static const String assetPath = 'assets/mock/books.json';

  final AssetBundle? _bundle;

  /// 演示时用下拉菜单改这个字段，改完点刷新就生效
  MockFault fault;

  /// 一次拿几条，数据集 36 条 → 4 页
  final int pageSize;

  final Random _random = Random();

  /// 数据集只读一次，翻页时不用每页都重新解析整份 JSON
  List<Map<String, dynamic>>? _rawItems;

  /// 300~600ms 的随机延迟，每次都一样太假
  Duration get _latency => Duration(milliseconds: 300 + _random.nextInt(300));

  /// 请求第 [page] 页（从 1 开始）
  Future<BookPage> fetchPage(int page) async {
    await Future<void>.delayed(_latency);

    // 造故障。按页码来的，这样能演「第一页好好的，翻到第二页挂了」
    if (fault == MockFault.offline) {
      throw const NetworkException('连不上服务器，请检查网络连接');
    }
    if (fault == MockFault.timeout) {
      throw TimeoutException('等 5 秒都没响应，请求超时');
    }
    if (fault == MockFault.notFound && page == 1) {
      throw const HttpStatusException(404);
    }
    if (fault == MockFault.serverError && page == 2) {
      throw const HttpStatusException(500);
    }
    if (fault == MockFault.emptyResult && page == 1) {
      return BookPage(items: const <Book>[], page: page, pageSize: pageSize, total: 0);
    }

    final items = await _readItems();
    final start = (page - 1) * pageSize;
    if (start >= items.length) {
      // 越界了就当空页，返回 total 让界面知道「到底有几条」
      return BookPage(items: const <Book>[], page: page, pageSize: pageSize, total: items.length);
    }
    final slice = items.skip(start).take(pageSize).map(Book.fromJson).toList();
    return BookPage(items: slice, page: page, pageSize: pageSize, total: items.length);
  }

  Future<List<Map<String, dynamic>>> _readItems() async {
    final cached = _rawItems;
    if (cached != null) {
      return cached;
    }
    final raw = await (_bundle ?? rootBundle).loadString(assetPath);
    final json = jsonDecode(raw) as Map<String, dynamic>;
    final items = (json['items'] as List<dynamic>).cast<Map<String, dynamic>>();
    _rawItems = items;
    return items;
  }
}
