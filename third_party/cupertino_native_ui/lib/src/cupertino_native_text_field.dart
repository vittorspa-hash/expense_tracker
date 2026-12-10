import 'dart:async';
import 'dart:convert';

import 'package:flutter/cupertino.dart' show OverlayVisibilityMode;
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart' show Theme;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'cupertino_native_glass_container.dart' show CupertinoNativeGlass;
import 'internal/widget_lowering.dart';
import 'internal/native_platform_view_mixin.dart';
import 'internal/keyboard_avoidance.dart';
import 'internal/text_field_wire.dart';
import 'cupertino_search_row_visibility.dart';
import 'models/cupertino_native_icon.dart';
import 'internal/native_color.dart';

/// Disambiguates a quick drag (scroll the ancestor `Scrollable`, like a plain
/// Flutter `TextField` allows) from a press-and-hold (enter native text
/// selection, with its handles/magnifier) on the same touch that starts on
/// the field.
class _NativeTextFieldGestureRecognizer extends OneSequenceGestureRecognizer {
  _NativeTextFieldGestureRecognizer({required this.isSelectionActive});

  /// Whether the native field currently shows a non-empty selection (reported
  /// by the platform side). Selection handles are on screen during that
  /// window, and grabbing one is an immediate drag, indistinguishable from a
  /// scroll by the slop/timeout heuristic, so every touch is claimed for the
  /// native field instead. Scrolling from elsewhere on the page still works.
  final bool Function() isSelectionActive;

  static const Duration _holdTimeout = Duration(milliseconds: 300);
  static const double _slop = 12.0;

  Offset? _downPosition;
  Timer? _timer;

  @override
  void addAllowedPointer(PointerDownEvent event) {
    startTrackingPointer(event.pointer, event.transform);
    if (isSelectionActive()) {
      resolve(GestureDisposition.accepted);
      return;
    }
    _downPosition = event.position;
    _timer = Timer(_holdTimeout, () => resolve(GestureDisposition.accepted));
  }

  @override
  void handleEvent(PointerEvent event) {
    if (event is PointerMoveEvent) {
      final start = _downPosition;
      if (start != null && (event.position - start).distance > _slop) {
        _timer?.cancel();
        resolve(GestureDisposition.rejected);
      }
    } else if (event is PointerUpEvent) {
      _timer?.cancel();
      // Released quickly without much movement: a plain tap, let it through
      // so focus/caret placement still reaches the native field.
      resolve(GestureDisposition.accepted);
    } else if (event is PointerCancelEvent) {
      _timer?.cancel();
    }
    if (event is PointerUpEvent || event is PointerCancelEvent) {
      stopTrackingPointer(event.pointer);
    }
  }

  @override
  void acceptGesture(int pointer) {
    _timer?.cancel();
  }

  @override
  void rejectGesture(int pointer) {
    _timer?.cancel();
    stopTrackingPointer(pointer);
  }

  @override
  void didStopTrackingLastPointer(int pointer) {
    _timer?.cancel();
    _downPosition = null;
  }

  @override
  String get debugDescription => 'CupertinoNativeTextField selection gesture';
}

/// A native single-line iOS text field backed by `UITextField`, exposing
/// customization comparable to Flutter's [TextField]/`CupertinoTextField`.
///
/// Provide a [controller] for two-way text sync, or just use [onChanged]. The
/// field fills the available width by default (like Flutter's `TextField`);
/// pass [width]/[height] to size it explicitly.
///
/// Single-line only.
class CupertinoNativeTextField extends StatefulWidget {
  final TextEditingController? controller;

