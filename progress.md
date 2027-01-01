# 进度报告十一 · 网络访问与异步交互

**年级专业**：计算机科学与技术 2025 级　**学号**：20251060066　**姓名**：姚文婷　**提交周**：第 13 周
**作业**：课堂作业十一 · 案例复现 `data_app`（三态 / 分页刷新 / 缓存先旧后新）
**代码仓库**：https://github.com/18692496298/lecture11
**数据来源**：课程统一模拟数据集（`assets/mock/books.json`），**未调用第三方真实接口**

---

## 一、任务理解

评分单页上，案例复现是「三步三提交」，我把每步的验收标准拆成这样：

| 步骤 | 要求 | 我理解的验收标准 |
|---|---|---|
| 步一 | 拉列表 + 三态 | loading / empty / error / success 四态都能演；错误要分「断网 / 超时 / 服务端返回错误码」三类，每类都能重试 |
| 步二 | 模型化 + 刷新分页 | 七个字段全解，缺字段不崩；下拉刷新是第 1 页替换不是追加；触底加载下一页，页码正确，到底有哨兵 |
| 步三 | 缓存 + 先旧后新 | 冷启动先出缓存（标「来自缓存」）再出网络（标「来自网络」）；**失败绝不写缓存**；列表上要看得出数据是哪来的 |

自主实践五条里，「统一数据集模型化（全部字段＋缺字段兜底）」「加载/错误/空三态」「下拉刷新与上拉加载」
「最近一次结果本地缓存（冷启动有效）」「AI 使用与数据来源标注」正好和上面三步一一对应。

数据合规三条铁律我是这么落的：**数据来源唯一**（只有 `assets/mock/books.json`，没有第二份数据，也没联网去抓）、
**用户数据最小化**（工程里没有任何用户标识、账号、设备信息）、**隐私红线**（没有密码、没有真实姓名手机号、
没有上报接口）。

## 二、环境与工具

- 系统：Windows 11；Flutter 3.35.5（stable）、Dart 3.9.2（`flutter --version` 实测）
- 编辑器 / AI：TraeCode（Trae CN，内置 AI 助手）
- 目标平台：Web（`flutter build web` 必达）+ Windows 桌面，Android 目录也生成了
- 依赖：`shared_preferences 2.5.5`（只用来存缓存），其余都是 SDK 自带 —— 没用 `http`，因为没有真接口
- 验证手段：
  - `flutter analyze` → 目标零 error（实际 `No issues found!`）
  - `flutter test` → 14 条用例
  - `flutter build web` → 在 `X:\lecture11` 构建成功（中文路径的坑见 6.1）

## 三、实现过程

1. `flutter create --platforms=android,web,windows --project-name lecture11 lecture11`，删掉默认计数器模板和 `test/widget_test.dart`。
2. 先写数据层：`assets/mock/books.json` 造 36 条中性书目（有几条**故意缺字段**，用来验证兜底），
   `lib/data/mock_api.dart` 负责读它、加 300~600ms 延迟、按 `MockFault` 造故障。
3. 步一：`lib/data/api_failure.dart` 定义 `FailureKind` 与 `ApiFailure.from()`；`lib/pages/book_list_page.dart` 用
   `ListStatus` 枚举管四态，错误态给分类标签 + 重试。
4. 步二：`lib/models/book.dart` 补全七个字段与 `toJson`，三个 `_asXxx` 做类型容错；`lib/models/book_page.dart` 管一页；
   页面加 `RefreshIndicator` + `ScrollController` 触底加载 + 底部哨兵。
5. 步三：`lib/data/book_cache.dart`（`shared_preferences` 一个键）、`lib/data/book_repository.dart`
   （**只有成功才写缓存**的那句判断就在 `fetchPage` 里）、页面加 `DataSource` 枚举 + `_SourceBadge` + 关于页。
6. 测试：三态 3 条 + 分页 3 条 + 缓存 3 条 + 模型 4 条 + 真数据集 1 条 = 14 条。
7. `flutter analyze` → `No issues found!`；`flutter test` → `All tests passed!`（14 条）；
   `subst X:` 后 `flutter build web` → `√ Built build\web`。
8. 三次提交，信息分别对应「三态 / 模型与分页 / 缓存与来源标注」。

## 四、关键代码

### (1) 错误分类只有一个入口（`lib/data/api_failure.dart`）

```dart
factory ApiFailure.from(Object error) {
  if (error is NetworkException) {
    return ApiFailure(FailureKind.network, error.message);
  }
  if (error is TimeoutException) {
    return const ApiFailure(FailureKind.timeout, '请求超时：等了 5 秒还没返回');
  }
  if (error is HttpStatusException) {
    final msg = switch (error.statusCode) {
      404 => '数据不存在，可能地址写错了（404）',
      500 => '服务器内部出错了，稍后再试（500）',
      _ => '服务端返回了 ${error.statusCode}',
    };
    return ApiFailure(FailureKind.server, msg, statusCode: error.statusCode);
  }
  return ApiFailure(FailureKind.unknown, '出了点没预料到的问题：$error');
}
```

