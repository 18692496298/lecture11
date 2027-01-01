# lecture11 · data_app（课堂作业十一）

移动应用软件开发实训 · 第 13 周「网络访问与异步交互」课堂作业。
课堂案例 `data_app` 的复现，按实践指南十一分三步提交：

| 提交 | 做了什么 |
|---|---|
| `feat: list with loading/error/empty states` | 拉列表 + 三态 + 错误分类 + 模拟故障开关 |
| `feat: typed model with refresh and paging` | 强类型模型（缺字段兜底）+ 下拉刷新 + 触底分页 |
| `feat: cache first then network, with source badge` | 缓存先旧后新 + 来源标注 + 关于页 |

## 一、数据来源（先说清楚）

**数据来源：课程统一模拟数据集（`assets/mock/books.json`），未调用第三方真实接口。**

课程没有发真实接口地址，所以用一个本地 `MockApi`（`lib/data/mock_api.dart`）读 assets 里的 JSON（36 条中性书目），
模拟 300~600ms 网络延迟，并支持人为制造故障，方便当场演示三态。
数据只有书名、作者、分类、年份、评分、简介这类公开信息，**不含任何用户个人数据**；
工程里没有密钥、密码、真实账号，也没有任何上报 / 埋点代码。

## 二、步一：列表 + 三态

`lib/pages/book_list_page.dart`，状态用一个枚举管：

```dart
enum ListStatus { loading, empty, error, success }
```

| 状态 | 什么时候出现 | 界面上长什么样 |
|---|---|---|
| loading | 请求发出到返回之间 | 转圈 + 「正在加载…」 |
| success | 请求成功且列表非空 | 书的列表 |
| empty | 请求成功但一条都没有 | 「暂时没有数据」+「再请求一次」 |
| error | 请求抛异常 | 分类标签 + 一句人话 +「重试」按钮 |

关键点：**空态不是错误态**。请求成功但列表为空走 `empty`，不会弹一个「出错了」吓人。

### 错误分类

`lib/data/api_failure.dart` 里 `ApiFailure.from(error)` 是唯一入口，把底层异常翻成三类加一类：

| 分类（`FailureKind`） | 底层异常 | 提示文案 |
|---|---|---|
| 网络断开 `network` | `NetworkException`（模拟 SocketException） | 连不上服务器，请检查网络连接 |
| 请求超时 `timeout` | `TimeoutException` | 请求超时：等了 5 秒还没返回 |
| 服务端错误 `server` | `HttpStatusException` | 按状态码给不同的话，见下表 |
| 未知错误 `unknown` | 其它 | 出了点没预料到的问题 |

HTTP 状态码怎么判定（`ApiFailure.from` 里的 switch）：

| 状态码 | 提示 |
|---|---|
| 200 | 不进错误分支，正常渲染列表 |
| 400 / 401 / 403 | 请求参数不对 / 没有权限 / 被拒绝 |
| 404 | 数据不存在，可能地址写错了（404） |
| 500 | 服务器内部出错了，稍后再试（500） |
| 503 | 服务暂时不可用（503） |
| 其它 | 服务端返回了 xxx |

### 怎么演示

右上角虫子图标 → 选「断网 / 超时 / 第 2 页 500 / 第 1 页 404 / 返回空列表」→ 点刷新，
三态和三类错误都能当场演；选回「正常」再点重试就恢复。

## 三、步二：强类型模型

`lib/models/book.dart`，七个字段全部模型化，`fromJson` / `toJson` 成对：

| 字段 | 类型 | 缺了怎么兜 | 理由 |
|---|---|---|---|
| `id` | `int` | -1 | 没有 id 的条目不该出现，兜个负数一眼能看出是脏数据 |
| `title` | `String` | （标题缺失） | 标题是列表主信息，空串会让列表看着像空的 |
| `author` | `String` | 佚名 | 数据集第 18 条真的没写作者 |
| `category` | `String` | 未分类 | 同上，第 30 条没有分类 |
| `year` | `int?` | null | **不知道就 null**，填 0 会让界面显示「0 年」 |
| `rating` | `double?` | null | 同上，界面显示「暂无评分」 |
| `brief` | `String` | '' | 简介可以为空，不算异常 |

另外做了一层类型容错：JSON 里 `8` 和 `8.0` 混着来，`as int` 会直接崩，
所以 `_asInt / _asDouble / _asText` 三个小函数统一转一次（`test/book_model_test.dart` 里有对应用例）。

`lib/models/book_page.dart` 是一页数据：`items / page / pageSize / total`，
`hasMore => page * pageSize < total` 就是「还有没有下一页」的唯一判据。

