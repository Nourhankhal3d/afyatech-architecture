import 'dart:typed_data';

import 'package:firebase_storage/firebase_storage.dart';

/// Thin wrapper over Firebase Storage (External layer, IdentityModule).
class StorageClient {
  StorageClient([FirebaseStorage? storage])
    : _storage = storage ?? FirebaseStorage.instance;

  final FirebaseStorage _storage;

  /// FR-006: uploads a license / national ID file and returns its download URL.
  Future<String> upload(String path, Uint8List bytes) async {
    final ref = _storage.ref(path);
    await ref.putData(bytes);
    return ref.getDownloadURL();
  }
}
