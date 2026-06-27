import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/app_layout.dart';

/// Horizontal list wrapper that shows left/right arrow buttons on desktop
/// instead of a scrollbar. On mobile it renders the list as-is (no arrows).
///
/// Pass [controller] to reuse an existing ScrollController (e.g. one already
/// wired to an infinite-scroll listener). If omitted, the widget owns its own.
class HorizArrowScroll extends StatefulWidget {
  final Widget Function(ScrollController ctrl) builder;
  final double height;
  final ScrollController? controller;

  const HorizArrowScroll({
    super.key,
    required this.builder,
    required this.height,
    this.controller,
  });

  @override
  State<HorizArrowScroll> createState() => _HorizArrowScrollState();
}

class _HorizArrowScrollState extends State<HorizArrowScroll> {
  late ScrollController _ctrl;
  bool _ownsCtrl = false;

  @override
  void initState() {
    super.initState();
    if (widget.controller != null) {
      _ctrl = widget.controller!;
    } else {
      _ctrl = ScrollController();
      _ownsCtrl = true;
    }
    _ctrl.addListener(_onScroll);
    // Rebuild once layout is done so arrow visibility is correct on first frame
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() {});
    });
  }

  void _onScroll() => setState(() {});

  @override
  void dispose() {
    _ctrl.removeListener(_onScroll);
    if (_ownsCtrl) _ctrl.dispose();
    super.dispose();
  }

  void _scrollBy(double delta) {
    if (!_ctrl.hasClients) return;
    _ctrl.animateTo(
      (_ctrl.offset + delta).clamp(0.0, _ctrl.position.maxScrollExtent),
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    // Use platform detection so arrows show on any desktop window size,
    // not just when the window happens to be >= 1000px wide.
    final isDesktop = AppLayout.isDesktopPlatform();

    Widget listContent = widget.builder(_ctrl);

    // On desktop, listen for scroll-metrics changes so we rebuild when the
    // ListView first attaches its client (which happens after async data loads).
    if (isDesktop) {
      listContent = NotificationListener<ScrollMetricsNotification>(
        onNotification: (_) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) setState(() {});
          });
          return false;
        },
        child: listContent,
      );
    }

    // Hide scrollbar on desktop — arrow buttons replace it
    final listWidget = ScrollConfiguration(
      behavior: ScrollConfiguration.of(context).copyWith(scrollbars: !isDesktop),
      child: listContent,
    );

    if (!isDesktop) return SizedBox(height: widget.height, child: listWidget);

    final canLeft = _ctrl.hasClients && _ctrl.offset > 0;
    final canRight = _ctrl.hasClients &&
        _ctrl.position.maxScrollExtent > 0 &&
        _ctrl.offset < _ctrl.position.maxScrollExtent;

    return SizedBox(
      height: widget.height,
      child: Stack(
        children: [
          listWidget,
          if (canLeft)
            Positioned(
              left: 0,
              top: 0,
              bottom: 0,
              child: _ArrowBtn(
                icon: Icons.chevron_left_rounded,
                onTap: () => _scrollBy(-300),
              ),
            ),
          if (canRight)
            Positioned(
              right: 0,
              top: 0,
              bottom: 0,
              child: _ArrowBtn(
                icon: Icons.chevron_right_rounded,
                onTap: () => _scrollBy(300),
              ),
            ),
        ],
      ),
    );
  }
}

class _ArrowBtn extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  const _ArrowBtn({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final isLeft = icon == Icons.chevron_left_rounded;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 52,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: isLeft ? Alignment.centerLeft : Alignment.centerRight,
            end: isLeft ? Alignment.centerRight : Alignment.centerLeft,
            colors: [
              AppColors.kBackground.withValues(alpha: 0.92),
              AppColors.kBackground.withValues(alpha: 0.0),
            ],
          ),
        ),
        child: Center(
          child: Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: AppColors.kSurface,
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.kDivider, width: 0.5),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.30),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Icon(icon, size: 18, color: AppColors.kTextPrimary),
          ),
        ),
      ),
    );
  }
}
