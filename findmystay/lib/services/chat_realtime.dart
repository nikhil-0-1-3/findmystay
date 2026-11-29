import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;

import 'mobile_api.dart';

class ChatRealtime {
  ChatRealtime._();

  static final ChatRealtime instance = ChatRealtime._();
  io.Socket? _socket;
  String? _uid;
  final Map<String, _ChatRoom> _rooms = {};

  Stream<List<ApiDocument>> watchMessages(String chatId) {
    final existing = _rooms[chatId];
    if (existing != null) return existing.controller.stream;

    late final _ChatRoom room;
    room = _ChatRoom(
      controller: StreamController<List<ApiDocument>>.broadcast(
        onCancel: () => _release(chatId, room),
      ),
    );
    _rooms[chatId] = room;
    scheduleMicrotask(() {
      unawaited(_loadHistory(chatId, room)); // works even if the websocket cannot connect
      unawaited(_joinRoom(chatId, room));
    });
    return room.controller.stream;
  }

  Future<void> _ensureSocket() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw StateError('Sign in before starting chat.');
    if (_socket != null && _uid == user.uid) {
      if (!_socket!.connected) _socket!.connect();
      return;
    }

    _socket?.dispose();
    _uid = user.uid;
    final socket = io.io(
      apiBaseUrl,
      io.OptionBuilder()
          .setTransports(['websocket'])
          .setAuthFn((callback) {
            unawaited(MobileApi.idToken().then(
              (token) => callback({'token': token}),
              onError: (_) => callback({}),
            ));
          })
          .disableAutoConnect()
          .enableReconnection()
          .enableForceNew()
          .build(),
    );
    _socket = socket;
    socket.onConnect((_) {
      for (final entry in _rooms.entries) {
        _joinRoom(entry.key, entry.value);
      }
    });
    socket.on('chat:message', _onMessage);
    socket.onConnectError((error) {
      for (final room in _rooms.values) {
        if (!room.controller.isClosed)
          room.controller
              .addError(StateError('Chat connection failed: $error'));
      }
    });
    socket.connect();
  }

  Future<void> _loadHistory(String chatId, _ChatRoom room) async {
    try {
      final history =
          MobileApi.list(await MobileApi.get('/chats/$chatId/messages'))
              .map((item) => ApiDocument.fromJson(MobileApi.map(item)))
              .toList();
      _replaceMessages(room, history);
    } catch (error, stack) {
      if (!room.controller.isClosed) room.controller.addError(error, stack);
    }
  }

  Future<void> _joinRoom(String chatId, _ChatRoom room) async {
    try {
      await _ensureSocket();
      final socket = _socket!;
      if (!socket.connected) return;
      final result = await _ack(socket, 'chat:join', {'chatId': chatId});
      if (result['ok'] != true)
        throw StateError(result['error']?.toString() ?? 'Could not join chat.');
      final history =
          MobileApi.list(await MobileApi.get('/chats/$chatId/messages'))
              .map((item) => ApiDocument.fromJson(MobileApi.map(item)))
              .toList();
      _replaceMessages(room, history);
    } catch (error, stack) {
      if (!room.controller.isClosed) room.controller.addError(error, stack);
    }
  }

  void _onMessage(dynamic payload) {
    if (payload is! Map) return;
    final chatId = payload['chatId'];
    final message = payload['message'];
    final room = _rooms[chatId];
    if (room == null || message is! Map) return;
    _mergeMessage(
        room, ApiDocument.fromJson(Map<String, dynamic>.from(message)));
  }

  void _replaceMessages(_ChatRoom room, List<ApiDocument> messages) {
    room.messages
      ..clear()
      ..addEntries(messages.map((message) => MapEntry(message.id, message)));
    _publish(room);
  }

  void _mergeMessage(_ChatRoom room, ApiDocument message) {
    room.messages[message.id] = message;
    _publish(room);
  }

  void _publish(_ChatRoom room) {
    final messages = room.messages.values.toList()
      ..sort((a, b) => _date(a['at']).compareTo(_date(b['at'])));
    if (!room.controller.isClosed) room.controller.add(messages);
  }

  DateTime _date(dynamic value) =>
      DateTime.tryParse(value?.toString() ?? '') ??
      DateTime.fromMillisecondsSinceEpoch(0);

  /// Waits briefly for the websocket; returns null when it cannot connect.
  Future<io.Socket?> _connectedSocket() async {
    try {
      await _ensureSocket();
    } catch (_) {
      return null;
    }
    final socket = _socket;
    if (socket == null) return null;
    for (var i = 0; i < 20 && !socket.connected; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 250));
    }
    return socket.connected ? socket : null;
  }

  Future<Map<String, dynamic>> send(
      String chatId, Map<String, dynamic> message) async {
    final socket = await _connectedSocket();
    if (socket == null) {
      // Websocket unavailable (server cold start / offline socket): send over HTTP instead.
      final saved = MobileApi.map(
          await MobileApi.post('/chats/$chatId/messages', message));
      final room = _rooms[chatId];
      if (room != null) _mergeMessage(room, ApiDocument.fromJson(saved));
      return saved;
    }
    final result =
        await _ack(socket, 'chat:send', {'chatId': chatId, 'message': message});
    if (result['ok'] != true)
      throw StateError(
          result['error']?.toString() ?? 'Message could not be sent.');
    return Map<String, dynamic>.from(result['message'] as Map);
  }

  Future<Map<String, dynamic>> _ack(
      io.Socket socket, String event, Map<String, dynamic> payload) {
    final completer = Completer<Map<String, dynamic>>();
    socket.emitWithAck(event, payload, ack: (dynamic response) {
      if (response is Map) {
        if (!completer.isCompleted)
          completer.complete(Map<String, dynamic>.from(response));
      } else if (!completer.isCompleted) {
        completer
            .completeError(StateError('Invalid response from chat server.'));
      }
    });
    return completer.future.timeout(const Duration(seconds: 20));
  }

  void _release(String chatId, _ChatRoom room) {
    if (!identical(_rooms[chatId], room)) return;
    _rooms.remove(chatId);
    if (_socket?.connected == true)
      _socket!.emit('chat:leave', {'chatId': chatId});
    room.controller.close();
  }

  void disconnect() {
    for (final room in _rooms.values) {
      if (!room.controller.isClosed) room.controller.close();
    }
    _rooms.clear();
    _socket?.dispose();
    _socket = null;
    _uid = null;
  }
}

class _ChatRoom {
  final StreamController<List<ApiDocument>> controller;
  final Map<String, ApiDocument> messages = {};

  _ChatRoom({required this.controller});
}
