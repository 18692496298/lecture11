import '../models/book_page.dart';
import 'book_cache.dart';
import 'mock_api.dart';

/// 页面只跟仓库打交道：缓存 + 接口都在这一层组合好。
/// 关键一条：**只有请求成功才写缓存**，抛异常的那条路一个字节都不写，
/// 所以断网 / 500 之后打开应用，看到的还是上一次成功的数据。
class BookRepository {
  BookRepository({required this.api, required this.cache});

  final MockApi api;
  final BookCache cache;

  /// 首屏先读缓存（可能没有，返回 null）
  Future<CachedBooks?> readCache() => cache.read();

  /// 请求某一页。第 1 页成功就顺手把结果写进缓存（列表只缓存首屏那份）
  Future<BookPage> fetchPage(int page) async {
    final result = await api.fetchPage(page);
    if (page == 1 && result.items.isNotEmpty) {
      await cache.write(result.items);
    }
    return result;
  }

  Future<void> clearCache() => cache.clear();
}
