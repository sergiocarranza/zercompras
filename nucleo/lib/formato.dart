// Formatos de fecha, número de compra, cantidades y montos (sin dependencias extra).

/// Texto en minúsculas y sin acentos, para buscar y ordenar alfabéticamente.
String sinAcentos(String s) {
  const de = 'áàäâéèëêíìïîóòöôúùüûñçÁÀÄÂÉÈËÊÍÌÏÎÓÒÖÔÚÙÜÛÑÇ';
  const a = 'aaaaeeeeiiiioooouuuuncAAAAEEEEIIIIOOOOUUUUNC';
  final b = StringBuffer();
  for (final ch in s.split('')) {
    final i = de.indexOf(ch);
    b.write(i >= 0 ? a[i] : ch);
  }
  return b.toString().toLowerCase().trim();
}

/// Orden alfabético sin distinguir mayúsculas ni acentos (á junto a a, ñ junto a n).
int compararTexto(String a, String b) {
  final r = sinAcentos(a).compareTo(sinAcentos(b));
  return r != 0 ? r : a.compareTo(b);
}

String dosDigitos(int n) => n.toString().padLeft(2, '0');

/// dd/mm/aaaa
String fecha(DateTime d) => '${dosDigitos(d.day)}/${dosDigitos(d.month)}/${d.year}';

/// dd/mm/aaaa hh:mm
String fechaHora(DateTime d) => '${fecha(d)} ${dosDigitos(d.hour)}:${dosDigitos(d.minute)}';

/// Compra # 0001
String numeroCompra(int id) => 'Compra # ${id.toString().padLeft(4, '0')}';

/// 1234.5 -> "1,234.50"
String monto(double v) {
  final negativo = v < 0;
  final partes = v.abs().toStringAsFixed(2).split('.');
  final entero = partes[0];
  final b = StringBuffer();
  for (var i = 0; i < entero.length; i++) {
    if (i > 0 && (entero.length - i) % 3 == 0) b.write(',');
    b.write(entero[i]);
  }
  return '${negativo ? '-' : ''}$b.${partes[1]}';
}

String montoConMoneda(double v, [String simbolo = 'S/']) => '$simbolo ${monto(v)}';

/// 2.0 -> "2", 1.5 -> "1.5", 0.25 -> "0.25"
String cantidad(double v) {
  if (v == v.roundToDouble()) return v.toInt().toString();
  var s = v.toStringAsFixed(3);
  while (s.endsWith('0')) {
    s = s.substring(0, s.length - 1);
  }
  return s;
}

/// "2 kg", "3"
String cantidadConUnidad(double v, String unidad) =>
    unidad.trim().isEmpty ? cantidad(v) : '${cantidad(v)} ${unidad.trim()}';

/// Lee un número escrito por el usuario: acepta coma o punto decimal. Devuelve null si no es válido.
double? leerNumero(String texto) {
  final t = texto.trim().replaceAll(' ', '');
  if (t.isEmpty) return null;
  // "1.234,50" -> 1234.50 ; "1,5" -> 1.5 ; "1234.5" -> 1234.5
  String normal;
  if (t.contains(',') && t.contains('.')) {
    normal = t.lastIndexOf(',') > t.lastIndexOf('.')
        ? t.replaceAll('.', '').replaceAll(',', '.')
        : t.replaceAll(',', '');
  } else {
    normal = t.replaceAll(',', '.');
  }
  return double.tryParse(normal);
}
