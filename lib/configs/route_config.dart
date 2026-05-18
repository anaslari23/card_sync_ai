import 'package:card_sync_ai/screens/home_screen.dart';
import 'package:card_sync_ai/screens/loading_screen.dart';
import 'package:card_sync_ai/screens/camera_scan_screen.dart';
import 'package:card_sync_ai/services/auth_service.dart';
import 'package:card_sync_ai/utils/qr_scanner.dart';

import '../exports.dart';

class RouteConfig {
  //
  static const String routeName = HomeScreen.routeName;
  //
  static List<RouteItem> get _routes {
    return [
      RouteItem(
        screen: const SigninScreen(),
        routeName: SigninScreen.routeName,
        isProtected: false,
      ),
      RouteItem(
        screen: const HomeScreen(),
        routeName: HomeScreen.routeName,
      ),
      RouteItem(
        screen: const AddCardFormScreen(),
        routeName: AddCardFormScreen.routeName,
      ),
      RouteItem(
        screen: const QRScannerScreen(),
        routeName: QRScannerScreen.routeName,
      ),
      RouteItem(
        screen: const CameraScanScreen(),
        routeName: CameraScanScreen.routeName,
      ),
      RouteItem(
        screen: const CardReviewScreen(),
        routeName: CardReviewScreen.routeName,
      ),
    ];
  }

  //
  static List<GetPage> get getPages {
    return _routes.map(
      (routeItem) {
        return GetPage(
          name: routeItem.routeName,
          page: () {
            return RouteWrapper(
              routeItem: routeItem,
              child: routeItem.screen,
            );
          },
          middlewares: [],
          transition: Transition.fadeIn,
          transitionDuration: const Duration(milliseconds: 300),
        );
      },
    ).toList();
  }

  //
}

class RouteItem {
  final Widget screen;
  final String routeName;
  final bool isProtected;

  RouteItem({
    required this.screen,
    required this.routeName,
    this.isProtected = true,
  });
}

class RouteWrapper extends StatefulWidget {
  final Widget child;
  final RouteItem routeItem;
  const RouteWrapper({
    super.key,
    required this.child,
    required this.routeItem,
  });

  @override
  State<RouteWrapper> createState() => _RouteWrapperState();
}

class _RouteWrapperState extends State<RouteWrapper> {
  @override
  Widget build(BuildContext context) {
    return GetX<AuthService>(
      builder: (authController) {
        if (!authController.isAuthInit.value) {
          return const Center(
            child: LoadingScreen(),
          );
        }
        if (authController.isAuthenticated.value == false &&
            widget.routeItem.isProtected) {
          return const SigninScreen();
        }
        return widget.child;
      },
    );
  }
}
