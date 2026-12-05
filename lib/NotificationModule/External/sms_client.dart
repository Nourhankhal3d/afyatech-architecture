/// Port for the SMS gateway (provider still to be chosen). Returns true when the gateway accepted the message.
abstract class SMSClient {
  Future<bool> send({
    required String userId,
    required String title,
    required String body,
  });
}
