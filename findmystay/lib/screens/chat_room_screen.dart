import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import '../models.dart';
import '../services.dart';
import '../services/mobile_api.dart';
import '../theme.dart';
import '../widgets.dart';

class ChatRoomScreen extends StatefulWidget {
  final String chatId, otherUid, title;
  const ChatRoomScreen({super.key, required this.chatId, required this.otherUid, this.title = ''});
  @override
  State<ChatRoomScreen> createState() => _ChatRoomScreenState();
}

class _ChatRoomScreenState extends State<ChatRoomScreen> {
  final ctrl = TextEditingController();
  final scroll = ScrollController();
  bool uploading = false;

  Future<void> _send() async {
    final t = ctrl.text.trim();
    if (t.isEmpty) return;
    ctrl.clear();
    try {
      await Svc.send(widget.chatId, text: t);
    } catch (_) {
      if (mounted) toast(context, 'Message failed to send.');
    }
  }

  Future<void> _attach() async {
    final x = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 70, maxWidth: 1600);
    if (x == null) return;
    setState(() => uploading = true);
    try {
      final url = await Svc.upload('chats', File(x.path));
      await Svc.send(widget.chatId, type: 'image', image: url);
    } catch (_) {
      if (mounted) toast(context, 'Could not send the photo.');
    }
    if (mounted) setState(() => uploading = false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          titleSpacing: 0,
          actions: [
            PopupMenuButton<String>(
              onSelected: (v) async {
                if (v == 'report') {
                  await reportDialog(context, 'user', widget.otherUid);
                } else if (await confirmDialog(context, 'Block this user?', "You won't see their chats or profile anymore.", 'Block')) {
                  await Svc.block(widget.otherUid);
                  if (mounted) Navigator.pop(context);
                }
              },
              itemBuilder: (_) => const [PopupMenuItem(value: 'report', child: Text('Report')), PopupMenuItem(value: 'block', child: Text('Block user'))],
            ),
          ],
          title: FutureBuilder<AppUser?>(
            future: Svc.getUser(widget.otherUid),
            builder: (c, s) => Row(children: [
              Avatar(s.data?.photoUrl ?? '', s.data?.name ?? '?', size: 38),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(s.data?.name ?? 'Chat', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                  if (widget.title.isNotEmpty) Text(widget.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, color: kGrey)),
                ]),
              ),
            ]),
          ),
        ),
        body: Column(children: [
          Expanded(
            child: StreamBuilder<List<ApiDocument>>(
              stream: Svc.messages(widget.chatId),
              builder: (c, s) {
                if (s.hasError && !s.hasData) return EmptyState(Icons.cloud_off, 'Could not load this chat.\nCheck your connection and reopen it.');
                if (!s.hasData) return const Center(child: CircularProgressIndicator(color: kTeal));
                final docs = s.data!;
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (scroll.hasClients) scroll.jumpTo(scroll.position.maxScrollExtent);
                  Svc.markRead(widget.chatId);
                });
                return ListView.builder(
                  controller: scroll, padding: const EdgeInsets.all(16), itemCount: docs.length,
                  itemBuilder: (_, i) => _bubble(docs[i].data()),
                );
              },
            ),
          ),
          if (uploading) const LinearProgressIndicator(color: kTeal),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 6, 14, 8),
              child: Row(children: [
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.only(left: 16, right: 6),
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(26), border: Border.all(color: const Color(0xFFE4E9EC))),
                    child: Row(children: [
                      Expanded(child: TextField(controller: ctrl, onSubmitted: (_) => _send(), decoration: const InputDecoration(hintText: 'Type a message...', border: InputBorder.none))),
                      IconButton(onPressed: uploading ? null : _attach, icon: const Icon(Icons.attach_file, color: kGrey)),
                    ]),
                  ),
                ),
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: _send,
                  child: Container(width: 48, height: 48, decoration: const BoxDecoration(color: kTeal, shape: BoxShape.circle), child: const Icon(Icons.send, color: Colors.white, size: 20)),
                ),
              ]),
            ),
          ),
        ]),
      );

  Widget _bubble(Map<String, dynamic> m) {
    final mine = m['from'] == Svc.uid;
    final t = Svc.asDateTime(m['at']);
    Widget body;
    if (m['type'] == 'visit') {
      body = _VisitCard(m['extra']['visitId']);
    } else if (m['type'] == 'image') {
      body = ClipRRect(borderRadius: BorderRadius.circular(10), child: PropertyImage(m['image'], fit: BoxFit.cover));
    } else {
      body = Text(m['text'] ?? '', style: const TextStyle(fontSize: 14, height: 1.3));
    }
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * .72),
        padding: const EdgeInsets.fromLTRB(14, 10, 12, 6),
        decoration: BoxDecoration(color: mine ? kMint : kField, borderRadius: BorderRadius.circular(14)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Align(alignment: Alignment.centerLeft, child: body),
          const SizedBox(height: 3),
          Text(t == null ? '' : DateFormat('h:mm a').format(t), style: const TextStyle(fontSize: 9, color: kGrey)),
        ]),
      ),
    );
  }
}

class _VisitCard extends StatelessWidget {
  final String visitId;
  const _VisitCard(this.visitId);
  @override
  Widget build(BuildContext context) => StreamBuilder<ApiDocument>(
        stream: Svc.visitDoc(visitId),
        builder: (c, s) {
          if (!s.hasData || !s.data!.exists) return const Text('Visit details unavailable');
          final v = Visit.fromMap(s.data!.id, s.data!.data());
          final isOwner = v.ownerId == Svc.uid;
          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Row(children: [Icon(Icons.event_available, color: kDark), SizedBox(width: 8), Text('Visit request', style: TextStyle(fontWeight: FontWeight.w800))]),
            const SizedBox(height: 6),
            Text(DateFormat('EEE, d MMM • h:mm a').format(v.when)),
            const SizedBox(height: 4),
            Text(v.status.toUpperCase(), style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: v.status == 'confirmed' ? kTeal : v.status == 'pending' ? Colors.orange : Colors.red)),
            if (isOwner && v.status == 'pending')
              Row(children: [
                TextButton(onPressed: () => Svc.setVisitStatus(v.id, 'confirmed'), child: const Text('Accept')),
                TextButton(onPressed: () => Svc.setVisitStatus(v.id, 'declined'), child: const Text('Decline', style: TextStyle(color: Colors.red))),
              ]),
            if (!isOwner && v.status != 'cancelled' && v.status != 'declined')
              TextButton(onPressed: () => Svc.setVisitStatus(v.id, 'cancelled'), child: const Text('Cancel visit', style: TextStyle(color: Colors.red))),
          ]);
        },
      );
}
