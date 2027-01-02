import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

final _db = FirebaseFirestore.instance;

Future<void> openListingChat(BuildContext context, {required String listingId, required Map<String, dynamic> listing}) async {
  final user = FirebaseAuth.instance.currentUser;
  final ownerId = (listing['ownerId'] ?? '').toString();
  if (user == null) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Chat ke liye pehle login karein.')),
    );
    return;
  }
  if (ownerId.isEmpty || ownerId == user.uid) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Is listing ke owner se chat available nahi hai.')),
    );
    return;
  }
  final ids = [ownerId, user.uid]..sort();
  final chatId = '${listingId}_${ids.join('_')}';
  try {
    await _db.collection('chats').doc(chatId).set({
      'listingId': listingId,
      'listingTitle': (listing['title'] ?? 'Rental item').toString(),
      'ownerId': ownerId,
      'renterId': user.uid,
      'participants': [ownerId, user.uid],
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
    if (!context.mounted) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ChatRoomPage(
          chatId: chatId,
          title: (listing['title'] ?? 'Chat').toString(),
        ),
      ),
    );
  } catch (error) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Chat open nahi hui: $error')),
      );
    }
  }
}

Future<void> openBookingChat(BuildContext context, {required String bookingId, required Map<String, dynamic> booking}) async {
  final user = FirebaseAuth.instance.currentUser;
  final ownerId = (booking['ownerId'] ?? '').toString();
  final renterId = (booking['renterId'] ?? '').toString();
  if (user == null || ownerId.isEmpty || renterId.isEmpty || (user.uid != ownerId && user.uid != renterId)) return;
  try {
    await _db.collection('chats').doc(bookingId).set({
      'bookingId': bookingId,
      'listingId': (booking['listingId'] ?? '').toString(),
      'listingTitle': (booking['listingTitle'] ?? 'Rental item').toString(),
      'ownerId': ownerId,
      'renterId': renterId,
      'participants': [ownerId, renterId],
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
    if (!context.mounted) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ChatRoomPage(
          chatId: bookingId,
          title: (booking['listingTitle'] ?? 'Chat').toString(),
        ),
      ),
    );
  } catch (error) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Booking chat open nahi hui: $error')),
      );
    }
  }
}

class ListingCommentsSection extends StatefulWidget {
  final String listingId;
  const ListingCommentsSection({super.key, required this.listingId});
  @override
  State<ListingCommentsSection> createState() => _ListingCommentsSectionState();
}

class _ListingCommentsSectionState extends State<ListingCommentsSection> {
  final controller = TextEditingController();
  bool sending = false;

  Future<void> send() async {
    final user = FirebaseAuth.instance.currentUser;
    final text = controller.text.trim();
    if (user == null || text.isEmpty || sending) return;
    setState(() => sending = true);
    try {
      await _db.collection('listings').doc(widget.listingId).collection('comments').add({
        'text': text, 'userId': user.uid, 'userName': user.displayName ?? user.email ?? 'User',
        'createdAt': FieldValue.serverTimestamp(),
      });
      if (!mounted) return;
      controller.clear();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Comment send nahi hua: $e')));
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  @override
  void dispose() { controller.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Text('Comments', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
      const SizedBox(height: 8),
      Row(children: [
        Expanded(child: TextField(controller: controller, minLines: 1, maxLines: 3, decoration: const InputDecoration(hintText: 'Sawal ya comment likhein...', border: OutlineInputBorder()))),
        IconButton(onPressed: sending ? null : send, icon: sending ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.send)),
      ]),
      StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: _db.collection('listings').doc(widget.listingId).collection('comments').orderBy('createdAt').snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) return const Text('Comments load nahi ho pa rahe.');
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
          if (snapshot.data!.docs.isEmpty) return const Text('Abhi koi comment nahi hai.');
          return Column(children: snapshot.data!.docs.map((doc) {
            final data = doc.data();
            return ListTile(contentPadding: EdgeInsets.zero, leading: const CircleAvatar(child: Icon(Icons.person)), title: Text((data['userName'] ?? 'User').toString()), subtitle: Text((data['text'] ?? '').toString()));
          }).toList());
        },
      ),
    ],
  );
}

