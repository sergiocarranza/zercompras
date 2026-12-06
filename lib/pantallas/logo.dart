// El ícono de la app (carrito de compras) para mostrar dentro de la app. Igual que Logo en la app iOS.
import 'package:material_ui/material_ui.dart';

import 'colores_iconos.dart';

import '../datos/repositorio.dart' show versionZer;
import 'bitacora.dart';

/// Título de la barra superior de cada pestaña: el carrito y «ZerCompras - v<versión>».
class TituloApp extends StatelessWidget {
  const TituloApp({super.key});

  @override
  Widget build(BuildContext context) {
    final titulo = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(5),
          child: Image.asset('assets/icono/icono.png', width: 22, height: 22),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text('ZerCompras - v$versionZer',
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
        ),
        // Solo en la Mac: ícono de la bitácora de cambios.
        if (bitacoraVisible) ...[
          const SizedBox(width: 6),
          Icon(Icons.history_edu, size: 18, color: ColoresIcono.recibo),
        ],
      ],
    );
    if (!bitacoraVisible) return titulo;
    return Tooltip(
      message: 'Bitácora de cambios',
      child: InkWell(
        borderRadius: BorderRadius.circular(6),
        onTap: () => abrirBitacora(context),
        child: Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: titulo),
      ),
    );
  }
}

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
