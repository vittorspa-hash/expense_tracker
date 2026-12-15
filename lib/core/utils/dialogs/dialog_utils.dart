import 'dart:io';
import 'package:expense_tracker/l10n/app_localizations.dart';
import 'package:expense_tracker/core/config/app_colors.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
// Gli import seguenti servono solo a dialog_cupertino.dart (part of).
// L'enum CupertinoDatePickerMode è quello di Flutter, deprecato a favore di
// cupertino_ui, ma è quello che usa ancora cupertino_native_ui.
// ignore: deprecated_member_use
import 'package:flutter/cupertino.dart'
    as flutter_cupertino
    show CupertinoDatePickerMode;
import 'package:cupertino_native_ui/cupertino_native_ui.dart'
    show
        CupertinoNativeActionSheet,
        CupertinoNativeAlertDialog,
        CupertinoNativeButton,
        CupertinoNativeDatePicker,
        CupertinoNativeDatePickerStyle,
        CupertinoNativeDialogAction,
        CupertinoNativeGlassContainer,
        CupertinoNativeTextField;

part 'dialog_cupertino.dart';
part 'dialog_material.dart';

/// FILE: dialog_utils.dart
/// DESCRIZIONE: Classe di utilità statica per la gestione centralizzata dei dialoghi.
/// Ogni metodo pubblico qui espone l'API unica (showConfirmDialog, showSortSheet,
/// ecc.) e delega l'implementazione concreta alle funzioni private definite in
/// dialog_cupertino.dart (iOS) e dialog_material.dart (Android), tenute insieme
/// tramite part/part of: i tre file restano un'unica libreria logica, quindi le
/// funzioni "_cupertinoXxx"/"_materialXxx" restano private all'esterno del
/// modulo e nessuna chiamata altrove nel progetto cambia.
///
/// Su iOS dialoghi, sheet, campi di testo e picker sono controlli NATIVI
/// (cupertino_native_ui, con il design Liquid Glass su iOS 26+); su Android
/// sono widget Material. Le due varianti hanno lo stesso risultato, ma
/// qualche dettaglio differisce (vedi dialog_cupertino.dart).
///
/// Organizzazione:
/// - dialog_utils.dart: API pubblica, helper condivisi e i widget usati solo
///   dalla variante Material (DialogCheckboxRow, InputDialogWidget).
/// - dialog_cupertino.dart: implementazioni iOS (controlli nativi).
/// - dialog_material.dart: implementazioni Android (widget Material).

/// Descrizione di un'azione di dialogo, indipendente dalla piattaforma: ogni
/// variante la trasforma nel proprio pulsante.
class _DialogActionSpec {
  final String text;

  /// Valore restituito dal dialogo quando l'azione viene scelta.
  final bool? value;

  /// iOS: azione in grassetto con ruolo "annulla".
  final bool isCancel;

  /// Azione distruttiva (testo rosso).
  final bool isDestructive;

  const _DialogActionSpec(
    this.text, {
    this.value,
    this.isCancel = false,
    this.isDestructive = false,
  });
}

class DialogUtils {
  // --- HELPER CONDIVISI (non legati a una piattaforma specifica) ---

  static bool get isIOS => Platform.isIOS;

  static bool isDark(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark;

  static Color textColor(BuildContext context) =>
      isDark(context) ? AppColors.textLight : AppColors.textDark;

  // Euristica per determinare se un'azione è distruttiva (Rosso) basandosi sul testo.
  static bool isDestructiveAction(BuildContext context, String text) {
    final loc = AppLocalizations.of(context);
    if (loc == null) return false;
    final t = text.toLowerCase();
    return t == loc.delete.toLowerCase() || t == loc.logout.toLowerCase();
  }

  /// Titolo standard per i bottom sheet Material.
  static Widget buildSheetTitle(String title) => Text(
    title,
    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15.sp),
  );

  // --- DIALOGHI DI BASE ---

  /// Dialogo informativo con il solo pulsante OK.
  static Future<void> showInfoDialog(
    BuildContext context, {
    required String title,
    required String content,
  }) async {
    if (!context.mounted) return;
    final loc = AppLocalizations.of(context)!;

    await _showGenericDialog(
      context: context,
      title: title,
      content: content,
      actions: [_DialogActionSpec(loc.ok, isCancel: true)],
    );
  }

