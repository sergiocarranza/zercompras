// Bitácora de cambios (BITACORA.md en la raíz del proyecto). Solo se muestra en la app de Mac.
import 'package:flutter/foundation.dart' show kIsWeb, defaultTargetPlatform, TargetPlatform;
import 'package:flutter/services.dart' show rootBundle;
import 'package:material_ui/material_ui.dart';

/// La bitácora solo se ofrece en la app de Mac (no en iPhone, iPad, Android ni web).
bool get bitacoraVisible => !kIsWeb && defaultTargetPlatform == TargetPlatform.macOS;

void abrirBitacora(BuildContext context) {
  Navigator.of(context, rootNavigator: true)
      .push(MaterialPageRoute(builder: (_) => const PantallaBitacora()));
}

class PantallaBitacora extends StatelessWidget {
  const PantallaBitacora({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Bitácora de cambios')),
        body: FutureBuilder<String>(
          future: rootBundle.loadString('BITACORA.md'),
          builder: (context, foto) {
            if (foto.hasError) return Center(child: Text('No se pudo leer la bitácora: ${foto.error}'));
            if (!foto.hasData) return const Center(child: CircularProgressIndicator());
            final lineas = foto.data!.split('\n');
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [for (final l in lineas) _linea(context, l)],
            );
          },
        ),
      );

  /// Markdown sencillo: «# » título, «## » versión, «- » viñeta; se quitan ** y `.
  Widget _linea(BuildContext context, String l) {
    final tema = Theme.of(context).textTheme;
    String limpio(String s) => s.replaceAll('**', '').replaceAll('`', '');
    if (l.trim().isEmpty) return const SizedBox(height: 4);
    if (l.startsWith('# ')) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Text(limpio(l.substring(2)), style: tema.titleLarge),
      );
    }
    if (l.startsWith('## ')) {
      return Padding(
        padding: const EdgeInsets.only(top: 12, bottom: 2),
        child: Text(limpio(l.substring(3)),
            style: tema.titleSmall?.copyWith(
                fontWeight: FontWeight.w700, color: Theme.of(context).colorScheme.primary)),
      );
    }
    if (l.startsWith('- ')) {
      return Padding(
        padding: const EdgeInsets.only(left: 8, top: 2),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('•  '),
          Expanded(child: SelectableText(limpio(l.substring(2)), style: tema.bodyMedium)),
        ]),
      );
    }
    return SelectableText(limpio(l), style: tema.bodyMedium);
  }
}