## 四、步二：下拉刷新 + 触底分页

**下拉刷新**：`RefreshIndicator` 包住 `ListView`，`onRefresh: _refresh`。
刷新是**第 1 页替换整个列表**（不是追加），并把 `page` 重置回 1。
刷新失败时列表里还有旧数据，所以不把整页换成错误页，只在底部留一行提示 + 弹一句 SnackBar。

**触底分页**：`ScrollController` 监听滚动，`pixels >= maxScrollExtent - 200` 时拉下一页，
页码存在 `_page`，请求 `_page + 1`，拿到后 `_books = [..._books, ...next.items]` 追加。

**三个防重复的细节**（都是踩过才知道）：

1. `_loadingMore` 挡住同一页的重复请求；
2. `_lastAppendPixels` 记录上次追加时的位置 —— 追加完页面高度变、滚动位置会被轻微修正，
   而修正也会触发滚动通知，不挡的话一次触底能把剩下几页连着拉光（`test/book_paging_test.dart` 第 1 条守着）；
3. 页面状态不是 `success` 时不触发上拉加载。

**底部哨兵**（列表最后多出来的一行，`_buildFooter()`）：

| 情况 | 显示 |
|---|---|
| 正在请求下一页 | 小转圈 +「正在加载第 N 页…」 |
| 这一页失败了 | 「这一页没取到 · 服务端错误」+ 原因 +「重试这一页」 |
| 还有下一页 | 「上拉加载更多（第 N 页）」 |
| 没有更多了 | 「— 没有更多了 · 共 36 条 —」 |

## 五、步三：缓存 + 先旧后新

### 缓存放在哪

`lib/data/book_cache.dart`，一条 key：`books_cache_v1`，值是：

```json
{ "savedAt": "2027-01-01T08:30:00.000", "items": [ { ...Book.toJson()... } ] }
```

只缓存**首屏那一页**（10 条）。理由：缓存是给冷启动撑门面用的，首屏够用；
存全量翻页数据会和「拉到第几页」这种状态绑死，反而更复杂。
用 `shared_preferences` 而不是 sqflite，因为就一份 JSON，没有按条件查询的需求。

### 先旧后新（`_bootLoad()`）

```
initState → 把这一轮存进 _bootFuture（只发一次）
  ├─ 先读缓存：有就立刻渲染，标「来自缓存 · 08:30:00」，不转圈
  └─ 再请求第 1 页：成功 → 覆盖界面，标「来自网络 · 08:30:07」，并写回缓存
                    失败 → 界面不动（缓存数据留着），底部提示一行 + SnackBar
```

- 没有缓存时：正常走 loading → success / empty / error，行为和步一一样。
- 有缓存但网络失败时：**不进错误页**，因为手里有数据能看，只是提示「更新失败，现在显示的是本地缓存」。
- 缓存期间标题下面的条数会写「缓存 10 条，正在获取最新…」，避免把旧数据当最新的。

### 只有成功才写缓存

写缓存的动作只在 `lib/data/book_repository.dart` 的 `fetchPage()` 里，而且在一句判断之后：

```dart
final result = await api.fetchPage(page);      // 抛异常就直接往外扔
if (page == 1 && result.items.isNotEmpty) {
  await cache.write(result.items);             // 只有走到这儿才写
}
return result;
```

失败路径压根没机会执行到 `cache.write()`，所以断网 / 500 之后缓存还是上次那份好数据。
`test/book_cache_test.dart` 第 1 条就是守这个：预置两份旧缓存 → 请求断网 → 断言界面还是旧数据、缓存文件里也还是旧数据和旧的时间戳。

### 数据来源标注

`AppBar.bottom` 那一条固定显示（`_SourceBadge`）：

| 来源 | 标签 |
|---|---|
| 本地缓存 | 磁盘图标 +「来自缓存 · HH:mm:ss」（取缓存里的 `savedAt`） |
| 网络 | 云图标 +「来自网络 · HH:mm:ss」（取这次请求完成的时间） |

右边跟着 `已加载 10 / 共 36 条`，翻页有没有接上一眼能看出来。

### 关于页

右上角 ⓘ → `lib/pages/about_page.dart`，里面写了数据来源、三态与错误分类、缓存策略、分页规则，
答辩的时候不用翻 README。

### 请求风暴为什么被 `_future` 缓存避免

课上那个案例是在 `build()` 里 `FutureBuilder(future: api.fetch())` —— `build` 每帧都可能重跑，
每跑一次就新建一个 `Future`，于是请求一帧一个。修法是把 `Future` 提到 `initState` 里存成字段，
`build` 只读同一个 `Future`。这个工程里对应的是 `_bootFuture`：