  /// Dialogo di conferma. Restituisce true se l'utente conferma, false se
  /// annulla, null se chiude senza scegliere (su Android, toccando fuori).
  static Future<bool?> showConfirmDialog(
    BuildContext context, {
    required String title,
    required String content,
    String? confirmText,
    String? cancelText,
  }) async {
    if (!context.mounted) return false;
    final loc = AppLocalizations.of(context)!;

    final effectiveConfirmText = confirmText ?? loc.confirm;
    final effectiveCancelText = cancelText ?? loc.cancel;

    return await _showGenericDialog(
      context: context,
      title: title,
      content: content,
      actions: [
        _DialogActionSpec(effectiveCancelText, value: false, isCancel: true),
        _DialogActionSpec(
          effectiveConfirmText,
          value: true,
          isDestructive: isDestructiveAction(context, effectiveConfirmText),
        ),
      ],
    );
  }

  /// Dialogo con l'opzione "Non mostrare più". Restituisce true se l'utente
  /// l'ha scelta. Su Android è una checkbox; su iOS, dove un alert nativo non
  /// ha checkbox, è un'azione a parte accanto a quella di conferma.
  static Future<bool> showInstructionDialog(
    BuildContext context, {
    required String title,
    required String message,
    String? confirmText,
    String? checkboxLabel,
  }) async {
    if (!context.mounted) return false;
    final loc = AppLocalizations.of(context)!;
    final effectiveConfirmText = confirmText ?? loc.ok;
    final effectiveCheckboxLabel = checkboxLabel ?? loc.dontShowAgain;

    return isIOS
        ? await _cupertinoInstructionDialog(
            context,
            title: title,
            message: message,
            confirmText: effectiveConfirmText,
            checkboxLabel: effectiveCheckboxLabel,
          )
        : await _materialInstructionDialog(
            context,
            title: title,
            message: message,
            confirmText: effectiveConfirmText,
            checkboxLabel: effectiveCheckboxLabel,
          );
  }

  // --- DIALOGHI DI INPUT ---

  /// Dialogo con uno o più campi di testo. Ogni campo in `fields` può avere
  /// "initialValue", "hintText" (o "label"), "keyboardType" e "obscureText".
  /// Restituisce i testi nell'ordine dei campi se l'utente conferma, altrimenti
  /// null.
  ///
  /// iOS: alert nativo, senza icona occhio per la password né "prefixIcon";
  /// "Password dimenticata?" è un'azione che chiude il dialogo e poi chiama
  /// [onForgotPassword] (il risultato è null).
  /// Android: dialogo Material con occhio e link "Password dimenticata?" che
  /// lascia il dialogo aperto.
  static Future<List<String>?> showInputDialogAdaptive(
    BuildContext context, {
    required String title,
    required List<Map<String, dynamic>> fields,
    String? confirmText,
    String? cancelText,
    VoidCallback? onForgotPassword,
  }) async {
    if (!context.mounted) return null;
    final loc = AppLocalizations.of(context)!;
    final effectiveConfirmText = confirmText ?? loc.save;
    final effectiveCancelText = cancelText ?? loc.cancel;

    if (isIOS) {
      return await _cupertinoInputDialog(
        context,
        title: title,
        fields: fields,
        confirmText: effectiveConfirmText,
        cancelText: effectiveCancelText,
        onForgotPassword: onForgotPassword,
      );
    }
    return await showDialog<List<String>>(
      context: context,
      builder: (_) => InputDialogWidget(
        title: title,
        fields: fields,
        confirmText: effectiveConfirmText,
        cancelText: effectiveCancelText,
        onForgotPassword: onForgotPassword,
      ),
    );
  }

  // --- BOTTOM SHEETS & MENU ---

  /// Sheet di scelta per l'ordinamento. Restituisce il "criteria" dell'opzione
  /// scelta, oppure null se l'utente annulla.
  static Future<String?> showSortSheet(
    BuildContext context, {
    required bool isDark,
    required List<Map<String, String>> options,
    required String title,
  }) async {
    if (!context.mounted) return null;
    final loc = AppLocalizations.of(context)!;
    final cancelLabel = loc.cancel;

    return isIOS
        ? await _cupertinoSortSheet(
            context,
            isDark: isDark,
            options: options,
            title: title,
            cancelLabel: cancelLabel,
          )
        : await _materialSortSheet(
            context,
            isDark: isDark,
            options: options,
            title: title,
            cancelLabel: cancelLabel,
          );
  }

  // --- DATE & TIME PICKERS ---

