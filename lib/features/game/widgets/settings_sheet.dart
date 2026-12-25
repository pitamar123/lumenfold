import 'package:flutter/material.dart';
import '../../../app/theme.dart';
import '../app_controller.dart';

/// Sleek offline Preferences & Accessibility bottom sheet.
class SettingsSheet extends StatefulWidget {
  const SettingsSheet({super.key, required this.app});

  final AppController app;

  @override
  State<SettingsSheet> createState() => _SettingsSheetState();
}

class _SettingsSheetState extends State<SettingsSheet> {
  bool _confirmingReset = false;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.app,
      builder: (context, _) {
        final prefs = widget.app.preferences;
        return SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: LumenColors.borderGlow,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'OPTICAL INSTRUMENTS',
                        style: TextStyle(
                          fontFamily: 'LumenMono',
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 2.0,
                          color: LumenColors.inkPrimary,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Close Settings',
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close_rounded, color: LumenColors.inkSecondary),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                _SettingRow(
                  icon: Icons.music_note_rounded,
                  title: 'Crystalline Audio',
                  subtitle: 'Synthesized glass-harp chimes & brass detent clicks',
                  value: prefs.soundEnabled,
                  onChanged: (v) => widget.app.updatePreferences(
                    prefs.copyWith(soundEnabled: v),
                  ),
                ),
                _SettingRow(
                  icon: Icons.vibration_rounded,
                  title: 'Brass Haptics',
                  subtitle: 'Tactile detents on rotation & crystal lock-in',
                  value: prefs.hapticsEnabled,
                  onChanged: (v) => widget.app.updatePreferences(
                    prefs.copyWith(hapticsEnabled: v),
                  ),
                ),
                _SettingRow(
                  icon: Icons.category_outlined,
                  title: 'Spectral Glyphs',
                  subtitle: 'Colorblind-safe geometric symbols on beams & crystals',
                  value: prefs.spectralGlyphs,
                  onChanged: (v) => widget.app.updatePreferences(
                    prefs.copyWith(spectralGlyphs: v),
                  ),
                ),
                _SettingRow(
                  icon: Icons.motion_photos_off_outlined,
                  title: 'Reduced Motion',
                  subtitle: 'Static luminous beams without pulse or floating dust',
                  value: prefs.reducedMotion,
                  onChanged: (v) => widget.app.updatePreferences(
                    prefs.copyWith(reducedMotion: v),
                  ),
                ),
                const SizedBox(height: 12),
                const Divider(height: 1),
                const SizedBox(height: 14),
                Row(
                  children: [
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Reset Campaign & Streaks',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                              color: LumenColors.inkPrimary,
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            '100% offline local storage — no cloud data',
                            style: TextStyle(
                              fontSize: 12,
                              color: LumenColors.inkSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 48),
                      child: OutlinedButton(
                        onPressed: () async {
                          if (!_confirmingReset) {
                            setState(() => _confirmingReset = true);
                            return;
                          }
                          await widget.app.resetProgress();
                          if (context.mounted) {
                            setState(() => _confirmingReset = false);
                          }
                        },
                        style: OutlinedButton.styleFrom(
                          foregroundColor: _confirmingReset
                              ? LumenColors.danger
                              : LumenColors.inkSecondary,
                          side: BorderSide(
                            color: _confirmingReset
                                ? LumenColors.danger
                                : LumenColors.borderSubtle,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: Text(
                          _confirmingReset ? 'CONFIRM' : 'RESET',
                          style: const TextStyle(
                            fontFamily: 'LumenMono',
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.1,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _SettingRow extends StatelessWidget {
  const _SettingRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: LumenColors.obsidian,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: LumenColors.borderSubtle),
            ),
            child: Icon(icon, size: 19, color: LumenColors.brass),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: LumenColors.inkPrimary,
                  ),
                ),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 12,
                    color: LumenColors.inkSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Switch(
            value: value,
            activeTrackColor: LumenColors.cyan.withValues(alpha: 0.42),
            activeThumbColor: LumenColors.cyan,
            inactiveTrackColor: LumenColors.obsidian,
            inactiveThumbColor: LumenColors.inkMuted,
            trackOutlineColor: WidgetStateProperty.resolveWith(
              (states) => states.contains(WidgetState.selected)
                  ? LumenColors.cyan.withValues(alpha: 0.55)
                  : LumenColors.borderGlow,
            ),
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}
