import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';
import 'package:sqflite/sqflite.dart';

import 'app/app_router.dart';
import 'core/constants/app_constants.dart';
import 'core/localization/app_localizations.dart';
import 'core/localization/language_controller.dart';
import 'core/localization/language_selector.dart';
import 'core/offline/offline_registration_sync_service.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/appearance_provider.dart';
import 'features/auth/data/datasources/auth_local_sqflite_datasource.dart';
import 'features/auth/data/datasources/auth_remote_datasource.dart';
import 'features/auth/data/repositories/auth_repository_impl.dart';
import 'features/auth/data/repositories/demo_auth_repository.dart';
import 'features/auth/data/repositories/local_registration_fallback_repository.dart';
import 'features/auth/domain/failures/auth_failures.dart';
import 'features/auth/domain/entities/auth_user_entity.dart';
import 'features/auth/domain/repositories/auth_repository.dart';
import 'features/auth/domain/repositories/preferred_language_repository.dart';
import 'features/auth/domain/usecases/get_current_user_usecase.dart';
import 'features/auth/domain/usecases/complete_credential_setup_usecase.dart';
import 'features/auth/domain/usecases/login_usecase.dart';
import 'features/auth/domain/usecases/logout_usecase.dart';
import 'features/auth/domain/usecases/recover_password_usecase.dart';
import 'features/auth/domain/usecases/register_user_usecase.dart';
import 'features/auth/domain/usecases/sync_queued_registrations_usecase.dart';
import 'features/auth/presentation/providers/auth_provider.dart' as app_auth;
import 'features/demo/data/in_memory_demo_repository.dart';
import 'features/demo/data/demo_persistence.dart';
import 'features/demo/presentation/providers/demo_provider.dart';
import 'features/admin/data/datasources/admin_remote_datasource.dart';
import 'features/admin/data/repositories/admin_repository_impl.dart';
import 'features/admin/data/repositories/demo_admin_repository.dart';
import 'features/admin/domain/admin_repository.dart';
import 'features/admin/presentation/providers/admin_provider.dart';
import 'features/learning/data/repositories/learning_repository_impl.dart';
import 'features/learning/data/datasources/learning_local_cache_datasource.dart';
import 'features/learning/domain/learning_repository.dart';
import 'features/learning/presentation/providers/learning_provider.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final webOptions = kIsWeb ? _webFirebaseOptions() : null;
  const demoModeSetting = String.fromEnvironment('SAAMEP_DEMO_MODE');
  final demoMode = AppConstants.shouldEnableLocalDemoMode(
    debugBuild: kDebugMode,
    web: kIsWeb,
    firebaseConfigured: webOptions != null,
    demoModeSetting: demoModeSetting,
  );
  const demoFallbackEnabled =
      bool.fromEnvironment('SAAMEP_DEMO_ON_BACKEND_FAILURE');
  final shouldCheckBackend = !demoMode &&
      demoModeSetting != 'false' &&
      demoFallbackEnabled &&
      kIsWeb &&
      kDebugMode;
  var backendReady = true;
  if (shouldCheckBackend) {
    try {
      backendReady = await _isBackendReady();
    } catch (error, stackTrace) {
      debugPrint('Backend readiness check failed: $error');
      debugPrintStack(stackTrace: stackTrace);
      backendReady = false;
    }
  }
  final startInDemoMode = demoMode || !backendReady;
  if (!backendReady) {
    debugPrint('Backend is unavailable; starting in local Demo Mode.');
  }
  var firebaseReady = false;
  if (!startInDemoMode && (!kIsWeb || webOptions != null)) {
    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp(options: webOptions);
      }
      firebaseReady = true;
    } on FirebaseException catch (error) {
      debugPrint(
        'Firebase initialization failed: ${error.message ?? error.code}',
      );
    } on PlatformException catch (error) {
      debugPrint('Firebase initialization failed: ${error.message}');
    } catch (error, stackTrace) {
      debugPrint('Firebase initialization failed: $error');
      debugPrintStack(stackTrace: stackTrace);
    }
  }
  if (startInDemoMode) {
    try {
      await initializeDemoPersistence();
    } catch (error, stackTrace) {
      debugPrint('Could not initialize local demo storage: $error');
      debugPrintStack(stackTrace: stackTrace);
    }
  }
  final learningCache = LearningLocalSqliteCacheDataSource();
  final appearanceProvider = AppearanceProvider(
    read: learningCache.read,
    write: learningCache.write,
  );
  try {
    await appearanceProvider.load();
  } catch (error, stackTrace) {
    debugPrint('Could not load saved appearance preferences: $error');
    debugPrintStack(stackTrace: stackTrace);
  }
  final languageController = LanguageController(
    store: SharedPreferencesLanguageStore(),
  );
  try {
    await languageController.load();
  } catch (error, stackTrace) {
    debugPrint('Could not load saved language preference: $error');
    debugPrintStack(stackTrace: stackTrace);
  }

  final AuthRepository repository;
  final InMemoryDemoRepository? demoRepository;
  final AdminRepository? adminRepository;
  final LearningRepository? learningRepository;
  if (startInDemoMode) {
    InMemoryDemoRepository restoredRepository;
    try {
      restoredRepository = InMemoryDemoRepository.restore();
    } catch (error, stackTrace) {
      debugPrint('Could not restore local demo data: $error');
      debugPrintStack(stackTrace: stackTrace);
      restoredRepository = InMemoryDemoRepository();
    }
    demoRepository = restoredRepository;
    try {
      await demoRepository.migrateLegacyMaterialFiles();
    } catch (error, stackTrace) {
      debugPrint('Could not migrate local demo files: $error');
      debugPrintStack(stackTrace: stackTrace);
    }
    repository = DemoAuthRepository(demoRepository: demoRepository);
    adminRepository = DemoAdminRepository(demoRepository);
    learningRepository = null;
  } else if (firebaseReady) {
    demoRepository = null;
    final client = http.Client();
    final remote = AdminRemoteDataSource(
      firebaseAuth: FirebaseAuth.instance,
      httpClient: client,
      apiBaseUrl: AppConstants.apiBaseUrl,
      languageCode: () => languageController.languageCode,
    );
    adminRepository = AdminRepositoryImpl(
      remote: remote,
    );
    learningRepository = LearningRepositoryImpl(
      remote: remote,
      cache: learningCache,
    );
    repository = AuthRepositoryImpl(
      remote: FirebaseAuthRemoteDataSource(
        firebaseAuth: FirebaseAuth.instance,
        httpClient: client,
        apiBaseUrl: AppConstants.apiBaseUrl,
        languageCode: () => languageController.languageCode,
      ),
      local: AuthLocalSqfliteDataSource(),
    );
  } else {
    debugPrint(
      'Firebase is unavailable; starting SAAMEP with local registration '
      'fallback. Authenticated backend features require Firebase configuration.',
    );
    demoRepository = null;
    adminRepository = null;
    learningRepository = null;
    repository = LocalRegistrationFallbackRepository(
      local: AuthLocalSqfliteDataSource(),
    );
  }
  runApp(SAAMEPApp(
    repository: repository,
    demoRepository: demoRepository,
    adminRepository: adminRepository,
    learningRepository: learningRepository,
    demoMode: startInDemoMode,
    appearanceProvider: appearanceProvider,
    languageController: languageController,
  ));
}