  /// Selettore di data (default: dal 2000 a oggi). iOS: calendario nativo in un
  /// pannello a comparsa. Restituisce la data scelta, oppure null se annulla.
  static Future<DateTime?> showDatePickerAdaptive(
    BuildContext context, {
    required DateTime initialDate,
    DateTime? firstDate,
    DateTime? lastDate,
  }) async {
    if (!context.mounted) return null;
    final dark = isDark(context);
    final minDate = firstDate ?? DateTime(2000);
    final maxDate = lastDate ?? DateTime.now();

    return isIOS
        ? await _cupertinoDatePicker(
            context,
            initialDate: initialDate,
            minDate: minDate,
            maxDate: maxDate,
            isDark: dark,
          )
        : await _materialDatePicker(
            context,
            initialDate: initialDate,
            minDate: minDate,
            maxDate: maxDate,
            isDark: dark,
          );
  }

  /// Selettore di ora. iOS: ruota nativa in un pannello a comparsa (il formato
  /// 12/24 ore segue il dispositivo). Restituisce l'ora scelta, oppure null se
  /// annulla.
  static Future<TimeOfDay?> showTimePickerAdaptive(
    BuildContext context, {
    required TimeOfDay initialTime,
  }) async {
    if (!context.mounted) return null;
    final dark = isDark(context);

    return isIOS
        ? await _cupertinoTimePicker(
            context,
            initialTime: initialTime,
            isDark: dark,
          )
        : await _materialTimePicker(
            context,
            initialTime: initialTime,
            isDark: dark,
          );
  }

  /// Sheet di scelta dell'anno. Restituisce l'anno scelto, oppure null se
  /// l'utente annulla.
  static Future<String?> showYearPickerAdaptive(
    BuildContext context, {
    required List<String> years,
    required String selectedYear,
  }) async {
    if (!context.mounted) return null;
    final dark = isDark(context);
    final loc = AppLocalizations.of(context)!;

    return isIOS
        ? await _cupertinoYearPicker(
            context,
            years: years,
            selectedYear: selectedYear,
            isDark: dark,
            title: loc.selectYear,
            cancelLabel: loc.cancel,
          )
        : await _materialYearPicker(
            context,
            years: years,
            selectedYear: selectedYear,
            isDark: dark,
            title: loc.selectYear,
            cancelLabel: loc.cancel,
          );
  }

  // --- PRIVATE DISPATCH: DIALOGO GENERICO (Info/Confirm) ---

  static Future<bool?> _showGenericDialog({
    required BuildContext context,
    required String title,
    required String content,
    required List<_DialogActionSpec> actions,
  }) async {
    return isIOS
        ? await _cupertinoGenericDialog(
            context,
            title: title,
            content: content,
            actions: actions,
          )
        : await _materialGenericDialog(
            context,
            title: title,
            content: content,
            actions: actions,
          );
  }
}

// --- WIDGET USATI SOLO DALLA VARIANTE MATERIAL (Android) ---
// Su iOS il dialogo con "Non mostrare più" e quello di input sono alert nativi
// (vedi dialog_cupertino.dart) e non usano questi widget.

/// Riga con checkbox per il dialogo "Non mostrare più" su Android.
class DialogCheckboxRow extends StatelessWidget {
  final bool value;
  final String label;
  final ValueChanged<bool> onChanged;

  const DialogCheckboxRow({
    super.key,
    required this.value,
    required this.label,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => onChanged(!value),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Checkbox.adaptive(
            value: value,
            onChanged: (v) => onChanged(v ?? false),
            activeColor: AppColors.primary,
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          SizedBox(width: 6.w),
          Flexible(
            child: Text(label, style: TextStyle(fontSize: 13.sp)),
          ),
        ],
      ),
    );
  }
}

/// Contenuto (testo + checkbox) del dialogo "Non mostrare più" su Android.
Widget _instructionDialogContent({
  required String message,
  required String checkboxLabel,
  required bool dontShowAgain,
  required ValueChanged<bool> onToggle,
}) {
  return Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(
        message,
        style: TextStyle(fontSize: 14.sp),
        textAlign: TextAlign.center,
      ),
      SizedBox(height: 16.h),
      DialogCheckboxRow(
        value: dontShowAgain,
        label: checkboxLabel,
        onChanged: onToggle,
      ),
    ],
  );
}

