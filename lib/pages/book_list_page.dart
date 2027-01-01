import 'package:flutter/material.dart';

import '../data/api_failure.dart';
import '../data/book_repository.dart';
import '../data/mock_api.dart';
import '../models/book.dart';
import '../models/book_page.dart';
import '../widgets/book_tile.dart';
import 'about_page.dart';

/// 列表的界面状态。用枚举而不是几个 bool 拼，状态之间就不会出现
/// 「既 loading 又 error」这种肉眼看不懂的组合。
enum ListStatus { loading, empty, error, success }

/// 现在屏幕上这批数据是哪来的：缓存 / 网络 / 还没有
enum DataSource { none, cache, network }

class BookListPage extends StatefulWidget {
  const BookListPage({super.key, required this.repository});

  final BookRepository repository;

  @override
  State<BookListPage> createState() => _BookListPageState();
}

class _BookListPageState extends State<BookListPage> {
  final ScrollController _scrollController = ScrollController();

  ListStatus _status = ListStatus.loading;
  List<Book> _books = const <Book>[];
  ApiFailure? _failure;

  DataSource _source = DataSource.none;

  /// 这批数据的到手时间，标在「来自缓存 / 来自网络」后面
  DateTime? _sourceAt;

  int _page = 0;
  int _total = 0;
  bool _hasMore = false;

  /// 上拉那一页正在请求，用它挡住重复请求
  bool _loadingMore = false;

  /// 上拉失败的错误，显示在列表底部，不影响上面已经拿到的数据
  ApiFailure? _moreFailure;

  /// 上一次追加成功时的滚动位置。追加完页面高度会变，滚动位置会被轻微修正，
  /// 那个修正也会通知监听器 —— 不挡一下的话一次触底能把剩下几页连着拉光。
  double _lastAppendPixels = 0;

