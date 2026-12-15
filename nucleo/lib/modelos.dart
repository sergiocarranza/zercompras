// Modelos de ZerShopping. Cada clase se arma desde una fila de SQLite (Map) y se convierte de vuelta
// con aFila(): así viajan también en JSON entre la app y el servidor central.

/// Algo que se puede mandar como fila (Map) en JSON.
abstract interface class Fila {
  Map<String, Object?> aFila();
}

String? _iso(DateTime? d) => d?.toIso8601String();

class Tipo implements Fila {
  final int id;
  final String nombre;
  final String origen;
  const Tipo({required this.id, required this.nombre, this.origen = ''});

  factory Tipo.desdeFila(Map<String, Object?> f) =>
      Tipo(id: f['id'] as int, nombre: f['nombre'] as String, origen: (f['origen'] as String?) ?? '');

  @override
  Map<String, Object?> aFila() => {'id': id, 'nombre': nombre, 'origen': origen};
}

class Tienda implements Fila {
  final int id;
  final String nombre;
  final String origen;
  const Tienda({required this.id, required this.nombre, this.origen = ''});

  factory Tienda.desdeFila(Map<String, Object?> f) =>
      Tienda(id: f['id'] as int, nombre: f['nombre'] as String, origen: (f['origen'] as String?) ?? '');

  @override
  Map<String, Object?> aFila() => {'id': id, 'nombre': nombre, 'origen': origen};
}

class Unidad implements Fila {
  final int id;
  final String nombre;
  final String abreviatura;
  final String origen;
  const Unidad({required this.id, required this.nombre, required this.abreviatura, this.origen = ''});

  factory Unidad.desdeFila(Map<String, Object?> f) => Unidad(
        id: f['id'] as int,
        nombre: f['nombre'] as String,
        abreviatura: f['abreviatura'] as String,
        origen: (f['origen'] as String?) ?? '',
      );

  @override
  Map<String, Object?> aFila() => {'id': id, 'nombre': nombre, 'abreviatura': abreviatura, 'origen': origen};
}

class Moneda implements Fila {
  final int id;
  final String codigo;
  final String nombre;
  final String simbolo;
  final bool predeterminada;
  final String origen;
  const Moneda({
    required this.id,
    required this.codigo,
    required this.nombre,
    required this.simbolo,
    this.predeterminada = false,
    this.origen = '',
  });

  factory Moneda.desdeFila(Map<String, Object?> f) => Moneda(
        id: f['id'] as int,
        codigo: f['codigo'] as String,
        nombre: f['nombre'] as String,
        simbolo: f['simbolo'] as String,
        predeterminada: (f['predeterminada'] as int?) == 1,
        origen: (f['origen'] as String?) ?? '',
      );

  @override
  Map<String, Object?> aFila() => {
        'id': id,
        'codigo': codigo,
        'nombre': nombre,
        'simbolo': simbolo,
        'predeterminada': predeterminada ? 1 : 0,
        'origen': origen,
      };
}

class Producto implements Fila {
  final int id;
  final String nombre;
  final int tipoId;
  final String tipoNombre;
  final String unidad;
  final String origen;
  const Producto({
    required this.id,
    required this.nombre,
    required this.tipoId,
    required this.tipoNombre,
    required this.unidad,
    this.origen = '',
  });

  factory Producto.desdeFila(Map<String, Object?> f) => Producto(
        id: f['id'] as int,
        nombre: f['nombre'] as String,
        tipoId: f['tipo_id'] as int,
        tipoNombre: (f['tipo_nombre'] as String?) ?? '',
        unidad: (f['unidad'] as String?) ?? '',
        origen: (f['origen'] as String?) ?? '',
      );

  @override
  Map<String, Object?> aFila() =>
      {'id': id, 'nombre': nombre, 'tipo_id': tipoId, 'tipo_nombre': tipoNombre, 'unidad': unidad, 'origen': origen};
}

class Plan implements Fila {
  final int id;
  final String nombre;
  final DateTime creado;
  final String estado; // 'activo' | 'ejecutado'
  final int cantidadItems;
  final String origen;
  const Plan({
    required this.id,
    required this.nombre,
    required this.creado,
    required this.estado,
    required this.cantidadItems,
    this.origen = '',
  });

  factory Plan.desdeFila(Map<String, Object?> f) => Plan(
        id: f['id'] as int,
        nombre: f['nombre'] as String,
        creado: DateTime.parse(f['creado'] as String),
        estado: f['estado'] as String,
        cantidadItems: (f['items'] as int?) ?? 0,
        origen: (f['origen'] as String?) ?? '',
      );

  @override
  Map<String, Object?> aFila() => {
        'id': id,
        'nombre': nombre,
        'creado': _iso(creado),
        'estado': estado,
        'items': cantidadItems,
        'origen': origen,
      };
}

