enum AppDestination {
  platformAdmin,
  owner,
  personalTrainer,
  dietitian,
  reception,
  member,
}

const supportedAppRoles = <String>{
  'owner',
  'pt',
  'dietitian',
  'reception',
  'member',
};

bool isSupportedAppRole(String? role) => supportedAppRoles.contains(role);

bool isStaffAppRole(String? role) =>
    role == 'owner' || role == 'pt' || role == 'dietitian' || role == 'reception';

AppDestination? resolveAppDestination({
  required String? role,
  bool isPlatformAdmin = false,
}) {
  if (isPlatformAdmin) return AppDestination.platformAdmin;
  return switch (role) {
    'owner' => AppDestination.owner,
    'pt' => AppDestination.personalTrainer,
    'dietitian' => AppDestination.dietitian,
    'reception' => AppDestination.reception,
    'member' => AppDestination.member,
    _ => null,
  };
}
