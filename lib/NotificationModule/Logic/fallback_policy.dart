class FallbackPolicy {
  const FallbackPolicy({
    this.channelOrder = const ['push', 'sms'],
    this.retryDelays = const [
      Duration(seconds: 1),
      Duration(seconds: 3),
      Duration(seconds: 10),
    ],
  });

  /// A new channel (for example WhatsApp) is added here and gets a client in External/.
  final List<String> channelOrder;

  /// Back-off between retries on one channel. With the defaults a critical alert reaches the
  /// last channel in well under 60 seconds (AVAIL-3).
  final List<Duration> retryDelays;
}