页面里再没有 `if (e is Xxx)` 这种判断，错误分类只在这一处定义。

### (2) 缺字段兜底（`lib/models/book.dart`）

```dart
year: _asInt(json['year']),        // null 就是「不知道」，不填 0
rating: _asDouble(json['rating']),  // 界面显示「暂无评分」
author: _asText(json['author']) ?? '佚名',
category: _asText(json['category']) ?? '未分类',
```

`8` / `8.0` / `"8.5"` 三种写法都能读（`_asInt / _asDouble`），
因为数据是手写的 JSON，混着来太正常了。

### (3) 先旧后新（`_bootLoad()`）

```dart
Future<void> _bootLoad() async {
  final cached = await widget.repository.readCache();
  if (cached != null) {
    setState(() {
      _books = cached.items;
      _source = DataSource.cache;     // 界面标「来自缓存」
      _sourceAt = cached.savedAt;
      _status = ListStatus.success;   // 有数据就不用转圈
    });
  }
  await _loadFirstPage();             // 后新：请求第 1 页，成功就覆盖 + 写缓存
}
```

### (4) 成功才写缓存（`lib/data/book_repository.dart`）

```dart
Future<BookPage> fetchPage(int page) async {
  final result = await api.fetchPage(page);   // 抛异常就直接往上扔，下面一句都不执行
  if (page == 1 && result.items.isNotEmpty) {
    await cache.write(result.items);
  }
  return result;
}
```

### (5) 触底分页的两个闸门（`_onScroll` / `_loadMore`）

```dart
void _onScroll() {
  final position = _scrollController.position;
  if (position.pixels < _lastAppendPixels + 120) return;   // 刚追加过，位置修正不算「用户下滑」
  if (position.pixels >= position.maxScrollExtent - 200) _loadMore();
}

Future<void> _loadMore() async {
  if (_loadingMore || !_hasMore || _status != ListStatus.success) return;
  ...
}
```

## 五、检查点结果

- [x] 三态可演示（含断网重试）：虫子菜单切「断网」→ 错误页 → 切回正常 → 重试成功
- [x] 错误分类：断网 / 超时 / 404 / 500 四类在 `test/book_list_page_test.dart` 与手点里都验过
- [x] 触底分页追加正确：条数 10 → 20 → 30 → 36，最后一行「没有更多了 · 共 36 条」
- [x] 来源标注合规：`_SourceBadge` 显示「来自缓存 · HH:mm:ss」/「来自网络 · HH:mm:ss」
- [x] 失败时缓存未被覆盖：`test/book_cache_test.dart` 第 1 条守着
- [x] 口头解释请求风暴：`_bootFuture` 在 `initState` 里只建一次，`build()` 里没有发请求的代码（README 第五节）
- [x] `flutter analyze`：`No issues found!`
- [x] `flutter test`：`All tests passed!`（14 条）
- [x] `flutter build web`：`√ Built build\web`（在 `X:\lecture11` 里构建）
- [x] 三次提交，信息与三个增量一一对应：`cd46a34`、`ff3ae58`、本提交

## 六、问题与调试

### 6.1 `flutter build web` 在中文路径下报 shader 写不出来

**症状**：`analyze` / `test` 都正常，`build web` 到着色器那步报
`Could not write file to ...\build\web\assets\shaders/ink_sparkle.frag`。

**定位**：前几课遇到过，是 impellerc 对非 ASCII 路径的兼容问题，不是代码问题。
`subst X: "D:\姚文婷\作业文件夹"`，在 `X:\lecture11` 里重新构建，直接 `√ Built build\web`。
提交仍在真实路径下做，只有构建时切到 `X:`。

### 6.2 一次触底把后面几页连着拉光了（真的踩到了）

**症状**：`test/book_paging_test.dart` 第 1 条一开始断言 `已加载 20 / 共 24 条`，实际拿到的是
`已加载 24 / 共 24 条` —— 一次触底把第 2、3 页全拉了。

**定位**：追加完列表高度变大，`ScrollPosition` 会做一次很小的位置修正（实测 304.00 → 304.58），
这次修正也会通知 `_onScroll`；那一刻 `_loadingMore` 已经复位成 `false`，于是又满足「离底部不到 200」，
马上又发了一页。等于自己触发了自己。

**修法**：记一个 `_lastAppendPixels`，追加成功后把当前位置记下来，`_onScroll` 里要求位置比它往下至少 120 像素
才允许再拉下一页。改完 10 → 20 → 24，一次触底只加一页。

### 6.3 测试里 pump 一次不等一次请求

