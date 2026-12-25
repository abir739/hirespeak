import 'dart:async';
import 'dart:io';

import 'package:crypto/crypto.dart';

/// Downloads [uri] to [target], checking its size and SHA-256 on the way.
///
/// The file is written next to [target] under a temporary name and only
/// renamed once it is complete and verified, so an interrupted or corrupted
/// download never leaves a broken file at [target]. [onProgress] receives
/// values from 0 to 1.
Future<void> verifiedDownload(
  Uri uri,
  File target, {
  required int expectedSize,
  required String expectedSha256,
  void Function(double progress)? onProgress,
  HttpClient? client,
}) async {
  final http = client ?? HttpClient();
  final partial = File('${target.path}.part');
  await target.parent.create(recursive: true);

  try {
    final request = await http.getUrl(uri);
    final response = await request.close();
    if (response.statusCode != HttpStatus.ok) {
      await response.drain<void>();
      throw HttpException('Download failed with status ${response.statusCode}', uri: uri);
    }

    final digestSink = _DigestSink();
    final hasher = sha256.startChunkedConversion(digestSink);
    final out = partial.openWrite();
    var received = 0;
    try {
      await for (final chunk in response) {
        received += chunk.length;
        if (received > expectedSize) {
          throw HttpException('Download is larger than expected', uri: uri);
        }
        hasher.add(chunk);
        out.add(chunk);
        onProgress?.call(received / expectedSize);
      }
    } finally {
      await out.close();
      hasher.close();
    }

    if (received != expectedSize) {
      throw HttpException('Download incomplete: $received of $expectedSize bytes', uri: uri);
    }
    if (digestSink.value.toString() != expectedSha256) {
      throw HttpException('Downloaded file is corrupted (checksum mismatch)', uri: uri);
    }

    await partial.rename(target.path);
  } finally {
    if (await partial.exists()) await partial.delete();
    if (client == null) http.close(force: true);
  }
}

class _DigestSink implements Sink<Digest> {
  late Digest value;

  @override
  void add(Digest data) => value = data;

  @override
  void close() {}
}
