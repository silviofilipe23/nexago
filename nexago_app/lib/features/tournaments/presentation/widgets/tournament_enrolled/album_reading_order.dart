import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';

/// Ordem de leitura das camadas da tela. Elas se sobrepõem: sem isto o leitor
/// de tela começaria pela grade, e não pela barra.
class AlbumReadingOrder extends StatelessWidget {
  const AlbumReadingOrder.bar({super.key, required this.child}) : _order = 0;
  const AlbumReadingOrder.content({super.key, required this.child})
    : _order = 1;
  const AlbumReadingOrder.dock({super.key, required this.child}) : _order = 2;

  final double _order;
  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    explicitChildNodes: true,
    sortKey: OrdinalSortKey(_order),
    child: child,
  );
}
