import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/vertex_models.dart';

enum ResetDelivery { demoLink, requested }

enum DataFeed { catalogue, bookings, inbox, favorites, accounts, moderation }

abstract interface class VertexDemoSession {
  Future<void> openDemo(Role role);
}

abstract interface class LiveVertexSession {
  bool get loading;
  String? get recordsMessage;
  bool isLoading(DataFeed feed);
  String? feedError(DataFeed feed);
  bool availabilityLoading(DateTime day);
  String? availabilityError(DateTime day, {String? fieldId});
  void retryAvailability(DateTime day);
  String? get connectionError;
  Future<void> resendVerification();
  Future<void> retryConnection();
  void watchAvailability(DateTime day);
  void watchReviews(String fieldId);
}

abstract interface class VertexRepository implements Listenable {
  DateTime get now;
  Account? get account;
  String? get sessionMessage;

  Future<void> login(String email, String password);
  Future<void> register(
    String name,
    String email,
    String password,
    Role role,
    String phone,
  );
  Future<void> verifyEmail();
  Future<ResetDelivery> requestReset(String email);
  Future<void> resetPassword(String email, String password);
  FutureOr<void> logout();
  FutureOr<void> updateProfile(String name, String phone);

  List<SportsField> discover(FieldFilter filter);
  List<SportsField> get favorites;
  bool isFavorite(String fieldId);
  FutureOr<void> toggleFavorite(String fieldId);
  Facility facility(String id);
  SportsField field(String id);
  List<Rating> ratings(String fieldId);
  List<Slot> slots(String fieldId, DateTime day, {String? moving});
  List<Slot> blocked(String fieldId);
  List<Reservation> get reservations;
  Account customerFor(Reservation reservation);
  Future<Reservation> book(String fieldId, Slot slot);
  Future<Reservation> reschedule(String id, Slot slot);
  FutureOr<void> cancel(String id, {bool unpaidOutsideVertex = false});
  FutureOr<void> rate(String reservationId, int stars, String comment);
  bool hasRating(String reservationId);
  List<VertexNotice> get notices;
  FutureOr<void> markRead();

  List<Facility> get ownedFacilities;
  List<SportsField> get ownedFields;
  FutureOr<void> saveFacility(Facility facility);
  FutureOr<void> saveField(SportsField field);
  FutureOr<void> setBlocked(String fieldId, Slot slot, bool blocked);
  FutureOr<void> deactivate(String fieldId);

  List<Account> get accounts;
  List<SportsField> get registeredFields;
  List<ModerationEvent> moderationHistory({String? targetId});
  FutureOr<void> setBan(String id, bool banned, {String reason = ''});
  FutureOr<void> removeField(String id, {String reason = ''});
}
