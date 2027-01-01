# lecture11 · data_app（课堂作业十一）

移动应用软件开发实训 · 第 13 周「网络访问与异步交互」课堂作业。
课堂案例 `data_app` 的复现：列表三态、下拉刷新与触底分页、缓存先旧后新。

## 一、数据来源（先说清楚）

**数据来源：课程统一模拟数据集（`assets/mock/books.json`），未调用第三方真实接口。**
课程没有发真实接口地址，所以用一个本地 `MockApi` 读 assets 里的 JSON，模拟 300~600ms 网络延迟，
并支持人为制造故障（断网 / 超时 / 500 / 404 / 空列表），方便当场演示三态。
数据集是中性书目信息（书名、作者、分类、年份、评分、简介），**不含任何用户个人数据**，
工程里也没有密钥、密码、真实账号。

## 二、步一：列表 + 三态

`lib/pages/book_list_page.dart`，状态用一个枚举管：

```dart
enum ListStatus { loading, empty, error, success }
```

| 状态 | 什么时候出现 | 界面上长什么样 |
|---|---|---|
| loading | 请求发出到返回之间 | 转圈 + 「正在加载…」 |
| success | 请求成功且列表非空 | 书的列表 |
| empty | 请求成功但一条都没有 | 「暂时没有数据」+ 「再请求一次」 |
| error | 请求抛异常 | 分类标签 + 一句人话 + 「重试」按钮 |

关键点：**空态不是错误态**。请求成功但列表为空，走 `empty`，不会弹一个「出错了」吓人。

### 错误分类

`lib/data/api_failure.dart` 里 `ApiFailure.from(error)` 是唯一入口，把底层异常翻译成三类：

| 分类 | 底层异常 | 提示文案 |
|---|---|---|
| 网络断开 | `NetworkException`（模拟 SocketException） | 连不上服务器，请检查网络连接 |
| 请求超时 | `TimeoutException` | 请求超时：等了 5 秒还没返回 |
| 服务端错误 | `HttpStatusException` | 按状态码给不同的话，见下表 |
| 未知错误 | 其它 | 出了点没预料到的问题 |

HTTP 状态码怎么判定（`ApiFailure.from` 里的 switch）：

| 状态码 | 提示 |
|---|---|
| 200 | 不进错误分支，正常渲染列表 |
| 404 | 数据不存在，可能地址写错了（404） |
| 500 | 服务器内部出错了，稍后再试（500） |
| 其它 4xx/5xx | 服务端返回了 xxx |

### 怎么演示

右上角虫子图标 → 选「断网 / 超时 / 第 2 页 500 / 第 1 页 404 / 返回空列表」→ 点刷新，
三态和三类错误都能当场演。选回「正常」再点重试就恢复。

## 三、运行方式

```bash
flutter pub get
flutter run -d chrome
flutter analyze     # 期望 No issues found!
flutter test        # 期望 All tests passed!
flutter build web   # 期望 √ Built build\web
```

> 路径含中文时 `flutter build web` 会在着色器那步失败（impellerc 对非 ASCII 路径的已知问题）：
> `subst X: "D:\姚文婷\作业文件夹"`，然后在 `X:\lecture11` 里构建。
