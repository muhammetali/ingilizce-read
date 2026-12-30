import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Keeps a provider up to date with a query of the database. Every query that a screen depends on goes through here.
///
/// The first error is the last word. A provider that follows another one pauses it for a moment with every change, and
/// Drift asks a query that has no answer again after a pause: a broken database would be asked for ever.
StreamProvider<T> queryProvider<T>(Stream<T> Function(Ref ref) watch) => StreamProvider(
  (ref) => watch(ref).transform(
    StreamTransformer.fromHandlers(
      handleError: (error, stack, sink) => sink
        ..addError(error, stack)
        ..close(),
    ),
  ),
  retry: (_, _) => null,
);

/// What follows from two answers, once both are there.
AsyncValue<T> fromBoth<A, B, T>(AsyncValue<A> first, AsyncValue<B> second, T Function(A first, B second) work) =>
    switch ((first, second)) {
      (AsyncError(:final error, :final stackTrace), _) ||
      (_, AsyncError(:final error, :final stackTrace)) => AsyncError(error, stackTrace),
      (AsyncData(value: final first), AsyncData(value: final second)) => AsyncData(work(first, second)),
      _ => const AsyncLoading(),
    };