  /// An optional Flutter [FocusNode]. It is bridged to the native field's
  /// first-responder state: focusing/unfocusing the node shows/hides the
  /// keyboard, and tapping the field focuses the node. Because of this bridge,
  /// `FocusScope.of(context).unfocus()` dismisses the native keyboard. When
  /// null, an internal node is created so `unfocus()` still works.
  final FocusNode? focusNode;
  final String? placeholder;
  final TextInputType keyboardType;
  final TextInputAction? textInputAction;
  final bool obscureText;
  final bool autocorrect;
  final bool enableSuggestions;
  final TextCapitalization textCapitalization;
  final TextAlign textAlign;
  final int? maxLength;
  final bool enabled;
  final bool readOnly;
  final bool autofocus;

  /// Text style. `fontSize`, `fontWeight`, and `color` are forwarded natively.
  final TextStyle? style;
  final Color? cursorColor;

  /// When the built-in clear (×) button appears: the same
  /// [OverlayVisibilityMode] `CupertinoTextField.clearButtonMode` takes,
  /// forwarded to UIKit's `UITextField.ViewMode`.
  final OverlayVisibilityMode clearButtonMode;

  /// Background color. Defaults to transparent (iOS default).
  final Color? backgroundColor;

  /// Corner radius of that background, and of the [glass] shape (16 when
  /// null).
  final double? cornerRadius;

  /// Renders the field on Liquid Glass: `.glassEffect(glass.interactive())`
  /// (a material below iOS 26). Null: no glass effect at all.
  final CupertinoNativeGlass? glass;

  /// `Glass.tint`: a colour mixed into the [glass].
  final Color? glassTint;

  /// Leading SF Symbol inside the field.
  final CupertinoNativeIcon? prefix;

  /// Trailing SF Symbol inside the field (native `UITextField.rightView`).
  final CupertinoNativeIcon? suffix;

  /// Space between [prefix] / [suffix] and the text. UIKit lays its side
  /// views flush against the text, so this is the only gap.
  final double iconSpacing;

  /// Where the line of text sits within an explicit [height]: top, center or
  /// bottom.
  final TextAlignVertical verticalAlignment;

  /// iOS autofill/content type hint (e.g. `'password'`, `'username'`,
  /// `'emailAddress'`, `'oneTimeCode'`, `'name'`, `'telephoneNumber'`,
  /// `'fullStreetAddress'`, `'URL'`). Passed through to `UITextContentType`.
  final String? textContentType;

  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final VoidCallback? onEditingComplete;

  /// The bar that rides above the keyboard while this field is focused:
  /// SwiftUI's own `ToolbarItemGroup(placement: .keyboard)`, the row of
  /// actions Notes and Numbers put there.
  ///
  /// Write the package's own controls, and a [Spacer] where the bar should
  /// break:
  ///
  /// ```dart
  /// toolbarActions: [
  ///   CupertinoNativeButton(onPressed: _bold, child: const Text('B')),
  ///   const Spacer(),
  ///   CupertinoNativeButton(onPressed: _done, child: const Text('Done')),
  /// ],
  /// ```
  ///
  /// These widgets are **read, not mounted**. The bar lives in the keyboard's
  /// own window, so SwiftUI builds its contents: the package's native views
  /// ([CupertinoNativeButton], [CupertinoNativeSwitch],
  /// [CupertinoNativePicker], [CupertinoNativeSymbol], [Text], [Spacer],
  /// [SizedBox], [CupertinoNativeGlassContainer]) are transcribed straight
  /// into SwiftUI, the same lowering a `CupertinoNativePageScaffold.nativeBody`
  /// uses, and each keeps its own `onPressed` / `onChanged`. The lowering is
  /// recursive: a [Row], a [Column] or a [CupertinoNativeGlassContainer] can
  /// hold further items, and every level follows the same rule. Flutter
  /// content goes through a [CupertinoNativeFlutterView], usually a
  /// `CupertinoNativeBodyRoute.island`, a route hosted in its own engine,
  /// and only it costs one. Anything else asserts.
  ///
  /// The bar belongs to *this* field's responder: it appears when this field
  /// is focused and not for a Flutter `TextField` elsewhere on the page.
  final List<Widget> toolbarActions;

  /// Called when the field gains focus (e.g. the user taps it).
  final VoidCallback? onTap;