class MessagesPage extends StatelessWidget {
  const MessagesPage({super.key});
  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return const Center(child: Text('Login zaroori hai.'));
    return Scaffold(
      appBar: AppBar(title: const Text('Messages')),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: _db.collection('chats').where('participants', arrayContains: user.uid).snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) return Center(child: Text('Chats load error: ${snapshot.error}'));
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
          final docs = [...snapshot.data!.docs];
          docs.sort((a, b) {
            final at = a.data()['updatedAt']; final bt = b.data()['updatedAt'];
            final am = at is Timestamp ? at.millisecondsSinceEpoch : 0;
            final bm = bt is Timestamp ? bt.millisecondsSinceEpoch : 0;
            return bm.compareTo(am);
          });
          if (docs.isEmpty) return const Center(child: Text('Abhi koi chat nahi hai.\nListing par jaakar owner se baat karein.', textAlign: TextAlign.center));
          return ListView.builder(itemCount: docs.length, itemBuilder: (context, index) {
            final doc = docs[index]; final data = doc.data();
            return ListTile(
              leading: const CircleAvatar(child: Icon(Icons.chat_bubble_outline)),
              title: Text((data['listingTitle'] ?? 'Rental chat').toString()),
              subtitle: Text((data['lastMessage'] ?? 'Message bhejein').toString()),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ChatRoomPage(chatId: doc.id, title: (data['listingTitle'] ?? 'Chat').toString()))),
            );
          });
        },
      ),
    );
  }
}

class ChatRoomPage extends StatefulWidget {
  final String chatId;
  final String title;
  const ChatRoomPage({super.key, required this.chatId, required this.title});
  @override
  State<ChatRoomPage> createState() => _ChatRoomPageState();
}

class _ChatRoomPageState extends State<ChatRoomPage> {
  final controller = TextEditingController();
  bool sending = false;

  Future<void> send() async {
    final user = FirebaseAuth.instance.currentUser;
    final text = controller.text.trim();
    if (user == null || text.isEmpty || sending) return;
    setState(() => sending = true);
    final chat = _db.collection('chats').doc(widget.chatId);
    try {
      await chat.collection('messages').add({
        'text': text, 'senderId': user.uid, 'senderName': user.displayName ?? user.email ?? 'User',
        'createdAt': FieldValue.serverTimestamp(),
      });
      await chat.set({'lastMessage': text, 'updatedAt': FieldValue.serverTimestamp()}, SetOptions(merge: true));
      if (!mounted) return;
      controller.clear();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Message send nahi hua: $e')));
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  @override
  void dispose() { controller.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: Column(children: [
        Expanded(child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: _db.collection('chats').doc(widget.chatId).collection('messages').orderBy('createdAt').snapshots(),
          builder: (context, snapshot) {
            if (snapshot.hasError) return const Center(child: Text('Messages load nahi ho pa rahe.'));
            if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
            final docs = snapshot.data!.docs;
            if (docs.isEmpty) return const Center(child: Text('Chat shuru karein.'));
            return ListView.builder(padding: const EdgeInsets.all(12), itemCount: docs.length, itemBuilder: (context, index) {
              final data = docs[index].data(); final mine = data['senderId'] == uid;
              return Align(
                alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
                child: Container(
                  constraints: const BoxConstraints(maxWidth: 300),
                  margin: const EdgeInsets.symmetric(vertical: 4),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: mine ? Theme.of(context).colorScheme.primaryContainer : Colors.grey.shade200, borderRadius: BorderRadius.circular(14)),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    if (!mine) Text((data['senderName'] ?? 'User').toString(), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                    Text((data['text'] ?? '').toString()),
                  ]),
                ),
              );
            });
          },
        )),
        SafeArea(child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
          child: Row(children: [
            Expanded(child: TextField(controller: controller, minLines: 1, maxLines: 4, decoration: const InputDecoration(hintText: 'Message likhein...', border: OutlineInputBorder()))),
            const SizedBox(width: 8),
            IconButton.filled(onPressed: sending ? null : send, icon: sending ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.send)),
          ]),
        )),
      ]),
    );
  }
}
