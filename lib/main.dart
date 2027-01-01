import 'package:flutter/material.dart';

import 'data/book_cache.dart';
import 'data/book_repository.dart';
import 'data/mock_api.dart';
import 'pages/book_list_page.dart';

void main() {
  // 缓存要用 shared_preferences，先把 binding 起起来
  WidgetsFlutterBinding.ensureInitialized();

  // 数据源是本地模拟的（assets/mock/books.json），没有真接口
  final repository = BookRepository(api: MockApi(), cache: BookCache());

  runApp(DataApp(repository: repository));
}

class DataApp extends StatelessWidget {
  const DataApp({super.key, required this.repository});

  final BookRepository repository;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'data_app',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorSchemeSeed: const Color(0xFF33618D),
        brightness: Brightness.light,
      ),
      darkTheme: ThemeData(
        colorSchemeSeed: const Color(0xFF33618D),
        brightness: Brightness.dark,
      ),
      home: BookListPage(repository: repository),
    );
  }
}
