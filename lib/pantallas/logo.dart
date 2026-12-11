// El ícono de la app (carrito de compras) para mostrar dentro de la app. Igual que Logo en la app iOS.
import 'package:material_ui/material_ui.dart';

import 'colores_iconos.dart';

import '../datos/repositorio.dart' show versionZer;
import 'bitacora.dart';

/// Título de la barra superior de cada pestaña: el carrito y «ZerCompras - v<versión>». Tocarlo abre «Acerca de»
/// (título, autor, versión y lenguaje). En la Mac, el ícono del libro a su lado abre la bitácora de cambios.
class TituloApp extends StatelessWidget {
  const TituloApp({super.key});

  @override
  Widget build(BuildContext context) {
    final nombre = InkWell(
      borderRadius: BorderRadius.circular(6),
      onTap: () => mostrarAcercaDe(context),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(5),
              child: Image.asset('assets/icono/icono.png', width: 22, height: 22),
            ),
            const SizedBox(width: 8),
            // Pantalla angosta (iPhone, celular): en dos líneas, para que la versión no se corte.
            if (MediaQuery.sizeOf(context).width < 600)
              Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('ZerCompras',
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
                  Text('v$versionZer',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(color: Theme.of(context).colorScheme.outline)),
                ],
              )
            else
              Flexible(
                child: Text('ZerCompras - v$versionZer',
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
              ),
          ],
        ),
      ),
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(child: Tooltip(message: 'Acerca de ZerCompras', child: nombre)),
        // Solo en la Mac: la bitácora de cambios.
        if (bitacoraVisible)
          IconButton(
            tooltip: 'Bitácora de cambios',
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.history_edu, size: 18, color: ColoresIcono.recibo),
            onPressed: () => abrirBitacora(context),
          ),
      ],
    );
  }
}

/// Ventana «Acerca de»: se cierra tocándola (o tocando afuera). Gemela de AcercaDe en Comunes.swift.
Future<void> mostrarAcercaDe(BuildContext context) => showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (ctx) {
        final tema = Theme.of(ctx);
        Widget fila(String etiqueta, String valor) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(children: [
                SizedBox(
                    width: 80,
                    child: Text(etiqueta, style: tema.textTheme.bodyMedium?.copyWith(color: tema.colorScheme.outline))),
                Expanded(child: Text(valor, style: tema.textTheme.bodyMedium)),
              ]),
            );
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => Navigator.of(ctx).pop(),
          child: AlertDialog(
            content: SizedBox(
              width: 280,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const LogoZer(lado: 64, conNombre: false),
                  const SizedBox(height: 10),
                  Text('ZerCompras', style: tema.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
                  Text('Asistente de compras del supermercado', style: tema.textTheme.bodySmall),
                  const SizedBox(height: 14),
                  fila('Autor', 'Sergio Carranza'),
                  fila('Versión', versionZer),
                  fila('Lenguaje', 'Dart (Flutter)'),
                  const SizedBox(height: 12),
                  Text('Tocá para cerrar', style: tema.textTheme.labelSmall?.copyWith(color: tema.colorScheme.outline)),
                ],
              ),
            ),
          ),
        );
      },
    );

class LogoZer extends StatelessWidget {
  final double lado;
  final bool conNombre;
  const LogoZer({super.key, this.lado = 88, this.conNombre = true});

  @override
  Widget build(BuildContext context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(lado * 0.22),
            child: Image.asset('assets/icono/icono.png', width: lado, height: lado),
          ),
          if (conNombre) ...[
            const SizedBox(height: 10),
            Text('ZerCompras', style: Theme.of(context).textTheme.titleLarge),
            Text('v$versionZer', style: Theme.of(context).textTheme.bodySmall),
          ],
        ],
      );
}
