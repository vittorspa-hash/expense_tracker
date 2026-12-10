# Modifiche locali a cupertino_native_ui

Copia locale di `cupertino_native_ui` 0.2.0 (pub.dev), usata come dipendenza `path`
in `pubspec.yaml`. Per tornare alla versione ufficiale basta ripristinare
`cupertino_native_ui: ^<versione>` nel `pubspec.yaml` dell'app e cancellare questa cartella,
dopo aver verificato che l'autore abbia corretto i due punti qui sotto.

Rimossi dalla copia: `example/`, `test/`, `doc/`, `.dart_tool/`, `analysis_options.yaml`, `pubspec.lock`.

## 1. Controllo di disponibilità iOS 16 in `NativeContextMenuView.swift`

File: `ios/cupertino_native_ui/Sources/cupertino_native_ui/NativeContextMenuView.swift`

`action.subtitle` è disponibile solo da iOS 16 ma veniva usato senza controllo, e la build
iOS (Swift Package Manager) falliva con "'subtitle' is only available in iOS 16.0 or newer".
Ora è racchiuso in `if #available(iOS 16.0, *) { ... }`.

## 2. Lettura del tema dell'app tramite `material_ui`

File: tutti i file in `lib/` che importavano `package:flutter/material.dart`
(sostituito con `package:material_ui/material_ui.dart`), più la dipendenza
`material_ui: ^1.12.0` nel `pubspec.yaml` del pacchetto.

Il progetto usa `material_ui`, il cui `Theme` è diverso da quello di `flutter/material.dart`.
Il pacchetto leggeva il tema sbagliato e passava sempre `isDark = false` alla parte nativa:
dialog e picker restavano in chiaro anche con il tema scuro dell'app.
