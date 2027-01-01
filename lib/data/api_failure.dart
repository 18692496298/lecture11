import 'dart:async';

/// 请求会失败，失败有好几种，界面得能分出来。
/// 分类只有三加一：断网 / 超时 / 服务端（带状态码） / 其它。
enum FailureKind { network, timeout, server, unknown }

/// 底层抛出来的是 SocketException、TimeoutException、状态码异常这些东西，
/// 界面不该认识它们，所以统一翻译成 ApiFailure 再往上传。
class ApiFailure implements Exception {
  const ApiFailure(this.kind, this.message, {this.statusCode});

  final FailureKind kind;
  final String message;

  /// 只有服务端那一类才有值，用来展示 200 / 404 / 500 的判定结果
  final int? statusCode;

  /// 错误分类就这一个入口，别在页面里再写 if (e is Xxx) 了
  factory ApiFailure.from(Object error) {
    if (error is ApiFailure) {
      return error;
    }
    if (error is NetworkException) {
      return ApiFailure(FailureKind.network, error.message);
    }
    if (error is TimeoutException) {
      return const ApiFailure(FailureKind.timeout, '请求超时：等了 5 秒还没返回');
    }
    if (error is HttpStatusException) {
      final code = error.statusCode;
      // 状态码怎么提示：200 走成功分支，这里只会收到非 2xx 的
      final msg = switch (code) {
        400 => '请求参数不对（400）',
        401 => '没有权限，需要重新登录（401）',
        403 => '被拒绝了，不允许访问（403）',
        404 => '数据不存在，可能地址写错了（404）',
        500 => '服务器内部出错了，稍后再试（500）',
        503 => '服务暂时不可用（503）',
        _ => '服务端返回了 $code',
      };
      return ApiFailure(FailureKind.server, msg, statusCode: code);
    }
    return ApiFailure(FailureKind.unknown, '出了点没预料到的问题：$error');
  }

  /// 给界面上的小标签用，两个字的短词
  String get label => switch (kind) {
        FailureKind.network => '网络断开',
        FailureKind.timeout => '请求超时',
        FailureKind.server => '服务端错误',
        FailureKind.unknown => '未知错误',
      };

  @override
  String toString() => '$label：$message';
}

/// 模拟「网线被拔了」：连不上服务端
class NetworkException implements Exception {
  const NetworkException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// 服务端返回了非 2xx 的状态码
class HttpStatusException implements Exception {
  const HttpStatusException(this.statusCode);

  final int statusCode;

  @override
  String toString() => 'HTTP $statusCode';
}
