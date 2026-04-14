import 'package:flutter/material.dart';
import 'dart:async';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  runApp(const SafetyApp());
}

class SafetyApp extends StatelessWidget {
  const SafetyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      debugShowCheckedModeBanner: false,
      home: HomeScreen(),
    );
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  Timer? _timer;
  String? deviceToken;

  @override
  void initState() {
    super.initState();
    setupFirebase();

    // 🔔 FOREGROUND NOTIFICATION
    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      debugPrint("🔔 FOREGROUND: ${message.notification?.title}");

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message.notification?.title ?? "🚨 Alert"),
          backgroundColor: Colors.red,
        ),
      );
    });
  }

  // 🔥 TOKEN SETUP (WAIT UNTIL AVAILABLE)
  void setupFirebase() async {
    FirebaseMessaging messaging = FirebaseMessaging.instance;

    await messaging.requestPermission();

    String? token;

    // ⏳ WAIT UNTIL TOKEN MIL JAYE
    while (token == null) {
      token = await messaging.getToken();
      await Future.delayed(const Duration(seconds: 1));
    }

    deviceToken = token;

    debugPrint("🔥 FINAL TOKEN: $deviceToken");
  }

  // 📍 LOCATION FUNCTION
  Future<Position> getLocation() async {
    bool serviceEnabled;
    LocationPermission permission;

    serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      throw Exception("Location off hai");
    }

    permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }

    return await Geolocator.getCurrentPosition();
  }

  // 🚨 ALERT FUNCTION (FINAL)
  void sendAlert() async {
    try {
      if (deviceToken == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("⏳ App initializing... wait"),
          ),
        );
        return;
      }

      Position pos = await getLocation();

      debugPrint("📍 ${pos.latitude}, ${pos.longitude}");
      debugPrint("📱 TOKEN SEND: $deviceToken");

      var url = Uri.parse("http://172.29.42.41:8000/alert/");

      var response = await http.post(
        url,
        headers: {"Content-Type": "application/json"},
        body: jsonEncode({
          "lat": pos.latitude,
          "lng": pos.longitude,
          "token": deviceToken,
        }),
      );

      debugPrint("STATUS: ${response.statusCode}");
      debugPrint("BODY: ${response.body}");

      if (!mounted) return;

      if (response.statusCode == 200) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("🚨 Alert Sent"),
            backgroundColor: Colors.green,
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("❌ Server Error"),
            backgroundColor: Colors.red,
          ),
        );
      }

    } catch (e) {
      debugPrint("ERROR: $e");

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("❌ Network Error"),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  // ⏱️ HOLD LOGIC
  void startHold() {
    _timer = Timer(const Duration(seconds: 3), () {
      sendAlert();
    });
  }

  void endHold() {
    _timer?.cancel();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: const Text("Safety App"),
        backgroundColor: Colors.red,
      ),
      body: Center(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onLongPressStart: (_) => startHold(),
          onLongPressEnd: (_) => endHold(),
          child: Container(
            width: 200,
            height: 200,
            decoration: const BoxDecoration(
              color: Colors.red,
              shape: BoxShape.circle,
            ),
            child: const Center(
              child: Text(
                "HOLD 3s",
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}