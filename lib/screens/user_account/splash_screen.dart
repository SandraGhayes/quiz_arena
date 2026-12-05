import 'package:flutter/material.dart';

class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F2FC),
      body: SafeArea(
        child: Center(
          child: Column(
            children: [
              const Spacer(flex: 3),
              Image.asset('assets/images/quiz_arena_logo.png', width: 28),
              const SizedBox(height: 12),
              const Text(
                'Quiz Arena',
                style: TextStyle(
                  color: Color(0xFF452194),
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Think. Play. Win.',
                style: TextStyle(color: Color(0xFF6538C2), fontSize: 12),
              ),
              const Spacer(flex: 3),
              const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  color: Color(0xFF6538C2),
                  backgroundColor: Color(0xFFE0D4FF),
                  strokeWidth: 2.5,
                  strokeCap: StrokeCap.round,
                  semanticsLabel: 'Starting Quiz Arena',
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                'Loading...',
                style: TextStyle(color: Color(0xFF59506B), fontSize: 13),
              ),
              const Spacer(),
            ],
          ),
        ),
      ),
    );
  }
}
