import 'package:flutter/foundation.dart';

const googleAuthRedirect = 'h2hfitness://login-callback/google';

final googleSignInLinkFailed = ValueNotifier<bool>(false);

bool isGoogleSignInLink(Uri uri) =>
    uri.scheme == 'h2hfitness' &&
    uri.host == 'login-callback' &&
    uri.path == '/google';

bool hasGoogleSignInCode(Uri uri) =>
    (uri.queryParameters['code']?.isNotEmpty ?? false) &&
    !uri.queryParameters.keys.any(
      (key) => const {'error', 'error_code', 'error_description'}.contains(key),
    );

bool get supportsGoogleSignIn =>
    !kIsWeb &&
    (defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS);
