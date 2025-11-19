import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  final User? _user = FirebaseAuth.instance.currentUser;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// Marks all unread notifications as read using a batch write
  Future<void> _markNotificationsAsRead(
    List<QueryDocumentSnapshot> docs,
  ) async {
    final batch = _firestore.batch();

    for (var doc in docs) {
      if ((doc.data() as Map<String, dynamic>)['isRead'] == false) {
        batch.update(doc.reference, {'isRead': true});
      }
    }

    await batch.commit();
  }

  @override
  Widget build(BuildContext context) {
    if (_user == null) {
      return const Scaffold(
        body: Center(child: Text('Please log in to see notifications.')),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Notifications')),
      body: StreamBuilder<QuerySnapshot>(
        stream: _firestore
            .collection('notifications')
            .where('userId', isEqualTo: _user.uid)
            .orderBy('createdAt', descending: true)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return const Center(child: Text('You have no notifications.'));
          }

          final docs = snapshot.data!.docs;

          // Only mark unread notifications as read once after first frame
          final unreadDocs = docs
              .where(
                (d) => (d.data() as Map<String, dynamic>)['isRead'] == false,
              )
              .toList();
          if (unreadDocs.isNotEmpty) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              _markNotificationsAsRead(unreadDocs);
            });
          }

          return ListView.builder(
            itemCount: docs.length,
            itemBuilder: (context, index) {
              final data = docs[index].data() as Map<String, dynamic>;

              // Check unread before marking as read
              final bool wasUnread = data['isRead'] == false;

              final timestamp = data['createdAt'] is Timestamp
                  ? data['createdAt'] as Timestamp
                  : null;
              final formattedDate = timestamp != null
                  ? DateFormat('MM/dd/yy hh:mm a').format(timestamp.toDate())
                  : '';

              return ListTile(
                leading: Icon(
                  wasUnread ? Icons.circle : Icons.circle_outlined,
                  color: wasUnread ? Colors.deepPurple : Colors.grey,
                  size: 12,
                ),
                title: Text(
                  data['title'] ?? 'No Title',
                  style: TextStyle(
                    fontWeight: wasUnread ? FontWeight.bold : FontWeight.normal,
                  ),
                ),
                subtitle: Text('${data['body'] ?? ''}\n$formattedDate'),
                isThreeLine: true,
              );
            },
          );
        },
      ),
    );
  }
}
