import 'dart:convert';
import 'dart:io';

import 'package:makchagak_server/api.dart';

/// 서버가 어느 타임존에서 돌든 한국 표준시 벽시계 값을 쓴다.
DateTime _koreaNow() {
  final utc = DateTime.now().toUtc().add(const Duration(hours: 9));
  return DateTime(
    utc.year,
    utc.month,
    utc.day,
    utc.hour,
    utc.minute,
    utc.second,
  );
}

Future<void> main() async {
  final port = int.tryParse(Platform.environment['PORT'] ?? '') ?? 8080;
  final api = MakchaApi(now: _koreaNow);
  final server = await HttpServer.bind(InternetAddress.anyIPv4, port);
  stdout.writeln('막차각 API 서버: http://localhost:$port');

  await for (final request in server) {
    final response = request.response;
    response.headers
      ..contentType = ContentType('application', 'json', charset: 'utf-8')
      ..set('Access-Control-Allow-Origin', '*');
    try {
      final result = api.handle(request.method, request.uri);
      response.statusCode = result.status;
      response.write(jsonEncode(result.body));
    } catch (error, stack) {
      stderr.writeln('요청 처리 실패: $error\n$stack');
      response.statusCode = 500;
      response.write(jsonEncode({'error': '서버 오류'}));
    }
    await response.close();
  }
}
