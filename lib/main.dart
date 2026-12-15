import 'dart:ui' show PlatformDispatcher;

import 'package:material_ui/material_ui.dart';

import 'datos/conexion.dart';
import 'datos/repositorio.dart';
import 'pantallas/colores_iconos.dart';
import 'pantallas/comprar.dart';
import 'pantallas/historial.dart';
import 'pantallas/logo.dart';
import 'pantallas/maestros.dart';
import 'pantallas/planear.dart';

/// Para mostrar avisos desde cualquier lugar (por ejemplo, si se corta la conexión con el central).
final mensajero = GlobalKey<ScaffoldMessengerState>();

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // Un error de datos que nadie atrapó (típicamente: sin conexión con el central) se muestra como aviso.
  PlatformDispatcher.instance.onError = (error, pila) {
    if (error is ErrorZer) {
      mensajero.currentState
        ?..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(error.mensaje)));
      return true;
    }
    return false;
  };
  runApp(const ZerComprasApp());
}

class ZerComprasApp extends StatelessWidget {
  const ZerComprasApp({super.key});

  @override
  Widget build(BuildContext context) {
    const semilla = Color(0xFF2E7D32);
    return MaterialApp(
      title: 'ZerShopping - v$versionZer',
      debugShowCheckedModeBanner: false,
      scaffoldMessengerKey: mensajero,
      // Títulos de las barras de arriba pegados a la izquierda (en Mac e iPhone Flutter los centraría).
      theme: ThemeData(
          colorSchemeSeed: semilla,
          useMaterial3: true,
          appBarTheme: const AppBarTheme(centerTitle: false, titleSpacing: 8)),
      darkTheme: ThemeData(
          colorSchemeSeed: semilla,
          brightness: Brightness.dark,
          useMaterial3: true,
          appBarTheme: const AppBarTheme(centerTitle: false, titleSpacing: 8)),
      home: const Arranque(),
    );
  }
}

/// Abre la base de este equipo (y, en la Mac, el punto de encuentro) antes de mostrar la app.
class Arranque extends StatefulWidget {
  const Arranque({super.key});

  @override
  State<Arranque> createState() => _ArranqueState();
}

class _ArranqueState extends State<Arranque> {
  bool _listo = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _abrir();
  }

  Future<void> _abrir() async {
    setState(() {
      _error = null;
      _listo = false;
    });
    try {
      await Conexion.abrir();
      if (mounted) setState(() => _listo = true);
    } on ErrorZer catch (e) {
      if (mounted) setState(() => _error = e.mensaje);
    } catch (e) {
      if (mounted) setState(() => _error = 'No se pudieron abrir los datos: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_listo) return const Inicio();
    final error = _error;
    if (error == null) {
      return const Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [LogoZer(lado: 112), SizedBox(height: 28), CircularProgressIndicator()],
          ),
        ),
      );
    }
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const LogoZer(lado: 72),
                const SizedBox(height: 16),
                Text(error, textAlign: TextAlign.center),
                const SizedBox(height: 24),
                FilledButton.icon(onPressed: _abrir, icon: const Icon(Icons.refresh), label: const Text('Reintentar')),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Contorno gris fino del ícono blanco de Historial (v1.28.0).
const _contorno = [
  Shadow(color: Color(0xAA000000), blurRadius: 1.2),
  Shadow(color: Color(0x66000000), blurRadius: 2.5),
];

class Inicio extends StatefulWidget {
  const Inicio({super.key});

  @override
  State<Inicio> createState() => _InicioState();
}

class _InicioState extends State<Inicio> with WidgetsBindingObserver {
  int _pestana = 0;
  // Cambia cada vez que se elige una pestaña (o cambia el almacén), para que la pantalla recargue sus datos.
  final List<int> _generacion = [0, 0, 0, 0];
  // Navegador de cada pestaña (se rehace cuando la pestaña se vuelve a elegir: vuelve a su pantalla principal).
  List<GlobalKey<NavigatorState>> _navegadores = List.generate(4, (_) => GlobalKey<NavigatorState>());

  @override
  void initState() {
    super.initState();
    Conexion.cambios.addListener(_recargarTodo);
    // iPhone/iPad/Android: sincroniza solo con la Mac mientras la app está abierta.
    WidgetsBinding.instance.addObserver(this);
    Conexion.alLlegarDatos = (m) => mensajero.currentState
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(m), duration: const Duration(seconds: 4), persist: false));
    Conexion.iniciarAutomatico();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    Conexion.detenerAutomatico();
    Conexion.cambios.removeListener(_recargarTodo);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState estado) {
    if (estado == AppLifecycleState.resumed) {
      Conexion.iniciarAutomatico();
    } else if (estado == AppLifecycleState.paused) {
      Conexion.detenerAutomatico();
    }
  }

  void _recargarTodo() => setState(() {
        for (var i = 0; i < _generacion.length; i++) {
          _generacion[i]++;
        }
        _navegadores = List.generate(4, (_) => GlobalKey<NavigatorState>());
      });

  void _ir(int i) => setState(() {
        _pestana = i;
        _generacion[i]++;
        _navegadores[i] = GlobalKey<NavigatorState>();
      });

  @override
  Widget build(BuildContext context) {
    final pantallas = <Widget>[
      PantallaPlanear(key: ValueKey('planear-${_generacion[0]}')),
      PantallaComprar(key: ValueKey('comprar-${_generacion[1]}'), irAPlanear: () => _ir(0)),
      PantallaHistorial(key: ValueKey('historial-${_generacion[2]}')),
      PantallaMaestros(key: ValueKey('maestros-${_generacion[3]}')),
    ];
    return Scaffold(
      // Cada pestaña tiene su propio navegador: lo que se abre desde ella (detalle de un plan, lista de productos,
      // detalle de una compra…) queda arriba de la barra inferior, que así está siempre visible.
      body: Navigator(
        key: _navegadores[_pestana],
        onGenerateRoute: (_) => MaterialPageRoute(builder: (_) => pantallas[_pestana]),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _pestana,
        onDestinationSelected: _ir,
        destinations: const [
          NavigationDestination(icon: Icon(Icons.edit_note_outlined, color: ColoresIcono.planear), selectedIcon: Icon(Icons.edit_note, color: ColoresIcono.planear), label: 'Planear'),
          NavigationDestination(icon: Icon(Icons.shopping_cart_outlined, color: ColoresIcono.pestanaComprar), selectedIcon: Icon(Icons.shopping_cart, color: ColoresIcono.pestanaComprar), label: 'Comprar'),
          // Blanco con un contorno gris fino, para que también se vea sobre la barra clara.
          NavigationDestination(icon: Icon(Icons.receipt_long_outlined, color: ColoresIcono.pestanaHistorial, shadows: _contorno), selectedIcon: Icon(Icons.receipt_long, color: ColoresIcono.pestanaHistorial, shadows: _contorno), label: 'Historial'),
          NavigationDestination(icon: Icon(Icons.inventory_2_outlined, color: ColoresIcono.pestanaMaestros), selectedIcon: Icon(Icons.inventory_2, color: ColoresIcono.pestanaMaestros), label: 'Maestros'),
        ],
      ),
    );
  }
}
