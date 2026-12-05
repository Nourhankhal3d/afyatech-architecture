/// Port for the push provider (FCM). Returns true when the provider accepted the message.
abstract class PushClient {
  Future<bool> send({
    required String userId,
    required String title,
    required String body,
  });
}
