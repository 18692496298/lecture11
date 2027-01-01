import 'book.dart';

/// 一页数据。接口里除了 items 还带页码和总数，
/// 界面靠 [hasMore] 判断要不要显示「没有更多了」。
class BookPage {
  const BookPage({
    required this.items,
    required this.page,
    required this.pageSize,
    required this.total,
  });

  final List<Book> items;
  final int page;
  final int pageSize;
  final int total;

  /// 已经拿到的条数还没到总数，就还有下一页
  bool get hasMore => page * pageSize < total;
}
