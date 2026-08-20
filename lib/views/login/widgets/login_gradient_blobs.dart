import 'package:flutter/material.dart';

class LoginGradientBlobs extends StatelessWidget {
  const LoginGradientBlobs({super.key});

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).primaryColor;
    return Stack(
      children: [
        Positioned(
          top: -120,
          left: -100,
          child: _Blob(size: 600, color: primary.withValues(alpha: 0.12)),
        ),
        Positioned(
          bottom: -80,
          right: -60,
          child: _Blob(size: 500, color: Colors.indigo.withValues(alpha: 0.09)),
        ),
        Positioned.fill(
          child: Center(
            child: _Blob(size: 340, color: Colors.teal.withValues(alpha: 0.06)),
          ),
        ),
      ],
    );
  }
}

class _Blob extends StatelessWidget {
  const _Blob({required this.size, required this.color});
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [color, Colors.transparent],
          stops: const [0.0, 0.7],
        ),
      ),
    );
  }
}