Future<bool> _isBackendReady() async {
  final baseUrl = AppConstants.apiBaseUrl.replaceFirst(RegExp(r'/+$'), '');
  try {
    final response = await http
        .get(Uri.parse('$baseUrl/health'))
        .timeout(const Duration(seconds: 3));
    return response.statusCode == 200;
  } on http.ClientException catch (error) {
    debugPrint('Backend health check failed: ${error.message}');
  } on TimeoutException {
    debugPrint('Backend health check timed out.');
  } on FormatException catch (error) {
    debugPrint('Backend health URL is invalid: ${error.message}');
  }
  return false;
}

FirebaseOptions? _webFirebaseOptions() {
  const apiKey = String.fromEnvironment('SAAMEP_FIREBASE_API_KEY');
  const appId = String.fromEnvironment('SAAMEP_FIREBASE_APP_ID');
  const messagingSenderId =
      String.fromEnvironment('SAAMEP_FIREBASE_MESSAGING_SENDER_ID');
  const projectId = String.fromEnvironment('SAAMEP_FIREBASE_PROJECT_ID');
  const authDomain = String.fromEnvironment('SAAMEP_FIREBASE_AUTH_DOMAIN');
  const storageBucket =
      String.fromEnvironment('SAAMEP_FIREBASE_STORAGE_BUCKET');
  if (apiKey.isEmpty ||
      appId.isEmpty ||
      messagingSenderId.isEmpty ||
      projectId.isEmpty) {
    return null;
  }
  return FirebaseOptions(
    apiKey: apiKey,
    appId: appId,
    messagingSenderId: messagingSenderId,
    projectId: projectId,
    authDomain: authDomain.isEmpty ? null : authDomain,
    storageBucket: storageBucket.isEmpty ? null : storageBucket,
  );
}

