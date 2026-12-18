import 'package:flutter/widgets.dart';

/// PageView 내 각 탭이 독립된 객체처럼 자신의 상태를 유지하도록 감싸는 래퍼
class KeepAliveTab extends StatefulWidget {
  const KeepAliveTab({
    super.key,
    required this.child,
  });

  final Widget child;

  @override
  State<KeepAliveTab> createState() => _KeepAliveTabState();
}

class _KeepAliveTabState extends State<KeepAliveTab>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}
