import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

void main() {
  runApp(const EsfMonitorApp());
}

class EsfEvent {
  final String type;
  final String time;
  final String process;
  final String processPath;
  final String signingId;
  final int? pid;
  final int? ppid;
  final String description;
  final String? targetPath;

  EsfEvent({
    required this.type,
    required this.time,
    required this.process,
    required this.processPath,
    required this.signingId,
    this.pid,
    this.ppid,
    required this.description,
    this.targetPath,
  });

  factory EsfEvent.fromJson(Map<String, dynamic> json) {
    return EsfEvent(
      type: json['type'] as String? ?? '',
      time: json['time'] as String? ?? '',
      process: json['process'] as String? ?? '',
      processPath: json['process_path'] as String? ?? '',
      signingId: json['signing_id'] as String? ?? '',
      pid: json['pid'] as int?,
      ppid: json['ppid'] as int?,
      description: json['description'] as String? ?? '',
      targetPath: json['target_path'] as String?,
    );
  }

  String get shortTime {
    try {
      final dt = DateTime.parse(time).toLocal();
      return '${dt.hour.toString().padLeft(2, '0')}:'
          '${dt.minute.toString().padLeft(2, '0')}:'
          '${dt.second.toString().padLeft(2, '0')}';
    } catch (_) {
      return time;
    }
  }
}

class EsfMonitorApp extends StatelessWidget {
  const EsfMonitorApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ESF Monitor',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.blueGrey,
          brightness: Brightness.dark,
        ),
        brightness: Brightness.dark,
      ),
      home: const MonitorScreen(),
    );
  }
}

class MonitorScreen extends StatefulWidget {
  const MonitorScreen({super.key});

  @override
  State<MonitorScreen> createState() => _MonitorScreenState();
}

