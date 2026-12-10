part of 'dialog_utils.dart';

// --- IMPLEMENTAZIONI CUPERTINO (iOS) ---
// Tutte le costruzioni di widget/dialog specifiche per lo stile iOS.
// Funzioni private alla libreria: richiamate solo da dialog_utils.dart.

Widget _cupertinoActionButton(
  BuildContext context,
  String text,
  Color color,
  bool? returnValue,
) {
  return CupertinoDialogAction(
    isDefaultAction: returnValue != false,
    isDestructiveAction:
        returnValue == true && DialogUtils.isDestructiveAction(context, text),
    onPressed: () => Navigator.pop(context, returnValue),
    child: Text(text, style: TextStyle(color: color, fontSize: 14.sp)),
  );
}

Widget _cupertinoSheetAction(
  BuildContext context, {
  required String text,
  required VoidCallback onPressed,
  required bool isDark,
  required bool isDestructive,
  required bool isCancel,
}) {
  return CupertinoActionSheetAction(
    isDefaultAction: isCancel,
    isDestructiveAction: isDestructive,
    onPressed: onPressed,
    child: Text(
      text,
      style: TextStyle(
        color: isDestructive
            ? AppColors.delete
            : (isDark ? AppColors.textLight : AppColors.textDark),
        fontSize: 17.sp,
      ),
    ),
  );
}

Future<bool?> _cupertinoGenericDialog(
  BuildContext context, {
  required String title,
  required String content,
  required List<_DialogActionSpec> actions,
}) async {
  bool? result;
  await CupertinoNativeAlertDialog.show(
    context: context,
    title: title,
    content: content,
    actions: actions
        .map(
          (a) => CupertinoNativeDialogAction(
            isDefaultAction: a.isCancel,
            isDestructiveAction: a.isDestructive,
            onPressed: () => result = a.value,
            child: Text(a.text),
          ),
        )
        .toList(),
  );
  return result;
}

Future<bool> _cupertinoInstructionDialog(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmText,
  required String checkboxLabel,
}) async {
  bool dontShowAgain = false;
  await CupertinoNativeAlertDialog.show(
    context: context,
    title: title,
    content: message,
    actions: [
      CupertinoNativeDialogAction(
        child: Text(checkboxLabel),
        onPressed: () => dontShowAgain = true,
      ),
      CupertinoNativeDialogAction(
        child: Text(confirmText),
        isDefaultAction: true,
      ),
    ],
  );
  return dontShowAgain;
}

Future<List<String>?> _cupertinoInputDialog(
  BuildContext context, {
  required String title,
  required List<Map<String, dynamic>> fields,
  required String confirmText,
  required String cancelText,
  VoidCallback? onForgotPassword,
}) async {
  final loc = AppLocalizations.of(context)!;
  final controllers = fields
      .map((f) => TextEditingController(text: f["initialValue"] ?? ""))
      .toList();
  List<String>? result;
  bool forgotPassword = false;

  try {
    await CupertinoNativeAlertDialog.show(
      context: context,
      title: title,
      textFields: List.generate(fields.length, (i) {
        final f = fields[i];
        final keyboardType =
            f["keyboardType"] as TextInputType? ?? TextInputType.text;
        final obscure = f["obscureText"] == true;
        final plain = obscure || keyboardType == TextInputType.emailAddress;
        return CupertinoNativeTextField(
          controller: controllers[i],
          placeholder: (f["hintText"] ?? f["label"]) as String?,
          keyboardType: keyboardType,
          obscureText: obscure,
          autocorrect: !plain,
        );
      }),
      actions: [
        CupertinoNativeDialogAction(
          child: Text(confirmText),
          onPressed: () => result = controllers.map((c) => c.text).toList(),
        ),
        if (onForgotPassword != null)
          CupertinoNativeDialogAction(
            child: Text(loc.forgotPassword),
            onPressed: () => forgotPassword = true,
          ),
        CupertinoNativeDialogAction(
          child: Text(cancelText),
          isDefaultAction: true,
        ),
      ],
    );
  } finally {
    for (final c in controllers) {
      c.dispose();
    }
  }

  if (forgotPassword) onForgotPassword?.call();
  return result;
}

Future<String?> _cupertinoSortSheet(
  BuildContext context, {
  required bool isDark,
  required List<Map<String, String>> options,
  required String title,
  required String cancelLabel,
}) async {
  String? result;
  await CupertinoNativeActionSheet.show(
    context: context,
    title: title,
    actions: [
      ...options.map(
        (opt) => CupertinoNativeDialogAction(
          child: Text(opt["title"] ?? ""),
          onPressed: () => result = opt["criteria"],
        ),
      ),
      CupertinoNativeDialogAction(
        child: Text(cancelLabel),
        isDefaultAction: true,
      ),
    ],
  );
  return result;
}

