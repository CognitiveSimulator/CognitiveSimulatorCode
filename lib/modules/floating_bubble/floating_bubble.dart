import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:math';

import 'package:clock/clock.dart';
import 'package:cognitive_simulator/core/facebook_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

part 'manager.dart';
part 'overlay.dart';
part 'paper_bridge.dart';
part 'webview.dart';

enum BubbleState {
  preloading,
  hidden,
  normal,
  dragging,
  snapping,
  collapsed,
  notifying,
  expanded,
  suspended,
  disposed
}

class FloatingBubbleConfig {
  final String bubbleUrl, contentHost;
  final bool enabled,
      preload,
      initiallyVisible,
      rememberPosition,
      autoCollapse,
      restoreOnFirstTap;
  final Size container;
  final double bubbleSize,
      edgeMargin,
      defaultVerticalPosition,
      dragThreshold,
      collapsedRatio,
      normalOpacity,
      collapsedOpacity;
  final bool defaultRight;
  final Duration idleTimeout,
      notificationDuration,
      snapDuration,
      collapseDuration,
      restoreDuration;

  FloatingBubbleConfig({
    this.bubbleUrl = const String.fromEnvironment(
      'BUBBLE_URL',
      defaultValue:
          'http://15.197.69.200/privacy/CognitiveSimulator/bubble_p.html',
    ),
    // Only the hostname is compared with Uri.host. H5 supplies the page URL.
    this.contentHost = const String.fromEnvironment(
      'BUBBLE_CONTENT_HOST',
      defaultValue: '15.197.69.200',
    ),
    this.enabled = true,
    this.preload = true,
    this.initiallyVisible = false,
    this.rememberPosition = true,
    this.autoCollapse = true,
    this.restoreOnFirstTap = true,
    this.container = const Size.square(80),
    this.bubbleSize = 60,
    this.edgeMargin = 4,
    this.defaultVerticalPosition = .4,
    this.defaultRight = true,
    this.dragThreshold = 8,
    this.collapsedRatio = .5,
    this.normalOpacity = 1,
    this.collapsedOpacity = .4,
    this.idleTimeout = const Duration(seconds: 8),
    this.notificationDuration = const Duration(seconds: 8),
    this.snapDuration = const Duration(milliseconds: 250),
    this.collapseDuration = const Duration(milliseconds: 300),
    this.restoreDuration = const Duration(milliseconds: 200),
  }) {
    if (!validSize(container) ||
        !(bubbleSize >= 30 && bubbleSize <= 120) ||
        !(edgeMargin >= 0 &&
            edgeMargin <= 24 &&
            defaultVerticalPosition >= 0 &&
            defaultVerticalPosition <= 1 &&
            dragThreshold >= 1 &&
            dragThreshold <= 32 &&
            collapsedRatio >= 0 &&
            collapsedRatio <= .8 &&
            normalOpacity > 0 &&
            normalOpacity <= 1 &&
            collapsedOpacity > 0 &&
            collapsedOpacity <= normalOpacity) ||
        [
          idleTimeout,
          notificationDuration,
          snapDuration,
          collapseDuration,
          restoreDuration
        ].any((d) => d.inMilliseconds < 1 || d.inSeconds > 3600)) {
      throw ArgumentError('Invalid bubble settings');
    }
  }
  bool validSize(Size s) =>
      s.shortestSide >= bubbleSize && s.longestSide <= 160;
  String get bubbleHost => Uri.tryParse(bubbleUrl)?.host ?? '';
  bool allows(String raw, {required bool content}) {
    final uri = Uri.tryParse(raw);
    return uri != null &&
        (uri.scheme == 'http' || uri.scheme == 'https') &&
        uri.host.isNotEmpty &&
        (content || raw == bubbleUrl);
  }

  /// External links opened outside the WebView: HTTP(S) or mailto:.
  bool allowsExternal(String raw) {
    final uri = Uri.tryParse(raw);
    if (uri == null) return false;
    if (uri.scheme == 'http' || uri.scheme == 'https') {
      return uri.host.isNotEmpty;
    }
    if (uri.scheme == 'mailto') {
      final recipient = uri.path.trim();
      return recipient.isNotEmpty &&
          recipient.contains('@') &&
          !RegExp(r'\s').hasMatch(recipient);
    }
    return false;
  }

  /// Top-frame bridge: bubble only on [bubbleUrl]; content on allowed HTTP(S).
  bool allowsBridge(String raw, {required bool content}) {
    if (content) return allows(raw, content: true);
    return raw == bubbleUrl;
  }
}

class BubbleBounds {
  final Rect safe;
  final Size size;
  final FloatingBubbleConfig config;
  BubbleBounds(this.safe, this.size, this.config);
  double get travel => max(0, safe.height - size.height);
  Offset position(bool right, double fraction, bool collapsed) {
    final inset = collapsed
        ? (size.width - config.bubbleSize) / 2 +
            min(config.bubbleSize * config.collapsedRatio,
                config.bubbleSize - 30)
        : -config.edgeMargin;
    return Offset(right ? safe.right - size.width + inset : safe.left - inset,
        safe.top + travel * fraction);
  }

  Offset clamp(Offset p) => Offset(
      p.dx.clamp(safe.left, max(safe.left, safe.right - size.width)),
      p.dy.clamp(safe.top, safe.top + travel));
}
