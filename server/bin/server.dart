import 'dart:convert';
import 'dart:io';

const eventTypes = [
  'exec', 'open', 'write', 'close', 'fork', 'exit',
  'rename', 'unlink', 'create',
];

final clients = <WebSocket>{};

void main() async {
  final server = await HttpServer.bind('localhost', 8765);
  print('ESF Monitor server listening on ws://localhost:8765');

  final process = await Process.start(
    'eslogger',
    [...eventTypes, '--format', 'json'],
  );
  print('eslogger started with PID ${process.pid}');

  process.stdout
      .transform(utf8.decoder)
      .transform(const LineSplitter())
      .listen((line) {
    try {
      final event = jsonDecode(line) as Map<String, dynamic>;
      final simplified = simplifyEvent(event);
      if (simplified != null) {
        final json = jsonEncode(simplified);
        for (final client in List.of(clients)) {
          try {
            client.add(json);
          } catch (_) {
            clients.remove(client);
          }
        }
      }
    } catch (_) {}
  });

  process.stderr.transform(utf8.decoder).listen(stderr.write);

  ProcessSignal.sigint.watch().listen((_) {
    process.kill();
    server.close();
    exit(0);
  });

  await for (final request in server) {
    if (WebSocketTransformer.isUpgradeRequest(request)) {
      final socket = await WebSocketTransformer.upgrade(request);
      clients.add(socket);
      print('Client connected (${clients.length} total)');
      socket.done.then((_) {
        clients.remove(socket);
        print('Client disconnected (${clients.length} total)');
      });
    } else {
      request.response
        ..statusCode = HttpStatus.ok
        ..write('ESF Monitor Server running')
        ..close();
    }
  }
}

Map<String, dynamic>? simplifyEvent(Map<String, dynamic> raw) {
  final eventData = raw['event'] as Map<String, dynamic>?;
  if (eventData == null) return null;

  final processInfo = raw['process'] as Map<String, dynamic>?;
  final executable = processInfo?['executable'] as Map<String, dynamic>?;
  final processPath = executable?['path'] as String? ?? 'unknown';
  final processName = processPath.split('/').last;
  final auditToken = processInfo?['audit_token'] as Map<String, dynamic>?;
  final pid = auditToken?['pid'] as int?;
  final ppid = processInfo?['ppid'] as int?;
  final signingId = processInfo?['signing_id'] as String? ?? '';
  final time = raw['time'] as String? ?? '';

  final eventType = eventData.keys.first;
  final details = eventData[eventType];

  String description = eventType;
  String? targetPath;

  switch (eventType) {
    case 'exec':
      final d = details as Map<String, dynamic>?;
      final target = d?['target'] as Map<String, dynamic>?;
      final targetExe = target?['executable'] as Map<String, dynamic>?;
      targetPath = targetExe?['path'] as String?;
      final args = (d?['args'] as List?)?.join(' ') ?? '';
      description = args.isNotEmpty ? args : (targetPath ?? 'unknown');
    case 'open':
      final d = details as Map<String, dynamic>?;
      final file = d?['file'] as Map<String, dynamic>?;
      targetPath = file?['path'] as String?;
      description = targetPath ?? 'unknown';
    case 'write' || 'close' || 'create' || 'unlink':
      final d = details as Map<String, dynamic>?;
      final target = d?['target'] as Map<String, dynamic>?;
      targetPath = target?['path'] as String?;
      description = targetPath ?? 'unknown';
    case 'rename':
      final d = details as Map<String, dynamic>?;
      final source = d?['source'] as Map<String, dynamic>?;
      final dest = (d?['destination'] ??
              d?['destination_existing'] ??
              d?['destination_new'])
          as Map<String, dynamic>?;
      final srcPath = source?['path'] as String? ?? '?';
      final dstPath = dest?['path'] as String? ?? '?';
      targetPath = srcPath;
      description = '$srcPath → $dstPath';
    case 'fork':
      final d = details as Map<String, dynamic>?;
      final child = d?['child'] as Map<String, dynamic>?;
      final childToken = child?['audit_token'] as Map<String, dynamic>?;
      final childPid = childToken?['pid'];
      description = 'child pid $childPid';
    case 'exit':
      final d = details as Map<String, dynamic>?;
      final stat = d?['stat'];
      description = 'status $stat';
  }

  return {
    'type': eventType,
    'time': time,
    'process': processName,
    'process_path': processPath,
    'signing_id': signingId,
    'pid': pid,
    'ppid': ppid,
    'description': description,
    'target_path': targetPath,
  };
}
