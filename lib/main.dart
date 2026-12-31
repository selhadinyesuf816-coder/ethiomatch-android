import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  runApp(const EthioMatchApp());
}

class EthioMatchApp extends StatelessWidget {
  const EthioMatchApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'EthioMatch',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorSchemeSeed: Colors.deepPurple,
        useMaterial3: true,
      ),
      home: StreamBuilder<User?>(
        stream: FirebaseAuth.instance.authStateChanges(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Scaffold(
              body: Center(child: CircularProgressIndicator()),
            );
          }
          if (snapshot.hasData && snapshot.data != null) {
            return MainShell(user: snapshot.data!);
          }
          return const AuthScreen();
        },
      ),
    );
  }
}

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _loading = false;
  String? _error;

  Future<void> _submit({required bool isRegister}) async {
    final email = _emailController.text.trim();
    final password = _passwordController.text.trim();

    if (email.isEmpty || password.isEmpty) {
      setState(() => _error = 'እባክህ ኢሜይል እና ፓስወርድ አስገባ።');
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      if (isRegister) {
        final cred = await FirebaseAuth.instance.createUserWithEmailAndPassword(
          email: email,
          password: password,
        );
        final uid = cred.user!.uid;
        await FirebaseFirestore.instance.collection('users').doc(uid).set(
          {
            'email': email,
            'coins': 0,
            'createdAt': FieldValue.serverTimestamp(),
          },
          SetOptions(merge: true),
        );
      } else {
        await FirebaseAuth.instance.signInWithEmailAndPassword(
          email: email,
          password: password,
        );
      }
    } on FirebaseAuthException catch (e) {
      setState(() => _error = e.message ?? 'የማረጋገጫ ስህተት ተፈጥሯል።');
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('EthioMatch')),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            TextField(
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(labelText: 'Email'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _passwordController,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Password'),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(
                _error!,
                style: const TextStyle(color: Colors.red),
                textAlign: TextAlign.center,
              ),
            ],
            const SizedBox(height: 20),
            if (_loading)
              const CircularProgressIndicator()
            else ...[
              FilledButton(
                onPressed: () => _submit(isRegister: false),
                child: const Text('Login'),
              ),
              TextButton(
                onPressed: () => _submit(isRegister: true),
                child: const Text('Register'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class MainShell extends StatefulWidget {
  const MainShell({super.key, required this.user});
  final User user;

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _index = 0;

  Future<void> _logout() async {
    await FirebaseAuth.instance.signOut();
  }

  @override
  Widget build(BuildContext context) {
    final userDocRef =
        FirebaseFirestore.instance.collection('users').doc(widget.user.uid);

    final pages = [
      _HomeTab(email: widget.user.email ?? ''),
      _CoinsTab(userDocRef: userDocRef, email: widget.user.email ?? ''),
      _GameTab(userDocRef: userDocRef),
      _ProfileTab(user: widget.user, onLogout: _logout),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('EthioMatch'),
        actions: [
          IconButton(
            tooltip: 'Logout',
            icon: const Icon(Icons.logout),
            onPressed: _logout,
          ),
        ],
      ),
      body: pages[_index],
      bottomNavigationBar: BottomNavigationBar(
        type: BottomNavigationBarType.fixed,
        currentIndex: _index,
        onTap: (i) => setState(() => _index = i),
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.home), label: 'Home'),
          BottomNavigationBarItem(
            icon: Icon(Icons.monetization_on),
            label: 'Coins',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.sports_esports),
            label: 'Game',
          ),
          BottomNavigationBarItem(icon: Icon(Icons.person), label: 'Profile'),
        ],
      ),
    );
  }
}

class _HomeTab extends StatelessWidget {
  const _HomeTab({required this.email});
  final String email;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'እንኳን ደህና መጡ ወደ EthioMatch',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Text('Email: $email'),
                const SizedBox(height: 12),
                const Text(
                  'Auth፣ Firestore ኮይን እና የሙከራ Game ትር ገብተዋል።',
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CoinsTab extends StatelessWidget {
  const _CoinsTab({required this.userDocRef, required this.email});
  final DocumentReference> userDocRef;
  final String email;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot>>(
      stream: userDocRef.snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        final data = snapshot.data?.data();
        final coins = (data?['coins'] as num?)?.toInt() ?? 0;

        return Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text('Email: $email'),
              const SizedBox(height: 10),
              Text(
                'Coins: $coins',
                style:
                    const TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              const Text(
                'Firestore collection: users / uid',
                style: TextStyle(color: Colors.grey),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _GameTab extends StatefulWidget {
  const _GameTab({required this.userDocRef});
  final DocumentReference> userDocRef;

  @override
  State<_GameTab> createState() => _GameTabState();
}

class _GameTabState extends State<_GameTab> {
  final Random _rng = Random();
  bool _busy = false;
  String _status = 'ጨዋታ ለመጀመር 10 ኮይን ይያዙ (አሸናፊ = +20)';

  Future<void> _playCoinFlip(bool pickHeads) async {
    if (_busy) return;
    setState(() => _busy = true);

    try {
      final won = _rng.nextBool();
      final delta = won ? 20 : -10;

      await FirebaseFirestore.instance.runTransaction((tx) async {
        final snap = await tx.get(widget.userDocRef);
        final current = (snap.data()?['coins'] as num?)?.toInt() ?? 0;
        if (current < 10) {
          throw StateError('በቂ ኮይን የለም (ቢያንስ 10 ያስፈልጋል)');
        }
        final next = (current + delta).clamp(0, 1 << 30);
        tx.set(
          widget.userDocRef,
          {'coins': next},
          SetOptions(merge: true),
        );
      });

      final choice = pickHeads ? 'Heads' : 'Tails';
      final result = won ? 'Heads/Tails ተሳክቷል (+20)' : 'አልተሳካም (-10)';
      setState(() => _status = 'ምርጫህ: $choice — $result');
    } catch (e) {
      setState(() => _status = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot>>(
      stream: userDocRef.snapshots(),
      builder: (context, snapshot) {
        final coins = (snapshot.data?.data()?['coins'] as num?)?.toInt() ?? 0;
        return Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                'Balance: $coins Coins',
                style:
                    const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              Text(_status, textAlign: TextAlign.center),
              const SizedBox(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  FilledButton(
                    onPressed: _busy ? null : () => _playCoinFlip(true),
                    child: const Text('Heads (10)'),
                  ),
                  const SizedBox(width: 12),
                  OutlinedButton(
                    onPressed: _busy ? null : () => _playCoinFlip(false),
                    child: const Text('Tails (10)'),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

class _ProfileTab extends StatelessWidget {
  const _ProfileTab({required this.user, required this.onLogout});
  final User user;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: MainAxisAlignment.start,
        children: [
          Text('Email: ${user.email ?? ''}'),
          const SizedBox(height: 8),
          Text('UID: ${user.uid}'),
          const SizedBox(height: 24),
          OutlinedButton.icon(
            onPressed: onLogout,
            icon: const Icon(Icons.logout),
            label: const Text('Logout'),
          ),
        ],
      ),
    );
  }
}