Future<String?> _cupertinoYearPicker(
  BuildContext context, {
  required List<String> years,
  required String selectedYear,
  required bool isDark,
  required String title,
  required String cancelLabel,
}) async {
  String? result;
  await CupertinoNativeActionSheet.show(
    context: context,
    title: title,
    actions: [
      ...years.map(
        (year) => CupertinoNativeDialogAction(
          child: Text(year == selectedYear ? "✓  $year" : year),
          onPressed: () => result = year,
        ),
      ),
      CupertinoNativeDialogAction(
        child: Text(cancelLabel),
        isDefaultAction: true,
      ),
    ],
  );
  return result;
}

/// Scaffolding condiviso tra i picker iOS (data e ora): stesso Container con
/// altezza fissa, stesso PickerHeader, stesso Divider — cambia solo il
/// CupertinoDatePicker interno (mode diverso). Elimina la duplicazione che
/// c'era tra showDatePickerAdaptive e showTimePickerAdaptive nel file originale.
Future<T?> _cupertinoPickerSheet<T>(
  BuildContext context, {
  required bool isDark,
  required VoidCallback Function(BuildContext ctx) buildOnConfirm,
  required Widget picker,
}) async {
  return await showCupertinoModalPopup<T>(
    context: context,
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: EdgeInsets.all(8.w),
        child: CupertinoNativeGlassContainer(
          cornerRadius: 32.r,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              PickerHeader(
                textColor: DialogUtils.textColor(context),
                onConfirm: buildOnConfirm(ctx),
              ),
              Padding(
                padding: EdgeInsets.only(bottom: 8.h),
                child: Center(child: picker),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

Future<DateTime?> _cupertinoDatePicker(
  BuildContext context, {
  required DateTime initialDate,
  required DateTime minDate,
  required DateTime maxDate,
  required bool isDark,
}) async {
  DateTime tempPicked = initialDate;
  return await _cupertinoPickerSheet<DateTime>(
    context,
    isDark: isDark,
    buildOnConfirm: (ctx) => () => Navigator.pop(ctx, tempPicked),
    picker: CupertinoNativeDatePicker(
      mode: flutter_cupertino.CupertinoDatePickerMode.date,
      style: CupertinoNativeDatePickerStyle.graphical,
      initialDateTime: initialDate,
      minimumDate: minDate,
      maximumDate: maxDate,
      activeColor: AppColors.primary,
      onDateTimeChanged: (val) => tempPicked = val,
    ),
  );
}

Future<TimeOfDay?> _cupertinoTimePicker(
  BuildContext context, {
  required TimeOfDay initialTime,
  required bool isDark,
}) async {
  TimeOfDay picked = initialTime;
  final now = DateTime.now();
  return await _cupertinoPickerSheet<TimeOfDay>(
    context,
    isDark: isDark,
    buildOnConfirm: (ctx) => () => Navigator.pop(ctx, picked),
    picker: CupertinoNativeDatePicker(
      mode: flutter_cupertino.CupertinoDatePickerMode.time,
      style: CupertinoNativeDatePickerStyle.wheel,
      initialDateTime: DateTime(
        now.year,
        now.month,
        now.day,
        initialTime.hour,
        initialTime.minute,
      ),
      activeColor: AppColors.primary,
      onDateTimeChanged: (val) =>
          picked = TimeOfDay(hour: val.hour, minute: val.minute),
    ),
  );
}
/// Header con Annulla/Conferma per i picker a comparsa iOS (data, ora).
/// Header con Annulla/Conferma per i picker a comparsa iOS (data, ora).
class PickerHeader extends StatelessWidget {
  final Color textColor; // non più usato: il colore lo decide il nativo
  final VoidCallback? onCancel;
  final VoidCallback onConfirm;

  const PickerHeader({
    super.key,
    required this.textColor,
    this.onCancel,
    required this.onConfirm,
  });

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 10.h),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          CupertinoNativeButton.glass(
            onPressed: onCancel ?? () => Navigator.pop(context, null),
            child: Text(loc.cancel),
          ),
          CupertinoNativeButton.glassProminent(
            color: AppColors.primary,
            onPressed: onConfirm,
            child: Text(loc.ok),
          ),
        ],
      ),
    );
  }
}