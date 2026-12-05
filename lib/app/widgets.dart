import 'package:flutter/material.dart';

import 'package:afyatech_architecture/app/app_colors.dart';

/// White 24 px card used by every screen, the same look as the existing patient app's cards.
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.color,
    this.padding = const EdgeInsets.all(16),
  });

  final Widget child;
  final Color? color;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => Card(
    color: color,
    margin: const EdgeInsets.symmetric(vertical: 6),
    child: Padding(padding: padding, child: child),
  );
}

/// Loading / error / empty states shared by all screens.
class StateView extends StatelessWidget {
  const StateView.loading({super.key})
    : message = null,
      isError = false,
      loading = true;
  const StateView.empty(this.message, {super.key})
    : isError = false,
      loading = false;
  const StateView.error(this.message, {super.key})
    : isError = true,
      loading = false;

  final String? message;
  final bool isError;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    if (loading) return const Center(child: CircularProgressIndicator());
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          message ?? '',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: isError ? AppColors.error : AppColors.textLight,
          ),
        ),
      ),
    );
  }
}

/// Wraps a stream with loading, error and empty handling.
class StreamList<T> extends StatelessWidget {
  const StreamList({
    super.key,
    required this.stream,
    required this.emptyText,
    required this.itemBuilder,
    this.transform,
  });

  final Stream<List<T>> stream;
  final String emptyText;
  final Widget Function(BuildContext, T) itemBuilder;

  /// Filters or sorts the items without changing the stream (so the listener is kept).
  final List<T> Function(List<T>)? transform;

  @override
  Widget build(BuildContext context) => StreamBuilder<List<T>>(
    stream: stream,
    builder: (context, snap) {
      if (snap.hasError) return StateView.error(errorText(snap.error!));
      if (!snap.hasData) return const StateView.loading();
      final items = transform == null ? snap.data! : transform!(snap.data!);
      if (items.isEmpty) return StateView.empty(emptyText);
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [for (final i in items) itemBuilder(context, i)],
      );
    },
  );
}

/// Turns an error key (from a view model) or an exception into a user message.
String errorText(Object error) {
  final key = error.toString();
  return switch (key) {
    'unauthenticated' => 'Please sign in again.',
    'permissionDenied' ||
    'permission-denied' => 'You are not allowed to do this.',
    'notFound' => 'The item was not found.',
    'failedPrecondition' => 'This cannot be done in the current state.',
    'invalidArgument' => 'Some of the entered data is not valid.',
    'alreadyExists' => 'This was already done.',
    'unavailable' => 'The service is unavailable. Try again.',
    'gateway_not_configured' => 'Online payment is not available yet.',
    'slot_taken' => 'This slot was just taken. Choose another one.',
    _ => 'Something went wrong. Try again.',
  };
}

void showSnack(BuildContext context, String text) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

String formatDateTime(DateTime d) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${d.year}-${two(d.month)}-${two(d.day)} ${two(d.hour)}:${two(d.minute)}';
}

String formatMoney(int piasters) =>
    '${(piasters / 100).toStringAsFixed(2)} EGP';

DateTime? toDate(Object? v) =>
    v == null ? null : (v as dynamic).toDate() as DateTime;
