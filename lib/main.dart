import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'blocs/assignments/assignment_bloc.dart';
import 'blocs/assignments/assignment_event.dart';
import 'blocs/assignments/assignment_state.dart';
import 'blocs/auth/auth_bloc.dart';
import 'blocs/auth/auth_event.dart';
import 'blocs/auth/auth_state.dart';
import 'blocs/driver_profile/driver_profile_bloc.dart';
import 'blocs/driver_profile/driver_profile_event.dart';
import 'blocs/driver_profile/driver_profile_state.dart';
import 'blocs/notification/notification_bloc.dart';
import 'blocs/notification/notification_event.dart';
import 'blocs/notification/notification_state.dart';
import 'blocs/order_details/order_detail_bloc.dart';
import 'blocs/order_details/order_detail_event.dart';
import 'core/constants/app_constants.dart';
import 'core/services/order_alert_service.dart';
import 'core/theme/app_theme.dart';
import 'core/utils/app_ui.dart';
import 'core/utils/page_transitions.dart';
import 'presentation/screens/auth/login_screen.dart';
import 'presentation/screens/splash/splash_screen.dart';

final GlobalKey<NavigatorState> appNavigatorKey = GlobalKey<NavigatorState>();

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
    ),
  );

  runApp(const FreshiesDeliveryApp());
}

class FreshiesDeliveryApp extends StatefulWidget {
  const FreshiesDeliveryApp({super.key});

  @override
  State<FreshiesDeliveryApp> createState() => _FreshiesDeliveryAppState();
}

class _FreshiesDeliveryAppState extends State<FreshiesDeliveryApp>
    with WidgetsBindingObserver {
  final _authBloc = AuthBloc()..add(CheckAuthStatusEvent());
  final _driverProfileBloc = DriverProfileBloc();
  final _assignmentBloc = AssignmentBloc();
  final _orderDetailBloc = OrderDetailBloc();
  final _notificationBloc = NotificationBloc();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    OrderAlertService.instance.initPushNotifications();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _authBloc.close();
    _driverProfileBloc.close();
    _assignmentBloc.close();
    _orderDetailBloc.close();
    _notificationBloc.close();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        _authBloc.state is AuthenticatedState) {
      _assignmentBloc.add(const LoadMyAssignmentsEvent(silent: true));
      _notificationBloc.add(LoadNotificationsEvent());
    }
  }

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider<AuthBloc>.value(value: _authBloc),
        BlocProvider<DriverProfileBloc>.value(value: _driverProfileBloc),
        BlocProvider<AssignmentBloc>.value(value: _assignmentBloc),
        BlocProvider<OrderDetailBloc>.value(value: _orderDetailBloc),
        BlocProvider<NotificationBloc>.value(value: _notificationBloc),
      ],
      child: MultiBlocListener(
        listeners: [
          BlocListener<AuthBloc, AuthState>(
            listenWhen: (prev, curr) =>
                (prev is AuthenticatedState) != (curr is AuthenticatedState),
            listener: (context, state) {
              if (state is AuthenticatedState) {
                context.read<DriverProfileBloc>().add(
                      LoadDriverProfileEvent(state.user.effectiveDriverId),
                    );
                context
                    .read<AssignmentBloc>()
                    .add(const LoadMyAssignmentsEvent());
                context.read<NotificationBloc>().add(StartNotificationsEvent());
              } else if (state is UnauthenticatedState) {
                OrderAlertService.instance.reset();
                context
                    .read<DriverProfileBloc>()
                    .add(ResetDriverProfileEvent());
                context.read<AssignmentBloc>().add(ResetAssignmentsEvent());
                context.read<OrderDetailBloc>().add(ClearOrderDetailsEvent());
                context.read<NotificationBloc>().add(ResetNotificationsEvent());

                final nav = appNavigatorKey.currentState;
                if (nav != null && !appRouteObserver.isCurrentRoute('/login')) {
                  nav.pushAndRemoveUntil(
                    FadeScalePageRoute(
                      page: const LoginScreen(),
                      routeName: '/login',
                    ),
                    (route) => false,
                  );
                }
              }
            },
          ),
          BlocListener<AuthBloc, AuthState>(
            listenWhen: (_, curr) => curr is SessionExpiredState,
            listener: (_, state) {
              final nav = appNavigatorKey.currentState;
              if (nav == null) return;
              if (!appRouteObserver.isCurrentRoute('/login')) {
                nav.pushAndRemoveUntil(
                  FadeScalePageRoute(
                    page: const LoginScreen(),
                    routeName: '/login',
                  ),
                  (route) => false,
                );
              }
              final ctx = appNavigatorKey.currentContext;
              if (ctx != null && state is SessionExpiredState) {
                AppSnackBar.warning(ctx, state.message);
              }
            },
          ),
          // Alert driver immediately when a new order assignment arrives
          BlocListener<AssignmentBloc, AssignmentState>(
            listenWhen: (prev, curr) =>
                curr.hasLoaded && prev.assignments != curr.assignments,
            listener: (context, state) {
              OrderAlertService.instance
                  .onAssignmentsUpdated(state.assignments);
            },
          ),
          // Alert driver immediately when a new notification arrives & sync assignments
          BlocListener<NotificationBloc, NotificationState>(
            listenWhen: (prev, curr) =>
                curr.hasLoaded && prev.notifications != curr.notifications,
            listener: (context, notifState) {
              OrderAlertService.instance.onNotificationsUpdated(
                notifState.notifications,
                currentAssignments:
                    context.read<AssignmentBloc>().state.assignments,
                onNewAssignmentDetected: () {
                  context
                      .read<AssignmentBloc>()
                      .add(const LoadMyAssignmentsEvent(silent: true));
                },
              );
            },
          ),
          BlocListener<AssignmentBloc, AssignmentState>(
            listenWhen: (prev, curr) =>
                (curr.actionSuccessMessage != null &&
                    curr.actionSuccessMessage != prev.actionSuccessMessage) ||
                (curr.errorMessage != null &&
                    curr.errorMessage != prev.errorMessage),
            listener: (context, state) {
              final ctx = appNavigatorKey.currentContext;
              if (ctx == null) return;
              if (state.actionSuccessMessage != null) {
                AppSnackBar.success(ctx, state.actionSuccessMessage!);
                final authState = context.read<AuthBloc>().state;
                if (authState is AuthenticatedState) {
                  context.read<DriverProfileBloc>().add(
                        LoadDriverProfileEvent(
                            authState.user.effectiveDriverId),
                      );
                }
              } else if (state.errorMessage != null) {
                AppSnackBar.error(ctx, state.errorMessage!);
              }
            },
          ),
          BlocListener<DriverProfileBloc, DriverProfileState>(
            listenWhen: (prev, curr) =>
                (curr.successMessage != null &&
                    curr.successMessage != prev.successMessage &&
                    !curr.isSaving) ||
                (curr.errorMessage != null &&
                    curr.errorMessage != prev.errorMessage),
            listener: (_, state) {
              final ctx = appNavigatorKey.currentContext;
              if (ctx == null) return;
              if (state.successMessage != null) {
                AppSnackBar.success(ctx, state.successMessage!);
              } else if (state.errorMessage != null) {
                AppSnackBar.error(ctx, state.errorMessage!);
              }
            },
          ),
        ],
        child: MaterialApp(
          navigatorKey: appNavigatorKey,
          navigatorObservers: [appRouteObserver],
          title: '${AppConstants.appName} ${AppConstants.appSubName}',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.lightTheme,
          home: const SplashScreen(),
        ),
      ),
    );
  }
}