/// Dialogo di input Material (Android): gestisce i controller, il focus e
/// la visibilità della password di ogni campo, e delega il contenitore a
/// _materialInputDialogChrome (dialog_material.dart).
class InputDialogWidget extends StatefulWidget {
  final String title;
  final List<Map<String, dynamic>> fields;
  final String confirmText;
  final String cancelText;
  final VoidCallback? onForgotPassword;

  const InputDialogWidget({
    super.key,
    required this.title,
    required this.fields,
    required this.confirmText,
    required this.cancelText,
    this.onForgotPassword,
  });

  @override
  State<InputDialogWidget> createState() => _InputDialogWidgetState();
}

class _InputDialogWidgetState extends State<InputDialogWidget> {
  late final List<TextEditingController> _controllers;
  late final List<ValueNotifier<bool>> _obscureStates;
  late final List<FocusNode> _focusNodes;

  Color get _textColor => DialogUtils.textColor(context);

  @override
  void initState() {
    super.initState();
    _controllers = widget.fields
        .map((f) => TextEditingController(text: f["initialValue"] ?? ""))
        .toList();
    _obscureStates = widget.fields
        .map((f) => ValueNotifier<bool>(f["obscureText"] ?? false))
        .toList();
    _focusNodes = List.generate(widget.fields.length, (_) => FocusNode());
  }

  @override
  void dispose() {
    for (var c in _controllers) {
      c.dispose();
    }
    for (var n in _obscureStates) {
      n.dispose();
    }
    for (var f in _focusNodes) {
      f.dispose();
    }
    super.dispose();
  }

  void _onConfirm() {
    Navigator.pop(context, _controllers.map((c) => c.text).toList());
  }

  Widget _buildTextField(int index) {
    final field = widget.fields[index];
    final isLast = index == widget.fields.length - 1;
    final hasPassword = field["obscureText"] == true;

    return Padding(
      padding: EdgeInsets.only(bottom: isLast ? 0 : 12.h),
      child: ValueListenableBuilder<bool>(
        valueListenable: _obscureStates[index],
        builder: (_, hide, _) => Theme(
          data: Theme.of(context).copyWith(
            textSelectionTheme: TextSelectionThemeData(
              selectionHandleColor: AppColors.primary,
            ),
          ),
          child: TextField(
            controller: _controllers[index],
            focusNode: _focusNodes[index],
            cursorColor: AppColors.primary,
            obscureText: hide,
            keyboardType: field["keyboardType"] ?? TextInputType.text,
            textInputAction: isLast
                ? TextInputAction.done
                : TextInputAction.next,
            onSubmitted: (_) {
              final scope = FocusScope.of(context);
              isLast
                  ? scope.unfocus()
                  : scope.requestFocus(_focusNodes[index + 1]);
            },
            style: TextStyle(fontSize: 15.sp),
            decoration: InputDecoration(
              labelText: field["label"],
              floatingLabelStyle: TextStyle(color: _textColor),
              focusedBorder: UnderlineInputBorder(
                borderSide: BorderSide(color: AppColors.primary),
              ),
              prefixIcon: field["prefixIcon"] != null
                  ? Icon(field["prefixIcon"], size: 20.sp)
                  : null,
              hintText: field["hintText"],
              hintStyle: TextStyle(fontSize: 14.sp),
              suffixIcon: hasPassword
                  ? IconButton(
                      icon: Icon(
                        hide ? Icons.visibility_off : Icons.visibility,
                        color: _textColor,
                        size: 20.sp,
                      ),
                      onPressed: () => _obscureStates[index].value = !hide,
                    )
                  : null,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildForgotPassword() {
    final loc = AppLocalizations.of(context)!;
    return Padding(
      padding: EdgeInsets.only(top: 8.h),
      child: Align(
        alignment: Alignment.centerRight,
        child: TextButton(
          onPressed: widget.onForgotPassword,
          style: TextButton.styleFrom(
            padding: EdgeInsets.zero,
            minimumSize: Size(0, 30.h),
          ),
          child: Text(
            loc.forgotPassword,
            style: TextStyle(
              color: _textColor,
              fontSize: 13.sp,
              decoration: TextDecoration.underline,
              decorationColor: _textColor,
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final content = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ...List.generate(widget.fields.length, _buildTextField),
        if (widget.onForgotPassword != null) _buildForgotPassword(),
      ],
    );

    return _materialInputDialogChrome(
      context,
      title: widget.title,
      content: content,
      cancelText: widget.cancelText,
      confirmText: widget.confirmText,
      textColor: _textColor,
      onConfirm: _onConfirm,
    );
  }
}