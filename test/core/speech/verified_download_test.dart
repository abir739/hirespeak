import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hirespeak/core/speech/verified_download.dart';

void main() {
  late HttpServer server;
  late Directory dir;
  late Uint8List body;
  var status = HttpStatus.ok;

  setUp(() async {
    body = Uint8List.fromList(List.generate(100000, (i) => i % 251));
    status = HttpStatus.ok;
    dir = await Directory.systemTemp.createTemp('hirespeak_dl_');
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      request.response.statusCode = status;
      if (status == HttpStatus.ok) {
        // Send in several chunks so progress has more than one step.
        for (var i = 0; i < body.length; i += 16384) {
          request.response.add(body.sublist(i, (i + 16384).clamp(0, body.length)));
          await request.response.flush();
        }
      }
      await request.response.close();
    });
  });

  tearDown(() async {
    await server.close(force: true);
    await dir.delete(recursive: true);
  });

  Uri url() => Uri.parse('http://127.0.0.1:${server.port}/model.bin');
  File target() => File('${dir.path}/models/model.bin');
  String hashOf(List<int> bytes) => sha256.convert(bytes).toString();

  List<String> leftovers() => dir.listSync(recursive: true).whereType<File>().map((f) => f.uri.pathSegments.last).toList();

  test('downloads, verifies and reports progress up to 1', () async {
    final progress = <double>[];
    await verifiedDownload(
      url(),
      target(),
      expectedSize: body.length,
      expectedSha256: hashOf(body),
      onProgress: progress.add,
    );

    expect(await target().readAsBytes(), body);
    expect(progress, isNotEmpty);
    expect(progress.last, 1.0);
    expect(progress, orderedEquals([...progress]..sort()));
    expect(leftovers(), ['model.bin']);
  });

  test('rejects a checksum mismatch and leaves nothing behind', () async {
    await expectLater(
      verifiedDownload(url(), target(), expectedSize: body.length, expectedSha256: hashOf([1, 2, 3])),
      throwsA(isA<HttpException>().having((e) => e.message, 'message', contains('checksum'))),
    );
    expect(leftovers(), isEmpty);
  });

  test('rejects a file smaller than expected', () async {
    await expectLater(
      verifiedDownload(url(), target(), expectedSize: body.length + 1, expectedSha256: hashOf(body)),
      throwsA(isA<HttpException>().having((e) => e.message, 'message', contains('incomplete'))),
    );
    expect(leftovers(), isEmpty);
  });

  test('stops as soon as a file is larger than expected', () async {
    await expectLater(
      verifiedDownload(url(), target(), expectedSize: 1000, expectedSha256: hashOf(body)),
      throwsA(isA<HttpException>().having((e) => e.message, 'message', contains('larger'))),
    );
    expect(leftovers(), isEmpty);
  });

  test('rejects an error status', () async {
    status = HttpStatus.notFound;
    await expectLater(
      verifiedDownload(url(), target(), expectedSize: body.length, expectedSha256: hashOf(body)),
      throwsA(isA<HttpException>().having((e) => e.message, 'message', contains('404'))),
    );
    expect(leftovers(), isEmpty);
  });

  test('a failed retry keeps an earlier good file untouched', () async {
    await verifiedDownload(url(), target(), expectedSize: body.length, expectedSha256: hashOf(body));
    await expectLater(
      verifiedDownload(url(), target(), expectedSize: body.length, expectedSha256: hashOf([9])),
      throwsA(isA<HttpException>()),
    );
    expect(await target().readAsBytes(), body);
  });
}