**症状**：`await tester.pump(const Duration(milliseconds: 800))` 之后，界面还停在「正在加载第 2 页…」，
偶尔还报 `A Timer is still pending`。

**定位**：一次 `pump(duration)` 只推进一帧，`Future.delayed` 的回调虽然到点了，
但界面重绘跟不上这次推进；另外我用 `tester.drag` 模拟手指时会带惯性动画，
动画每帧都在发滚动通知，也会把状态搅乱。

**修法**：两处都改掉 —— 测试里写 `_waitRequest()` 按 100ms 一帧往前推 12 次；
滚动改用 `controller.jumpTo(maxScrollExtent)` 直接定位，不带惯性。改完 14 条稳定全绿。

## 七、独立研究（选做）

这次**没做**独立研究任务（请求取消与防抖 / 缓存策略对比 / 错误分类上报落日志）。
原因是必做的三步 + 14 条用例 + Web 构建已经占满时间，与其抄一段结论，不如老实说没做。
只留两个自己观察到的点（不算研究结论）：

- `RefreshIndicator` 的 `onRefresh` 必须返回一个 Future，且要等它完成刷新圈才收起来；
  所以 `_refresh()` 里我在最前面 `await _bootFuture`，避免冷启动和下拉两个请求打架。
- 缓存用 `shared_preferences` 在 Web 上落在 `localStorage`，关掉标签页再开还在，
  所以「先旧后新」在 Web 上也是真能演示的（刷新浏览器就能看到先「来自缓存」后「来自网络」）。

## 八、AI 使用记录

| # | 使用点 | 我提的要求 | 我怎么验证的 |
|---|---|---|---|
| 1 | 工程脚手架、目录划分 | 建 lecture11，`models` / `data` / `pages` / `widgets` 分开，别过度抽象 | `flutter pub get` 通过；`flutter analyze` 0 issue |
| 2 | `MockApi` + 故障开关 | 「没有真接口，读 assets 里的 JSON，延迟 300~600ms，能按页码造 500 / 404 / 断网 / 超时 / 空列表」 | 每种故障都点一遍，文案分类对得上；`test/mock_dataset_test.dart` 保证数据文件本身没坏 |
| 3 | 三态与错误分类 | 「四态枚举；错误分断网、超时、服务端，状态码要给提示」 | 先写 `test/book_list_page_test.dart` 3 条，红 → 改 → 绿 |
| 4 | 触底重复加载 | 「一次触底只加一页」 | 用例第一次跑就发现 10 直接跳 24，加 `_lastAppendPixels` 后停住 |
| 5 | 缓存写入时机 | 「只有成功才能写缓存，失败不能污染」 | 预置旧缓存 + 断网，回读缓存条数与 `savedAt` 都没变 |
| 6 | 测试的等待写法 | 「pump 一次为什么等不到请求」 | 改成按 100ms 推进 + `jumpTo` 代替 `drag`，14 条稳定通过 |
| 7 | 报告与 README 骨架 | 按十节模板和评分点列表 | 文中 analyze / test / build / git 输出都是本机真实结果，截图没做就不放 |

## 九、自评

| 评分点 | 自评 | 依据 |
|---|---|---|
| 统一数据集模型化（全部字段＋缺字段兜底） | 完成 | 七字段 + 三个容错函数，4 条模型用例；数据集真有一条只剩 id 和标题也没崩 |
| 加载 / 错误 / 空三态（齐全且错误可重试） | 完成 | 四态枚举 + 全部可重试；3 条用例 |
| 下拉刷新与上拉加载 | 完成 | `RefreshIndicator` 替换、触底追加、哨兵三态；3 条用例 |
| 最近一次结果本地缓存（冷启动有效） | 完成 | 先旧后新 + 来源标注；失败不写缓存的用例 |
| AI 使用标注与数据来源标注 | 完成 | README 第一、八节；应用内「关于」页也写了 |
| 三步三提交 / 仓库规范 | 完成 | 三次提交信息与三个增量对应，`analyze` 零问题、14 条测试全绿 |

扣分风险：`shots/` 里的截图还没补（目录已建好）；独立研究任务没做（明说没做）；
没有真接口，所以真实网络环境下的超时、DNS 失败这些只能靠模拟。

## 十、一句话收获与下一步

**一句话**：请求会失败，这件事得在**写第一行 UI 之前**就想好 —— 三态、错误分类、缓存写不写，
全是数据层的决定；页面只管「现在该显示哪一态」，代码才好读。

**下一步**：

1. 把 `shots/` 补齐：三态各一张、分页到底的哨兵、来源标注的两张（缓存 / 网络）；
2. 把 `MockApi` 换成真 `http`：`client.get(uri).timeout(...)` + `response.statusCode` 判定，
   顺便试试离开页面时取消请求（`CancelableOperation`）；
3. 给缓存加过期时间（`maxAge`），过期了先显示缓存但标黄「可能已过期」。
