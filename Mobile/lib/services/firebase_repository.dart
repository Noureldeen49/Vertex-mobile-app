import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../models/vertex_models.dart';
import '../utils/egypt_time.dart';
import 'field_photo.dart';
import 'firebase_codec.dart';
import 'vertex_repository.dart';

part 'firebase_reservations.dart';

class FirebaseVertexRepository extends ChangeNotifier
    implements VertexRepository, LiveVertexSession {
  FirebaseVertexRepository(this.auth, this.db) {
    _authEvents = auth.authStateChanges().listen(
      _openSession,
      onError: _failFeed,
    );
  }

  final FirebaseAuth auth;
  final FirebaseFirestore db;
  late final StreamSubscription<User?> _authEvents;
  StreamSubscription<DocumentSnapshot<RecordData>>? _profileEvents;
  final _feedTimeouts = <String, Timer>{};
  final _feedErrors = <String, String>{};
  final _loadedFeeds = <String>{};
  final _watchTokens = <String, Object>{};
  final _invalidCalendars = <DateTime, Set<String>>{};
  final _invalidSources = <String>{};
  final _feeds = <String, StreamSubscription<QuerySnapshot<RecordData>>>{};
  final _venues = <String, Facility>{};
  final _fields = <String, SportsField>{};
  final _publicOwners = <String>{};
  final _catalogues = <String, List<String>>{};
  final _availableDays = <DateTime, Map<String, String>>{};
  final _watchedDates = <DateTime>[];
  final _reviews = <String, List<Rating>>{};
  final _watchedReviews = <String>[];
  List<Account> _accounts = [];
  List<Reservation> _reservations = [];
  Map<String, RecordData> _bookingData = {};
  List<RecordData> _blocks = [];
  Set<String> _favorites = {};
  List<VertexNotice> _events = [];
  List<ModerationEvent> _moderation = [];
  Account? _account;
  User? _user;
  DateTime? _readAt;
  String? _sessionMessage;
  String? _connectionError;
  bool _loading = true;
  bool _registering = false;
  bool _loggingIn = false;
  bool _verifying = false;
  bool _awaitingServerProfile = false;
  int _generation = 0;

  @override
  Account? get account => _account;
  @override
  DateTime get now => DateTime.now().toUtc();
  @override
  String? get sessionMessage => _sessionMessage;
  @override
  String? get connectionError => _connectionError;
  @override
  bool get loading => _loading;
  @override
  String? get recordsMessage =>
      _feedErrors.entries
          .where((error) => !error.key.startsWith('cal:'))
          .firstOrNull
          ?.value ??
      (_invalidSources.isEmpty
          ? null
          : 'Some records could not be displayed because their data is invalid.');

  bool _keyPending(String key) =>
      !_loadedFeeds.contains(key) && !_feedErrors.containsKey(key);

  @override
  bool isLoading(DataFeed feed) {
    final user = _account;
    if (user == null || !user.verified) return false;
    return switch (feed) {
      DataFeed.catalogue => switch (user.role) {
        Role.player =>
          _keyPending('directory') ||
              (_publicOwners.isNotEmpty &&
                  _publicOwners.any(
                    (id) =>
                        _keyPending('venues:$id') || _keyPending('fields:$id'),
                  )),
        Role.owner =>
          _keyPending('venues:${user.id}') || _keyPending('fields:${user.id}'),
        Role.admin => _keyPending('venues:all') || _keyPending('fields:all'),
      },
      DataFeed.bookings =>
        user.role != Role.admin && _keyPending('bookings'),
      DataFeed.inbox => user.role != Role.admin && _keyPending('inbox'),
      DataFeed.favorites =>
        user.role == Role.player && _keyPending('favorites'),
      DataFeed.accounts => user.role == Role.admin && _keyPending('users'),
      DataFeed.moderation => _keyPending('moderation'),
    };
  }

  @override
  String? feedError(DataFeed feed) {
    final user = _account;
    if (user == null || !user.verified) return null;
    String? firstError(Iterable<String> keys) =>
        keys.map((key) => _feedErrors[key]).whereType<String>().firstOrNull;
    return switch (feed) {
      DataFeed.catalogue => switch (user.role) {
        Role.player => firstError([
          'directory',
          for (final id in _publicOwners) ...['venues:$id', 'fields:$id'],
        ]),
        Role.owner => firstError(['venues:${user.id}', 'fields:${user.id}']),
        Role.admin => firstError(['venues:all', 'fields:all']),
      },
      DataFeed.bookings => _feedErrors['bookings'],
      DataFeed.inbox => _feedErrors['inbox'],
      DataFeed.favorites => _feedErrors['favorites'],
      DataFeed.accounts => _feedErrors['users'],
      DataFeed.moderation => _feedErrors['moderation'],
    };
  }

  String _calendarFeed(DateTime day) => 'cal:${day.millisecondsSinceEpoch}';

  @override
  bool availabilityLoading(DateTime day) =>
      !_availableDays.containsKey(day) &&
      !_feedErrors.containsKey(_calendarFeed(day));

  @override
  String? availabilityError(DateTime day, {String? fieldId}) =>
      _feedErrors[_calendarFeed(day)] ??
      (fieldId != null &&
              (_invalidCalendars[day]?.contains(calendarId(fieldId, day)) ??
                  false)
          ? 'The saved calendar for this field is invalid. Contact support or choose another date.'
          : null);

  @override
  void retryAvailability(DateTime day) {
    _watchedDates.remove(day);
    _feedErrors.remove(_calendarFeed(day));
    _availableDays.remove(day);
    watchAvailability(day);
    notifyListeners();
  }

  DocumentReference<RecordData> _doc(String collection, String id) =>
      db.collection(collection).doc(id);
  DocumentReference<RecordData> _ownProfile(String id) => _doc('users', id);

  Future<T> _attempt<T>(Future<T> Function() task) async {
    try {
      return await task();
    } on FirebaseAuthException catch (error) {
      throw VertexException(switch (error.code) {
        'invalid-credential' ||
        'wrong-password' ||
        'user-not-found' => 'Email or password is incorrect.',
        'email-already-in-use' => 'An account already uses this email.',
        'invalid-email' => 'Enter a valid email address.',
        'weak-password' => 'Choose a stronger password.',
        'too-many-requests' => 'Too many attempts. Wait briefly and try again.',
        'user-disabled' => 'This account is restricted.',
        'operation-not-allowed' =>
          'Email sign-in is unavailable on this project.',
        'network-request-failed' => 'Check your internet connection and retry.',
        _ => 'Authentication could not complete. Please retry.',
      });
    } on FirebaseException catch (error) {
      throw VertexException(switch (error.code) {
        'permission-denied' => 'The server rejected this action. Check your account and the latest listing or reservation.',
        'unavailable' || 'deadline-exceeded' =>
          'Firestore is temporarily unavailable. Please retry.',
        'aborted' =>
          'The record changed while you were editing it. Review it and retry.',
        _ => 'Firestore could not save or load the data. Please retry.',
      });
    } on FormatException catch (error) {
      _report('record-operation', error);
      throw const VertexException(
        'This record contains invalid data. Refresh or contact support.',
      );
    } on TypeError catch (error) {
      _report('record-operation', error);
      throw const VertexException(
        'This record could not be read. Refresh or contact support.',
      );
    } on ArgumentError catch (error) {
      _report('record-operation', error);
      throw const VertexException(
        'This record has an invalid value. Refresh or contact support.',
      );
    }
  }

  String _feedMessage(Object error) {
    if (error is FirebaseException) {
      return switch (error.code) {
        'network-request-failed' => 'Check your internet connection and retry.',
        'unauthenticated' || 'user-token-expired' || 'user-disabled' => 'Your session could not be authenticated. Sign out and sign in again.',
        'permission-denied' => 'Your account does not have permission to load these records. Check your access or contact support.',
        'unavailable' ||
        'deadline-exceeded' ||
        'aborted' => 'Firestore is temporarily unavailable. Try again shortly.',
        _ =>
          'Firestore could not load these records. Retry or contact support.',
      };
    }
    return 'Saved data could not be read. Retry or contact support.';
  }

  void _report(String source, Object error, {bool invalid = false}) {
    if (invalid) _invalidSources.add(source);
    if (kDebugMode) {
      final category = error is FirebaseException
          ? error.code
          : error.runtimeType;
      debugPrint('VERTEX $source: $category');
    }
  }

  void _failFeed(Object error) {
    _report('session', error);
    _loading = false;
    _connectionError = _feedMessage(error);
    notifyListeners();
  }

  void _clearData() {
    for (final feed in _feeds.values) {
      unawaited(feed.cancel());
    }
    for (final timer in _feedTimeouts.values) {
      timer.cancel();
    }
    _feedTimeouts.clear();
    _feeds.clear();
    _watchTokens.clear();
    _feedErrors.clear();
    _loadedFeeds.clear();
    _invalidSources.clear();
    _invalidCalendars.clear();
    _venues.clear();
    _fields.clear();
    _publicOwners.clear();
    _catalogues.clear();
    _availableDays.clear();
    _watchedDates.clear();
    _reviews.clear();
    _watchedReviews.clear();
    _accounts = [];
    _reservations = [];
    _bookingData = {};
    _blocks = [];
    _favorites = {};
    _events = [];
    _moderation = [];
    _readAt = null;
  }

  void _openSession(User? user) {
    final generation = ++_generation;
    _profileEvents?.cancel();
    _profileEvents = null;
    _clearData();
    _account = null;
    _user = user;
    _connectionError = null;
    _awaitingServerProfile = false;
    _loading = user != null;
    if (user != null) {
      _profileEvents = _ownProfile(user.uid)
          .snapshots(includeMetadataChanges: true)
          .listen(
            (snapshot) {
              if (generation != _generation) return;
              try {
                _loadProfile(
                  snapshot.data(),
                  fromCache: snapshot.metadata.isFromCache,
                );
              } on Object catch (error) {
                if (_registering) return;
                _account = null;
                _clearData();
                _failFeed(error);
              }
            },
            onError: (Object error) {
              if (generation != _generation) return;
              // During active registration, auth token / profile creation can
              // briefly race with the initial profile listener.
              if (_registering) return;
              _failFeed(error);
            },
          );
    }
    notifyListeners();
  }

  void _loadProfile(RecordData? profile, {bool fromCache = false}) {
    final user = _user;
    if (user == null) {
      _loading = false;
      _connectionError = null;
      _account = null;
      _clearData();
      _sessionMessage = null;
      _awaitingServerProfile = false;
      notifyListeners();
      return;
    }
    if (profile == null) {
      // Wait for active registration transactions or a server-confirmed
      // snapshot before declaring the profile missing/incomplete.
      if (_registering || fromCache || _awaitingServerProfile) {
        _loading = true;
        _connectionError = null;
        _sessionMessage = null;
        notifyListeners();
        return;
      }
      _loading = false;
      _connectionError = null;
      _account = null;
      _clearData();
      _sessionMessage =
          'Your account profile is incomplete. Use Create an account with the same email to finish it.';
      notifyListeners();
      return;
    }
    _awaitingServerProfile = false;
    _connectionError = null;
    final restored = readAccount(
      user.uid,
      profile,
      verified: user.emailVerified,
    );
    if (restored.banned) {
      _loading = false;
      if (_loggingIn) {
        // Let login() finish cleanly with its own sign-out and error message.
        return;
      }
      _restrict(restored.warnings, reason: restored.restrictionReason);
      return;
    }
    _loading = false;
    final needFeeds =
        _account == null ||
        !_account!.verified ||
        restored.role != _account!.role;
    if (_account != null && restored.role != _account!.role) _clearData();
    _account = restored;
    _sessionMessage = null;
    final readAt = profile['readAt'];
    _readAt = readAt is Timestamp ? readAt.toDate().toUtc() : null;
    if (restored.verified && needFeeds) {
      _connectRecords(restored);
      if (profile['verified'] != true) {
        // Background sync failure must never tear down an active verified session.
        unawaited(
          _ownProfile(user.uid)
              .update({'verified': true})
              .catchError((Object error) => _report('profile-sync', error)),
        );
      }
    }
    notifyListeners();
  }

  void _restrict(int warnings, {String reason = ''}) {
    _account = null;
    _clearData();
    final trimmed = reason.trim();
    _sessionMessage = trimmed.isNotEmpty
        ? 'This account is restricted. Reason: $trimmed'
        : warnings >= 3
        ? 'Your account is restricted after three late cancellations.'
        : 'This account is restricted.';
    notifyListeners();
    unawaited(auth.signOut().catchError(_failFeed));
  }

  void _watch(
    String key,
    Query<RecordData> query,
    void Function(List<QueryDocumentSnapshot<RecordData>>) read, {
    bool serverOnly = false,
  }) {
    final generation = _generation;
    _stopFeed(key);
    final token = Object();
    _watchTokens[key] = token;
    bool isCurrent() =>
        generation == _generation &&
        _account != null &&
        identical(_watchTokens[key], token);
    void failed(Object error) {
      if (!isCurrent()) return;
      _feedTimeouts.remove(key)?.cancel();
      _loadedFeeds.remove(key);
      _report(key.split(':').first, error);
      _feedErrors[key] = _feedMessage(error);
      notifyListeners();
    }

    _feeds[key] = query.snapshots(includeMetadataChanges: serverOnly).listen((
      snap,
    ) {
      if (!isCurrent()) return;
      if (serverOnly && snap.metadata.isFromCache) {
        _feedTimeouts.putIfAbsent(
          key,
          () => Timer(const Duration(seconds: 8), () {
            if (!isCurrent()) return;
            _feedErrors[key] = 'Could not reach Firestore to confirm availability. Check your connection and retry.';
            notifyListeners();
          }),
        );
        return;
      }
      _feedTimeouts.remove(key)?.cancel();
      try {
        _feedErrors.remove(key);
        _invalidSources.remove(key);
        read(snap.docs);
        _loadedFeeds.add(key);
        notifyListeners();
      } on Object catch (error) {
        failed(error);
      }
    }, onError: failed);
  }

  void _stopFeed(String key) {
    _feedTimeouts.remove(key)?.cancel();
    _watchTokens.remove(key);
    _feedErrors.remove(key);
    _loadedFeeds.remove(key);
    _invalidSources.remove(key);
    _feeds.remove(key)?.cancel();
  }

  V? _decode<V>(String source, V Function() read) =>
      decodeRecord(read, (error) {
        _invalidSources.add(source);
        _report(source.split(':').first, error);
      });

  void _readCatalogue<V>(
    String key,
    List<QueryDocumentSnapshot<RecordData>> docs,
    Map<String, V> target,
    V Function(String, RecordData) decode,
  ) {
    for (final id in _catalogues[key] ?? const []) {
      target.remove(id);
    }
    _catalogues[key] = docs.map((doc) => doc.id).toList();
    for (final doc in docs) {
      final value = _decode(key, () => decode(doc.id, doc.data()));
      if (value != null) target[doc.id] = value;
    }
  }

  void _watchCatalogue(String? ownerId, {bool public = false}) {
    final source = ownerId ?? 'all';
    Query<RecordData> facilities = db.collection('facilities');
    Query<RecordData> fields = db.collection('fields');
    if (ownerId != null) {
      facilities = facilities.where('ownerId', isEqualTo: ownerId);
      fields = fields.where('ownerId', isEqualTo: ownerId);
    }
    if (public) fields = fields.where('status', isEqualTo: 'active');
    _watch('venues:$source', facilities, (docs) {
      _readCatalogue('venues:$source', docs, _venues, readFacility);
    });
    _watch('fields:$source', fields, (docs) {
      _readCatalogue('fields:$source', docs, _fields, readField);
    });
  }

  void _connectRecords(Account user) {
    if (user.role == Role.player) {
      _watch(
        'directory',
        db.collection('ownerDirectory').where('active', isEqualTo: true),
        (docs) {
          final visible = docs.map((doc) => doc.id).toSet();
          for (final id in _publicOwners.difference(visible)) {
            for (final key in ['venues:$id', 'fields:$id']) {
              _stopFeed(key);
            }
            for (final fieldId
                in _catalogues.remove('fields:$id') ?? const <String>[]) {
              _fields.remove(fieldId);
              _stopFeed('reviews:$fieldId');
              _watchedReviews.remove(fieldId);
              _reviews.remove(fieldId);
            }
            for (final venueId
                in _catalogues.remove('venues:$id') ?? const <String>[]) {
              _venues.remove(venueId);
            }
          }
          for (final id in visible.difference(_publicOwners)) {
            _watchCatalogue(id, public: true);
          }
          _publicOwners
            ..clear()
            ..addAll(visible);
        },
      );
      _watch('favorites', _ownProfile(user.id).collection('favorites'), (docs) {
        _favorites = docs.map((doc) => doc.id).toSet();
      });
    } else {
      _watchCatalogue(user.role == Role.owner ? user.id : null);
    }

    if (user.role == Role.admin) {
      _watch('users', db.collection('users').orderBy('name'), (docs) {
        _accounts = [
          for (final doc in docs)
            ?_decode(
              'users',
              () => readAccount(
                doc.id,
                doc.data(),
                verified: doc.data()['verified'] == true,
              ),
            ),
        ];
      });
      _watch(
        'moderation',
        db
            .collection('moderationEvents')
            .orderBy('createdAt', descending: true)
            .limit(100),
        (docs) {
          _moderation = [
            for (final doc in docs)
              ?_decode(
                'moderation',
                () => readModerationEvent(doc.id, doc.data()),
              ),
          ];
        },
      );
      return;
    }

    _watch(
      'moderation',
      db
          .collection('moderationEvents')
          .where('recipientId', isEqualTo: user.id)
          .orderBy('createdAt', descending: true)
          .limit(100),
      (docs) {
        _moderation = [
          for (final doc in docs)
            ?_decode(
              'moderation',
              () => readModerationEvent(doc.id, doc.data()),
            ),
        ];
      },
    );

    final key = user.role == Role.player ? 'customerId' : 'ownerId';
    _watch(
      'bookings',
      db
          .collection('bookings')
          .where(key, isEqualTo: user.id)
          .orderBy('start', descending: true),
      (docs) {
        final data = <String, RecordData>{};
        final bookings = <Reservation>[];
        final blocks = <RecordData>[];
        for (final doc in docs) {
          final record = doc.data();
          final valid = _decode('bookings', () {
            final status = readBookingStatus(record['status']);
            validateCalendarReference(
              nonEmpty(record['fieldId']),
              record,
              readSlot(record),
            );
            switch (record['kind']) {
              case 'booking':
                bookings.add(readBooking(doc.id, record));
              case 'block':
                readSlot(record);
                if (status == 'confirmed') blocks.add(record);
              default:
                throw const FormatException('Unknown reservation type');
            }
            return true;
          });
          if (valid == true) data[doc.id] = record;
        }
        _bookingData = data;
        _reservations = bookings;
        _blocks = blocks;
      },
    );
    _watch(
      'inbox',
      db
          .collection('bookingEvents')
          .where('members', arrayContains: user.id)
          .orderBy('createdAt', descending: true)
          .limit(100),
      (docs) {
        _events = [
          for (final doc in docs)
            ?_decode(
              'inbox',
              () => _notice(
                doc.id,
                doc.data(),
                fromTimestamp(doc.data()['createdAt']),
              ),
            ),
        ];
      },
    );
    watchAvailability(cairoDay(inCairo(now)));
  }

  @override
  void watchAvailability(DateTime day) {
    if (_account?.verified != true || _watchedDates.contains(day)) return;
    _watchedDates.add(day);
    if (_watchedDates.length > 4) {
      final old = _watchedDates.removeAt(0);
      _stopFeed(_calendarFeed(old));
      _availableDays.remove(old);
      _invalidCalendars.remove(old);
    }
    _watch(
      _calendarFeed(day),
      db
          .collection('calendars')
          .where('day', isEqualTo: Timestamp.fromDate(day)),
      (docs) {
        final masks = <String, String>{};
        final invalid = <String>{};
        for (final doc in docs) {
          final mask = _decode(
            _calendarFeed(day),
            () => readLedger(doc.data()['mask']),
          );
          if (mask == null) {
            invalid.add(doc.id);
          } else {
            masks[doc.id] = mask;
          }
        }
        _availableDays[day] = masks;
        _invalidCalendars[day] = invalid;
      },
      serverOnly: true,
    );
  }

  @override
  void watchReviews(String fieldId) {
    if (_account?.verified != true || _watchedReviews.contains(fieldId)) return;
    if (_watchedReviews.length >= 2) {
      final previous = _watchedReviews.removeAt(0);
      _stopFeed('reviews:$previous');
      _reviews.remove(previous);
    }
    _watchedReviews.add(fieldId);
    _watch(
      'reviews:$fieldId',
      db
          .collection('ratings')
          .where('fieldId', isEqualTo: fieldId)
          .orderBy('createdAt', descending: true)
          .limit(50),
      (docs) {
        _reviews[fieldId] = [
          for (final doc in docs)
            ?_decode(
              'reviews:$fieldId',
              () => Rating(
                doc.id,
                fieldId,
                doc.data()['stars'] as int,
                doc.data()['comment'] as String,
              ),
            ),
        ];
      },
    );
  }

  @override
  Future<void> retryConnection() => _attempt(() async {
    await auth.currentUser?.reload();
    _openSession(auth.currentUser);
  });

  @override
  Future<void> login(String email, String password) => _attempt(() async {
    _loggingIn = true;
    try {
      final credential = await auth.signInWithEmailAndPassword(
        email: normalizeEmail(email),
        password: password,
      );
      final profile = await _ownProfile(credential.user!.uid)
          .get(const GetOptions(source: Source.server));
      final data = profile.data();
      if (data?['banned'] == true) {
        final reason = (data?['restrictionReason'] as String? ?? '').trim();
        await auth.signOut();
        throw VertexException(
          reason.isNotEmpty
              ? 'This account is restricted. Reason: $reason'
              : 'This account is restricted.',
        );
      }
    } finally {
      _loggingIn = false;
    }
  });

  @override
  Future<void> register(
    String name,
    String email,
    String password,
    Role role,
    String phone,
  ) => _attempt(() async {
    if (role == Role.admin) {
      throw const VertexException(
        'Administrator accounts are internally provisioned.',
      );
    }
    final address = normalizeEmail(email);
    if (accountNameError(name) != null ||
        emailError(address) != null ||
        passwordError(password) != null ||
        phoneError(phone) != null) {
      throw const VertexException('Check your registration details.');
    }
    _registering = true;
    _sessionMessage = null;
    _connectionError = null;
    var profileCommitted = false;
    try {
      final signedIn = auth.currentUser;
      final User user;
      if (signedIn != null && signedIn.email == address) {
        user = signedIn;
      } else {
        final credentials = await auth.createUserWithEmailAndPassword(
          email: address,
          password: password,
        );
        user = credentials.user!;
      }
      final profile = _ownProfile(user.uid);
      final createdData = <String, dynamic>{
        'name': name.trim(),
        'email': address,
        'phone': normalizedPhone(phone)!,
        'role': role.name,
        'banned': false,
        'warnings': 0,
      };
      await db.runTransaction((tx) async {
        final existing = await tx.get(profile);
        if (existing.exists) {
          throw const VertexException('This account already has a profile.');
        }
        tx.set(profile, {
          ...createdData,
          'createdAt': FieldValue.serverTimestamp(),
        });
        if (role == Role.owner) {
          tx.set(_doc('ownerDirectory', user.uid), {'active': true});
        }
      });
      profileCommitted = true;
      _awaitingServerProfile = true;
      // Prime the session directly so there is no gap between transaction
      // commit and the Firestore snapshot listener delivering the new doc.
      if (_user?.uid == user.uid && _account == null) {
        _loadProfile(createdData);
      }
      if (!user.emailVerified) {
        try {
          await user.sendEmailVerification();
        } on FirebaseAuthException {
          _sessionMessage =
              'Verification email could not be sent. Use Resend verification email to retry.';
          notifyListeners();
        }
      }
    } finally {
      _registering = false;
      if (!profileCommitted && _user != null && _account == null) {
        _loading = false;
        notifyListeners();
      }
    }
  });

  @override
  Future<void> verifyEmail() => _attempt(() async {
    if (_verifying) return;
    _verifying = true;
    try {
      final user = auth.currentUser;
      if (user == null) throw const VertexException('Sign in to continue.');
      await user.reload();
      final checked = auth.currentUser;
      if (checked?.emailVerified != true) {
        throw const VertexException(
          'Open the link in your inbox before checking verification.',
        );
      }
      await checked!.getIdToken(true);
      _openSession(checked);
    } finally {
      _verifying = false;
    }
  });

  @override
  Future<void> resendVerification() => _attempt(() async {
    final user = auth.currentUser;
    if (user == null) throw const VertexException('Sign in to continue.');
    await user.sendEmailVerification();
  });

  @override
  Future<ResetDelivery> requestReset(String email) => _attempt(() async {
    try {
      await auth.sendPasswordResetEmail(email: normalizeEmail(email));
    } on FirebaseAuthException catch (error) {
      if (error.code != 'user-not-found') rethrow;
    }
    return ResetDelivery.requested;
  });

  @override
  Future<void> resetPassword(String email, String password) async =>
      throw const VertexException(
        'Reset your password using the Firebase email link.',
      );

  @override
  Future<void> logout() => _attempt(() async {
    _sessionMessage = null;
    await auth.signOut();
  });

  Account _require([Role? role]) {
    final user = _account;
    if (user == null ||
        !user.verified ||
        user.banned ||
        (role != null && user.role != role)) {
      throw const VertexException(
        'This action is unavailable for your account.',
      );
    }
    return user;
  }

  @override
  Future<void> updateProfile(String name, String phone) => _attempt(() async {
    final number = normalizedPhone(phone);
    if (number == null || accountNameError(name) != null) {
      throw const VertexException('Enter a valid name and phone number.');
    }
    await _ownProfile(_require().id)
        .update({'name': name.trim(), 'phone': number});
  });

  @override
  Facility facility(String id) =>
      _venues[id] ?? (throw const VertexException('Facility unavailable.'));

  @override
  SportsField field(String id) =>
      _fields[id] ?? (throw const VertexException('Field unavailable.'));

  bool _publicListing(SportsField field) {
    final venue = _venues[field.facilityId];
    return venue != null &&
        field.status == FieldStatus.active &&
        venue.sports.contains(field.sport) &&
        (_catalogues['fields:${venue.ownerId}']?.contains(field.id) ?? false);
  }

  @override
  List<SportsField> discover(FieldFilter filter) {
    bool contains(String value, String query) =>
        value.toLowerCase().contains(query.trim().toLowerCase());
    return _fields.values.where((field) {
      final venue = _venues[field.facilityId];
      if (venue == null ||
          (_account?.role == Role.player && !_publicListing(field)) ||
          !venue.sports.contains(field.sport) ||
          !contains(field.name, filter.query) ||
          !contains(venue.governorate, filter.governorate) ||
          !contains(venue.district, filter.district)) {
        return false;
      }
      if (filter.sport != null && field.sport != filter.sport ||
          filter.format != null &&
              (field.sport != Sport.football ||
                  filter.format != field.format) ||
          filter.maxPrice != null &&
              (field.price == null || field.price! > filter.maxPrice!)) {
        return false;
      }
      final day = filter.date;
      if (day == null) return true;
      return slots(field.id, day).any((slot) {
        final local = inCairo(slot.start);
        return filter.minute == null ||
            local.hour * 60 + local.minute == filter.minute;
      });
    }).toList()..sort((a, b) => a.name.compareTo(b.name));
  }

  @override
  List<SportsField> get favorites => [
    for (final id in _favorites)
      if (_fields[id] case final field? when _publicListing(field)) field,
  ];
  @override
  bool isFavorite(String fieldId) => _favorites.contains(fieldId);

  @override
  Future<void> toggleFavorite(String fieldId) => _attempt(() async {
    final ref = _ownProfile(_require(Role.player).id)
        .collection('favorites')
        .doc(fieldId);
    await db.runTransaction((tx) async {
      if ((await tx.get(ref)).exists) {
        tx.delete(ref);
      } else {
        tx.set(ref, {'createdAt': FieldValue.serverTimestamp()});
      }
    });
  });

  @override
  List<Rating> ratings(String fieldId) => _reviews[fieldId] ?? const [];

  @override
  List<Slot> slots(String fieldId, DateTime day, {String? moving}) {
    final f = field(fieldId);
    final masks = _availableDays[day];
    if (masks == null ||
        _account?.role == Role.player &&
            (f.price == null || !_publicListing(f))) {
      return [];
    }
    final id = calendarId(fieldId, day);
    if (availabilityError(day, fieldId: fieldId) != null) return [];
    var mask = masks[id] ?? emptyLedger;
    final booking = _bookingData[moving];
    if (booking != null &&
        booking['calendar'] == id &&
        booking['status'] == 'confirmed') {
      try {
        mask = changeLedger(mask, booking, '1', '0');
      } on VertexException {
        // Booking and calendar transactions may reach the two listeners in either order.
        return [];
      }
    }
    final clock = now;
    final deadline = _account?.role != Role.player
        ? null
        : booking == null
        ? (f.deposit == null ? null : clock.add(f.deposit!.window))
        : readBooking(moving!, booking).deadline;
    return regularSlots(f, day).where((s) {
      if (!s.start.isAfter(clock) ||
          (deadline != null && !s.start.isAfter(deadline))) {
        return false;
      }
      final coords = slotCoordinates(fieldId, s);
      return !mask
          .substring(coords['from'] as int, coords['to'] as int)
          .contains(RegExp('[12]'));
    }).toList();
  }

  @override
  List<Slot> blocked(String fieldId) => [
    for (final block in _blocks)
      if (block['fieldId'] == fieldId) readSlot(block),
  ];
  @override
  List<Reservation> get reservations => List.unmodifiable(_reservations);

  @override
  Account customerFor(Reservation reservation) {
    final owner = _require(Role.owner);
    final data = _bookingData[reservation.id];
    if (data == null || data['ownerId'] != owner.id) {
      throw const VertexException('Reservation unavailable.');
    }
    return Account(
      id: reservation.customerId,
      name: data['customerName'] as String,
      email: data['customerEmail'] as String,
      phone: data['customerPhone'] as String? ?? '',
      role: Role.player,
    );
  }

  @override
  Future<Reservation> book(String fieldId, Slot slot) =>
      _attempt(() => _book(fieldId, slot));
  @override
  Future<Reservation> reschedule(String id, Slot slot) =>
      _attempt(() => _reschedule(id, slot));
  @override
  Future<void> cancel(String id, {bool unpaidOutsideVertex = false}) =>
      _attempt(() => _cancel(id, unpaidOutsideVertex));

  @override
  bool hasRating(String reservationId) =>
      _bookingData[reservationId]?['rated'] == true;

  @override
  Future<void> rate(String reservationId, int stars, String comment) =>
      _attempt(() => _rate(reservationId, stars, comment));

  @override
  List<VertexNotice> get notices {
    final combined = <VertexNotice>[
      ..._events,
      for (final event in _moderation)
        if (_account?.role == Role.admin || event.recipientId == _account?.id)
          VertexNotice(
            'mod_${event.id}',
            event.actionLabel,
            event.reason.trim().isEmpty
                ? 'Account status updated.'
                : event.reason.trim(),
            event.createdAt,
          ),
    ]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    for (final notice in combined) {
      notice.read = _readAt != null && !_readAt!.isBefore(notice.createdAt);
    }
    return List.unmodifiable(combined);
  }

  VertexNotice _notice(String id, RecordData data, DateTime created) {
    final viewer = account;
    final when = fromTimestamp(data['start']);
    final notice = VertexNotice(
      id,
      switch (data['type']) {
        'confirmed' => 'Reservation confirmed',
        'rescheduled' => 'Reservation rescheduled',
        'late' when viewer?.id == data['customerId'] =>
          'Late cancellation warning',
        'cancelled' || 'late' => 'Reservation cancelled',
        _ => throw const FormatException('Unknown notification type'),
      },
      '${data['fieldName']} · ${dateLabel(when)}, ${timeLabel(when)} · ${data['bookingId']}',
      created,
    );
    notice.read = _readAt != null && !_readAt!.isBefore(created);
    return notice;
  }

  @override
  Future<void> markRead() => _attempt(() async {
    await _ownProfile(_require().id)
        .set({'readAt': FieldValue.serverTimestamp()}, SetOptions(merge: true));
  });

  @override
  List<Facility> get ownedFacilities =>
      _venues.values.toList()..sort((a, b) => a.name.compareTo(b.name));
  @override
  List<SportsField> get ownedFields =>
      _fields.values.toList()..sort((a, b) => a.name.compareTo(b.name));

  @override
  Future<void> saveFacility(Facility value) => _attempt(() async {
    final owner = _require(Role.owner);
    final data = writeFacility(value)..['ownerId'] = owner.id;
    if (!value.hasLocation) {
      throw const VertexException('Select the facility location on the map.');
    }
    if (value.sports.isEmpty) {
      throw const VertexException('Select one or more supported sports.');
    }
    if (_fields.values.any(
      (field) =>
          field.facilityId == value.id &&
          field.status != FieldStatus.removed &&
          !value.sports.contains(field.sport),
    )) {
      throw const VertexException(
        'Keep the sports assigned to your existing fields.',
      );
    }
    if (value.id.isEmpty) {
      await db.collection('facilities').add({
        ...data,
        'sportCounts': {for (final sport in Sport.values) sport.name: 0},
        'sportChange': '',
      });
    } else {
      await _doc('facilities', value.id).update(data);
    }
  });

  RecordData _facilitySportChange(String fieldId, {String? from, String? to}) =>
      {
        'sportChange': fieldId,
        if (from != null) 'sportCounts.$from': FieldValue.increment(-1),
        if (to != null) 'sportCounts.$to': FieldValue.increment(1),
      };

  @override
  Future<void> saveField(SportsField value) => _attempt(() async {
    final owner = _require(Role.owner);
    if (value.photos.length > maxFieldPhotos ||
        value.photos.any(
          (photo) => (photo.bytes?.length ?? 0) > maxFieldPhotoBytes,
        )) {
      throw const VertexException(
        'Use up to three field photos, each 200 KB or smaller.',
      );
    }
    final data = writeField(value);
    if (value.id.isEmpty) {
      final field = db.collection('fields').doc();
      final batch = db.batch();
      batch.set(field, {
        ...data,
        'ownerId': owner.id,
        'status': 'active',
        'ratingCount': 0,
        'ratingSum': 0,
      });
      batch.update(
        _doc('facilities', value.facilityId),
        _facilitySportChange(field.id, to: value.sport.name),
      );
      await batch.commit();
    } else {
      final field = _doc('fields', value.id);
      await db.runTransaction((transaction) async {
        final current = (await transaction.get(field)).data();
        if (current == null || current['status'] == FieldStatus.removed.name) {
          throw const VertexException('This field is no longer editable.');
        }
        final previousSport = current['sport'] as String;
        if (previousSport != value.sport.name) {
          transaction.update(
            _doc('facilities', current['facilityId'] as String),
            _facilitySportChange(
              field.id,
              from: previousSport,
              to: value.sport.name,
            ),
          );
        }
        transaction.update(field, data);
      });
    }
  });

  @override
  Future<void> setBlocked(String fieldId, Slot slot, bool blocked) =>
      _attempt(() => blocked ? _block(fieldId, slot) : _unblock(fieldId, slot));
  @override
  Future<void> deactivate(String fieldId) => _attempt(() async {
    _require(Role.owner);
    await _doc('fields', fieldId).update({'status': 'inactive'});
  });

  @override
  List<Account> get accounts => List.unmodifiable(_accounts);
  @override
  List<SportsField> get registeredFields => ownedFields
      .where((field) => _venues.containsKey(field.facilityId))
      .toList();

  @override
  List<ModerationEvent> moderationHistory({String? targetId}) => [
    for (final event in _moderation)
      if (targetId == null || event.targetId == targetId) event,
  ];

  @override
  Future<void> setBan(String id, bool banned, {String reason = ''}) =>
      _attempt(() async {
        final admin = _require(Role.admin);
        final target = _accounts.firstWhere((user) => user.id == id);
        final note = reason.trim().isNotEmpty
            ? reason.trim()
            : banned
            ? 'Account restricted by administrator.'
            : 'Account restored by administrator.';
        final boundedNote = note.length > 280 ? note.substring(0, 280) : note;
        final batch = db.batch();
        batch.update(_ownProfile(id), {
          'banned': banned,
          'restrictionReason': banned ? boundedNote : '',
          'restrictedAt': banned ? FieldValue.serverTimestamp() : null,
          if (!banned) 'warnings': 0,
        });
        if (target.role == Role.owner) {
          batch.set(_doc('ownerDirectory', id), {'active': !banned});
        }
        batch.set(db.collection('moderationEvents').doc(), {
          'targetType': 'user',
          'targetId': id,
          'recipientId': id,
          'action': banned ? 'ban' : 'unban',
          'reason': boundedNote,
          'actorId': admin.id,
          'createdAt': FieldValue.serverTimestamp(),
        });
        await batch.commit();
      });

  @override
  Future<void> removeField(String id, {String reason = ''}) =>
      _attempt(() async {
        final admin = _require(Role.admin);
        final note = reason.trim().isNotEmpty
            ? reason.trim()
            : 'Field removed after rating threshold review.';
        final boundedNote = note.length > 280 ? note.substring(0, 280) : note;
        final field = _doc('fields', id);
        await db.runTransaction((transaction) async {
          final current = (await transaction.get(field)).data();
          if (current == null ||
              current['status'] == FieldStatus.removed.name) {
            throw const VertexException(
              'This field is no longer eligible for removal.',
            );
          }
          transaction.update(field, {'status': 'removed'});
          transaction.update(
            _doc('facilities', current['facilityId'] as String),
            _facilitySportChange(id, from: current['sport'] as String),
          );
          transaction.set(db.collection('moderationEvents').doc(), {
            'targetType': 'field',
            'targetId': id,
            'recipientId': current['ownerId'] as String,
            'action': 'removeField',
            'reason': boundedNote,
            'actorId': admin.id,
            'createdAt': FieldValue.serverTimestamp(),
          });
        });
      });

  @override
  void dispose() {
    _authEvents.cancel();
    _profileEvents?.cancel();
    _clearData();
    super.dispose();
  }
}
