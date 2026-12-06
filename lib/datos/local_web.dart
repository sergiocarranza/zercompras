// En el navegador no hay base local ni punto de encuentro: la versión web usa siempre un servidor.
import 'package:zercompras_nucleo/almacen.dart';

const bool hayBaseLocal = false;

Future<Almacen> abrirBaseLocal() =>
    Future.error(const ErrorZer('La versión web trabaja solo con un servidor.'));

const int puertoMac = 3003;

Future<String> iniciarPuntoDeEncuentro(Almacen almacen, {void Function()? alRecibirDatos}) =>
    Future.error(const ErrorZer('La versión web no puede recibir sincronizaciones.'));

String direccionDeEstaMac() => '';

bool avisarEquipos() => false;
