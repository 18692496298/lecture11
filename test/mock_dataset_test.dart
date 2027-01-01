import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lecture11/data/mock_api.dart';
import 'package:lecture11/models/book.dart';

/// 别的用例都用假数据集跑得快，这一条专门读真的 assets，
/// 免得数据集被改坏了（少个逗号之类）却没人发现。
void main() {
  testWidgets('真数据集读得出来，36 条全部能解析', (tester) async {
    final raw = await rootBundle.loadString(MockApi.assetPath);
    final json = jsonDecode(raw) as Map<String, dynamic>;
    final items = (json['items'] as List<dynamic>).cast<Map<String, dynamic>>();

    expect(items.length, 36);

    final books = items.map(Book.fromJson).toList();
    expect(books.first.title, '算法导论');
    // 一条都不该兜到「标题缺失」，兜到了说明数据文件坏了
    expect(books.where((book) => book.title == '（标题缺失）'), isEmpty);

    // 第 30 条只有 id 和标题，其余字段全靠兜底
    final bare = books.firstWhere((book) => book.id == 30);
    expect(bare.title, '移动应用开发实践手册');
    expect(bare.author, '佚名');
    expect(bare.category, '未分类');
    expect(bare.year, isNull);
    expect(bare.rating, isNull);
  });
}