  /// 首屏那一轮请求只走一次。课上说的「请求风暴」就是在 build 里直接发请求，
  /// 一帧发一次；这里把 Future 存在 state 里，谁要用就 await 同一个 Future。
  Future<void>? _bootFuture;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    _bootFuture = _bootLoad();
  }

  @override
  void dispose() {
    _scrollController
      ..removeListener(_onScroll)
      ..dispose();
    super.dispose();
  }

  /// 冷启动的顺序：先拿缓存把界面撑起来（标「来自缓存」），
  /// 再请求网络，成功了覆盖界面并写回缓存（标「来自网络」）。
  Future<void> _bootLoad() async {
    final cached = await widget.repository.readCache();
    if (!mounted) {
      return;
    }
    if (cached != null) {
      setState(() {
        _books = cached.items;
        _page = 1;
        _total = cached.items.length;
        // 缓存只有首屏这一页，到底还有没有下一页得等网络回来才知道，
        // 先别急着显示「没有更多了」
        _hasMore = false;
        _source = DataSource.cache;
        _sourceAt = cached.savedAt;
        _status = ListStatus.success;
      });
    }
    // 后新：不管有没有缓存，都去请求一次第一页
    await _loadFirstPage();
  }

  /// 触底就加载下一页。留 200 像素余量，别等真的滑到底才发请求
  void _onScroll() {
    if (!_scrollController.hasClients) {
      return;
    }
    final position = _scrollController.position;
    // 位置没往下走够 120 像素就别再拉下一页了，见 _lastAppendPixels 的注释
    if (position.pixels < _lastAppendPixels + 120) {
      return;
    }
    if (position.pixels >= position.maxScrollExtent - 200) {
      _loadMore();
    }
  }

  /// 请求第一页：缓存兜住界面时不要整页转圈，直接静默替换
  Future<void> _loadFirstPage() async {
    if (_books.isEmpty) {
      setState(() {
        _status = ListStatus.loading;
        _failure = null;
      });
    } else {
      setState(() => _moreFailure = null);
    }

    try {
      final first = await widget.repository.fetchPage(1);
      if (!mounted) {
        return;
      }
      setState(() {
        _applyFirstPage(first);
        _source = DataSource.network;
        _sourceAt = DateTime.now();
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      final failure = ApiFailure.from(error);
      if (_books.isNotEmpty) {
        // 界面已经被缓存撑着了，这时候失败只提示一句，别把好好的列表清空
        setState(() => _moreFailure = failure);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('更新失败 · ${failure.label}，现在显示的是本地缓存'),
          ),
        );
      } else {
        setState(() {
          _failure = failure;
          _status = ListStatus.error;
        });
      }
    }
  }

  /// 下拉刷新：不整页转圈，拿到新数据直接替换
  Future<void> _refresh() async {
    // 冷启动那一轮要是还没结束，就先等它，不然等于同一页发两次请求
    await _bootFuture;
    try {
      final first = await widget.repository.fetchPage(1);
      if (!mounted) {
        return;
      }
      setState(() {
        _applyFirstPage(first);
        _source = DataSource.network;
        _sourceAt = DateTime.now();
        _moreFailure = null;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      // 刷新失败时列表里还有旧数据，别把它换成一整页错误
      final failure = ApiFailure.from(error);
      setState(() => _moreFailure = failure);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('刷新失败 · ${failure.label}：${failure.message}')),
      );
    }
  }

  void _applyFirstPage(BookPage first) {
    _books = first.items;
    _page = first.page;
    _total = first.total;
    _hasMore = first.hasMore;
    // 请求成功但一条都没有，是空态，不是错误
    _status = first.items.isEmpty ? ListStatus.empty : ListStatus.success;
    _failure = null;
  }

  /// 触底加载下一页：追加，不替换
  Future<void> _loadMore() async {
    if (_loadingMore || !_hasMore || _status != ListStatus.success) {
      return;
    }
    setState(() {
      _loadingMore = true;
      _moreFailure = null;
    });

    try {
      final next = await widget.repository.fetchPage(_page + 1);
      if (!mounted) {
        return;
      }
      setState(() {
        _books = <Book>[..._books, ...next.items];
        _page = next.page;
        _total = next.total;
        _hasMore = next.hasMore;
        _loadingMore = false;
        _lastAppendPixels = _scrollController.hasClients
            ? _scrollController.position.pixels
            : 0;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _moreFailure = ApiFailure.from(error);
        _loadingMore = false;
      });
    }
  }

  /// 右上角那个调试菜单：答辩时切一下就能演三态
  void _pickFault(MockFault fault) {
    setState(() => widget.repository.api.fault = fault);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('模拟模式：${fault.label}，点右上角刷新重试'),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  /// 标题下面那行条数。缓存状态时说明白「这是缓存」，别让人以为是最新的
  String? get _countText {
    if (_status != ListStatus.success) {
      return null;
    }
    if (_source == DataSource.cache) {
      return '缓存 ${_books.length} 条，正在获取最新…';
    }
    return '已加载 ${_books.length} / 共 $_total 条';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('课堂图书列表'),
        actions: [
          PopupMenuButton<MockFault>(
            tooltip: '模拟故障（演示用）',
            icon: const Icon(Icons.bug_report_outlined),
            initialValue: widget.repository.api.fault,
            onSelected: _pickFault,
            itemBuilder: (context) => [
              for (final fault in MockFault.values)
                PopupMenuItem<MockFault>(value: fault, child: Text(fault.label)),
            ],
          ),
          IconButton(
            tooltip: '重新请求第一页',
            onPressed: _loadFirstPage,
            icon: const Icon(Icons.refresh),
          ),
          IconButton(
            tooltip: '关于',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (context) => const AboutPage()),
            ),
            icon: const Icon(Icons.info_outline),
          ),
        ],
        // 数据来源 + 条数，固定贴在标题下面，滚到哪都看得见
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(34),
          child: _buildInfoBar(),
        ),
      ),
      body: _buildBody(),
    );
  }

  Widget _buildInfoBar() {
    final theme = Theme.of(context);
    final count = _countText;
    return SizedBox(
      height: 34,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Row(
          children: [
            if (_source != DataSource.none)
              _SourceBadge(source: _source, at: _sourceAt),
            const Spacer(),
            if (count != null)
              Text(count, style: theme.textTheme.labelSmall),
          ],
        ),
      ),
    );
  }

  Widget _buildBody() {
    switch (_status) {
      case ListStatus.loading:
        return const Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(),
              SizedBox(height: 12),
              Text('正在加载…'),
            ],
          ),
        );
      case ListStatus.error:
        return _ErrorView(failure: _failure!, onRetry: _loadFirstPage);
      case ListStatus.empty:
        return _EmptyView(onRetry: _loadFirstPage);
      case ListStatus.success:
        return RefreshIndicator(
          onRefresh: _refresh,
          child: ListView.builder(
            controller: _scrollController,
            // 列表短的时候也能下拉，不然刷新手势出不来
            physics: const AlwaysScrollableScrollPhysics(),
            // 最后多一项放「加载更多 / 没有更多了」那一行
            itemCount: _books.length + 1,
            itemBuilder: (context, index) {
              if (index == _books.length) {
                return _buildFooter();
              }
              return BookTile(book: _books[index]);
            },
          ),
        );
    }
  }

  /// 列表底部那一行：分页的哨兵
  Widget _buildFooter() {
    final theme = Theme.of(context);

    if (_source == DataSource.cache) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 20),
        child: Center(
          child: Text(
            '以上是本地缓存，最新数据正在路上…',
            style: theme.textTheme.bodySmall?.copyWith(color: theme.hintColor),
          ),
        ),
      );
    }

    if (_loadingMore) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            const SizedBox(width: 8),
            Text('正在加载第 ${_page + 1} 页…', style: theme.textTheme.bodySmall),
          ],
        ),
      );
    }

    final failure = _moreFailure;
    if (failure != null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
        child: Column(
          children: [
            Text(
              '这一页没取到 · ${failure.label}',
              style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.error),
            ),
            Text(failure.message, style: theme.textTheme.bodySmall),
            TextButton.icon(
              onPressed: _loadMore,
              icon: const Icon(Icons.refresh, size: 18),
              label: const Text('重试这一页'),
            ),
          ],
        ),
      );
    }

    if (!_hasMore) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 20),
        child: Center(
          child: Text(
            '— 没有更多了 · 共 $_total 条 —',
            style: theme.textTheme.bodySmall?.copyWith(color: theme.hintColor),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 20),
      child: Center(
        child: Text(
          '上拉加载更多（第 ${_page + 1} 页）',
          style: theme.textTheme.bodySmall?.copyWith(color: theme.hintColor),
        ),
      ),
    );
  }
}

