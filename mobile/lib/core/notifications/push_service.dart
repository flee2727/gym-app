import 'dart:async';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// No Firebase project secrets are embedded in the application. Only public
/// client configuration is supplied at build time, and opt-in is per account.
class PushService {
  PushService._();
  static final instance=PushService._();
  static const _apiKey=String.fromEnvironment('FCM_API_KEY');
  static const _appId=String.fromEnvironment('FCM_APP_ID');
  static const _sender=String.fromEnvironment('FCM_SENDER_ID');
  static const _project=String.fromEnvironment('FCM_PROJECT_ID');
  bool get configured=>!kIsWeb&&defaultTargetPlatform==TargetPlatform.android&&
    [_apiKey,_appId,_sender,_project].every((v)=>v.isNotEmpty);
  Future<FirebaseApp>? _initializing;
  StreamSubscription<String>? _refresh;
  String? _activeUser;
  String? _token;
  String _key(String uid)=>'push_opt_in_$uid';
  Future<FirebaseApp> _init()=>_initializing??=Firebase.initializeApp(options:const FirebaseOptions(
    apiKey:_apiKey,appId:_appId,messagingSenderId:_sender,projectId:_project));
  Future<bool> enabled(String uid) async => (await SharedPreferences.getInstance()).getBool(_key(uid))??false;
  Future<bool> enable() async {
    if(!configured)return false;
    final db=Supabase.instance.client;
    final uid=db.auth.currentUser?.id;
    if(uid==null)return false;
    await _init();
    final m=FirebaseMessaging.instance;
    final permission=await m.requestPermission();
    if(permission.authorizationStatus!=AuthorizationStatus.authorized&&permission.authorizationStatus!=AuthorizationStatus.provisional)return false;
    if(db.auth.currentUser?.id!=uid)return false;
    await m.setAutoInitEnabled(true);
    final token=await m.getToken();
    if(token==null||db.auth.currentUser?.id!=uid)return false;
    await _register(uid,token);
    await (await SharedPreferences.getInstance()).setBool(_key(uid),true);
    _listen(uid);
    return true;
  }
  Future<void> _register(String uid,String token) async {
    final db=Supabase.instance.client;
    if(db.auth.currentUser?.id!=uid)throw StateError('Account changed');
    if(_token!=null&&_token!=token){
      await db.from('push_devices').delete().eq('user_id',uid).eq('token',_token!);
    }
    await db.from('push_devices').upsert({'user_id':uid,'token':token,'platform':'android','updated_at':DateTime.now().toUtc().toIso8601String()});
    _token=token;_activeUser=uid;
  }
  void _listen(String uid){
    unawaited(_refresh?.cancel());
    _refresh=FirebaseMessaging.instance.onTokenRefresh.listen((token) async {
      if(_activeUser!=uid||Supabase.instance.client.auth.currentUser?.id!=uid)return;
      try{await _register(uid,token);}catch(_){}
    });
  }
  Future<void> restore(String uid) async {
    if(!configured||!await enabled(uid))return;
    try{
      await _init();
      if(Supabase.instance.client.auth.currentUser?.id!=uid)return;
      final m=FirebaseMessaging.instance;
      final permission=await m.getNotificationSettings();
      if(permission.authorizationStatus!=AuthorizationStatus.authorized&&permission.authorizationStatus!=AuthorizationStatus.provisional){await disable();return;}
      final token=await m.getToken();
      if(token!=null){await _register(uid,token);_listen(uid);}
    }catch(_){}
  }
  Future<void> disable() async {
    final db=Supabase.instance.client;
    final uid=db.auth.currentUser?.id;
    _activeUser=null;
    await _refresh?.cancel();_refresh=null;
    final wasEnabled=uid!=null&&await enabled(uid);
    if(uid!=null)await (await SharedPreferences.getInstance()).setBool(_key(uid),false);
    if(!configured||(!wasEnabled&&_initializing==null))return;
    await _init();
    final m=FirebaseMessaging.instance;
    final token=_token??await m.getToken();
    _token=null;
    try{if(uid!=null&&token!=null)await db.from('push_devices').delete().eq('user_id',uid).eq('token',token).timeout(const Duration(seconds:5));}
    finally{await m.setAutoInitEnabled(false);await m.deleteToken();}
  }
}

Future<void> signOutWithPush(SupabaseClient client) async {
  try{await PushService.instance.disable().timeout(const Duration(seconds:8));}catch(_){}
  await client.auth.signOut();
}
