import 'package:material_ui/material_ui.dart';

/// Khung bo cuc dung chung cho cac form xac thuc.
///
/// - `Center` + `ConstrainedBox(maxWidth: 480)` giu form gon gang tren tablet
///   man hinh lon (Lenovo Idea Tab Pro 12.7") thay vi keo gian het chieu ngang.
/// - `SingleChildScrollView` dam bao khong bi tran khi ban phim ao bat len
///   hoac khi xoay ngang.
class AuthLayout extends StatelessWidget {
  const AuthLayout({
    super.key,
    required this.children,
    this.maxWidth = 480,
    this.padding = const EdgeInsets.all(24),
  });

  final List<Widget> children;
  final double maxWidth;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: padding,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: children,
            ),
          ),
        ),
      ),
    ),
  );
}