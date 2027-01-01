import 'package:flutter_test/flutter_test.dart';
import 'package:lecture11/models/book.dart';

void main() {
  test('字段齐全时原样解析', () {
    final book = Book.fromJson(const <String, dynamic>{
      'id': 1,
      'title': '算法导论',
      'author': 'Thomas H. Cormen',
      'category': '算法',
      'year': 2009,
      'rating': 9.3,
      'brief': '算法教材',
    });

    expect(book.id, 1);
    expect(book.title, '算法导论');
    expect(book.author, 'Thomas H. Cormen');
    expect(book.year, 2009);
    expect(book.rating, 9.3);
  });

  test('缺字段兜底：不崩，也不瞎填', () {
    // 数据集里确实有这种条目：没写年、没写评分、没写作者
    final book = Book.fromJson(const <String, dynamic>{'id': 30, 'title': '移动应用开发实践手册'});

    expect(book.id, 30);
    expect(book.title, '移动应用开发实践手册');
    expect(book.author, '佚名');
    expect(book.category, '未分类');
    expect(book.year, isNull); // 不知道就是 null，不要填 0
    expect(book.rating, isNull);
    expect(book.brief, '');
  });

  test('数字类型不一致也能读：8.0 当 int、字符串数字都认', () {
    final book = Book.fromJson(const <String, dynamic>{
      'id': '12',
      'title': 'Effective Java',
      'year': 2017.0,
      'rating': '8.5',
    });

    expect(book.id, 12);
    expect(book.year, 2017);
    expect(book.rating, 8.5);
  });

  test('toJson 转回去还能再读出来（缓存就靠这一对）', () {
    const source = <String, dynamic>{
      'id': 7,
      'title': '编译原理',
      'author': 'Alfred V. Aho',
      'category': '编译',
      'year': 2006,
      'rating': 8.1,
      'brief': '龙书',
    };

    final again = Book.fromJson(Book.fromJson(source).toJson());

    expect(again.id, 7);
    expect(again.title, '编译原理');
    expect(again.year, 2006);
    expect(again.rating, 8.1);
    expect(again.brief, '龙书');
  });
}
