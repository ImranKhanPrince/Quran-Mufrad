/// [n] with a comma between thousands: "1,651".
String grouped(int n) => '$n'.replaceAllMapped(RegExp(r'\B(?=(\d{3})+$)'), (_) => ',');

/// "14 words", "1 word".
String counted(int count, String one) => '${grouped(count)} ${count == 1 ? one : '${one}s'}';
