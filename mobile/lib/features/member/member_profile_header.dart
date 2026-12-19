import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';

class MemberProfileHeader extends StatelessWidget {
  const MemberProfileHeader({super.key, required this.name, this.email,
    this.photo, this.onEdit, this.onPhoto, this.onRemovePhoto});

  final String name;
  final String? email;
  final Uint8List? photo;
  final VoidCallback? onEdit, onPhoto, onRemovePhoto;

  @override
  Widget build(BuildContext context) {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    final initials = parts.isEmpty ? 'H2' : parts.take(2)
        .map((p) => p.characters.first.toUpperCase()).join();
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        color: AppTheme.panel,
        border: Border.all(color: AppTheme.surfaceBorder),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 22),
        child: Column(children: [
          Stack(clipBehavior: Clip.none, children: [
            Container(
              width: 84, height: 84,
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(shape: BoxShape.circle,
                border: Border.all(color: AppTheme.orange, width: 1.5)),
              child: ClipOval(child: photo == null
                ? ColoredBox(color: AppTheme.panelRaised,
                    child: Center(child: FittedBox(fit: BoxFit.scaleDown,
                      child: Padding(padding: const EdgeInsets.all(8),
                        child: Text(initials, style: const TextStyle(fontSize: 27,
                          fontWeight: FontWeight.w700, color: AppTheme.white))))))
                : Image.memory(photo!, fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => const ColoredBox(color: AppTheme.panelRaised,
                      child: Icon(Icons.person_outline, color: AppTheme.white)))),
            ),
            if (onPhoto != null) Positioned(right: -4, bottom: -4,
              child: IconButton.filled(
                style: IconButton.styleFrom(backgroundColor: AppTheme.white,
                  foregroundColor: AppTheme.navy),
                onPressed: onPhoto, tooltip: 'Profil fotoğrafı seç',
                icon: const Icon(Icons.camera_alt_outlined, size: 19),
              )),
          ]),
          const SizedBox(height: 13),
          Text(name.trim().isEmpty ? 'H2H Fitness üyesi' : name,
            textAlign: TextAlign.center, style: const TextStyle(
              fontSize: 21, fontWeight: FontWeight.w700, height: 1.2)),
          const SizedBox(height: 5),
          if (email != null && email!.isNotEmpty)
            Text(email!, textAlign: TextAlign.center,
              style: const TextStyle(color: AppTheme.muted, fontSize: 13)),
          const SizedBox(height: 9),
          if (onEdit != null) OutlinedButton(
            onPressed: onEdit, child: const Text('Profili düzenle', textAlign: TextAlign.center)),
          if (photo != null && onRemovePhoto != null)
            TextButton(onPressed: onRemovePhoto, child: const Text('Fotoğrafı kaldır')),
        ]),
      ),
    );
  }
}
