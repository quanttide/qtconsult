import 'package:flutter/material.dart';

import 'app.dart';
import 'environment_config.dart';
import 'services/auth_service.dart';

void main() {
  runApp(
    StudioApp(
      auth: AuthService(baseUrl: EnvironmentConfig.authBaseUrl),
      providerUrl: EnvironmentConfig.providerUrl,
      solutionsUrl: EnvironmentConfig.solutionsUrl,
    ),
  );
}
