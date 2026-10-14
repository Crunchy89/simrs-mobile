import 'dart:async';
import 'dart:convert';

import 'package:web_socket_channel/web_socket_channel.dart';

class CriticalLab {
  const CriticalLab({
    required this.patientId,
    required this.patient,
    required this.exam,
    required this.item,
    required this.result,
    required this.unit,
    required this.place,
    required this.order,
    required this.at,
  });

  factory CriticalLab.fromJson(Map<String, dynamic> json) {
    String text(Object? value) => value is String ? value.trim() : '';
    return CriticalLab(
      patientId: text(json['pasienid']),
      patient: text(json['patient']),
      exam: text(json['exam']),
      item: text(json['item']),
      result: text(json['result']),
      unit: text(json['unit']),
      place: text(json['place']),
      order: text(json['order']),
      at: text(json['at']),
    );
  }

  final String patientId;
  final String patient;
  final String exam;
  final String item;
  final String result;
  final String unit;
  final String place;
  final String order;
  final String at;

  String get title {
    final name = patient.isEmpty ? 'Pasien' : patient;
    final test = item.isEmpty ? exam : item;
    return test.isEmpty ? name : '$name · $test';
  }

  String get detail {
    final value = [
      if (result.isNotEmpty) result,
      if (unit.isNotEmpty) unit,
    ].join(' ');
    final where = place.isEmpty ? '' : place;
    return [
      if (exam.isNotEmpty && exam != item) exam,
      if (value.isNotEmpty) value,
      if (where.isNotEmpty) where,
      if (at.isNotEmpty) at,
    ].join(' · ');
  }
}

/// Shared realtime events from `/ws` (critical_lab, eresep, login, …).
class RealtimeEvents {
  RealtimeEvents._();

  static final StreamController<Map<String, dynamic>> _controller =
      StreamController<Map<String, dynamic>>.broadcast();

  static Stream<Map<String, dynamic>> get stream => _controller.stream;

  static void emit(Map<String, dynamic> event) {
    if (!_controller.isClosed) {
      _controller.add(event);
    }
  }
}

class CriticalLabSocket {
  CriticalLabSocket({
    required this.baseUrl,
    required this.token,
    required this.onLab,
    this.onEvent,
  });

  final String baseUrl;
  final String token;
  final void Function(CriticalLab lab) onLab;
  final void Function(Map<String, dynamic> event)? onEvent;

  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _subscription;
  Timer? _retry;
  bool _closed = false;
  int _generation = 0;

  void start() {
    _closed = false;
    _connect();
  }

  void close() {
    _closed = true;
    _retry?.cancel();
    _subscription?.cancel();
    _channel?.sink.close();
  }

  void _connect() {
    if (_closed) {
      return;
    }
    final generation = ++_generation;
    _subscription?.cancel();
    _channel?.sink.close();
    final http = Uri.parse(baseUrl);
    final socket = http.replace(
      scheme: http.scheme == 'https' ? 'wss' : 'ws',
      path: '/ws',
      queryParameters: {'token': token},
    );
    try {
      final channel = WebSocketChannel.connect(socket);
      _channel = channel;
      _subscription = channel.stream.listen(
        _onMessage,
        onError: (_) {
          if (generation == _generation) {
            _schedule();
          }
        },
        onDone: () {
          if (generation == _generation) {
            _schedule();
          }
        },
      );
    } on Object {
      _schedule();
    }
  }

  void _onMessage(Object? message) {
    final text = message is String ? message : '';
    if (text.isEmpty) {
      return;
    }
    final Object? decoded;
    try {
      decoded = jsonDecode(text);
    } on Object {
      return;
    }
    if (decoded is! Map) {
      return;
    }
    final event = decoded is Map<String, dynamic>
        ? decoded
        : Map<String, dynamic>.from(decoded);
    RealtimeEvents.emit(event);
    onEvent?.call(event);
    if (event['event'] != 'critical_lab') {
      return;
    }
    onLab(CriticalLab.fromJson(event));
  }

  void _schedule() {
    if (_closed || _retry != null) {
      return;
    }
    _retry = Timer(const Duration(seconds: 5), () {
      _retry = null;
      _connect();
    });
  }
}
