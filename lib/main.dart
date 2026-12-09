import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:livekit_client/livekit_client.dart' hide ConnectionState;

import 'config.dart';

void main() => runApp(const AkahApp());

class AkahApp extends StatelessWidget {
  const AkahApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Akah Live',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        colorSchemeSeed: const Color(0xFFFF5D7A),
        scaffoldBackgroundColor: const Color(0xFF12102B),
      ),
      home: const HomePage(),
    );
  }
}

class RoomInfo {
  final String room, title, host;
  final int viewers;
  RoomInfo(this.room, this.title, this.host, this.viewers);
  factory RoomInfo.fromJson(Map<String, dynamic> j) => RoomInfo(
      j['room'] as String,
      (j['title'] ?? '') as String,
      (j['host'] ?? '') as String,
      (j['viewers'] ?? 0) as int);
}

class Api {
  static Future<List<RoomInfo>> rooms() async {
    final r = await http.get(Uri.parse('$kServerUrl/rooms'));
    if (r.statusCode != 200) throw Exception('rooms ${r.statusCode}');
    return (jsonDecode(r.body) as List)
        .map((e) => RoomInfo.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// role: 'host' অথবা 'viewer'
  static Future<Map<String, dynamic>> join(
      {required String role,
      required String name,
      String? room,
      String? title}) async {
    final r = await http.post(
      Uri.parse('$kServerUrl/join'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(
          {'role': role, 'name': name, 'room': room, 'title': title}),
    );
    if (r.statusCode != 200) throw Exception(r.body);
    return jsonDecode(r.body) as Map<String, dynamic>;
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  late Future<List<RoomInfo>> _future = Api.rooms();
  String _name = 'দর্শক${Random().nextInt(900) + 100}';

  void _refresh() => setState(() => _future = Api.rooms());

  void _toast(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Future<void> _watch(RoomInfo r) async {
    try {
      final j = await Api.join(role: 'viewer', name: _name, room: r.room);
      if (!mounted) return;
      await Navigator.push(
          context,
          MaterialPageRoute(
              builder: (_) => LivePage(
                  url: j['url'], token: j['token'], title: r.title, host: false)));
      _refresh();
    } catch (e) {
      _toast('রুমে ঢোকা যায়নি: $e');
    }
  }

  Future<void> _goLive() async {
    final nameC = TextEditingController(text: _name);
    final titleC = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('লাইভ শুরু করুন'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(
              controller: nameC,
              decoration: const InputDecoration(labelText: 'আপনার নাম')),
          TextField(
              controller: titleC,
              decoration: const InputDecoration(labelText: 'লাইভের বিষয়')),
        ]),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('বাতিল')),
          FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('শুরু করুন')),
        ],
      ),
    );
    if (ok != true || nameC.text.trim().isEmpty) return;
    _name = nameC.text.trim();
    try {
      final j = await Api.join(
          role: 'host',
          name: _name,
          title: titleC.text.trim().isEmpty ? 'আমার লাইভ' : titleC.text.trim());
      if (!mounted) return;
      await Navigator.push(
          context,
          MaterialPageRoute(
              builder: (_) => LivePage(
                  url: j['url'],
                  token: j['token'],
                  title: titleC.text.trim(),
                  host: true)));
      _refresh();
    } catch (e) {
      _toast('লাইভ শুরু করা যায়নি: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: const Text('Akah Live',
            style: TextStyle(fontWeight: FontWeight.bold)),
        actions: [
          IconButton(onPressed: _refresh, icon: const Icon(Icons.refresh))
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _goLive,
        icon: const Icon(Icons.videocam),
        label: const Text('লাইভ'),
      ),
      body: FutureBuilder<List<RoomInfo>>(
        future: _future,
        builder: (c, s) {
          if (s.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (s.hasError) {
            return Center(
                child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                  'সার্ভারের সাথে সংযোগ হয়নি। lib/config.dart-এ ঠিকানা ঠিক আছে কিনা দেখুন।\n${s.error}',
                  textAlign: TextAlign.center),
            ));
          }
          final list = s.data!;
          if (list.isEmpty) {
            return const Center(
                child: Text('এখন কেউ লাইভে নেই। প্রথমজন হয়ে লাইভ শুরু করুন।'));
          }
          return GridView.builder(
            padding: const EdgeInsets.all(12),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                childAspectRatio: 3 / 4),
            itemCount: list.length,
            itemBuilder: (c, i) {
              final r = list[i];
              return InkWell(
                onTap: () => _watch(r),
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          Color(0xFF5F3DC4 + i * 0x070B03),
                          const Color(0xFFD6336C)
                        ]),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        decoration: BoxDecoration(
                            color: const Color(0xFFFF5D7A),
                            borderRadius: BorderRadius.circular(6)),
                        child: const Text('লাইভ',
                            style: TextStyle(fontWeight: FontWeight.bold)),
                      ),
                      const Spacer(),
                      Text(r.host.isEmpty ? 'হোস্ট' : r.host,
                          style: const TextStyle(
                              fontSize: 17, fontWeight: FontWeight.bold)),
                      Text('${r.title} · 👁 ${r.viewers}'),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class LivePage extends StatefulWidget {
  final String url, token, title;
  final bool host;
  const LivePage(
      {super.key,
      required this.url,
      required this.token,
      required this.title,
      required this.host});
  @override
  State<LivePage> createState() => _LivePageState();
}

class _LivePageState extends State<LivePage> {
  final Room _room = Room();
  late final EventsListener<RoomEvent> _events = _room.createListener();
  final _msgs = <String>[];
  final _input = TextEditingController();
  final _scroll = ScrollController();
  String? _error;
  bool _connected = false;

  @override
  void initState() {
    super.initState();
    _events
      ..on<DataReceivedEvent>((e) {
        _add('${e.participant?.identity ?? ''}: ${utf8.decode(e.data)}');
      })
      ..listen((_) {
        if (mounted) setState(() {});
      });
    _connect();
  }

  Future<void> _connect() async {
    try {
      await _room.connect(widget.url, widget.token);
      if (widget.host) {
        await _room.localParticipant?.setCameraEnabled(true);
        await _room.localParticipant?.setMicrophoneEnabled(true);
      }
      if (mounted) setState(() => _connected = true);
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    }
  }

  void _add(String m) {
    if (!mounted) return;
    setState(() => _msgs.add(m));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.jumpTo(_scroll.position.maxScrollExtent);
      }
    });
  }

  Future<void> _send(String text) async {
    if (text.trim().isEmpty) return;
    await _room.localParticipant?.publishData(utf8.encode(text.trim()));
    _add('আপনি: ${text.trim()}');
    _input.clear();
  }

  VideoTrack? _videoTrack() {
    if (widget.host) {
      for (final p in _room.localParticipant?.videoTrackPublications ?? []) {
        final t = p.track;
        if (t is VideoTrack && !p.muted) return t;
      }
    }
    for (final rp in _room.remoteParticipants.values) {
      for (final p in rp.videoTrackPublications) {
        final t = p.track;
        if (p.subscribed && t is VideoTrack) return t;
      }
    }
    return null;
  }

  @override
  void dispose() {
    _events.dispose();
    _room.disconnect();
    _room.dispose();
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final track = _videoTrack();
    return Scaffold(
      body: Stack(children: [
        Positioned.fill(
          child: track != null
              ? VideoTrackRenderer(track, fit: VideoViewFit.cover)
              : Center(
                  child: _error != null
                      ? Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text('সংযোগ ব্যর্থ: $_error'))
                      : Text(_connected
                          ? (widget.host
                              ? 'ক্যামেরা চালু হচ্ছে…'
                              : 'হোস্টের ভিডিওর অপেক্ষায়…')
                          : 'সংযোগ হচ্ছে…')),
        ),
        SafeArea(
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.all(12),
              child: Row(children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                      color: const Color(0xFFFF5D7A),
                      borderRadius: BorderRadius.circular(6)),
                  child: const Text('লাইভ',
                      style: TextStyle(fontWeight: FontWeight.bold)),
                ),
                const SizedBox(width: 10),
                Expanded(
                    child: Text(widget.title,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 16, fontWeight: FontWeight.bold))),
                Text('👁 ${_room.remoteParticipants.length + 1}'),
                IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close)),
              ]),
            ),
            const Spacer(),
            SizedBox(
              height: 180,
              child: ListView.builder(
                controller: _scroll,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                itemCount: _msgs.length,
                itemBuilder: (c, i) => Align(
                  alignment: Alignment.centerLeft,
                  child: Container(
                    margin: const EdgeInsets.symmetric(vertical: 2),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                        color: Colors.black54,
                        borderRadius: BorderRadius.circular(12)),
                    child: Text(_msgs[i]),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Row(children: [
                Expanded(
                  child: TextField(
                    controller: _input,
                    onSubmitted: _send,
                    decoration: InputDecoration(
                      hintText: 'কিছু লিখুন…',
                      filled: true,
                      fillColor: Colors.black45,
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(30),
                          borderSide: BorderSide.none),
                    ),
                  ),
                ),
                IconButton(
                    onPressed: () => _send(_input.text),
                    icon: const Icon(Icons.send)),
                IconButton(
                    onPressed: () => _send('🎁'),
                    icon: const Text('🎁', style: TextStyle(fontSize: 22))),
              ]),
            ),
          ]),
        ),
      ]),
    );
  }
}
