# lecture11 · data_app（课堂作业十一）

移动应用软件开发实训 · 第 13 周「网络访问与异步交互」课堂作业。
课堂案例 `data_app` 的复现，按实践指南十一分三步走：列表三态 → 模型化与刷新分页 → 缓存先旧后新。

## 一、数据来源（先说清楚）

**数据来源：课程统一模拟数据集（`assets/mock/books.json`），未调用第三方真实接口。**

课程没有发真实接口地址，所以用一个本地 `MockApi` 读 assets 里的 JSON（36 条中性书目），
模拟 300~600ms 网络延迟，并支持人为制造故障（断网 / 超时 / 500 / 404 / 空列表），方便当场演示三态。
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
| `title` | `String` | （标题缺失） | 标题是列表主信息，空字符串会让列表看起来像空的 |
| `author` | `String` | 佚名 | 数据集第 18 条真的没写作者 |
| `category` | `String` | 未分类 | 同上，第 30 条没有分类 |
| `year` | `int?` | null | **不知道就 null**，填 0 会让界面显示「0 年」 |
| `rating` | `double?` | null | 同上，显示「暂无评分」 |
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
2. `_lastAppendPixels` 记录上次追加时的位置，追加完后位置会被轻微修正、
   而修正也会触发滚动通知，不挡的话一次触底能把剩下几页连着拉光；
3. 页面状态不是 `success` 时不触发上拉加载。

**底部哨兵**（列表最后多出来的一行，`_buildFooter()`）：

| 情况 | 显示 |
|---|---|
| 正在请求下一页 | 小转圈 +「正在加载第 N 页…」 |
| 这一页失败了 | 「这一页没取到 · 服务端错误」+ 具体原因 +「重试这一页」 |
| 还有下一页 | 「上拉加载更多（第 N 页）」 |
| 没有更多了 | 「— 没有更多了 · 共 36 条 —」 |

条数（`已加载 10 / 共 36 条`）挂在标题下面，翻页有没有真的接上一眼就能看出来。

## 五、运行方式

```bash
flutter pub get
flutter run -d chrome   # 或 -d windows
flutter analyze         # 期望 No issues found!
flutter test            # 期望 All tests passed!
flutter build web       # 期望 √ Built build\web
```

> 路径含中文时 `flutter build web` 会在着色器那步失败（impellerc 对非 ASCII 路径的已知问题）：
> `subst X: "D:\姚文婷\作业文件夹"`，然后在 `X:\lecture11` 里构建。

手点验证：点右上角虫子切成「断网」→ 列表变错误页 → 切回「正常」点重试；
一直往上滑 → 底部「正在加载第 N 页…」→ 加到最后出现「没有更多了」；往下拉 → 刷新回第一页。
