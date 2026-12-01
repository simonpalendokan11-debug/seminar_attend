import 'package:cloud_firestore/cloud_firestore.dart';

class EventService {
  EventService._();

  static final EventService instance = EventService._();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  Stream<QuerySnapshot<Map<String, dynamic>>> watchEvents() {
    return _firestore
        .collection('events')
        .orderBy('tanggal', descending: true)
        .snapshots()
        .asBroadcastStream();
  }

  Future<void> addEvent(Map<String, dynamic> data) async {
    final eventRef = _firestore.collection('events').doc();
    await eventRef.set({
      ...data,
      'eventId': eventRef.id,
    });
  }

  Future<void> updateEvent(
    String eventId,
    Map<String, dynamic> data,
  ) async {
    await _firestore.collection('events').doc(eventId).update(data);
  }
}
