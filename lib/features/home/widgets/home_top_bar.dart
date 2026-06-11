import 'package:flutter/material.dart';
import 'search_bar.dart';

class HomeTopBar extends StatelessWidget {
  final VoidCallback onMenuPressed;

  final VoidCallback? onRecenterPressed;

  const HomeTopBar({
    super.key,
    required this.onMenuPressed,
    this.onRecenterPressed,
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              decoration: BoxDecoration(
                color: Colors.black.withOpacity(0.55),
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white.withOpacity(0.12)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.45),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: IconButton(
                icon: const Icon(
                  Icons.menu,
                  color: Colors.white,
                ),
                onPressed: onMenuPressed,
              ),
            ),
            const SizedBox(width: 12),
            const Expanded(child: SearchBarWidget()),
            const SizedBox(width: 12),
            Container(
              decoration: BoxDecoration(
                color: Colors.black.withOpacity(0.55),
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white.withOpacity(0.12)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.45),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: IconButton(
                icon: const Icon(
                  Icons.my_location,
                  color: Colors.white,
                ),
                onPressed: onRecenterPressed,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

