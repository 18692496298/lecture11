import 'package:flutter/material.dart';

import '../models/book.dart';

/// 一行书：标题 + 作者/分类/年份，右边挂个评分
class BookTile extends StatelessWidget {
  const BookTile({super.key, required this.book});

  final Book book;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final year = book.year == null ? '年份未知' : '${book.year} 年';
    final rating = book.rating == null ? '暂无评分' : book.rating!.toStringAsFixed(1);

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: theme.colorScheme.primaryContainer,
          child: Text(
            '${book.id}',
            style: theme.textTheme.labelLarge?.copyWith(
              color: theme.colorScheme.onPrimaryContainer,
            ),
          ),
        ),
        title: Text(book.title, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Text(
          '${book.author} · ${book.category} · $year',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.star_rate_rounded, size: 18, color: Colors.amber),
            const SizedBox(width: 2),
            Text(rating, style: theme.textTheme.labelMedium),
          ],
        ),
      ),
    );
  }
}
