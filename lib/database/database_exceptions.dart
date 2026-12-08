class TransactionVoidException implements Exception {
  final String message;

  const TransactionVoidException(this.message);

  @override
  String toString() => message;
}
