import 'package:flutter/material.dart';

/// 关于页：把数据来源、三态、缓存策略写在应用里，答辩时不用翻 README
class AboutPage extends StatelessWidget {
  const AboutPage({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('关于这个示例')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _section(context, '数据来源', [
            '数据来源：课程统一模拟数据集（assets/mock/books.json），未调用第三方真实接口。',
            '本地 MockApi 读这份 JSON，模拟 300~600ms 网络延迟，并按需要人为返回 404 / 500 / 超时 / 断网。',
            '数据集是公开的书目信息（书名、作者、分类、年份、评分、简介），不含任何用户个人数据。',
          ]),
          _section(context, '三态与错误分类', [
            '加载中：转圈 +「正在加载…」；',
            '错误：按「网络断开 / 请求超时 / 服务端错误」分类显示，都带重试；',
            '空态：请求成功但没数据，跟错误分开；',
            '状态码：404 说资源不存在，500 说服务器出错，200 才正常渲染。',
          ]),
          _section(context, '缓存策略（先旧后新）', [
            '冷启动先用本地缓存渲染，标「来自缓存」；',
            '随后请求第一页，成功了覆盖界面并写回缓存，标「来自网络」；',
            '只有请求成功才写缓存——失败不动缓存，断网重启还是上次那份好数据。',
          ]),
          _section(context, '分页', [
            '每页 10 条，触底（离底部 200 像素内）自动加载下一页；',
            '页码存在 state 里，追加而不是替换；',
            '到底了底部显示「没有更多了」，不认识的空页不硬塞。',
          ]),
          const SizedBox(height: 8),
          Text(
            '课堂作业十一 · 移动应用软件开发实训',
            style: theme.textTheme.bodySmall?.copyWith(color: theme.hintColor),
          ),
        ],
      ),
    );
  }

  Widget _section(BuildContext context, String title, List<String> lines) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: theme.textTheme.titleMedium),
          const SizedBox(height: 6),
          for (final line in lines)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text('· $line', style: theme.textTheme.bodyMedium),
            ),
        ],
      ),
    );
  }
}
