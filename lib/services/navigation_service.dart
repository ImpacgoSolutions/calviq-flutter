import 'package:go_router/go_router.dart';

class NavigationService {
  static final NavigationService _instance = NavigationService._internal();
  factory NavigationService() => _instance;
  NavigationService._internal();

  static GoRouter? _router;

  static void setRouter(GoRouter router) {
    _router = router;
  }

  static void navigateTo(String location, {Object? extra}) {
    _router?.push(location, extra: extra);
  }
}