import 'package:cloud_firestore/cloud_firestore.dart';

class EventService {
  EventService._();

  static final EventService instance = EventService._();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  late final Stream<QuerySnapshot<Map<String, dynamic>>> _eventsStream =
      _firestore.collection('events').orderBy('tanggal').snapshots();

  Stream<QuerySnapshot<Map<String, dynamic>>> watchEvents() => _eventsStream;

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
