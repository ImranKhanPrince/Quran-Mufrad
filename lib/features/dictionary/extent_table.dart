import 'dart:typed_data';

/// The rows of a long list with their heights known in advance. All offsets
/// are worked out once, so finding a row or a position never lays anything
/// out.
class ExtentTable<T> {
  ExtentTable(this.rows, double Function(T row) extentOf)
    : _offsets = Float64List(rows.length + 1) {
    for (var i = 0; i < rows.length; i++) {
      _offsets[i + 1] = _offsets[i] + extentOf(rows[i]);
    }
  }

  final List<T> rows;

  /// Where each row begins; one more entry for the end of the last.
  final Float64List _offsets;

  int get length => rows.length;

  /// Height of the whole list.
  double get extent => _offsets.last;

  /// Distance from the top of the list to row [index].
  double offsetOf(int index) => _offsets[index];

  double extentAt(int index) => _offsets[index + 1] - _offsets[index];

  /// The row that covers [offset]; the first or last one when it lies outside
  /// the list. -1 for an empty list.
  int indexAt(double offset) {
    if (rows.isEmpty) return -1;
    var low = 0;
    var high = rows.length - 1;
    while (low < high) {
      final middle = (low + high + 1) ~/ 2;
      if (_offsets[middle] <= offset) {
        low = middle;
      } else {
        high = middle - 1;
      }
    }
    return low;
  }
}