```dart
_bootFuture = _bootLoad();          // initState 里只跑一次
...
await _bootFuture;                  // 下拉刷新时先等这一轮，别抢着再发一个
```

`build()` 里没有任何发请求的代码，所以重建多少次都不会多发请求。

## 六、运行方式

```bash
flutter pub get
flutter run -d chrome   # 或 -d windows
flutter analyze         # 期望 No issues found!
flutter test            # 期望 All tests passed!（14 条）
flutter build web       # 期望 √ Built build\web
```

> 路径含中文时 `flutter build web` 会在着色器那步失败（impellerc 对非 ASCII 路径的已知问题）：
> `subst X: "D:\姚文婷\作业文件夹"`，然后在 `X:\lecture11` 里构建。

手点验证路线：

1. 点右上角虫子 → 选「断网」→ 点刷新 → 看到「网络断开」错误页 + 重试按钮；切回「正常」→ 重试 → 出列表。
2. 选「返回空列表」→ 点刷新 → 看到空态（不是错误）。
3. 一直往上滑 → 底部「正在加载第 N 页…」→ 条数 10 → 20 → 30 → 36 → 「没有更多了 · 共 36 条」。
4. 下拉 → 刷新回第 1 页，条数回到 10。
5. 关掉页面重开（Web 上刷新浏览器）→ 首屏先出「来自缓存」，随后变「来自网络」。

## 七、测试

| 文件 | 条数 | 测什么 |
|---|---|---|
| `test/book_list_page_test.dart` | 3 | 三态切换（loading → 断网错误 → 重试成功）、空态不是错误、404 归到服务端错误 |
| `test/book_paging_test.dart` | 3 | 触底追加（10 → 20 → 24 → 没有更多了）、下拉刷新回第 1 页、第 2 页 500 不丢已有数据 |
| `test/book_cache_test.dart` | 3 | **失败时缓存不被覆盖**、成功才写缓存、先旧后新的来源标注切换 |
| `test/book_model_test.dart` | 4 | 全字段解析、缺字段兜底、数字类型混着来、toJson 往返 |
| `test/mock_dataset_test.dart` | 1 | 真 assets 能读出来，36 条全部可解析（防止数据集被改坏） |

测试里用 `_FakeBundle` 塞假数据集，不读文件、跑得快；数据集本身由最后一条用例兜底。

## 八、AI 使用标注

| # | 使用点 | 我提的要求 | 怎么验证的 |
|---|---|---|---|
| 1 | 工程脚手架、目录划分 | 建 lecture11，`models` / `data` / `pages` / `widgets` 分开，别过度抽象 | `flutter pub get` 通过；`flutter analyze` 0 issue |
| 2 | `MockApi` 与故障开关 | 「没有真接口，用 assets 里的 JSON，延迟 300~600ms，能按页码造 500 / 404 / 断网 / 超时 / 空列表」 | 三种错误各点一遍，文案与分类对得上；`test/mock_dataset_test.dart` 保证数据文件可用 |
| 3 | 三态与错误分类 | 「loading / empty / error / success 四态；错误要分断网、超时、服务端，并给状态码提示」 | `test/book_list_page_test.dart` 3 条用例，先红后绿 |
| 4 | 分页的重复触发问题 | 「一次触底只加载一页，别把后面几页连着拉光」 | 写完先跑用例发现 10 条直接跳到 24 条，加了 `_lastAppendPixels` 才停住 |
| 5 | 缓存的写入时机 | 「只有请求成功才写缓存，失败不能污染」 | `test/book_cache_test.dart` 第 1 条：断网后回读缓存，条数与 `savedAt` 都没变 |
| 6 | `flutter build web` 中文路径排查 | 「build 失败怎么绕」 | `subst X:` 后在 `X:\lecture11` 构建通过，`analyze` / `test` 不受影响 |

AI 给的代码我都要过三关才留下：`flutter analyze` 静默、`flutter test` 全绿、chrome 里手点一遍关键交互。

## 九、已知局限

- `MockApi` 是内存里的模拟数据，没有真 HTTP、没有真超时（超时是直接抛 `TimeoutException` 模拟的），
  真接 `http` 时要换成 `client.get(...).timeout(...)`。
- 缓存只存首屏一页，翻到第 3 页再冷启动会回到第 1 页；要连页码一起缓存得另设计。
- 缓存没有过期时间，只在请求成功时被覆盖；真上生产得加 `maxAge`。
- 没做请求取消（离开页面时正在飞的请求仍会跑完，只是 `mounted` 判断后不再 setState）。
