import 'dart:async';
import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import 'models.dart';
import 'services/chat_realtime.dart';
import 'services/cloudinary_service.dart';
import 'services/mobile_api.dart';

const kCities = [
  'Delhi NCR',
  'Mumbai',
  'Bengaluru',
  'Pune',
  'Hyderabad',
  'Chennai',
  'Kolkata',
  'Jaipur'
];
final cityNotifier = ValueNotifier<String>('Delhi NCR');

class Svc {
  static final _auth = FirebaseAuth.instance;
  static User? get me => _auth.currentUser;
  static String get uid => _auth.currentUser!.uid;
  static bool get isGuest => me == null || me!.isAnonymous;
  static bool get emailVerified => me?.emailVerified ?? false;
  static bool get isVerified => emailVerified || me?.phoneNumber != null;

  static User _requireUser() {
    final user = me;
    if (user == null) throw StateError('Sign in before using this feature.');
    return user;
  }

  static Future<void> guest() async {
    if (me == null) await _auth.signInAnonymously();
    if (me?.isAnonymous == true) {
      try {
        await MobileApi.post('/profile/ensure');
      } catch (error) {
        debugPrint('Could not synchronize guest profile: $error');
      }
    }
  }

  static Future<void> signIn(String email, String pass) async {
    final credential =
        await _auth.signInWithEmailAndPassword(email: email, password: pass);
    try {
      await MobileApi.post(
          '/profile/ensure', {'name': credential.user?.displayName ?? ''});
    } catch (error) {
      debugPrint('Could not synchronize profile after sign-in: $error');
    }
  }

  static Future<void> resetPassword(String email) =>
      _auth.sendPasswordResetEmail(email: email);
  static Future<void> resendVerification() async =>
      _requireUser().sendEmailVerification();

  static Future<bool> reloadUser() async {
    await me?.reload();
    // the backend reads the email_verified claim from the ID token, so force a fresh token
    await _auth.currentUser?.getIdToken(true);
    return _auth.currentUser?.emailVerified ?? false;
  }

  static Future<bool> isAdmin() async =>
      (await me?.getIdTokenResult())?.claims?['admin'] == true;

  static Future<void> signUp(
      String name, String email, String pass, String role) async {
    final UserCredential credential;
    if (me != null && me!.isAnonymous) {
      credential = await me!.linkWithCredential(
          EmailAuthProvider.credential(email: email, password: pass));
    } else {
      credential = await _auth.createUserWithEmailAndPassword(
          email: email, password: pass);
    }
    await credential.user!.updateDisplayName(name);
    try {
      await MobileApi.post('/profile/ensure', {'name': name});
    } catch (error) {
      debugPrint('Could not synchronize profile after sign-up: $error');
    }
    try {
      await MobileApi.patch('/profile', {'name': name, 'role': role});
    } catch (error) {
      debugPrint('Could not save profile role after sign-up: $error');
    }
    try {
      await credential.user!.sendEmailVerification();
    } on FirebaseAuthException catch (error) {
      debugPrint('Email verification could not be sent: ${error.code}');
    }
  }

  static Future<void> signInGoogle() async {
    final googleUser = await GoogleSignIn().signIn();
    if (googleUser == null) return;
    final googleAuth = await googleUser.authentication;
    final credential = GoogleAuthProvider.credential(
      accessToken: googleAuth.accessToken,
      idToken: googleAuth.idToken,
    );

    UserCredential result;
    try {
      result = (me != null && me!.isAnonymous)
          ? await me!.linkWithCredential(credential)
          : await _auth.signInWithCredential(credential);
    } on FirebaseAuthException catch (error) {
      if (error.code == 'credential-already-in-use' &&
          error.credential != null) {
        result = await _auth.signInWithCredential(error.credential!);
      } else {
        rethrow;
      }
    }
    try {
      await MobileApi.post(
          '/profile/ensure', {'name': result.user?.displayName ?? ''});
    } catch (error) {
      debugPrint('Could not synchronize profile after Google sign-in: $error');
    }
  }

  static Future<void> signOut() async {
    final user = me;
    if (user != null && !user.isAnonymous) {
      try {
        final token = await FirebaseMessaging.instance.getToken();
        if (token != null) {
          await MobileApi.put('/fcm-token', {'token': token, 'enabled': false});
        }
      } catch (error) {
        debugPrint('Could not unregister the push token: $error');
      }
    }
    ChatRealtime.instance.disconnect();
    await _tokenSub?.cancel();
    await _blockedSub?.cancel();
    _tokenSub = null;
    _blockedSub = null;
    blocked.value = {};
    try {
      await GoogleSignIn().signOut();
    } catch (error) {
      debugPrint('Google sign-out failed: $error');
    }
    await _auth.signOut();
  }

