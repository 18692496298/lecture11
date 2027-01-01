import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/services.dart' show AssetBundle, rootBundle;

import '../models/book.dart';
import 'api_failure.dart';

/// 人为造故障的开关：课上的演示站就是这么修一个记一个 commit 的，
/// 这里把它做成下拉菜单，答辩的时候能当场切着看。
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

/// 假的接口：数据是课程统一模拟数据集（assets/mock/books.json），
/// 延迟 300~600ms 模拟网络，可以按 [fault] 返回不同的失败。
class MockApi {
  MockApi({AssetBundle? bundle, this.fault = MockFault.none}) : _bundle = bundle;

  static const String assetPath = 'assets/mock/books.json';

  final AssetBundle? _bundle;

  /// 演示时用下拉菜单改这个字段，改完点重试就生效
  MockFault fault;

  final Random _random = Random();

  /// 300~600ms 的随机延迟，不想每次都一样，太假
  Duration get _latency => Duration(milliseconds: 300 + _random.nextInt(300));

  /// 步一：只要第一页
  Future<List<Book>> fetchFirstPage() async {
    await Future<void>.delayed(_latency);

    switch (fault) {
      case MockFault.offline:
        throw const NetworkException('连不上服务器，请检查网络连接');
      case MockFault.timeout:
        throw TimeoutException('等 5 秒还没响应');
      case MockFault.notFound:
        throw const HttpStatusException(404);
      case MockFault.serverError:
        throw const HttpStatusException(500);
      case MockFault.emptyResult:
        return const <Book>[];
      case MockFault.none:
        break;
    }

    final items = await _readItems();
    return items.take(10).map(Book.fromJson).toList();
  }

  Future<List<Map<String, dynamic>>> _readItems() async {
    final raw = await (_bundle ?? rootBundle).loadString(assetPath);
    final json = jsonDecode(raw) as Map<String, dynamic>;
    return (json['items'] as List<dynamic>).cast<Map<String, dynamic>>();
  }
}