class SAAMEPApp extends StatefulWidget {
  const SAAMEPApp({
    super.key,
    required this.repository,
    this.adminRepository,
    this.learningRepository,
    this.demoRepository,
    this.demoMode = false,
    required this.appearanceProvider,
    required this.languageController,
  });

  final AuthRepository repository;
  final AdminRepository? adminRepository;
  final LearningRepository? learningRepository;
  final InMemoryDemoRepository? demoRepository;
  final bool demoMode;
  final AppearanceProvider appearanceProvider;
  final LanguageController languageController;

  @override
  State<SAAMEPApp> createState() => _SAAMEPAppState();
}

class _SAAMEPAppState extends State<SAAMEPApp> {
  late final app_auth.AuthProvider _authProvider;
  late final DemoProvider? _demoProvider;
  late final AdminProvider? _adminProvider;
  late final LearningProvider? _learningProvider;
  late final OfflineRegistrationSyncService _syncService;
  final _portalRouteObserver = _PublicPortalRouteObserver();
  String? _lastLanguageUserId;

  @override
  void initState() {
    super.initState();
    _authProvider = app_auth.AuthProvider(
      loginUseCase: LoginUseCase(widget.repository),
      registerUserUseCase: RegisterUserUseCase(widget.repository),
      recoverPasswordUseCase: RecoverPasswordUseCase(widget.repository),
      logoutUseCase: LogoutUseCase(widget.repository),
      getCurrentUserUseCase: GetCurrentUserUseCase(widget.repository),
      completeCredentialSetupUseCase:
          CompleteCredentialSetupUseCase(widget.repository),
      authRepository: widget.repository,
      isDemoMode: widget.demoMode,
      onLogoutCleanup: (_) async {
        _adminProvider?.clearSession();
        await _learningProvider?.clearSession();
      },
    );
    widget.languageController.setUserPreferencePersister((languageCode) async {
      if (_authProvider.user == null) return;
      final repository = widget.repository;
      if (repository is PreferredLanguageRepository) {
        await (repository as PreferredLanguageRepository)
            .updatePreferredLanguage(languageCode);
      }
    });
    _authProvider.addListener(_syncAuthenticatedLanguage);
    _demoProvider = widget.demoRepository == null
        ? null
        : DemoProvider(repository: widget.demoRepository!);
    _adminProvider = widget.adminRepository == null
        ? null
        : AdminProvider(
            repository: widget.adminRepository!,
            sharedStore: widget.demoRepository,
          );
    _learningProvider = widget.learningRepository == null
        ? null
        : LearningProvider(repository: widget.learningRepository!);
    widget.languageController.addListener(_refreshLocalizedData);
    _syncService = OfflineRegistrationSyncService(
      connectivity: Connectivity(),
      syncQueuedRegistrationsUseCase:
          SyncQueuedRegistrationsUseCase(widget.repository),
      onSynchronized: _authProvider.onQueuedRegistrationsSynced,
      syncLearningWrites: _learningProvider?.syncPendingWrites,
      onError: (error, stackTrace) {
        debugPrint('Offline registration sync failed: $error');
      },
    );
    unawaited(_startSyncService());
  }

  Future<void> _startSyncService() async {
    try {
      await _syncService.start();
    } on PlatformException catch (error) {
      debugPrint('Could not start offline sync listener: $error');
    } on DatabaseException catch (error) {
      debugPrint('Could not open offline registration queue: $error');
    } on AuthFailure catch (error) {
      debugPrint('Could not sync offline registrations: $error');
    }
  }