  static bool get hasPassword =>
      me?.providerData.any((p) => p.providerId == 'password') ?? false;

  static Future<void> deleteAccount(String password) async {
    final user = _requireUser();
    if (hasPassword) {
      await user.reauthenticateWithCredential(EmailAuthProvider.credential(
          email: user.email!, password: password));
    } else {
      // phone and Google accounts: Firebase needs a recent login to delete
      final last = user.metadata.lastSignInTime;
      if (last == null || DateTime.now().difference(last).inMinutes >= 5) {
        throw FirebaseAuthException(code: 'requires-recent-login');
      }
    }
    await MobileApi.delete('/account-data');
    await user.delete();
  }

  static StreamSubscription<String>? _tokenSub;
  static Future<void> initMessaging() async {
    if (isGuest) return;
    try {
      final messaging = FirebaseMessaging.instance;
      await messaging.requestPermission();
      Future<void> save(String? token) async {
        if (token == null || isGuest) return;
        await MobileApi.put('/fcm-token', {'token': token, 'enabled': true});
      }

      await save(await messaging.getToken());
      await _tokenSub?.cancel();
      _tokenSub = messaging.onTokenRefresh.listen(
        (token) => save(token).catchError((Object error) {
          debugPrint('Could not save refreshed push token: $error');
        }),
        onError: (Object error) =>
            debugPrint('Push token refresh failed: $error'),
      );
    } catch (error) {
      debugPrint('Push notification setup failed: $error');
    }
  }

  static Stream<T> _poll<T>(
    Future<T> Function() load, {
    Duration interval = const Duration(seconds: 20),
  }) {
    late StreamController<T> controller;
    Timer? timer;
    var loading = false;

    Future<void> refresh() async {
      if (loading || controller.isClosed) return;
      loading = true;
      try {
        controller.add(await load());
      } catch (error, stack) {
        if (!controller.isClosed) controller.addError(error, stack);
      } finally {
        loading = false;
      }
    }

    controller = StreamController<T>.broadcast(
      onListen: () {
        unawaited(refresh());
        timer = Timer.periodic(interval, (_) => unawaited(refresh()));
      },
      onCancel: () => timer?.cancel(),
    );
    return controller.stream;
  }

  // User profiles and private account data
  static Stream<AppUser?> userStream(String id) => _poll(() async {
        final result =
            await MobileApi.get(id == uid ? '/profile' : '/users/$id');
        final data = MobileApi.document(result);
        return data == null || !data.exists
            ? null
            : AppUser.fromMap(data.id, data.data());
      });

  static Future<AppUser?> getUser(String id) async {
    final result = await MobileApi.get(id == uid ? '/profile' : '/users/$id');
    final data = MobileApi.document(result);
    return data == null || !data.exists
        ? null
        : AppUser.fromMap(data.id, data.data());
  }

  static Future<void> updateUser(Map<String, dynamic> data) async {
    await MobileApi.patch('/profile', data);
  }

  static Future<Map<String, dynamic>> getPrivate() async =>
      MobileApi.map(await MobileApi.get('/private'));

  static Future<void> updatePrivate(Map<String, dynamic> data) async {
    await MobileApi.patch('/private', data);
  }

  static Future<String> upload(String folder, File file) async =>
      (await CloudinaryService.uploadImage(file, folder: folder)).url;

  // Blocking and reporting
  static final blocked = ValueNotifier<Set<String>>({});
  static StreamSubscription<Set<String>>? _blockedSub;

  static void watchBlocked() {
    _blockedSub?.cancel();
    if (isGuest) {
      blocked.value = {};
      return;
    }
    _blockedSub = _poll(() async => Set<String>.from(
          MobileApi.list(await MobileApi.get('/blocked'))
              .map((item) => item.toString()),
        )).listen(
      (value) => blocked.value = value,
      onError: (Object error) =>
          debugPrint('Could not refresh blocked users: $error'),
    );
  }

  static Future<void> block(String other) async {
    await MobileApi.put('/blocked/$other');
    blocked.value = {...blocked.value, other};
  }

  static Future<void> unblock(String other) async {
    await MobileApi.delete('/blocked/$other');
    blocked.value = {...blocked.value}..remove(other);
  }

