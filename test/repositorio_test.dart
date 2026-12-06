// Las pruebas de la base y del servidor central están en nucleo/test y servidor/test:
//   cd nucleo && dart test        cd servidor && dart test
// (o todo junto: zsh preparar.sh)

import 'package:flutter_test/flutter_test.dart';
import 'package:zercompras/util/formato.dart';

void main() {
  test('formatos', () {
    expect(fecha(DateTime(2026, 12, 5)), '05/12/2026');
    expect(montoConMoneda(1234.5), 'S/ 1,234.50');
  });
}
