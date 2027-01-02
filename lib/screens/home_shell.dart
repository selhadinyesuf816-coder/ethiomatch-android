import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../core/app_theme.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key, required this.user});

  final User user;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _tabIndex = 0;

  DocumentReference<Map<String, dynamic>> get _userRef =>
      FirebaseFirestore.instance.collection('users').doc(widget.user.uid);

  String _chatIdFor(String otherUid) {
    final ids = [widget.user.uid, otherUid]..sort();
    return '${ids[0]}_${ids[1]}';
  }

  Future<void> _sendLike(Map<String, dynamic> target, {bool superLike = false}) async {
    final targetUid = (target['uid'] ?? '').toString();
    if (targetUid.isEmpty || targetUid == widget.user.uid) return;

    if (superLike) {
      final snap = await _userRef.get();
      final coins = (snap.data()?['coins'] as int?) ?? 0;
      if (coins < 15) {
        _toast('Super Like ለማድረግ በቂ ሳንቲም የለዎትም (15 ያስፈልጋል)።');
        return;
      }
      await _userRef.set({'coins': coins - 15}, SetOptions(merge: true));
    }

    await FirebaseFirestore.instance
        .collection('users')
        .doc(targetUid)
        .collection('likes')
        .doc(widget.user.uid)
        .set({
      'fromUid': widget.user.uid,
      'fromName': widget.user.displayName ?? widget.user.email ?? 'Member',
      'superLike': superLike,
      'createdAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));

    _toast(superLike ? 'Super Like ተልኳል!' : 'Like ተልኳል!');
  }

  void _openChat(String otherUid, String otherName) {
    final chatId = _chatIdFor(otherUid);
    final msgCtrl = TextEditingController();

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 16,
          bottom: MediaQuery.of(ctx).viewInsets.bottom + 16,
        ),
        child: SizedBox(
          height: 440,
          child: Column(
            children: [
              Text(
                otherName,
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
              ),
              const Divider(),
              Expanded(
                child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                  stream: FirebaseFirestore.instance
                      .collection('chats')
                      .doc(chatId)
                      .collection('messages')
                      .orderBy('createdAt', descending: false)
                      .snapshots(),
                  builder: (context, snap) {
                    final docs = snap.data?.docs ?? [];
                    if (docs.isEmpty) {
                      return const Center(child: Text('መልእክት ይጀምሩ...'));
                    }
                    return ListView.builder(
                      itemCount: docs.length,
                      itemBuilder: (_, i) {
                        final m = docs[i].data();
                        final isMe = m['senderId'] == widget.user.uid;
                        return Align(
                          alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
                          child: Container(
                            margin: const EdgeInsets.symmetric(vertical: 4),
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            decoration: BoxDecoration(
                              color: isMe ? AppColors.primary : Colors.grey.shade200,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Text(
                              (m['text'] ?? '').toString(),
                              style: TextStyle(color: isMe ? Colors.white : Colors.black87),
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: msgCtrl,
                      decoration: const InputDecoration(hintText: 'መልእክት ይጻፉ...'),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.send, color: AppColors.primary),
                    onPressed: () async {
                      final text = msgCtrl.text.trim();
                      if (text.isEmpty) return;
                      msgCtrl.clear();
                      await FirebaseFirestore.instance
                          .collection('chats')
                          .doc(chatId)
                          .set({
                        'members': [widget.user.uid, otherUid],
                        'updatedAt': FieldValue.serverTimestamp(),
                      }, SetOptions(merge: true));
                      await FirebaseFirestore.instance
                          .collection('chats')
                          .doc(chatId)
                          .collection('messages')
                          .add({
                        'senderId': widget.user.uid,
                        'text': text,
                        'createdAt': FieldValue.serverTimestamp(),
                      });
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openManualDepositSheet() {
    String method = 'Telebirr';
    final amountCtrl = TextEditingController(text: '100');
    final refCtrl = TextEditingController();

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) => Padding(
          padding: EdgeInsets.only(
            left: 16,
            right: 16,
            top: 16,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 16,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'የሳንቲም መሙያ ጥያቄ (Manual Approval)',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: method,
                isExpanded: true,
                items: const [
                  DropdownMenuItem(value: 'Telebirr', child: Text('Telebirr')),
                  DropdownMenuItem(value: 'CBE', child: Text('Commercial Bank of Ethiopia (CBE)')),
                ],
                onChanged: (v) {
                  if (v != null) setModal(() => method = v);
                },
                decoration: const InputDecoration(labelText: 'የመክፈያ መንገድ'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: amountCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'መጠን (ETB)'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: refCtrl,
                decoration: const InputDecoration(labelText: 'የደረሰኝ ቁጥር / Reference'),
              ),
              const SizedBox(height: 14),
              ElevatedButton(
                onPressed: () async {
                  final refCode = refCtrl.text.trim();
                  final amount = int.tryParse(amountCtrl.text.trim()) ?? 0;
                  if (refCode.isEmpty || amount <= 0) {
                    _toast('ትክክለኛ መጠን እና የደረሰኝ ቁጥር ያስገቡ።');
                    return;
                  }
                  await FirebaseFirestore.instance.collection('deposit_requests').add({
                    'uid': widget.user.uid,
                    'email': widget.user.email,
                    'method': method,
                    'amountEtb': amount,
                    'reference': refCode,
                    'status': 'pending',
                    'createdAt': FieldValue.serverTimestamp(),
                  });
                  if (ctx.mounted) Navigator.pop(ctx);
                  _toast('ጥያቄዎ ተልኳል። በአስተዳዳሪ እስኪጸድቅ ይጠብቁ።');
                },
                child: const Text('ጥያቄ ላክ'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: _userRef.snapshots(),
      builder: (context, userSnap) {
        final me = userSnap.data?.data() ?? <String, dynamic>{};
        final coins = (me['coins'] as int?) ?? 0;
        final myName = (me['name'] ?? widget.user.displayName ?? 'User').toString();
        final myBio = (me['bio'] ?? '').toString();

        final pages = [
          _buildDiscoverTab(),
          _buildLikesTab(),
          _buildChatsTab(),
          _buildProfileTab(myName, myBio, coins),
        ];

        return Scaffold(
          appBar: AppBar(
            title: const Text('EthioMatch'),
            actions: [
              TextButton.icon(
                onPressed: _openManualDepositSheet,
                icon: const Icon(Icons.account_balance_wallet),
                label: Text('$coins'),
              ),
            ],
          ),
          body: pages[_tabIndex],
          bottomNavigationBar: BottomNavigationBar(
            currentIndex: _tabIndex,
            type: BottomNavigationBarType.fixed,
            selectedItemColor: AppColors.primary,
            onTap: (i) => setState(() => _tabIndex = i),
            items: const [
              BottomNavigationBarItem(icon: Icon(Icons.local_fire_department), label: 'Match'),
              BottomNavigationBarItem(icon: Icon(Icons.favorite), label: 'Likes'),
              BottomNavigationBarItem(icon: Icon(Icons.chat_bubble), label: 'Chat'),
              BottomNavigationBarItem(icon: Icon(Icons.person), label: 'Me'),
            ],
          ),
        );
      },
    );
  }

  Widget _buildDiscoverTab() {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance.collection('users').limit(30).snapshots(),
      builder: (context, snap) {
        final others = (snap.data?.docs ?? [])
            .where((d) => d.id != widget.user.uid)
            .toList();

        if (others.isEmpty) {
          return const Center(
            child: Text('ሌሎች ተጠቃሚዎች እስኪመዘገቡ ይጠብቁ።'),
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: others.length,
          itemBuilder: (_, i) {
            final data = others[i].data();
            final uid = others[i].id;
            final name = (data['name'] ?? 'Member').toString();
            final city = (data['city'] ?? 'Ethiopia').toString();
            final bio = (data['bio'] ?? '').toString();

            return Card(
              margin: const EdgeInsets.only(bottom: 12),
              child: ListTile(
                title: Text(name, style: const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Text('$city • $bio'),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.star, color: Colors.amber),
                      onPressed: () => _sendLike({...data, 'uid': uid}, superLike: true),
                    ),
                    IconButton(
                      icon: const Icon(Icons.favorite, color: AppColors.primary),
                      onPressed: () => _sendLike({...data, 'uid': uid}),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildLikesTab() {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _userRef.collection('likes').snapshots(),
      builder: (context, snap) {
        final docs = snap.data?.docs ?? [];
        if (docs.isEmpty) {
          return const Center(child: Text('ገና Like ያደረገዎት ሰው የለም።'));
        }
        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: docs.length,
          itemBuilder: (_, i) {
            final d = docs[i].data();
            final fromUid = (d['fromUid'] ?? docs[i].id).toString();
            final fromName = (d['fromName'] ?? 'Member').toString();
            return Card(
              child: ListTile(
                leading: const Icon(Icons.favorite, color: AppColors.primary),
                title: Text(fromName),
                subtitle: Text(d['superLike'] == true ? 'Super Like' : 'Like'),
                onTap: () => _openChat(fromUid, fromName),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildChatsTab() {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('chats')
          .where('members', arrayContains: widget.user.uid)
          .snapshots(),
      builder: (context, snap) {
        final docs = snap.data?.docs ?? [];
        if (docs.isEmpty) {
          return const Center(child: Text('ምንም ውይይት የለም።'));
        }
        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: docs.length,
          itemBuilder: (_, i) {
            final members = List<String>.from(docs[i].data()['members'] ?? []);
            final otherUid = members.firstWhere(
              (id) => id != widget.user.uid,
              orElse: () => widget.user.uid,
            );
            return Card(
              child: ListTile(
                leading: const Icon(Icons.chat_bubble),
                title: Text('Chat: $otherUid'),
                onTap: () => _openChat(otherUid, 'Member'),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildProfileTab(String name, String bio, int coins) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        ListTile(
          title: Text(name, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          subtitle: Text(widget.user.email ?? ''),
        ),
        ListTile(
          title: const Text('Bio'),
          subtitle: Text(bio.isEmpty ? 'ባዮ አልተሞላም' : bio),
        ),
        Card(
          child: ListTile(
            leading: const Icon(Icons.account_balance_wallet, color: AppColors.primary),
            title: Text('$coins Coins'),
            subtitle: const Text('Telebirr / CBE Manual Deposit'),
            trailing: ElevatedButton(
              onPressed: _openManualDepositSheet,
              child: const Text('ሙላ'),
            ),
          ),
        ),
        const SizedBox(height: 16),
        ListTile(
          leading: const Icon(Icons.logout, color: Colors.red),
          title: const Text('ውጣ (Logout)'),
          onTap: () => FirebaseAuth.instance.signOut(),
        ),
      ],
    );
  }
}