  static Future<void> report(String type, String targetId, String reason,
      [String details = '']) async {
    await MobileApi.post('/reports', {
      'type': type,
      'targetId': targetId,
      'reason': reason,
      'details': details,
    });
  }

  // Properties
  static Stream<List<Property>> properties(String city, {int limit = 40}) =>
      _poll(() async {
        final data = MobileApi.list(await MobileApi.get(
          '/properties',
          query: {'city': city, 'limit': '$limit'},
        ));
        return data.map((item) {
          final map = MobileApi.map(item);
          return Property.fromMap(map['id'].toString(), map);
        }).toList();
      });

  static Stream<Property?> property(String id) => _poll(() async {
        final result =
            MobileApi.document(await MobileApi.get('/properties/$id'));
        return result == null || !result.exists
            ? null
            : Property.fromMap(result.id, result.data());
      });

  static Stream<List<Property>> myListings() => _poll(() async {
        final data = MobileApi.list(await MobileApi.get('/my/properties'));
        return data.map((item) {
          final map = MobileApi.map(item);
          return Property.fromMap(map['id'].toString(), map);
        }).toList();
      });

  static Future<void> createProperty(Map<String, dynamic> data) async {
    await MobileApi.post('/properties', data);
  }

  static Future<void> updateProperty(
      String id, Map<String, dynamic> data) async {
    await MobileApi.put('/properties/$id', data);
  }

  static Future<void> setActive(String id, bool value) async {
    await MobileApi.patch('/properties/$id/active', {'active': value});
  }

  static Future<void> deleteProperty(String id) async {
    await MobileApi.delete('/properties/$id');
  }

  static Stream<ApiQuerySnapshot> reviews(String propertyId) =>
      _poll(() async => MobileApi.querySnapshot(
          await MobileApi.get('/properties/$propertyId/reviews')));

  static Future<void> addReview(
      String propertyId, int stars, String text) async {
    await MobileApi.put(
        '/properties/$propertyId/review', {'stars': stars, 'text': text});
  }

  // Listing verification
  static Future<void> requestVerification(
      String propertyId, String title) async {
    await MobileApi.post('/properties/$propertyId/verification');
  }

  static Stream<ApiQuerySnapshot> verificationRequests() => _poll(() async =>
      MobileApi.querySnapshot(await MobileApi.get('/admin/verifications')));

  static Stream<ApiDocument> myVerification(String propertyId) =>
      _poll(() async => ApiDocument.fromJson(MobileApi.map(
          await MobileApi.get('/properties/$propertyId/verification'))));

  static Future<void> reviewVerification(
      String propertyId, bool approve) async {
    await MobileApi.post(
        '/admin/verifications/$propertyId', {'approve': approve});
  }

  // Saved listings
  static Stream<ApiQuerySnapshot> saved() =>
      _poll(() async => MobileApi.querySnapshot(await MobileApi.get('/saved')));

  static Stream<ApiDocument> isSaved(String propertyId) =>
      _poll(() async => ApiDocument.fromJson(
          MobileApi.map(await MobileApi.get('/saved/$propertyId'))));

  static Future<void> toggleSave(Property property, bool save) =>
      toggleSavedId(property.id, save);

  static Future<void> toggleSavedId(String propertyId, bool save) async {
    if (save) {
      await MobileApi.put('/saved/$propertyId');
    } else {
      await MobileApi.delete('/saved/$propertyId');
    }
  }

  // Notifications
  static Stream<ApiQuerySnapshot> notifications() => _poll(() async =>
      MobileApi.querySnapshot(await MobileApi.get('/notifications')));

  static Stream<int> unreadNotifications() => _poll(() async => (MobileApi.map(
          await MobileApi.get('/notifications/unread-count'))['count'] as num)
      .toInt());

  static Future<void> markNotificationsRead() async {
    await MobileApi.post('/notifications/mark-read');
  }

  // Chat
  static String chatIdFor(String other, String propertyId) {
    final participants = [uid, other]..sort();
    return '${participants[0]}_${participants[1]}_$propertyId';
  }

  static Future<String> openChat(String other,
      {String propertyId = 'direct', String title = ''}) async {
    final result = MobileApi.map(await MobileApi.post('/chats/open', {
      'otherUid': other,
      'propertyId': propertyId,
      'title': title,
    }));
    return result['id'].toString();
  }

  static String otherOf(Map<String, dynamic> chat) =>
      List<String>.from(chat['participants'] as List? ?? const [])
          .firstWhere((id) => id != uid, orElse: () => '');

