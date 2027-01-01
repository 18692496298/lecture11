import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/book.dart';

/// 缓存里的东西：上次成功拿到的那一页，加一个存下来的时间
class CachedBooks {
  const CachedBooks({required this.items, required this.savedAt});

  final List<Book> items;
  final DateTime savedAt;
}

/// 最近一次成功结果存本地，冷启动能先拿它撑住界面。
/// 只用 shared_preferences 存一个键，量级就是「首屏一页」，不需要数据库。
class BookCache {
  static const String storageKey = 'books_cache_v1';

  Future<CachedBooks?> read() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(storageKey);
    if (raw == null || raw.isEmpty) {
      return null;
    }
    try {
      final json = jsonDecode(raw) as Map<String, dynamic>;
      final items = (json['items'] as List<dynamic>)
          .cast<Map<String, dynamic>>()
          .map(Book.fromJson)
          .toList();
      final savedAt = DateTime.tryParse(json['savedAt'] as String? ?? '');
      if (items.isEmpty || savedAt == null) {
        return null;
      }
      return CachedBooks(items: items, savedAt: savedAt);
    } catch (_) {
      // 存坏了就当没有，别让一条脏缓存把冷启动卡死
      return null;
    }
  }

  /// 只有请求成功的时候才调用它 —— 失败绝不能写，否则旧的好数据被脏数据顶掉
  Future<void> write(List<Book> items, {DateTime? savedAt}) async {
    final prefs = await SharedPreferences.getInstance();
    final payload = <String, dynamic>{
      'savedAt': (savedAt ?? DateTime.now()).toIso8601String(),
      'items': items.map((book) => book.toJson()).toList(),
    };
    await prefs.setString(storageKey, jsonEncode(payload));
  }

  Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(storageKey);
  }
}