  @override
  void dispose() {
    unawaited(_syncService.dispose());
    _authProvider.removeListener(_syncAuthenticatedLanguage);
    widget.languageController.removeListener(_refreshLocalizedData);
    _authProvider.dispose();
    widget.appearanceProvider.dispose();
    widget.languageController.dispose();
    _portalRouteObserver.isPortalRoute.dispose();
    _demoProvider?.dispose();
    _adminProvider?.dispose();
    _learningProvider?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<app_auth.AuthProvider>.value(
          value: _authProvider,
        ),
        ChangeNotifierProvider<DemoProvider?>.value(
          value: _demoProvider,
        ),
        ChangeNotifierProvider<AdminProvider?>.value(
          value: _adminProvider,
        ),
        ChangeNotifierProvider<LearningProvider?>.value(
          value: _learningProvider,
        ),
      ],
      child: ChangeNotifierProvider<AppearanceProvider>.value(
        value: widget.appearanceProvider,
        child: ChangeNotifierProvider<LanguageController>.value(
          value: widget.languageController,
          child: Consumer2<AppearanceProvider, LanguageController>(
            builder: (context, appearance, language, _) => MaterialApp(
              onGenerateTitle: (context) =>
                  '${context.tr(AppConstants.appName)} | '
                  '${context.tr(AppConstants.schoolName)}',
              debugShowCheckedModeBanner: false,
              locale: Locale(language.languageCode),
              supportedLocales: const [Locale('en'), Locale('am')],
              localizationsDelegates: const [
                AppLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              theme: appearance.highContrast
                  ? AppTheme.highContrastLight()
                  : AppTheme.light(),
              darkTheme: appearance.highContrast
                  ? AppTheme.highContrastDark()
                  : AppTheme.dark(),
              highContrastTheme: AppTheme.highContrastLight(),
              highContrastDarkTheme: AppTheme.highContrastDark(),
              themeMode: appearance.darkMode ? ThemeMode.dark : ThemeMode.light,
              initialRoute: '/portal/overview',
              onGenerateRoute: AppRouter.onGenerateRoute,
              navigatorObservers: [_portalRouteObserver],
              builder: (context, navigator) => ValueListenableBuilder<bool>(
                valueListenable: _portalRouteObserver.isPortalRoute,
                builder: (context, isPortalRoute, _) {
                  final hasAuthenticatedUser =
                      context.watch<app_auth.AuthProvider>().user != null;
                  return Column(
                    children: [
                      if (!isPortalRoute || hasAuthenticatedUser)
                        const GlobalLanguageBar(),
                      Expanded(child: navigator ?? const SizedBox.shrink()),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _syncAuthenticatedLanguage() {
    final user = _authProvider.user;
    if (user == null) {
      _lastLanguageUserId = null;
      return;
    }
    if (_lastLanguageUserId == user.id) return;
    _lastLanguageUserId = user.id;
    if (widget.demoMode) return;
    widget.languageController
        .applyAuthenticatedPreference(user.preferredLanguage)
        .catchError((Object error) {
      debugPrint('Could not persist the account language preference: $error');
    });
  }

  void _refreshLocalizedData() {
    final user = _authProvider.user;
    final adminProvider = _adminProvider;
    final learningProvider = _learningProvider;
    if (widget.demoMode || user == null) return;
    if (user.role == UserRole.admin &&
        adminProvider != null &&
        !adminProvider.isLoading) {
      unawaited(adminProvider.refresh().catchError((Object error) {
        debugPrint(
            'Could not reload admin data for the selected language: $error');
      }));
      return;
    }
    if (user.role != UserRole.admin &&
        learningProvider != null &&
        !learningProvider.isLoading) {
      unawaited(learningProvider.refresh().catchError((Object error) {
        debugPrint(
            'Could not reload learning data for the selected language: $error');
      }));
    }
  }
}

class _PublicPortalRouteObserver extends NavigatorObserver {
  final ValueNotifier<bool> isPortalRoute = ValueNotifier(false);
  final List<Route<dynamic>> _routes = [];

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _routes.remove(route);
    _routes.add(route);
    _update();
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _routes.remove(route);
    if (previousRoute != null && !_routes.contains(previousRoute)) {
      _routes.add(previousRoute);
    }
    _update();
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _routes.remove(route);
    _update();
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    if (oldRoute != null) _routes.remove(oldRoute);
    if (newRoute != null) {
      _routes.remove(newRoute);
      _routes.add(newRoute);
    }
    _update();
  }

  void _update() {
    final routeName = _routes.isEmpty ? null : _routes.last.settings.name;
    final isPortal = (routeName?.startsWith('/portal/') ?? false) ||
        routeName == '/login' ||
        const {
          '/about',
          '/apps',
          '/overview',
          '/contact',
          '/contact-us',
        }.contains(routeName);
    if (isPortalRoute.value != isPortal) isPortalRoute.value = isPortal;
  }
}
