import 'package:flutter/material.dart';
import '../theme.dart';

class _Msg {
  final String text, time;
  final bool mine;
  const _Msg(this.text, this.time, this.mine);
}

class ChatScreen extends StatefulWidget {
  final bool standalone;
  const ChatScreen({super.key, this.standalone = false});
  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final ctrl = TextEditingController();
  final msgs = <_Msg>[
    const _Msg('Hi! Is the PG still available?', '9:12 AM', false),
    const _Msg('Yes, it is. Would you like to visit tomorrow?', '9:14 AM', true),
    const _Msg('Great! What time?', '9:15 AM', false),
    const _Msg('How about 5 PM?', '9:16 AM', true),
  ];

  void _send() {
    if (ctrl.text.trim().isEmpty) return;
    setState(() => msgs.add(_Msg(ctrl.text.trim(), TimeOfDay.now().format(context), true)));
    ctrl.clear();
  }

  @override
  Widget build(BuildContext context) => SafeArea(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 8, 16, 8),
            child: Row(children: [
              if (widget.standalone || Navigator.canPop(context))
                IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.arrow_back))
              else
                const SizedBox(width: 12),
              ClipOval(child: Image.asset('assets/images/chat_riya.png', width: 38, height: 38, fit: BoxFit.cover)),
              const SizedBox(width: 10),
              const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Riya Sharma', style: TextStyle(fontWeight: FontWeight.w800)),
                Text('Online', style: TextStyle(color: kTeal, fontSize: 11)),
              ]),
              const Spacer(),
              const Icon(Icons.notifications_none),
            ]),
          ),
          Expanded(
            child: Container(
              color: Colors.white,
              child: ListView(padding: const EdgeInsets.all(16), children: [
                for (final m in msgs) _bubble(m),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(color: kMintBg, borderRadius: BorderRadius.circular(14)),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      const Icon(Icons.event_available, color: kDark, size: 34),
                      const SizedBox(width: 12),
                      const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('Visit Scheduled', style: TextStyle(fontWeight: FontWeight.w800)),
                        Text('Tomorrow, 5:00 PM', style: TextStyle(color: kInk)),
                      ]),
                    ]),
                    const SizedBox(height: 10),
                    const Text('View Details →',
                        style: TextStyle(color: kDark, decoration: TextDecoration.underline, fontWeight: FontWeight.w600)),
                  ]),
                ),
              ]),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 6, 14, 10),
            child: Row(children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(26),
                      border: Border.all(color: const Color(0xFFE4E9EC))),
                  child: Row(children: [
                    Expanded(
                      child: TextField(
                        controller: ctrl,
                        onSubmitted: (_) => _send(),
                        decoration: const InputDecoration(hintText: 'Type a message...', border: InputBorder.none),
                      ),
                    ),
                    const Icon(Icons.attach_file, color: kGrey),
                  ]),
                ),
              ),
              const SizedBox(width: 8),
              GestureDetector(
                onTap: _send,
                child: Container(
                    width: 48,
                    height: 48,
                    decoration: const BoxDecoration(color: kTeal, shape: BoxShape.circle),
                    child: const Icon(Icons.send, color: Colors.white, size: 20)),
              ),
            ]),
          ),
        ]),
      );

  Widget _bubble(_Msg m) => Align(
        alignment: m.mine ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
          margin: const EdgeInsets.only(bottom: 12),
          constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * .68),
          padding: const EdgeInsets.fromLTRB(14, 10, 12, 6),
          decoration: BoxDecoration(
            color: m.mine ? kMint : kField,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Align(alignment: Alignment.centerLeft, child: Text(m.text, style: const TextStyle(fontSize: 14, height: 1.3))),
            const SizedBox(height: 2),
            Row(mainAxisSize: MainAxisSize.min, children: [
              Text(m.time, style: const TextStyle(fontSize: 9, color: kGrey)),
              if (m.mine) const Padding(padding: EdgeInsets.only(left: 3), child: Icon(Icons.done_all, size: 13, color: kTeal)),
            ]),
          ]),
        ),
      );
}
