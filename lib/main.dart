import 'package:anjus_duties/screens/home_page.dart';
import 'package:anjus_duties/service/widget_service.dart';
import 'package:anjus_duties/util/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  registerWidgetRefresh();
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'DutyLog',
      theme: dutyLogTheme(Brightness.light),
      darkTheme: dutyLogTheme(Brightness.dark),
      home: const HomePage(),
    );
  }
}
