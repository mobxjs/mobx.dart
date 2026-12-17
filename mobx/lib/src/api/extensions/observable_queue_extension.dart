part of '../extensions.dart';

/// Turn a [Queue] into an [ObservableQueue].
extension ObservableQueueExtension<T> on Queue<T> {
  ObservableQueue<T> asObservable({
    ReactiveContext? context,
    String? name,
    EqualityComparer<T>? equals,
  }) => ObservableQueue<T>.of(
    this,
    context: context,
    name: name,
    equals: equals,
  );
}