  /// Called when a pointer taps outside the field. Defaults to unfocusing the
  /// field, which dismisses the keyboard; pass a callback to replace that.
  final TapRegionCallback? onTapOutside;

  /// Explicit size. When null, the field fills the available width and uses its
  /// intrinsic height.
  final double? width;
  final double? height;

  /// Adopts the parent's height instead of [height]/the intrinsic one, so the
  /// native view physically resizes with its host. Used by
  /// `CupertinoNativeSliverNavigationBar.search`, whose collapsing slot squeezes the
  /// capsule proportionally to the scroll. [height] remains the fallback when
  /// the parent's height is unbounded.
  final bool fillHeight;

  /// Margin kept around the field when it is scrolled above the keyboard,
  /// like [TextField.scrollPadding].
  final EdgeInsets scrollPadding;

  const CupertinoNativeTextField({
    super.key,
    this.controller,
    this.focusNode,
    this.placeholder,
    this.keyboardType = TextInputType.text,
    this.textInputAction,
    this.obscureText = false,
    this.autocorrect = true,
    this.enableSuggestions = true,
    this.textCapitalization = TextCapitalization.none,
    this.textAlign = TextAlign.start,
    this.maxLength,
    this.enabled = true,
    this.readOnly = false,
    this.autofocus = false,
    this.style,
    this.cursorColor,
    this.clearButtonMode = OverlayVisibilityMode.never,
    this.backgroundColor,
    this.cornerRadius,
    this.glass,
    this.glassTint,
    this.prefix,
    this.suffix,
    this.iconSpacing = 8,
    this.verticalAlignment = TextAlignVertical.center,
    this.textContentType,
    this.onChanged,
    this.onSubmitted,
    this.onEditingComplete,
    this.toolbarActions = const [],
    this.onTap,
    this.onTapOutside,
    this.width,
    this.height,
    this.fillHeight = false,
    this.scrollPadding = const EdgeInsets.all(20),
  });

  @override
  State<CupertinoNativeTextField> createState() =>
      _CupertinoNativeTextFieldState();
}

/// The live native fields, shared so a field's tap-outside handler can tell
/// whether the tap landed on another native field of the same route. When it
/// did, dropping focus right away would dismiss the keyboard and re-present it
/// for the other field: the non-native flicker. Instead the tap is let
/// through: the other field's `onFocusChange(true)` report requests Flutter
/// focus, the traversal unfocuses this field's node, and by then UIKit has
/// already moved the first responder in one motion, like native.
class _NativeTextFieldRegistry {
  static final _NativeTextFieldRegistry instance = _NativeTextFieldRegistry();

  final List<_CupertinoNativeTextFieldState> fields = [];

  void add(_CupertinoNativeTextFieldState field) => fields.add(field);

  void remove(_CupertinoNativeTextFieldState field) => fields.remove(field);

  /// Whether a field other than [field] currently holds Flutter focus, i.e.
  /// the focus moved between two native fields rather than leaving them.
  bool anotherFieldHasFocus(_CupertinoNativeTextFieldState field) {
    for (final other in fields) {
      if (other != field && other._focusNode.hasFocus) return true;
    }
    return false;
  }

  /// Whether [position] (global) lands on another live field's box on the
  /// same [route]. Route-scoped so a field on a covered page cannot swallow
  /// taps meant for the visible one.
  bool tapsField(Offset position, ModalRoute<dynamic>? route) {
    for (final field in fields) {
      if (ModalRoute.of(field.context) != route) continue;
      final box = field.context.findRenderObject();
      if (box is! RenderBox || !box.attached || !box.hasSize) continue;
      final rect = box.localToGlobal(Offset.zero) & box.size;
      if (rect.contains(position)) return true;
    }
    return false;
  }
}

