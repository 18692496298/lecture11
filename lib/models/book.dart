/// 步二：把 JSON 全部字段都模型化，缺字段各自兜底。
/// 兜底原则：数值缺了给 null（表示「不知道」），文字缺了给一句占位话，
/// 别让一条数据把整个列表带崩。
class Book {
  const Book({
    required this.id,
    required this.title,
    required this.author,
    required this.category,
    required this.year,
    required this.rating,
    required this.brief,
  });

  final int id;
  final String title;
  final String author;
  final String category;

  /// 数据集里有条目没写年份，null 就是「不知道」，不要瞎填 0
  final int? year;
  final double? rating;
  final String brief;

  factory Book.fromJson(Map<String, dynamic> json) {
    return Book(
      id: _asInt(json['id']) ?? -1,
      title: _asText(json['title']) ?? '（标题缺失）',
      author: _asText(json['author']) ?? '佚名',
      category: _asText(json['category']) ?? '未分类',
      year: _asInt(json['year']),
      rating: _asDouble(json['rating']),
      brief: _asText(json['brief']) ?? '',
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'title': title,
      'author': author,
      'category': category,
      'year': year,
      'rating': rating,
      'brief': brief,
    };
  }

  // JSON 里的数字有时候是 8 有时候是 8.0，写死 as int 会炸，转一下
  static int? _asInt(Object? value) {
    if (value is int) {
      return value;
    }
    if (value is double) {
      return value.round();
    }
    if (value is String) {
      return int.tryParse(value);
    }
    return null;
  }

  static double? _asDouble(Object? value) {
    if (value is num) {
      return value.toDouble();
    }
    if (value is String) {
      return double.tryParse(value);
    }
    return null;
  }

  static String? _asText(Object? value) {
    if (value == null) {
      return null;
    }
    final text = value.toString().trim();
    return text.isEmpty ? null : text;
  }
}
