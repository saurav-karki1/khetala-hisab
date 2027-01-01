import 'package:cloud_firestore/cloud_firestore.dart';

/// Represents a single write operation in a remote batch.
class RemoteWriteOperation {
  final String path;
  final Map<String, dynamic> data;
  final bool merge;

  const RemoteWriteOperation({
    required this.path,
    required this.data,
    this.merge = true,
  });

  @override
  String toString() => 'RemoteWriteOperation(path: $path, merge: $merge)';
}

/// Abstract client for remote database batch synchronization.
abstract class RemoteSyncClient {
  /// Commits a batch of write operations to the remote endpoint.
  Future<void> commitBatch(List<RemoteWriteOperation> operations);
}

/// Production implementation backed by Firebase Firestore.
class FirestoreRemoteSyncClient implements RemoteSyncClient {
  final FirebaseFirestore? _explicitFirestore;

  FirestoreRemoteSyncClient({FirebaseFirestore? firestore})
    : _explicitFirestore = firestore;

  FirebaseFirestore get _firestore =>
      _explicitFirestore ?? FirebaseFirestore.instance;

  @override
  Future<void> commitBatch(List<RemoteWriteOperation> operations) async {
    if (operations.isEmpty) return;
    final batch = _firestore.batch();
    for (final op in operations) {
      final docRef = _firestore.doc(op.path);
      batch.set(docRef, op.data, SetOptions(merge: op.merge));
    }
    await batch.commit();
  }
}

/// Abstract client for querying and pulling remote collections.
abstract class RemotePullClient {
  /// Fetches documents from a subcollection of a household.
  Future<List<Map<String, dynamic>>> fetchSubcollection({
    required String householdId,
    required String subcollection,
    DateTime? updatedAfter,
  });

  /// Finds all households owned by the given auth UID.
  Future<List<Map<String, dynamic>>> findHouseholdsForOwner(String ownerUid);

  /// Fetches a single household document by ID.
  Future<Map<String, dynamic>?> fetchHousehold(String householdId);
}

/// Production implementation backed by Firebase Firestore.
class FirestoreRemotePullClient implements RemotePullClient {
  final FirebaseFirestore? _explicitFirestore;

  FirestoreRemotePullClient({FirebaseFirestore? firestore})
    : _explicitFirestore = firestore;

  FirebaseFirestore get _firestore =>
      _explicitFirestore ?? FirebaseFirestore.instance;

  @override
  Future<List<Map<String, dynamic>>> fetchSubcollection({
    required String householdId,
    required String subcollection,
    DateTime? updatedAfter,
  }) async {
    final collection = _firestore
        .collection('households')
        .doc(householdId)
        .collection(subcollection);

    Query<Map<String, dynamic>> query = collection;
    if (updatedAfter != null) {
      final fieldName = subcollection == 'audit_events'
          ? 'timestamp'
          : 'updated_at';
      query = query.where(
        fieldName,
        isGreaterThan: Timestamp.fromDate(updatedAfter),
      );
    }
    final snapshot = await query.get();
    return snapshot.docs.map((doc) => doc.data()).toList();
  }

  @override
  Future<List<Map<String, dynamic>>> findHouseholdsForOwner(
    String ownerUid,
  ) async {
    final query = _firestore
        .collection('households')
        .where('owner_uid', isEqualTo: ownerUid);
    final snapshot = await query.get();
    return snapshot.docs.map((doc) {
      final data = doc.data();
      if (!data.containsKey('id')) {
        data['id'] = doc.id;
      }
      return data;
    }).toList();
  }

  @override
  Future<Map<String, dynamic>?> fetchHousehold(String householdId) async {
    final doc = await _firestore
        .collection('households')
        .doc(householdId)
        .get();
    if (!doc.exists || doc.data() == null) return null;
    final data = doc.data()!;
    if (!data.containsKey('id')) {
      data['id'] = doc.id;
    }
    return data;
  }
}
