class _CoinsTab extends StatelessWidget {
  const _CoinsTab({required this.userDocRef, required this.email});
  final DocumentReference userDocRef;
  final String email;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot>(
      stream: userDocRef.snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        final raw = snapshot.data?.data();
        final data = raw is Map<String, dynamic> ? raw : <String, dynamic>{};
        final coins = (data['coins'] as num?)?.toInt() ?? 0;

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
  final DocumentReference userDocRef;

  @override
  State<_GameTab> createState() => _GameTabState();
}
