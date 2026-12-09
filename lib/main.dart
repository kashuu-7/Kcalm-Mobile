import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'auth/auth_service.dart';
import 'auth/profile_sync.dart';
import 'core/api_client.dart';
import 'core/token_store.dart';
import 'services/meal_plan_service.dart';
import 'data/sample_data.dart';
import 'screens/auth/forgot_password_screen.dart';
import 'screens/auth/login_screen.dart';
import 'screens/cook/recipe_done_screen.dart';
import 'screens/cook/recipe_player_screen.dart';
import 'screens/cook/recipe_steps_screen.dart';
import 'screens/not_found_screen.dart';
import 'screens/onboarding/basics_screen.dart';
import 'screens/onboarding/lifestyle_screen.dart';
import 'screens/onboarding/preferences_screen.dart';
import 'screens/onboarding/sign_up_screen.dart';
import 'screens/onboarding/targets_screen.dart';
import 'screens/onboarding/welcome_screen.dart';
import 'screens/plan/meal_detail_screen.dart';
import 'screens/profile/notifications_screen.dart';
import 'screens/profile/profile_screen.dart';
import 'screens/shell.dart';
import 'state/app_state.dart';
import 'state/kitchen_state.dart';
import 'state/progress_state.dart';
import 'theme/app_theme.dart';

final navigatorKey = GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark));

  final tokens = TokenStore();
  final api = ApiClient(tokens);
  final auth = AuthService(api, tokens);
  final profileSync = ProfileSync(api);
  final state = AppState(mealPlanService: MealPlanService(api));
  final kitchen = KitchenState(api);
  final progress = ProgressState(api);
  // Account badle ya logout: kitchen, progress aur notifications ka purana data saaf
  auth.addListener(() {
    kitchen.setAccount(auth.user?.id);
    progress.setAccount(auth.user?.id);
  });
  await state.load();
  final session = await auth.restore();
  kitchen.setAccount(auth.user?.id);
  progress.setAccount(auth.user?.id);

  // Session khatam ho jaye (refresh token reject) to login screen par bhej do
  api.onSessionExpired = () {
    auth.handleSessionLost();
    navigatorKey.currentState
        ?.pushNamedAndRemoveUntil(Routes.login, (_) => false);
  };

  final start = await _startRoute(auth, profileSync, state, session);
  if (session != SessionState.signedOut) {
    state.loadMealPlanForDate(DateTime.now());
  }
  runApp(MultiProvider(
    providers: [
      ChangeNotifierProvider.value(value: state),
      ChangeNotifierProvider.value(value: auth),
      ChangeNotifierProvider.value(value: kitchen),
      ChangeNotifierProvider.value(value: progress),
      Provider.value(value: api),
      Provider.value(value: profileSync),
    ],
    child: KcalmApp(initialRoute: start),
  ));
}

/// App khulte hi kahan jana hai: login nahi to welcome, warna app (ya onboarding).
Future<String> _startRoute(AuthService auth, ProfileSync profileSync,
    AppState state, SessionState session) async {
  if (session == SessionState.signedOut) return Routes.welcome;
  if (state.onboarded) {
    profileSync.refreshTargets(state); // peeche chalta rahe, app ko rokna nahi
    return Routes.app;
  }
  try {
    if (await auth.loadProfileInto(state)) {
      await profileSync.refreshTargets(state);
      return Routes.app;
    }
    return Routes.basics;
  } on ApiException {
    return Routes.welcome;
  }
}

class Routes {
  static const welcome = '/welcome';
  static const login = '/login';
  static const forgotPassword = '/forgot-password';
  static const signUp = '/sign-up';
  static const basics = '/basics';
  static const lifestyle = '/lifestyle';
  static const preferences = '/preferences';
  static const targets = '/targets';
  static const app = '/app';
  static const meal = '/meal';
  static const cook = '/cook';
  static const steps = '/steps';
  static const done = '/done';
  static const profile = '/profile';
  static const notifications = '/notifications';
}

class KcalmApp extends StatelessWidget {
  const KcalmApp({super.key, required this.initialRoute});

  final String initialRoute;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Kcalm',
      navigatorKey: navigatorKey,
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      onGenerateInitialRoutes: (_) =>
          [_route(RouteSettings(name: initialRoute))!],
      onGenerateRoute: _route,
      onUnknownRoute: (s) => MaterialPageRoute(
          builder: (_) => const NotFoundScreen(), settings: s),
    );
  }

  static Route<dynamic>? _route(RouteSettings s) {
    String mealArg() {
      final a = s.arguments;
      return (a is String && meals.containsKey(a)) ? a : 'chicken';
    }

    Widget? page;
    switch (s.name) {
      case Routes.welcome:
      case '/':
        page = const WelcomeScreen();
        break;
      case Routes.signUp:
        page = const SignUpScreen();
        break;
      case Routes.login:
        page = const LoginScreen();
        break;
      case Routes.forgotPassword:
        page = const ForgotPasswordScreen();
        break;
      case Routes.basics:
        page = const BasicsScreen();
        break;
      case Routes.lifestyle:
        page = const LifestyleScreen();
        break;
      case Routes.preferences:
        page = const PreferencesScreen();
        break;
      case Routes.targets:
        page = const TargetsScreen();
        break;
      case Routes.app:
        page =
            MainShell(initialTab: s.arguments is int ? s.arguments as int : 0);
        break;
      case Routes.meal:
        page = MealDetailScreen(mealId: mealArg());
        break;
      case Routes.cook:
        page = RecipePlayerScreen(mealId: mealArg());
        break;
      case Routes.steps:
        page = RecipeStepsScreen(mealId: mealArg());
        break;
      case Routes.done:
        page = RecipeDoneScreen(mealId: mealArg());
        break;
      case Routes.profile:
        page = const ProfileScreen();
        break;
      case Routes.notifications:
        page = const NotificationsScreen();
        break;
    }
    if (page == null) return null;
    final p = page;
    return PageRouteBuilder(
      settings: s,
      transitionDuration: const Duration(milliseconds: 380),
      reverseTransitionDuration: const Duration(milliseconds: 280),
      pageBuilder: (_, __, ___) => p,
      transitionsBuilder: (_, anim, __, child) {
        final curved =
            CurvedAnimation(parent: anim, curve: Curves.easeOutCubic);
        return FadeTransition(
          opacity: curved,
          child: SlideTransition(
              position: Tween(begin: const Offset(0, 0.04), end: Offset.zero)
                  .animate(curved),
              child: child),
         );
      },
    );
  }
}
