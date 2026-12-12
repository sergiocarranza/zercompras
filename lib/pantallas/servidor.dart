// «Sincronizar»: en el iPhone/iPad/Android, la dirección de la Mac y el botón para sincronizar; en la Mac,
// la dirección que hay que escribir en los otros equipos. Gemelo en Swift: Vistas/ServidorVista.swift.

import 'package:material_ui/material_ui.dart';

import '../datos/conexion.dart';
import '../datos/repositorio.dart';
import '../util/formato.dart';
import 'comunes.dart';
import 'colores_iconos.dart';
import 'logo.dart';

class PantallaSincronizar extends StatefulWidget {
  const PantallaSincronizar({super.key});

  @override
  State<PantallaSincronizar> createState() => _PantallaSincronizarState();
}

class _PantallaSincronizarState extends State<PantallaSincronizar> {
  final _direccion = TextEditingController();
  bool _trabajando = false;
  String? _resultado;
  bool _resultadoOk = false;
  DateTime? _ultima;

  @override
  void initState() {
    super.initState();
    Conexion.direccionMac().then((u) {
      if (u != null && mounted) _direccion.text = u.host + (u.port == puertoMacSugerido ? '' : ':${u.port}');
    });
    Conexion.ultimaSincronizacion().then((d) {
      if (mounted) setState(() => _ultima = d);
    });
  }

  @override
  void dispose() {
    _direccion.dispose();
    super.dispose();
  }

  static const puertoMacSugerido = 3003;

  Future<void> _sincronizar() async {
    final u = RepositorioRemoto.leerDireccionMac(_direccion.text);
    if (u == null) {
      setState(() {
        _resultado = 'Escribí la dirección de la Mac, por ejemplo mi-mac.local';
        _resultadoOk = false;
      });
      return;
    }
    setState(() {
      _trabajando = true;
      _resultado = null;
    });
    try {
      await Conexion.guardarDireccionMac(u);
      final r = await Conexion.sincronizar(direccion: u);
      _ultima = await Conexion.ultimaSincronizacion();
      if (!mounted) return;
      setState(() {
        _resultado = textoResultado(r);
        _resultadoOk = true;
      });
    } on ErrorZer catch (e) {
      if (mounted) {
        setState(() {
          _resultado = e.mensaje;
          _resultadoOk = false;
        });
      }
    } finally {
      if (mounted) setState(() => _trabajando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Sincronizar')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Center(child: LogoZer(lado: 72)),
          const SizedBox(height: 16),
          Text(
            'Cada equipo guarda sus propios datos. Al sincronizar, este equipo le manda a la Mac lo que ella no tiene '
            'y se trae lo que le falta: solo se suma, no se pisa ni se borra nada. Cada dato muestra dónde se ingresó: '
            '',
            style: tema.textTheme.bodyMedium,
          ),
          const SizedBox(height: 6),
          const Wrap(
            spacing: 16,
            runSpacing: 6,
            children: [
              _Leyenda('mac', 'Mac'),
              _Leyenda('iphone', 'iPhone / celular'),
              _Leyenda('ipad', 'iPad / tablet'),
            ],
          ),
          const SizedBox(height: 20),
          if (Conexion.esMac) ..._mac(tema) else ..._otroEquipo(tema),
        ],
      ),
    );
  }

  List<Widget> _mac(ThemeData tema) {
    final dir = Conexion.direccionPuntoDeEncuentro;
    return [
      Card(
        child: ListTile(
          leading: Icon(dir != null ? Icons.wifi_tethering : Icons.portable_wifi_off,
              color: dir != null ? ColoresIcono.sincronizar : ColoresIcono.borrar),
          title: Text(dir != null ? 'Esta Mac recibe las sincronizaciones' : 'Esta Mac no puede recibir sincronizaciones'),
          subtitle: Text(dir != null
              ? 'Mientras ZerShopping esté abierta acá. En el iPhone o iPad, en Sincronizar, escribí:\n$dir\n'
                  '(en la misma red Wi-Fi) o, fuera de casa, el nombre de esta Mac en Tailscale.'
              : Conexion.errorPuntoDeEncuentro ?? ''),
          isThreeLine: true,
        ),
      ),
      if (dir != null) ...[
        const SizedBox(height: 12),
        Align(
          alignment: Alignment.centerLeft,
          // Ícono de subir (assets/iconos/subir.png, de ~/ClaudeRoot/iconos): la Mac manda el aviso a los equipos.
          child: FilledButton.tonalIcon(
            onPressed: () => avisar(
                context,
                Conexion.enviarALosEquipos()
                    ? 'Listo: los iPhone/iPad con ZerShopping abierta sincronizan en unos segundos.'
                    : 'Esta Mac no está recibiendo sincronizaciones.'),
            icon: Image.asset('assets/iconos/subir.png', width: 22, height: 22, filterQuality: FilterQuality.medium),
            label: const Text('Enviar a los equipos'),
          ),
        ),
        const SizedBox(height: 6),
        Text(
            'Los iPhone/iPad también sincronizan solos: al abrir ZerShopping y cada 30 segundos mientras está '
            'abierta (si tienen escrita la dirección de esta Mac).',
            style: tema.textTheme.bodySmall),
      ],
    ];
  }

  List<Widget> _otroEquipo(ThemeData tema) => [
        TextField(
          controller: _direccion,
          keyboardType: TextInputType.url,
          autocorrect: false,
          decoration: const InputDecoration(
            labelText: 'Dirección de la Mac',
            hintText: 'mi-mac.local  (o mi-mac.tu-red.ts.net con Tailscale)',
            helperText: 'La muestra la app de la Mac en Maestros → Sincronizar',
            border: OutlineInputBorder(),
            prefixIcon: Icon(Icons.computer, color: ColoresIcono.sincronizar),
          ),
          onSubmitted: (_) => _sincronizar(),
        ),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: _trabajando ? null : _sincronizar,
          icon: _trabajando
              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
              : const Icon(Icons.sync, color: ColoresIcono.sincronizar),
          label: const Text('Sincronizar ahora'),
        ),
        if (_ultima != null) ...[
          const SizedBox(height: 8),
          Text('Última sincronización: ${fechaHora(_ultima!)}', style: tema.textTheme.bodySmall),
        ],
        if (_resultado != null) ...[
          const SizedBox(height: 16),
          Text(_resultado!,
              style: TextStyle(color: _resultadoOk ? tema.colorScheme.primary : tema.colorScheme.error)),
        ],
      ];
}

/// «Sincronizado con la Mac: 3 datos nuevos acá y 2 en la Mac.»
String textoResultado(ResultadoSincronizacion r) {
  if (r.aca == 0 && r.enMac == 0) return 'Sincronizado con la Mac: ya estaba todo igual.';
  String n(int x) => x == 1 ? '1 dato nuevo' : '$x datos nuevos';
  return 'Sincronizado con la Mac: ${n(r.aca)} acá y ${n(r.enMac)} en la Mac.';
}

class _Leyenda extends StatelessWidget {
  final String origen;
  final String texto;
  const _Leyenda(this.origen, this.texto);

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [IconoOrigen(origen, lado: 18), const SizedBox(width: 4), Text(texto)],
      );
}