/// Un renglón de un plan o de una compra (mismos datos básicos).
class Item implements Fila {
  final int id;
  final int productoId;
  final String producto;
  final String tipo;
  final String unidad;
  final double cantidad;
  final int? tiendaId;
  final String? tienda;
  // Solo para compras:
  final double? precio;
  final bool comprado;
  final bool planeado;
  /// Nota libre del renglón (marca, tamaño…); se escribe al planear y pasa a la compra.
  final String descripcion;
  /// Equipo donde se agregó el renglón.
  final String origen;

  const Item({
    required this.id,
    required this.productoId,
    required this.producto,
    required this.tipo,
    required this.unidad,
    required this.cantidad,
    this.tiendaId,
    this.tienda,
    this.precio,
    this.comprado = false,
    this.planeado = true,
    this.descripcion = '',
    this.origen = '',
  });

  factory Item.desdeFila(Map<String, Object?> f) => Item(
        id: f['id'] as int,
        productoId: f['producto_id'] as int,
        producto: f['producto'] as String,
        tipo: (f['tipo'] as String?) ?? '',
        unidad: (f['unidad'] as String?) ?? '',
        cantidad: (f['cantidad'] as num).toDouble(),
        tiendaId: f['tienda_id'] as int?,
        tienda: f['tienda'] as String?,
        precio: (f['precio'] as num?)?.toDouble(),
        comprado: ((f['comprado'] as int?) ?? 0) == 1,
        planeado: ((f['planeado'] as int?) ?? 1) == 1,
        descripcion: (f['descripcion'] as String?) ?? '',
        origen: (f['origen'] as String?) ?? '',
      );

  @override
  Map<String, Object?> aFila() => {
        'id': id,
        'producto_id': productoId,
        'producto': producto,
        'tipo': tipo,
        'unidad': unidad,
        'cantidad': cantidad,
        'tienda_id': tiendaId,
        'tienda': tienda,
        'precio': precio,
        'comprado': comprado ? 1 : 0,
        'planeado': planeado ? 1 : 0,
        'descripcion': descripcion,
        'origen': origen,
      };
}

class Compra implements Fila {
  final int id;
  /// Número para mostrar («Compra # 0001»): viaja con la compra a los otros equipos.
  final int numero;
  final String origen;
  final int? planId;
  final String? planNombre;
  final DateTime fecha;
  final String estado; // 'abierta' | 'cerrada'
  final DateTime? cerrada;
  final double total;
  final int cantidadItems;
  final int cantidadComprados;
  final int? monedaId;
  final String monedaSimbolo;
  final String monedaCodigo;
  /// Archivada: el Historial la oculta (v1.24.0).
  final bool archivada;

  const Compra({
    required this.id,
    int? numero,
    this.origen = '',
    this.planId,
    this.planNombre,
    required this.fecha,
    required this.estado,
    this.cerrada,
    required this.total,
    this.cantidadItems = 0,
    this.cantidadComprados = 0,
    this.monedaId,
    this.monedaSimbolo = 'S/',
    this.monedaCodigo = 'PEN',
    this.archivada = false,
  }) : numero = numero ?? id;

  factory Compra.desdeFila(Map<String, Object?> f) => Compra(
        id: f['id'] as int,
        numero: (f['numero'] as num?)?.toInt(),
        origen: (f['origen'] as String?) ?? '',
        planId: f['plan_id'] as int?,
        planNombre: f['plan_nombre'] as String?,
        fecha: DateTime.parse(f['fecha'] as String),
        estado: f['estado'] as String,
        cerrada: f['cerrada'] == null ? null : DateTime.parse(f['cerrada'] as String),
        total: (f['total'] as num).toDouble(),
        cantidadItems: (f['items'] as int?) ?? 0,
        cantidadComprados: (f['comprados'] as int?) ?? 0,
        monedaId: f['moneda_id'] as int?,
        monedaSimbolo: (f['moneda_simbolo'] as String?) ?? 'S/',
        monedaCodigo: (f['moneda_codigo'] as String?) ?? 'PEN',
        archivada: f['archivada'] == true || f['archivada'] == 1,
      );

  @override
  Map<String, Object?> aFila() => {
        'id': id,
        'plan_id': planId,
        'plan_nombre': planNombre,
        'fecha': _iso(fecha),
        'estado': estado,
        'cerrada': _iso(cerrada),
        'total': total,
        'items': cantidadItems,
        'comprados': cantidadComprados,
        'moneda_id': monedaId,
        'moneda_simbolo': monedaSimbolo,
        'moneda_codigo': monedaCodigo,
        'numero': numero,
        'origen': origen,
        'archivada': archivada,
      };
}

/// Resultado de cerrar una compra.
class CierreCompra implements Fila {
  final int compraId;
  final double total;
  final int? planNuevoId;
  const CierreCompra({required this.compraId, required this.total, this.planNuevoId});

  factory CierreCompra.desdeFila(Map<String, Object?> f) => CierreCompra(
        compraId: f['compra_id'] as int,
        total: (f['total'] as num).toDouble(),
        planNuevoId: f['plan_nuevo_id'] as int?,
      );

  @override
  Map<String, Object?> aFila() => {'compra_id': compraId, 'total': total, 'plan_nuevo_id': planNuevoId};
}
