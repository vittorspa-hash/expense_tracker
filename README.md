# Expense Tracker

![License](https://img.shields.io/badge/license-MIT-green)

**Expense Tracker** è un'app mobile Flutter per la gestione delle spese personali.  
Permette di creare e tenere traccia delle spese, con statistiche giornaliere, mensili e annuali, 
supporto a notifiche, dark mode, localizzazione completa (IT, EN, FR, ES, DE, PT) e un sistema multi-valuta intelligente con tassi di cambio storici.

---

## 🎯 Obiettivi del progetto
- Monitorare le spese personali in modo semplice e veloce.
- Supportare autenticazione sicura tramite Firebase Auth.
- Sincronizzare i dati su cloud (Firestore) per garantirne l'accesso da qualsiasi dispositivo.
- Visualizzare resoconti giornalieri, mensili e annuali.
- Inviare notifiche giornaliere e avvisi di superamento limite spesa.
- Garantire accessibilità internazionale tramite supporto multilingua e multivaluta.
- Offrire un'esperienza responsive e adaptive su dispositivi mobili.

---

## 📱 Funzionalità principali
- **Autenticazione Firebase Auth** (Login / Registrazione)
- **Gestione spese & Cloud Sync**: 
  - Aggiunta, modifica e cancellazione delle spese
  - Salvataggio automatico su Firestore per accesso multi-device.
- **Supporto Multilingua**:
  - Rilevamento automatico della lingua del dispositivo
  - Traduzione completa in:
    - 🇮🇹 Italiano (`it`)
    - 🇺🇸 Inglese (`en`)
    - 🇫🇷 Francese (`fr`)
    - 🇪🇸 Spagnolo (`es`)
    - 🇩🇪 Tedesco (`de`)
    - 🇵🇹 Portoghese (`pt`)
- **Multi-Valuta Smart**: 
  - Supporto per valute:
    - EUR (€),
    - USD ($),
    - GBP (£),
    - JPY (¥).
  - Conversione in tempo reale basata su API (Frankfurter).
- **Categorie spese**:
  - Classificazione delle spese per categoria
  - Visualizzazione della distribuzione tramite grafico a torta nella YearsPage
- **Resoconti**:
  - DaysPage → Riepilogo giornaliero
  - MonthsPage → Riepilogo mensile
  - YearsPage → Riepilogo annuale con grafico a barre e grafico a torta per categoria
- **Pagine principali**:
  - AuthPage → Login e registrazione
  - NavigationShell → Shell post-login con floating bottom navigation bar (Home, Report, Profile, Settings)
  - HomePage → Overview delle spese recenti
  - YearsPage → Riepilogo annuale con grafici
  - ProfilePage → Informazioni utente
  - SettingsPage → Impostazioni app (Tema, Notifiche, Lingua, Valuta)
- **Notifiche locali**:
  - Giornaliera
  - Superamento limite spesa
- **Dark Mode** e **Adaptive Layout** con supporto a Cupertino/Material
- **Responsive Layout** con `flutter_screenutil`

---

## 🌟 Feature Spotlight: Cloud Sync & Smart Multi-Currency
L'architettura unisce la potenza di Cloud Firestore per la sincronizzazione real-time tra dispositivi con una logica custom per la coerenza finanziaria:

1. **Cloud-First & Multi-Device**: Ogni spesa viene salvata direttamente su Firestore. Questo garantisce che i dati siano 
accessibili e sincronizzati istantaneamente su qualsiasi dispositivo su cui l'utente effettui il login.
2. **Snapshot dei Tassi Storici**: Al momento della creazione di una spesa, vengono scaricati e "congelati" i tassi di cambio attuali. 
Una spesa di 100$ fatta 6 mesi fa manterrà il suo controvalore storico in €, preservando la veridicità dei report finanziari.
3. **Hybrid Offline Resilience**:
 - *Dati Spesa*: Grazie alla persistenza locale di Firestore, l'utente può aggiungere spese anche senza internet; il database si sincronizzerà automaticamente al ritorno della connessione.
 - *Tassi di Cambio (Soft Fail)*: Se l'API dei cambi non è raggiungibile, il sistema tenta il recupero dalla cache locale. Se vuota, salva la spesa con un flag di warning e un tasso fallback, senza bloccare l'utente.
4. **Self-Healing (Smart Update)**: Il sistema implementa una logica di auto-riparazione. Quando la connessione torna disponibile 
e l'utente interagisce con una spesa "incompleta", l'app scarica silenziosamente i tassi storici mancanti, aggiorna il record su Firestore e rimuove il warning.

---

## ⚡ Screenshot
| Auth Page | Home Page | Years Page |
|:---:|:---:|:---:|
| <img src="assets/screenshots/auth_page.png" width="230"/> | <img src="assets/screenshots/home_page.png" width="230"/> | <img src="assets/screenshots/years_page.png" width="230"/> |

---

## 🗂️ Struttura del progetto

Il progetto segue un'architettura **feature-first**: il codice è organizzato per funzionalità
e non per tipo di file. Ogni feature contiene i propri layer (UI, state, logica, dati) e
dichiara i propri provider Riverpod.

```
lib/
├── main.dart        → Entry point: ambiente, inizializzazione Firebase, ProviderScope
├── app.dart         → Configurazione app: tema, localizzazione, routing, lifecycle
├── l10n/            → File .arb e localizzazioni generate (6 lingue)
├── core/            → Codice condiviso, indipendente da qualsiasi feature
│   ├── config/      → Colori, tema, locale supportate, opzioni Firebase
│   ├── di/          → Provider di infrastruttura (SharedPreferences, HTTP client, FirebaseAuth)
│   ├── utils/       → Sistema di dialoghi adattivi, snackbar, animazioni, clipboard
│   └── widgets/     → Widget condivisi tra più feature
└── features/        → Una cartella per ogni funzionalità
```

### Anatomia di una feature
Ogni feature contiene solo le cartelle di cui ha bisogno:

```
features/<feature>/
├── di/              → Provider Riverpod della feature
├── models/          → Domain model e data class
├── repositories/    → Accesso ai dati (Firestore)
├── services/        → Logica di business, orchestrata dai notifier
├── notifiers/       → Stato dell'interfaccia (Riverpod Notifier)
├── pages/           → Schermate
├── widgets/         → Componenti UI della feature
└── utils/           → Utility specifiche della feature
```

### Le feature

| Feature | Responsabilità | Dipende da |
|---|---|---|
| `auth` | Login, registrazione, recupero password, verifica email | — |
| `currency` | Valuta dell'app, modello `ExpenseCurrency`, tassi di cambio (Frankfurter) e cache | — |
| `notification` | Notifiche locali: promemoria giornaliero e avviso di superamento limite | — |
| `theme` | Tema chiaro/scuro e relativa persistenza | — |
| `language` | Lingua dell'app e relativa persistenza | — |
| `profile` | Dati utente, avatar, modifica nome/email/password, eliminazione account | `auth` |
| `expenses` | Dominio delle spese: modelli, repository Firestore, service, calcolatore, form di creazione/modifica, tile | `auth`, `currency`, `notification` |
| `home` | Home con lista spese, ricerca e ordinamento | `expenses`, `currency`, `notification` |
| `reports` | Resoconti annuali, mensili e giornalieri con grafici | `expenses`, `currency` |
| `settings` | Schermata impostazioni (UI che compone le altre feature) | `auth`, `currency`, `expenses`, `language`, `notification`, `theme` |
| `navigation` | Composizione dell'app: `AuthWrapper`, `NavigationShell`, router, bottom bar | tutte le schermate |

### Regole di dipendenza
- `core/` non importa mai nulla da `features/`.
- Le dipendenze tra feature vanno in una sola direzione (nessun ciclo): le feature di dominio
  (`auth`, `currency`, `notification`, ...) non conoscono quelle che le usano.
- Solo `navigation` ha il ruolo di collegare le schermate di tutte le altre feature.
- I provider sono definiti nella cartella `di/` della feature a cui appartengono;
  `sharedPreferencesProvider` viene sovrascritto una sola volta in `main.dart`.

---

## 🧱 Stack Tecnologico
- **Framework:** Flutter & Dart  
- **Architecture:** Feature-first, con layer interni a ogni feature (UI ↔ Riverpod Notifier ↔ Service ↔ Repository)
- **State Management & DI:** Riverpod
- **Database:** Firebase Firestore  
- **Autenticazione:** Firebase Auth  
- **UI/UX Pattern:** Adaptive Design (Material per Android, Cupertino per iOS)
- **Responsive Layout:** `flutter_screenutil`  
- **Networking:** `http` (API Frankfurter per tassi di cambio)
- **Notifications:** `flutter_local_notifications`  
- **Charts:** `fl_chart`  
- **Internationalization:** `flutter_localizations`, `intl`
- **Utilities:** `uuid` (ID univoci), `shared_preferences` (Cache locale)

---

## 🧪 Testing

Il progetto include una test suite  di **82 unit test** con **~99.1% di coverage** sui componenti core.

### 📊 Coverage Breakdown

| Componente | Test | Coverage | Descrizione |
|------------|------|----------|-------------|
| **ExpenseModel** | 13 | 100% | Serializzazione, conversione multi-valuta, copyWith, edge cases |
| **ExpenseCalculator** | 28 | 100% | Calcoli temporali, aggregazioni per grafici, ordinamento |
| **ExpenseService** | 27 | 100% | CRUD operations, soft-fail strategy, smart-update logic, budget checks |
| **CurrencyService** | 14 | 94.1% | Persistenza, HTTP mocking, network-cache strategy, multi-valuta |


### 🛠️ Tecnologie di Testing
- **flutter_test**: Framework di testing Flutter
- **mockito**: Mock di dipendenze (Firebase, HTTP, SharedPreferences)
- **build_runner**: Generazione automatica dei mock

---

## 🚀 Setup e installazione

Il repository **non include la configurazione Firebase**: per eseguire l'app devi
collegarla a un tuo progetto Firebase. Finché non lo fai, il progetto non compila.

### Prerequisiti
- Flutter SDK
- Un account Google
- [Firebase CLI](https://firebase.google.com/docs/cli)

### 1. Clona il repository
```bash
git clone https://github.com/vittorspa-hash/expense_tracker.git
cd expense_tracker
flutter pub get
```

### 2. Crea il progetto Firebase
Nella [console Firebase](https://console.firebase.google.com/):
1. Crea un nuovo progetto (il piano gratuito Spark è sufficiente).
2. In **Authentication** abilita il provider **Email/Password**.
3. In **Firestore Database** crea il database predefinito in modalità produzione.
4. Nella scheda **Regole** incolla il contenuto di [`firestore.rules`](firestore.rules) e pubblica.
5. Nella scheda **Indici** crea un indice composito:

   | Raccolta | Campo | Ordine |
   |---|---|---|
   | `expenses` | `userId` | Crescente |
   | `expenses` | `createdOn` | Decrescente |

   Ambito della query: **Raccolta**. Attendi che lo stato diventi *Abilitato*.

### 3. Collega l'app al tuo progetto
```bash
firebase login
dart pub global activate flutterfire_cli
flutterfire configure --platforms=android,ios --out=lib/core/config/firebase_options.dart
```
Seleziona il progetto appena creato. Il comando genera:
- `lib/core/config/firebase_options.dart`
- `android/app/google-services.json`
- `ios/Runner/GoogleService-Info.plist`
- `firebase.json`

Questi file sono esclusi da Git e non vanno committati.

### 4. Avvia l'app
```bash
flutter run
```

---

## 📝 Note importanti
- Ogni installazione usa il proprio backend: utenti, dati e quote restano nel tuo progetto Firebase.
- Per eseguire l'app su un iPhone fisico potresti dover cambiare il Bundle Identifier
  e selezionare il tuo team di firma in Xcode, prima di `flutterfire configure`.

---

## 📄 Licenza
MIT License © Vittorio Spagnuolo