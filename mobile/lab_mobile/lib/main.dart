import 'package:flutter/material.dart';

import 'app/app.dart';
import 'features/branding/school_branding.dart';

void main() => runApp(const MainApp(loadSettings: fetchSchoolSettings));