  static Stream<List<ApiDocument>> chats() => _poll(() async {
        final values = MobileApi.list(await MobileApi.get('/chats'))
            .map((item) => ApiDocument.fromJson(MobileApi.map(item)))
            .where((chat) => !blocked.value.contains(otherOf(chat.data())))
            .toList();
        return values;
      });

  static bool isUnread(Map<String, dynamic> chat) {
    final lastTime = asDateTime(chat['lastTime']);
    if (lastTime == null || chat['lastFrom'] == uid) return false;
    final reads = chat['reads'] is Map ? chat['reads'] as Map : const {};
    final readTime =
        asDateTime(reads[uid]) ?? DateTime.fromMillisecondsSinceEpoch(0);
    return lastTime.isAfter(readTime);
  }

  static Future<void> markRead(String chatId) async {
    await MobileApi.patch('/chats/$chatId/read');
  }

  static Stream<List<ApiDocument>> messages(String chatId) =>
      ChatRealtime.instance.watchMessages(chatId);

  static Future<void> send(
    String chatId, {
    String text = '',
    String image = '',
    String type = 'text',
    Map<String, dynamic>? extra,
  }) async {
    await ChatRealtime.instance.send(chatId, {
      'text': text,
      'image': image,
      'type': type,
      'extra': extra ?? <String, dynamic>{},
    });
  }

  // Roommate posts
  static Stream<List<RoommatePost>> posts(String city, {int limit = 40}) =>
      _poll(() async {
        final data = MobileApi.list(
            await MobileApi.get('/posts', query: {'city': city}));
        return data.map((item) {
          final map = MobileApi.map(item);
          return RoommatePost.fromMap(map['id'].toString(), map);
        }).toList();
      });

  static Stream<List<RoommatePost>> myPosts() => _poll(() async {
        final data = MobileApi.list(await MobileApi.get('/my/posts'));
        return data.map((item) {
          final map = MobileApi.map(item);
          return RoommatePost.fromMap(map['id'].toString(), map);
        }).toList();
      });

  static Future<void> createPost(Map<String, dynamic> data) async {
    await MobileApi.post('/posts', data);
  }

  static Future<void> setPostActive(String id, bool active) async {
    await MobileApi.patch('/posts/$id/active', {'active': active});
  }

  static Future<void> deletePost(String id) async {
    await MobileApi.delete('/posts/$id');
  }

  // Enquiries and visits
  static Future<void> createEnquiry(
      Property property, String message, String phone) async {
    await MobileApi.post('/enquiries', {
      'propertyId': property.id,
      'message': message,
      'phone': phone,
    });
  }

  static Future<String> bookVisit(Property property, DateTime when) async {
    final result = MobileApi.map(await MobileApi.post('/visits', {
      'propertyId': property.id,
      'when': when.toIso8601String(),
    }));
    return result['id'].toString();
  }

  static Stream<List<Visit>> _visits(String role) => _poll(() async {
        final data = MobileApi.list(
            await MobileApi.get('/visits', query: {'role': role}));
        return data.map((item) {
          final map = MobileApi.map(item);
          return Visit.fromMap(map['id'].toString(), map);
        }).toList();
      });

  static Stream<List<Visit>> myVisits() => _visits('seeker');
  static Stream<List<Visit>> visitRequests() => _visits('owner');

  static Stream<ApiDocument> visitDoc(String id) => _poll(() async {
        final response = await MobileApi.get('/visits/$id');
        return ApiDocument.fromJson(response == null
            ? {'id': id, 'exists': false}
            : MobileApi.map(response));
      });

  static Future<void> setVisitStatus(String id, String status) async {
    await MobileApi.patch('/visits/$id', {'status': status});
  }

  // Flatmate discovery
  static Future<List<AppUser>> candidates() async {
    final data = MobileApi.list(await MobileApi.get('/flatmates/candidates',
        query: {'city': cityNotifier.value}));
    return data.map((item) {
      final map = MobileApi.map(item);
      return AppUser.fromMap(map['id'].toString(), map);
    }).toList();
  }

  static Future<bool> swipe(String other, String type) async {
    final result = MobileApi.map(await MobileApi.post('/flatmates/swipes', {
      'otherUid': other,
      'type': type,
    }));
    return result['matched'] == true;
  }

  static Stream<List<String>> matchedUids() => _poll(() async =>
      MobileApi.list(await MobileApi.get('/flatmates/matches'))
          .map((item) => item.toString())
          .toList());

  static DateTime? asDateTime(dynamic value) {
    if (value is DateTime) return value;
    if (value is String) return DateTime.tryParse(value);
    return null;
  }
}
