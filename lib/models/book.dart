/// 步一：先只解析列表要用的三个字段。
/// 年和评分那些到步二再补，别一开始就想着把所有字段都写全。
class Book {
  const Book({required this.id, required this.title, required this.author});

  final int id;
  final String title;
  final String author;

  factory Book.fromJson(Map<String, dynamic> json) {
    return Book(
      id: json['id'] as int,
      title: json['title'] as String,
      // 数据集里第 18 条没写作者，直接 as String 会整页崩，先兜一下
      author: json['author'] as String? ?? '佚名',
    );
  }
}
