// Colores de los íconos, por función (todos los íconos van de color). Gemelo en Swift: ColorIcono en Comunes.swift.
import 'package:material_ui/material_ui.dart';

abstract final class ColoresIcono {
  static const agregar = Color(0xFF2E7D32);    // ＋, confirmar, listo (verde)
  static const borrar = Color(0xFFD32F2F);     // eliminar, quitar (rojo)
  static const ver = Color(0xFF1565C0);        // ojo, desplegar (azul)
  static const sincronizar = Color(0xFF0288D1); // ↻, conexión (celeste)
  static const tienda = Color(0xFFEF6C00);     // tiendas (naranja)
  static const categoria = Color(0xFF7B1FA2);  // categorías (morado)
  static const unidad = Color(0xFF00838F);     // unidades (verde azulado)
  static const moneda = Color(0xFFF9A825);     // monedas (ámbar)
  static const producto = Color(0xFF43A047);   // productos, carrito (verde claro)
  // v1.28.0 — pestañas de abajo: Planear azul, Comprar verde, Historial blanco (con contorno), Maestros naranja.
  static const planear = Color(0xFF1E88E5);   // pestaña Planear (azul)
  static const pestanaComprar = Color(0xFF2E9E44); // pestaña Comprar (verde)
  static const pestanaHistorial = Color(0xFFFFFFFF); // pestaña Historial (blanco)
  static const pestanaMaestros = Color(0xFFF57C00); // pestaña Maestros (naranja)
  static const nota = Color(0xFF3949AB);       // planes, descripciones (índigo)
  static const recibo = Color(0xFF6D4C41);     // historial (marrón)
  static const mover = Color(0xFF8E24AA);      // cambiar de tienda (violeta)
  static const fecha = Color(0xFFC2185B);      // fechas (fucsia)
  static const info = Color(0xFF546E7A);       // ajustes, información, flechas (gris azulado)
  static const estrella = Color(0xFFFFB300);   // predeterminada (dorado)
}
