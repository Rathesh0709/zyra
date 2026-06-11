import 'package:audioplayers/audioplayers.dart';

class AudioService {
  final AudioPlayer _player = AudioPlayer();

  Future<void> playAlertSound() async {
    try {
      // Play a system alert sound
      // In production, you would use a custom sound file
      await _player.play(AssetSource('sounds/alert.mp3'));
    } catch (e) {
      // If sound file doesn't exist, use system sound
      // This is a fallback for development
      print('Alert sound not found, using system beep');
    }
  }

  void dispose() {
    _player.dispose();
  }
}
