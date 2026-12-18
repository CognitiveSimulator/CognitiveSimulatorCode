part of 'floating_bubble.dart';

class FloatingBubbleHost extends StatefulWidget {
  @visibleForTesting
  static Widget Function(bool content)? testBrowser;
  const FloatingBubbleHost({super.key, required this.child, this.settings});
  final Widget child;
  final FloatingBubbleConfig? settings;
  @override
  State<FloatingBubbleHost> createState() => _HostState();
}

class _HostState extends State<FloatingBubbleHost> with WidgetsBindingObserver {
  final m = FloatingBubbleManager.instance;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    m.initialize(widget.settings);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) =>
      m._pause('app', state != AppLifecycleState.resumed);
  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    m.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(fit: StackFit.expand, children: [
        widget.child,
        ListenableBuilder(
            listenable: m.changes,
            builder: (_, child) {
              if (!m._active) return const SizedBox.shrink();
              final fullscreen = m._url != null && m._full;
              return Stack(fit: StackFit.expand, children: [
                if (fullscreen) const ColoredBox(color: Colors.black),
                SafeArea(
                    minimum: EdgeInsets.zero,
                    child: ClipRect(
                        child: Stack(fit: StackFit.expand, children: [
                      _Ball(key: ValueKey(m._generation), manager: m),
                      if (m._url != null) _Content(m),
                    ]))),
              ]);
            }),
      ]);
}

class _Ball extends StatefulWidget {
  const _Ball({super.key, required this.manager});
  final FloatingBubbleManager manager;
  @override
  State<_Ball> createState() => _BallState();
}

class _BallState extends State<_Ball> with SingleTickerProviderStateMixin {
  late final animation = AnimationController(vsync: this);
  FloatingBubbleManager get m => widget.manager;
  Offset start = Offset.zero,
      target = Offset.zero,
      press = Offset.zero,
      origin = Offset.zero;
  Offset get current => Offset.lerp(
      start, target, Curves.easeOutCubic.transform(animation.value))!;
  int? pointer;
  late BubbleBounds bounds;
  BubbleState? last;
  @override
  void initState() {
    super.initState();
    animation.addStatusListener((status) {
      if (status == AnimationStatus.completed && last == BubbleState.snapping) {
        m._snapped();
      }
    });
  }

  @override
  void dispose() {
    animation.dispose();
    super.dispose();
  }

  void down(PointerDownEvent e) {
    if (pointer != null || m.state == BubbleState.snapping) return;
    pointer = e.pointer;
    press = e.position;
    origin = bounds.clamp(current);
    m._press();
  }

  void move(PointerMoveEvent e) {
    if (pointer != e.pointer || !m.visible) return;
    final delta = e.position - press;
    if (m.state != BubbleState.dragging) {
      if (delta.distance <= m.config.dragThreshold) return;
      animation.stop();
      m._drag();
    }
    setState(() {
      start = target = bounds.clamp(origin + delta);
    });
  }

  void up(PointerEvent e) {
    if (pointer != e.pointer) return;
    pointer = null;
    if (!m.visible) return;
    if (m.state == BubbleState.dragging) {
      m._snap(current.dx + m.size.width / 2 >= bounds.safe.center.dx,
          bounds.travel == 0 ? 0 : (current.dy / bounds.travel).clamp(0, 1));
    } else {
      m._release(cancel: e is PointerCancelEvent);
    }
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (_, box) {
        final c = m.config;
        bounds = BubbleBounds(Offset.zero & box.biggest, m.size, c);
        if (!m.visible) pointer = null;
        final next = bounds.position(
            m.right, m.vertical, m.state == BubbleState.collapsed);
        if (m.state == BubbleState.dragging) {
          start = target = bounds.clamp(current);
        } else if (next != target || last != m.state) {
          final previous = last;
          last = m.state;
          start = current;
          target = next;
          if (m.visible &&
              (m.state == BubbleState.snapping ||
                  m.state == BubbleState.collapsed ||
                  previous == BubbleState.collapsed)) {
            animation.duration = m.state == BubbleState.snapping
                ? c.snapDuration
                : m.state == BubbleState.collapsed
                    ? c.collapseDuration
                    : c.restoreDuration;
            animation.forward(from: 0);
          } else {
            animation.stop();
            start = target;
          }
        }
        return Stack(children: [
          AnimatedBuilder(
              animation: animation,
              builder: (_, child) => Positioned(
                  left: current.dx,
                  top: current.dy,
                  width: m.size.width,
                  height: m.size.height,
                  child: child!),
              child: Offstage(
                  offstage: !m.visible,
                  child: Stack(fit: StackFit.expand, children: [
                    IgnorePointer(
                        child: FloatingBubbleHost.testBrowser?.call(false) ??
                            _Browser(m, false)),
                    Listener(
                        behavior: HitTestBehavior.opaque,
                        onPointerDown: down,
                        onPointerMove: move,
                        onPointerUp: up,
                        onPointerCancel: up),
                  ]))),
        ]);
      });
}

class _Content extends StatelessWidget {
  const _Content(this.m);
  final FloatingBubbleManager m;
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (_, box) {
        final size = m._full
            ? box.biggest
            : m._window == null
                ? box.biggest * .8
                : Size(
                    min(m._window!.width, max(160.0, box.maxWidth - 24)),
                    min(m._window!.height, max(120.0, box.maxHeight - 24)),
                  );
        final window = SizedBox(
            width: size.width,
            height: size.height,
            child: Material(
                color: const Color(0xFF051A23),
                child: FloatingBubbleHost.testBrowser?.call(true) ??
                    _Browser(m, true)));
        return Stack(children: [
          ModalBarrier(
              dismissible: false,
              color: m._full ? Colors.black : Colors.black54),
          Center(
              child: m._full
                  ? window
                  : ClipRRect(
                      borderRadius: BorderRadius.circular(18),
                      child: window)),
        ]);
      });
}
