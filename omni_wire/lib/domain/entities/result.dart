class Result<T> {
  final T? data;
  final bool error;
  final String errorMessage;

  const Result(this.data, this.error, this.errorMessage);
}
