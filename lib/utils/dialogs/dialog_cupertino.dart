part of 'dialog_utils.dart';

/// FILE: dialog_cupertino.dart
/// DESCRIZIONE: Implementazioni iOS dei dialoghi. Funzioni private alla
/// libreria (part of): richiamate solo da dialog_utils.dart.
///
/// Dialoghi, action sheet, campi di testo, bottoni e picker sono controlli
/// NATIVI iOS, presentati tramite cupertino_native_ui (copia locale in
/// third_party/cupertino_native_ui, vedi PATCHES.md): su iOS 26+ hanno il
/// design Liquid Glass, sulle versioni precedenti lo stile di sistema.
///
/// Differenze rispetto ai widget Flutter e alla versione Material:
/// - Li disegna UIKit/SwiftUI, non Flutter: font, dimensioni e colori passati
///   a Text(...) vengono ignorati, e il tema chiaro/scuro segue quello
///   dell'app. Per questo il parametro isDark resta nelle firme solo per
///   uniformità con le funzioni Material, e qui non viene usato.
/// - Un dialogo o uno sheet nativo si chiude da solo a ogni azione: non c'è
///   Navigator.pop. Il risultato si raccoglie nell'onPressed dell'azione
///   scelta (il Future di show() si completa a dialogo chiuso). Chiudere senza
///   scegliere non chiama nessuna azione e il risultato resta null.
/// - L'azione con isDefaultAction: true è quella di "annulla" di UIKit,
///   disegnata in grassetto (o in una capsula separata negli sheet).
/// - Niente checkbox negli alert: "Non mostrare più" è un'azione a parte.
/// - Niente icona occhio per la password: i campi degli alert sono quelli
///   nativi di UIKit.
///
/// Organizzazione:
/// - Helper in stile Cupertino classico (ancora widget Flutter).
/// - Dialoghi nativi: generico (info/conferma), istruzioni, input.
/// - Sheet nativi: ordinamento, anno.
/// - Picker a comparsa: pannello in vetro, header nativo, data e ora.

// --- HELPER IN STILE CUPERTINO CLASSICO (widget Flutter) ---
// Usati da DialogUtils.buildActionButton e DialogUtils.buildSheetAction.
// Disegnano ancora il vecchio stile iOS: non fanno parte dei dialoghi nativi.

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

// --- DIALOGHI NATIVI ---

/// Dialogo generico (info e conferma): titolo, testo e una lista di azioni.
/// Restituisce il valore dell'azione scelta, oppure null se non ne è stata
/// scelta nessuna.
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

/// Dialogo con opzione "Non mostrare più". Un alert nativo non ha checkbox:
/// l'opzione è un'azione a parte. Restituisce true solo se l'utente sceglie
/// quell'azione, false con il pulsante di conferma o chiudendo senza scegliere.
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

/// Dialogo di input con campi di testo nativi (UIKit). Ogni campo legge da
/// `fields`: initialValue, hintText (o label, come segnaposto), keyboardType e
/// obscureText. Restituisce i testi nell'ordine dei campi se l'utente conferma,
/// altrimenti null.
///
/// "Password dimenticata?" è un'azione dell'alert: chiude il dialogo e solo
/// dopo la chiusura viene chiamato onForgotPassword. In questo caso il
/// risultato è null.
Future<List<String>?> _cupertinoInputDialog(
  BuildContext context, {
  required String title,
  required List<Map<String, dynamic>> fields,
  required String confirmText,
  required String cancelText,
  VoidCallback? onForgotPassword,
}) async {
  final loc = AppLocalizations.of(context)!;

  // I campi nativi non sono montati nell'albero dei widget: il pacchetto legge
  // il testo iniziale dal controller e, alla pressione di un'azione, scrive il
  // testo digitato nel controller prima di chiamare onPressed. I controller
  // vanno quindi eliminati solo a dialogo chiuso.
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
        // Niente correzione automatica su password ed email.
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

// --- SHEET NATIVI ---

/// Action sheet nativo per l'ordinamento. Restituisce il "criteria" dell'opzione
/// scelta, oppure null se l'utente annulla o tocca fuori.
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

/// Action sheet nativo per la scelta dell'anno. Il testo nativo non può essere
/// in grassetto, quindi l'anno selezionato è segnato con una spunta. Restituisce
/// l'anno scelto, oppure null se l'utente annulla o tocca fuori.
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

// --- PICKER A COMPARSA (DATA E ORA) ---

/// Scaffolding condiviso tra i picker iOS di data e ora: un pannello in vetro
/// (Liquid Glass) con l'header Annulla/OK in alto e il picker nativo sotto.
/// Cambia solo il picker interno. L'altezza non è fissa: la decide il contenuto.
Future<T?> _cupertinoPickerSheet<T>(
  BuildContext context, {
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
              PickerHeader(onConfirm: buildOnConfirm(ctx)),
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

/// Selettore di data: calendario nativo inline. Restituisce la data scelta
/// (la data iniziale se l'utente conferma senza modificarla), oppure null se
/// annulla.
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
    buildOnConfirm: (ctx) => () => Navigator.pop(ctx, tempPicked),
    picker: CupertinoNativeDatePicker(
      // L'enum è quello di Flutter (deprecato a favore di cupertino_ui), non
      // quello di cupertino_ui: il pacchetto nativo usa ancora il primo.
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

/// Selettore di ora: ruota nativa. Il formato 12/24 ore segue le impostazioni
/// del dispositivo. Restituisce l'ora scelta (quella iniziale se l'utente
/// conferma senza modificarla), oppure null se annulla.
Future<TimeOfDay?> _cupertinoTimePicker(
  BuildContext context, {
  required TimeOfDay initialTime,
  required bool isDark,
}) async {
  TimeOfDay picked = initialTime;
  final now = DateTime.now();
  return await _cupertinoPickerSheet<TimeOfDay>(
    context,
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

/// Header con Annulla/OK per i picker a comparsa iOS (data, ora): due bottoni
/// nativi in vetro. Annulla chiude con null; OK chiama onConfirm.
class PickerHeader extends StatelessWidget {
  final VoidCallback? onCancel;
  final VoidCallback onConfirm;

  const PickerHeader({super.key, this.onCancel, required this.onConfirm});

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