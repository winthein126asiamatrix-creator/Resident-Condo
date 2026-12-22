import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:test/core/network/api_exception.dart';
import 'package:test/core/services/app_data_invalidation.dart';
import 'package:test/features/auth/data/models/auth_user.dart';
import 'package:test/features/auth/domain/entities/auth_session.dart';
import 'package:test/features/auth/domain/repositories/auth_repository.dart';
import 'package:test/features/auth/domain/usecases/auth_usecases.dart';
import 'package:test/features/auth/presentation/controllers/auth_controller.dart';
import 'package:test/features/parking/data/datasources/parking_local_data_source.dart';
import 'package:test/features/parking/data/repositories/parking_repository_impl.dart';
import 'package:test/features/parking/domain/entities/guest_parking_request.dart';
import 'package:test/features/parking/domain/entities/my_parking.dart';
import 'package:test/features/parking/domain/usecases/parking_usecases.dart';
import 'package:test/features/parking/presentation/controllers/parking_controller.dart';
import 'package:test/features/session/presentation/controllers/session_controller.dart';

import 'support/parking_test_support.dart';

class _FakeAuthRepository implements AuthRepository {
  @override
  Future<AuthSession> signIn(SignInRequest request) =>
      throw UnimplementedError();

  @override
  Future<AuthSession> fetchCurrentUser() => throw UnimplementedError();

  @override
  Future<AuthSession> updateMe() => throw UnimplementedError();

  @override
  Future<AuthUser> updateProfile({
    required AuthUser currentUser,
    required Map<String, Object?> changes,
  }) => throw UnimplementedError();

  @override
  Future<void> changePassword({
    required String oldPassword,
    required String newPassword,
  }) => throw UnimplementedError();

  @override
  Future<void> uploadAvatar({
    required String filePath,
    required String filename,
    String? mimeType,
  }) => throw UnimplementedError();

  @override
  Future<void> signOut() => throw UnimplementedError();

  @override
  Future<AuthSession?> restoreSession() => throw UnimplementedError();

  @override
  Future<void> persistSession(AuthSession session) =>
      throw UnimplementedError();
}

ParkingController buildController(FakeParkingRemoteDataSource remote) {
  return ParkingController(
    ParkingUseCases(
      ParkingRepositoryImpl(
        ParkingLocalDataSource(
          guestParkingReservations: const [],
          slotRequests: const [],
        ),
        remote,
      ),
    ),
  );
}

const emptyGuestRequests = GuestParkingRequestsResponse(
  items: [],
  page: 1,
  limit: 20,
  total: 0,
);

void main() {
  test('onInit makes no remote Parking request', () async {
    final remote = FakeParkingRemoteDataSource();
    final controller = buildController(remote);
    addTearDown(controller.onClose);

    controller.onInit();
    await pumpEventQueue();

    expect(remote.calls, 0);
    expect(remote.listCalls, 0);
  });

  test('session adoption makes no Parking request', () async {
    addTearDown(Get.reset);
    Get.put<SessionController>(SessionController());
    final remote = FakeParkingRemoteDataSource();
    Get.put<ParkingController>(buildController(remote));
    final auth = AuthController(AuthUseCases(_FakeAuthRepository()));

    await auth.adoptIntoSession(
      const AuthSession(
        username: 'resident',
        displayName: 'Resident',
        rememberMe: false,
        user: AuthUser(id: 1, name: 'Resident', phone: '', role: 'owner'),
      ),
    );
    await pumpEventQueue();

    expect(remote.calls, 0);
    expect(remote.listCalls, 0);
  });

  test('ensureLoaded requests each endpoint once', () async {
    final remote = FakeParkingRemoteDataSource();
    final controller = buildController(remote);
    addTearDown(controller.onClose);
    controller.onInit();

    await controller.ensureLoaded();

    expect(remote.calls, 1);
    expect(remote.listCalls, 1);
  });

  test('concurrent ensureLoaded calls share in-flight requests', () async {
    final remote = FakeParkingRemoteDataSource()
      ..pending = Completer<MyParkingResponse>()
      ..listPending = Completer<GuestParkingRequestsResponse>();
    final controller = buildController(remote);
    addTearDown(controller.onClose);

    final first = controller.ensureLoaded();
    final second = controller.ensureLoaded();
    await pumpEventQueue();

    expect(remote.calls, 1);
    expect(remote.listCalls, 1);

    remote.pending!.complete(sampleMyParking());
    remote.listPending!.complete(emptyGuestRequests);
    await Future.wait([first, second]);
  });

  test('concurrent guest request loads are deduplicated', () async {
    final remote = FakeParkingRemoteDataSource()
      ..listPending = Completer<GuestParkingRequestsResponse>();
    final controller = buildController(remote);

    final first = controller.loadGuestParkingRequests();
    final second = controller.loadGuestParkingRequests();
    await pumpEventQueue();

    expect(remote.listCalls, 1);

    remote.listPending!.complete(emptyGuestRequests);
    await Future.wait([first, second]);
  });

  test('a visitor invalidation before Parking loads makes no request', () async {
    addTearDown(Get.reset);
    final invalidation = AppDataInvalidation();
    Get.put<AppDataInvalidation>(invalidation);
    final remote = FakeParkingRemoteDataSource();
    final controller = buildController(remote);
    addTearDown(controller.onClose);
    controller.onInit();

    invalidation.invalidateVisitors();
    await pumpEventQueue();

    expect(remote.calls, 0);
    expect(remote.listCalls, 0);
  });

  test('a visitor invalidation after loading refreshes guest requests', () async {
    addTearDown(Get.reset);
    final invalidation = AppDataInvalidation();
    Get.put<AppDataInvalidation>(invalidation);
    final remote = FakeParkingRemoteDataSource();
    final controller = buildController(remote);
    addTearDown(controller.onClose);
    controller.onInit();
    await controller.loadGuestParkingRequests();
    final before = remote.listCalls;

    invalidation.invalidateVisitors();
    await pumpEventQueue();

    expect(remote.listCalls, greaterThan(before));
  });

  test('a failed load does not leave the page loading forever', () async {
    final remote = FakeParkingRemoteDataSource()
      ..error = const ApiException(
        'Network down.',
        kind: ApiFailureKind.network,
      )
      ..listError = const ApiException(
        'Network down.',
        kind: ApiFailureKind.network,
      );
    final controller = buildController(remote);

    await controller.ensureLoaded();

    expect(controller.isMyParkingLoading.value, isFalse);
    expect(controller.isGuestParkingRequestsLoading.value, isFalse);
    expect(controller.myParkingError.value, 'Network down.');
    expect(controller.guestParkingRequestsError.value, 'Network down.');
  });
}