class _MonitorScreenState extends State<MonitorScreen>
    with SingleTickerProviderStateMixin {
  WebSocketChannel? _channel;
  final List<EsfEvent> _events = [];
  final Map<String, int> _eventTypeCounts = {};
  final Map<String, int> _processCounts = {};
  bool _connected = false;
  bool _autoScroll = true;
  bool _paused = false;
  final ScrollController _scrollController = ScrollController();
  late TabController _tabController;
  static const int _maxEvents = 1000;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _connect();
  }

  void _connect() {
    try {
      _channel = WebSocketChannel.connect(Uri.parse('ws://localhost:8765'));
      _channel!.stream.listen(
        (data) {
          if (_paused) return;
          try {
            final json = jsonDecode(data as String) as Map<String, dynamic>;
            final event = EsfEvent.fromJson(json);
            setState(() {
              _connected = true;
              _events.add(event);
              if (_events.length > _maxEvents) {
                _events.removeAt(0);
              }
              _eventTypeCounts[event.type] =
                  (_eventTypeCounts[event.type] ?? 0) + 1;
              _processCounts[event.process] =
                  (_processCounts[event.process] ?? 0) + 1;
            });
            if (_autoScroll && _tabController.index == 0) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (_scrollController.hasClients) {
                  _scrollController.animateTo(
                    _scrollController.position.maxScrollExtent,
                    duration: const Duration(milliseconds: 100),
                    curve: Curves.easeOut,
                  );
                }
              });
            }
          } catch (_) {}
        },
        onError: (_) {
          setState(() => _connected = false);
          Future.delayed(const Duration(seconds: 2), _connect);
        },
        onDone: () {
          setState(() => _connected = false);
          Future.delayed(const Duration(seconds: 2), _connect);
        },
      );
    } catch (_) {
      setState(() => _connected = false);
      Future.delayed(const Duration(seconds: 2), _connect);
    }
  }

  @override
  void dispose() {
    _channel?.sink.close();
    _scrollController.dispose();
    _tabController.dispose();
    super.dispose();
  }

  Color _colorForType(String type) {
    return switch (type) {
      'exec' => Colors.greenAccent,
      'fork' => Colors.lightGreen,
      'exit' => Colors.red.shade300,
      'open' => Colors.blue.shade300,
      'close' => Colors.blue.shade200,
      'write' => Colors.orange,
      'create' => Colors.amber,
      'unlink' => Colors.red,
      'rename' => Colors.purple.shade300,
      _ => Colors.grey,
    };
  }

  IconData _iconForType(String type) {
    return switch (type) {
      'exec' => Icons.play_arrow,
      'fork' => Icons.call_split,
      'exit' => Icons.stop,
      'open' => Icons.folder_open,
      'close' => Icons.folder,
      'write' => Icons.edit,
      'create' => Icons.add_circle_outline,
      'unlink' => Icons.delete_outline,
      'rename' => Icons.drive_file_rename_outline,
      _ => Icons.circle,
    };
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Icon(
              Icons.circle,
              size: 12,
              color: _connected ? Colors.greenAccent : Colors.red,
            ),
            const SizedBox(width: 8),
            const Text('ESF Monitor'),
            const SizedBox(width: 16),
            Text(
              '${_events.length} events',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: Icon(_paused ? Icons.play_arrow : Icons.pause),
            tooltip: _paused ? 'Resume' : 'Pause',
            onPressed: () => setState(() => _paused = !_paused),
          ),
          IconButton(
            icon: Icon(
              Icons.vertical_align_bottom,
              color: _autoScroll ? Colors.greenAccent : null,
            ),
            tooltip: 'Auto-scroll',
            onPressed: () => setState(() => _autoScroll = !_autoScroll),
          ),
          IconButton(
            icon: const Icon(Icons.clear_all),
            tooltip: 'Clear',
            onPressed: () => setState(() {
              _events.clear();
              _eventTypeCounts.clear();
              _processCounts.clear();
            }),
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: 'Live Feed'),
            Tab(text: 'Summary'),
          ],
          indicatorColor: Colors.greenAccent,
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildLiveFeed(),
          _buildSummary(),
        ],
      ),
    );
  }

  Widget _buildLiveFeed() {
    if (_events.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.sensors, size: 64, color: Colors.grey.shade600),
            const SizedBox(height: 16),
            Text(
              _connected ? 'Waiting for events...' : 'Connecting to server...',
              style: TextStyle(color: Colors.grey.shade500, fontSize: 18),
            ),
            if (!_connected)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  'Run: sudo dart run  (in server/)',
                  style: TextStyle(color: Colors.grey.shade600, fontSize: 14),
                ),
              ),
          ],
        ),
      );
    }

    return ListView.builder(
      controller: _scrollController,
      itemCount: _events.length,
      itemBuilder: (context, index) {
        final event = _events[index];
        final color = _colorForType(event.type);
        return Container(
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(color: Colors.grey.shade800, width: 0.5),
            ),
          ),
          child: ListTile(
            dense: true,
            leading: Icon(_iconForType(event.type), color: color, size: 20),
            title: Row(
              children: [
                Container(
                  width: 56,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    event.type,
                    style: TextStyle(
                      color: color,
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  event.process,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
                Text(
                  ' [${event.pid}]',
                  style: TextStyle(color: Colors.grey.shade500, fontSize: 12),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    event.description,
                    style: TextStyle(
                      color: Colors.grey.shade400,
                      fontSize: 12,
                      fontFamily: 'monospace',
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            trailing: Text(
              event.shortTime,
              style: TextStyle(color: Colors.grey.shade600, fontSize: 11),
            ),
          ),
        );
      },
    );
  }

  Widget _buildSummary() {
    final sortedTypes = _eventTypeCounts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final sortedProcesses = _processCounts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final topProcesses = sortedProcesses.take(20).toList();
    final totalEvents =
        _eventTypeCounts.values.fold<int>(0, (sum, v) => sum + v);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Total Events: $totalEvents',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 24),
          Text('Events by Type',
              style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 12),
          ...sortedTypes.map((e) => _buildBar(
                e.key,
                e.value,
                totalEvents,
                _colorForType(e.key),
              )),
          const SizedBox(height: 32),
          Text('Top Processes',
              style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 12),
          ...topProcesses.map((e) => _buildBar(
                e.key,
                e.value,
                topProcesses.first.value,
                Colors.blueGrey.shade300,
              )),
        ],
      ),
    );
  }

  Widget _buildBar(String label, int count, int max, Color color) {
    final fraction = max > 0 ? count / max : 0.0;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          SizedBox(
            width: 140,
            child: Text(
              label,
              style: const TextStyle(fontSize: 13, fontFamily: 'monospace'),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          Expanded(
            child: Stack(
              children: [
                Container(
                  height: 22,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade800,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                FractionallySizedBox(
                  widthFactor: fraction,
                  child: Container(
                    height: 22,
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.6),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(
            width: 60,
            child: Text(
              '$count',
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 13,
                color: Colors.grey.shade400,
                fontFamily: 'monospace',
              ),
            ),
          ),
        ],
      ),
    );
  }
}