/// 「来自缓存 / 来自网络」那个小标签
class _SourceBadge extends StatelessWidget {
  const _SourceBadge({required this.source, required this.at});

  final DataSource source;
  final DateTime? at;

  String _timeText() {
    final time = at;
    if (time == null) {
      return '';
    }
    final h = time.hour.toString().padLeft(2, '0');
    final m = time.minute.toString().padLeft(2, '0');
    final s = time.second.toString().padLeft(2, '0');
    return ' · $h:$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final fromCache = source == DataSource.cache;
    final label = fromCache ? '来自缓存' : '来自网络';
    final color = fromCache ? theme.colorScheme.tertiary : theme.colorScheme.primary;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            fromCache ? Icons.sd_storage_outlined : Icons.cloud_done_outlined,
            size: 14,
            color: color,
          ),
          const SizedBox(width: 4),
          Text(
            '$label${_timeText()}',
            style: theme.textTheme.labelSmall?.copyWith(color: color),
          ),
        ],
      ),
    );
  }
}

/// 错误态：分类标签 + 一句人话 + 重试按钮
class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.failure, required this.onRetry});

  final ApiFailure failure;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cloud_off, size: 56, color: theme.colorScheme.error),
            const SizedBox(height: 12),
            Chip(
              avatar: Icon(
                Icons.warning_amber_rounded,
                size: 18,
                color: theme.colorScheme.onErrorContainer,
              ),
              backgroundColor: theme.colorScheme.errorContainer,
              label: Text(failure.label),
            ),
            const SizedBox(height: 12),
            Text(
              failure.message,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text('重试'),
            ),
          ],
        ),
      ),
    );
  }
}

/// 空态：请求是成功的，只是没数据，别跟错误混在一起
class _EmptyView extends StatelessWidget {
  const _EmptyView({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.inbox_outlined, size: 56, color: Theme.of(context).hintColor),
          const SizedBox(height: 12),
          const Text('暂时没有数据'),
          const SizedBox(height: 6),
          Text(
            '请求是成功的，只是列表里一条也没有',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 20),
          OutlinedButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh),
            label: const Text('再请求一次'),
          ),
        ],
      ),
    );
  }
}
