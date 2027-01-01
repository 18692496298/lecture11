import 'package:flutter/material.dart';

import 'data/mock_api.dart';
import 'pages/book_list_page.dart';

void main() {
  runApp(DataApp());
}

class DataApp extends StatelessWidget {
  const DataApp({super.key});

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
      // 数据源是本地模拟的，没有真接口，所以直接把 api 传给页面
      home: BookListPage(api: MockApi()),
    );
  }
}
