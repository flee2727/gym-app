import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class ProfilePhotoStore {
  ProfilePhotoStore(this._db);
  final SupabaseClient _db;
  String path(String id) => '$id/avatar.jpg';
  Future<Uint8List?> read(String id) async {
    if (_db.auth.currentUser == null || id.isEmpty) return null;
    final account=_db.auth.currentUser?.id;
    try {
      final bytes=await _db.storage.from('profile-avatars').download(path(id)).timeout(const Duration(seconds:8));
      return _db.auth.currentUser?.id==account && bytes.length<=262144 ? bytes : null;
    } catch (_) { return null; }
  }
  Future<void> upload(Uint8List bytes) async {
    final uid=_db.auth.currentUser!.id;
    if(bytes.length<4 || bytes.length>262144 || bytes[0]!=255 || bytes[1]!=216) throw StateError('Invalid JPEG');
    await _db.storage.from('profile-avatars').uploadBinary(path(uid),bytes,fileOptions:const FileOptions(upsert:true,contentType:'image/jpeg',cacheControl:'0'));
  }
  Future<bool> shared() async {
    final uid=_db.auth.currentUser!.id;
    final row=await _db.from('profile_photo_shares').select('share_with_staff').eq('user_id',uid).maybeSingle();
    return row?['share_with_staff']==true;
  }
  Future<void> setShared(bool enabled) async {
    final uid=_db.auth.currentUser!.id;
    await _db.from('profile_photo_shares').upsert({'user_id':uid,'share_with_staff':enabled});
  }
  Future<void> remove() async {
    final uid=_db.auth.currentUser!.id;
    await setShared(false);
    await _db.storage.from('profile-avatars').remove([path(uid)]);
  }
}

/// Uses authenticated downloads, not public or reusable signed URLs.
class ProfileAvatar extends StatefulWidget {
  const ProfileAvatar({super.key,required this.userId});
  final String userId;
  @override State<ProfileAvatar> createState()=>_ProfileAvatarState();
}
class _ProfileAvatarState extends State<ProfileAvatar> {
  late Future<Uint8List?> _image;
  String? _viewer;
  void _load(){
    try{
      final db=Supabase.instance.client;
      _viewer=db.auth.currentUser?.id;
      _image=ProfilePhotoStore(db).read(widget.userId);
    }catch(_){_viewer=null;_image=Future.value(null);}
  }
  @override void initState(){super.initState();_load();}
  @override void didUpdateWidget(covariant ProfileAvatar oldWidget){super.didUpdateWidget(oldWidget);if(oldWidget.userId!=widget.userId)_load();}
  @override Widget build(BuildContext context)=>FutureBuilder<Uint8List?>(future:_image,builder:(context,s){
    final image=_viewer!=null&&Supabase.instance.client.auth.currentUser?.id==_viewer&&s.connectionState==ConnectionState.done?s.data:null;
    return CircleAvatar(child:image==null?const Icon(Icons.person_outline):ClipOval(child:Image.memory(image,width:40,height:40,fit:BoxFit.cover,errorBuilder:(_,__,___)=>const Icon(Icons.person_outline))));
  });
}
