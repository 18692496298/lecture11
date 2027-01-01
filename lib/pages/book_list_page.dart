import 'package:flutter/material.dart';

import '../data/api_failure.dart';
import '../data/mock_api.dart';
import '../models/book.dart';
import '../widgets/book_tile.dart';

/// 列表的界面状态。用枚举而不是几个 bool 拼，状态之间就不会出现
/// 「既 loading 又 error」这种肉眼看不懂的组合。
enum ListStatus { loading, empty, error, success }

class BookListPage extends StatefulWidget {
  const BookListPage({super.key, required this.api});

  final MockApi api;

  @override
  State<BookListPage> createState() => _BookListPageState();
}

class _BookListPageState extends State<BookListPage> {
  ListStatus _status = ListStatus.loading;
  List<Book> _books = const <Book>[];
  ApiFailure? _failure;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    // 每次重新请求都先回到 loading，「加载中」才看得见
    setState(() {
      _status = ListStatus.loading;
      _failure = null;
    });

    try {
      final books = await widget.api.fetchFirstPage();
      if (!mounted) {
        return;
      }
      setState(() {
        _books = books;
        // 请求成功但一条都没有，是空态，不是错误
        _status = books.isEmpty ? ListStatus.empty : ListStatus.success;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _failure = ApiFailure.from(error);
        _status = ListStatus.error;
      });
    }
  }

  /// 右上角那个调试菜单：答辩时切一下就能演三态
  void _pickFault(MockFault fault) {
    setState(() => widget.api.fault = fault);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('模拟模式：${fault.label}，点右上角刷新重试'),
        duration: const Duration(seconds: 2),
      ),
    );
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
            initialValue: widget.api.fault,
            onSelected: _pickFault,
            itemBuilder: (context) => [
              for (final fault in MockFault.values)
                PopupMenuItem<MockFault>(value: fault, child: Text(fault.label)),
            ],
          ),
          IconButton(
            tooltip: '重新请求',
            onPressed: _load,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: _buildBody(),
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
        return _ErrorView(failure: _failure!, onRetry: _load);
      case ListStatus.empty:
        return _EmptyView(onRetry: _load);
      case ListStatus.success:
        return ListView.builder(
          itemCount: _books.length,
          itemBuilder: (context, index) => BookTile(book: _books[index]),
        );
    }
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