class _CupertinoNativeTextFieldState extends State<CupertinoNativeTextField>
    with
        NativePlatformViewStateMixin,
        WidgetsBindingObserver,
        RouteKeyboardDismissal {
  /// Whether the native field is showing a non-empty selection (and thus its
  /// draggable handles). Kept current by the `onSelectionActive` callback.
  bool _selectionActive = false;

  /// The app's brightness, synced to the native field.
  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  bool? _lastIsDark;

  /// Claims a press-and-hold for native text selection while ceding a quick
  /// drag to an ancestor `Scrollable`; while [_selectionActive], claims every
  /// touch so handle drags reach the native field, see
  /// [_NativeTextFieldGestureRecognizer].
  late final Set<Factory<OneSequenceGestureRecognizer>> _gestureRecognizers =
      <Factory<OneSequenceGestureRecognizer>>{
        Factory<OneSequenceGestureRecognizer>(
          () => _NativeTextFieldGestureRecognizer(
            isSelectionActive: () => _selectionActive,
          ),
        ),
      };

  /// The text native currently holds: used to break the controller<->native
  /// sync feedback loop.
  String _lastNativeText = '';

  /// The effective focus node: the caller's, or an internal one so that
  /// `FocusScope.unfocus()` and `onTapOutside` dismissal still work.
  late FocusNode _focusNode;
  bool _ownsFocusNode = false;

  @override
  void initState() {
    super.initState();
    _NativeTextFieldRegistry.instance.add(this);
    _lastNativeText = widget.controller?.text ?? '';
    widget.controller?.addListener(_onControllerChanged);
    _focusNode = widget.focusNode ?? _createInternalFocusNode();
    WidgetsBinding.instance.addObserver(this);
    watchKeyboardMotion();
  }

  /// Bottom view inset (physical px) seen at the previous metrics tick, to
  /// detect whether the keyboard is currently rising.
  double _lastBottomInset = 0;

  /// Keyboard insets changed. iOS reports this repeatedly while the keyboard
  /// animates (not just once at the end): reacting on each *rising* tick with
  /// an instant minimal jump tracks the keyboard's real motion progressively.
  /// Falling/settled insets are deliberately ignored so keyboard dismissal and
  /// post-settle blips (autocorrect bar, emoji switch) never move the scroll.
  @override
  void didChangeMetrics() {
    final view = WidgetsBinding.instance.platformDispatcher.implicitView;
    if (view == null) return;
    final bottomInset = view.viewInsets.bottom;
    final rising = bottomInset > _lastBottomInset;
    _lastBottomInset = bottomInset;
    if (rising && _keyboardOwner) _revealAboveKeyboard();
  }

  /// Resigns the native first responder as the route starts leaving, so the
  /// keyboard travels with the transition, see [RouteKeyboardDismissal].
  @override
  void dismissKeyboardForRoute() {
    if (_focusNode.hasFocus) _focusNode.unfocus();
  }

  /// The native field holds the responder, as UIKit last reported it.
  bool _nativeFocused = false;

  /// Who the keyboard is for. The native report, not only the Flutter node:
  /// the node follows it through the focus manager, which on the first focus
  /// of a debug run took over a second. The keyboard had finished rising
  /// before the node said this field was focused, so it was never lifted.
  bool get _keyboardOwner => _nativeFocused || _focusNode.hasFocus;

  /// Scrolls the minimum needed to keep the field above the keyboard.
  /// Instant, and a no-op when the field is already visible.
  void _revealAboveKeyboard({bool postFrame = false}) {
    void run({bool animate = false}) {
      if (!mounted || !_keyboardOwner) return;
      final box = context.findRenderObject();
      if (box is! RenderBox || !box.hasSize) return;
      // Only the part of the keyboard that really covers this viewport
      // counts as padding, see [keyboardCoverOfViewport]. A page that
      // already shrank for the keyboard adds nothing here, so a field that is
      // visible stays put.
      revealAboveKeyboard(
        context,
        box,
        padding: widget.scrollPadding,
        animate: animate,
      );
    }

    // The engine reports the inset on every vsync of the keyboard's own
    // animation (it mirrors the curve on a hidden view and samples its
    // presentation layer), so the scroll can be moved straight from the
    // metrics callback and land in the frame being built. Deferring to a
    // post-frame callback would put the content one frame behind the
    // keyboard for the whole animation, which is exactly the lag that reads
    // as "not native".
    if (postFrame) {
      // A focus report: under a keyboard already up, glide (see
      // [revealAboveKeyboard]).
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => run(animate: mounted && keyboardIsUp(context)),
      );
    } else {
      run();
    }
  }

  FocusNode _createInternalFocusNode() {
    _ownsFocusNode = true;
    return FocusNode(debugLabel: 'CupertinoNativeTextField');
  }

  @override
  void didUpdateWidget(covariant CupertinoNativeTextField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller?.removeListener(_onControllerChanged);
      widget.controller?.addListener(_onControllerChanged);
      _lastNativeText = widget.controller?.text ?? '';
    }
    if (oldWidget.focusNode != widget.focusNode) {
      if (_ownsFocusNode) {
        _focusNode.dispose();
        _ownsFocusNode = false;
      }
      _focusNode = widget.focusNode ?? _createInternalFocusNode();
    }
    // `_toMap` refreshes the toolbar's callbacks, then the config is pushed
    // only when it moved. Const widgets skip this method entirely.
    final map = _toMap();
    final json = jsonEncode(map);
    if (json == _lastConfigJson) return;
    updateNativeView('updateTextField', map);
    // A push that never reached the native side (no channel yet) is not
    // counted as sent; the creation callback re-syncs.
    if (channel != null) _lastConfigJson = json;
  }

  /// The config last pushed over the channel, encoded. Only set for pushes
  /// that actually went out.
  String? _lastConfigJson;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncBrightness();
    _syncSearchRowVisibility();
  }

  void _syncBrightness() {
    final isDark = _isDark;
    if (_lastIsDark == isDark) return;
    _lastIsDark = isDark;
    channel?.invokeMethod('setBrightness', {'isDark': isDark});
  }

  /// The enclosing [CupertinoNativeSliverNavigationBar]'s search-row visibility, when this
  /// field is hosted as its `searchField`. Flutter's `Opacity` can't fade a
  /// platform view's pixels, so the fade is forwarded to the native side.
  ValueListenable<double>? _searchRowVisibility;

  /// Last opacity actually sent, quantized: the scroll drives the value every
  /// frame and the channel shouldn't be spammed with sub-perceptual deltas.
  double? _lastSentOpacity;

  void _syncSearchRowVisibility() {
    final visibility = CupertinoSearchRowVisibility.maybeOf(context);
    if (identical(visibility, _searchRowVisibility)) return;
    _searchRowVisibility?.removeListener(_onSearchRowVisibilityChanged);
    _searchRowVisibility = visibility;
    visibility?.addListener(_onSearchRowVisibilityChanged);
  }

  void _onSearchRowVisibilityChanged() {
    final value = _searchRowVisibility?.value ?? 1.0;
    final quantized = (value * 20).roundToDouble() / 20;
    if (quantized == _lastSentOpacity) return;
    _lastSentOpacity = quantized;
    channel?.invokeMethod('setContentOpacity', {'opacity': quantized});
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _NativeTextFieldRegistry.instance.remove(this);
    widget.controller?.removeListener(_onControllerChanged);
    _searchRowVisibility?.removeListener(_onSearchRowVisibilityChanged);
    if (_ownsFocusNode) _focusNode.dispose();
    super.dispose();
  }

  /// Flutter focus changed (e.g. `FocusScope.unfocus()`); mirror it to the
  /// native first responder. Native responder ops are idempotent, so this
  /// won't loop with the native `onFocusChange` callback.
  void _onFlutterFocusChange(bool hasFocus) {
    if (hasFocus) {
      channel?.invokeMethod('focus');
      return;
    }
    // Losing focus to another native field is a responder *move*: UIKit swaps
    // the first responder in one motion and the keyboard stays up. Resigning
    // here first would close it and the next field would open it again,
    // which is what the toolbar's chevrons did. Deferred by a microtask
    // because Flutter unfocuses this node before focusing the next one.
    scheduleMicrotask(() {
      if (!mounted || _focusNode.hasFocus) return;
      if (_NativeTextFieldRegistry.instance.anotherFieldHasFocus(this)) return;
      channel?.invokeMethod('unfocus');
    });
  }

  /// The creation params, captured on the first build and never rebuilt:
  /// `UiKitView` only reads them at creation.
  Map<String, dynamic>? _creationParams;

  /// Push programmatic controller edits to native (guarded against the echo
  /// that native change notifications would otherwise cause).
  void _onControllerChanged() {
    final text = widget.controller?.text ?? '';
    if (text != _lastNativeText) {
      _lastNativeText = text;
      channel?.invokeMethod('setText', {'text': text});
    }
  }

  /// The toolbar items, lowered. Rebuilt with the map so a changed callback
  /// is the one that fires.
  LoweredToolbar _toolbar = LoweredToolbar(const [], isDark: false);

  Map<String, dynamic> _toMap() {
    _toolbar = LoweredToolbar(widget.toolbarActions, isDark: _isDark);
    return {
      'text': widget.controller?.text ?? '',
      'placeholder': widget.placeholder,
      'keyboardType': keyboardTypeName(widget.keyboardType),
      'textInputAction': widget.textInputAction?.name,
      'obscureText': widget.obscureText,
      'autocorrect': widget.autocorrect,
      'enableSuggestions': widget.enableSuggestions,
      'textCapitalization': widget.textCapitalization.name,
      'textAlign': widget.textAlign.name,
      'maxLength': widget.maxLength,
      'enabled': widget.enabled,
      'readOnly': widget.readOnly,
      'autofocus': widget.autofocus,
      'fontSize': widget.style?.fontSize,
      'fontWeight': widget.style?.fontWeight == null
          ? null
          : widget.style!.fontWeight!.value ~/ 100 - 1,
      'textColor': nativeArgb(widget.style?.color, isDark: _isDark),
      'cursorColor': nativeArgb(widget.cursorColor, isDark: _isDark),
      'clearButtonMode': clearButtonModeName(widget.clearButtonMode),
      'textContentType': widget.textContentType,
      'isDark': _isDark,
      'backgroundColor': nativeArgb(widget.backgroundColor, isDark: _isDark),
      'cornerRadius': widget.cornerRadius,
      'glass': widget.glass != null,
      'glassCornerRadius': widget.cornerRadius ?? 16,
      'glassVariant': (widget.glass ?? CupertinoNativeGlass.regular).name,
      'glassInteractive': true,
      'glassTint': nativeArgb(widget.glassTint, isDark: _isDark),
      'prefixIcon': widget.prefix?.toMap(isDark: _isDark),
      'suffixIcon': widget.suffix?.toMap(isDark: _isDark),
      'iconSpacing': widget.iconSpacing,
      'verticalAlignment': verticalAlignmentName(widget.verticalAlignment),
      'keyboardToolbar': _toolbar.nodes,
    };
  }

  Future<void> _onPlatformViewCreated(int id) async {
    setUpChannel(
      id,
      'cupertino_native_ui/textfield_$id',
      onMethodCall: _handleMethodCall,
    );
    // The creation params were memoized from the first build; push the live
    // config once so nothing that changed mid-creation is lost.
    final map = _toMap();
    _lastConfigJson = jsonEncode(map);
    updateNativeView('updateTextField', map);
    requestIntrinsicSize();
    // The view may be created mid-collapse (or already collapsed); align the
    // native content opacity with the current row visibility right away.
    if (_searchRowVisibility != null) _onSearchRowVisibilityChanged();
  }

  Future<dynamic> _handleMethodCall(MethodCall call) async {
    switch (call.method) {
      case 'onChanged':
        final text = (call.arguments['text'] as String?) ?? '';
        _lastNativeText = text;
        final controller = widget.controller;
        if (controller != null && controller.text != text) {
          controller.value = TextEditingValue(
            text: text,
            selection: TextSelection.collapsed(offset: text.length),
          );
        }
        widget.onChanged?.call(text);
        break;
      case 'onSubmitted':
        widget.onSubmitted?.call((call.arguments['text'] as String?) ?? '');
        break;
      case 'onEditingComplete':
        widget.onEditingComplete?.call();
        break;
      case 'onToolbarEvent':
        _toolbar.dispatch(
          (call.arguments['id'] as String?) ?? '',
          call.arguments['value'],
        );
        break;
      case 'onSelectionActive':
        _selectionActive = (call.arguments['active'] as bool?) ?? false;
        break;
      case 'onFocusChange':
        final focused = (call.arguments['focused'] as bool?) ?? false;
        _nativeFocused = focused;
        if (focused) {
          if (!_focusNode.hasFocus) _focusNode.requestFocus();
          widget.onTap?.call();
          _revealAboveKeyboard(postFrame: true);
        } else if (_focusNode.hasFocus) {
          _focusNode.unfocus();
        }
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      // The paint room is for what a control draws *outside* its box: a
      // glass rim and its shadow. A plain field draws nothing out there, and
      // the room is not free: an inflated platform view overlaps its
      // neighbours, and the engine cuts a new Flutter surface at every
      // overlap. Measured on a form page, that is the difference between 26
      // composited layers and a handful.
      final platformView = withPaintRoomFilling(
        wrapForTransition(
          UiKitView(
            viewType:
                'com.example.cupertino_native_ui/cupertino_native_text_field',
            layoutDirection: TextDirection.ltr,
            // Memoized: every later change goes over `updateTextField`, not
            // through a map rebuilt on every build.
            creationParams: _creationParams ??= _toMap(),
            creationParamsCodec: const StandardMessageCodec(),
            gestureRecognizers: _gestureRecognizers,
            onPlatformViewCreated: _onPlatformViewCreated,
          ),
        ),
        room: widget.glass != null ? 16 : 0,
      );

      final Widget sized;
      if (widget.fillHeight) {
        // Adopt the parent's (possibly animating) box outright, the app bar's
        // collapsing search slot, so the native view really resizes with it.
        sized = widget.width == null
            ? platformView
            : SizedBox(width: widget.width, child: platformView);
      } else if (widget.width != null || widget.height != null) {
        sized = SizedBox(
          width: widget.width,
          height: widget.height ?? intrinsicHeight ?? 52,
          child: platformView,
        );
      } else {
        // Fills the width offered, like Flutter's TextField; intrinsic height.
        sized = SizedBox(height: intrinsicHeight ?? 52, child: platformView);
      }

      // A tap outside dismisses the keyboard by default, unless it landed on
      // another native field, whose focus report moves the responder without
      // a dismiss/re-present round trip (see [_NativeTextFieldRegistry]).
      final content = TapRegion(
        onTapOutside:
            widget.onTapOutside ??
            (event) {
              if (_NativeTextFieldRegistry.instance.tapsField(
                event.position,
                ModalRoute.of(context),
              )) {
                return;
              }
              if (_focusNode.hasFocus) _focusNode.unfocus();
            },
        child: sized,
      );
      // Host the focus node so `FocusScope.unfocus()` reaches the native field.
      return Focus(
        focusNode: _focusNode,
        onFocusChange: _onFlutterFocusChange,
        child: content,
      );
    }

    // Fallback for non-iOS.
    return SizedBox(
      width: widget.width,
      height: widget.height ?? 36,
      child: Align(
        alignment: Alignment.centerLeft,
        child: Text(
          widget.controller?.text.isNotEmpty == true
              ? widget.controller!.text
              : (widget.placeholder ?? ''),
        ),
      ),
    );
  }
}
