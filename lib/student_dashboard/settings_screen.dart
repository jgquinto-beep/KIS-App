import 'package:flutter/material.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _notificationsEnabled = true;
  String _themePreference = 'Light';
  double _fontSize = 16.0;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context).copyWith(
      colorScheme: Theme.of(context).colorScheme.copyWith(
        primary: const Color(0xFF4CAF50), // Primary green color
        secondary: const Color(0xFF81C784), // Secondary lighter green
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Color(0xFF388E3C), // Darker green for AppBar
        titleTextStyle: TextStyle(
          fontWeight: FontWeight.bold,
          color: Colors.white,
          fontSize: 20.0,
        ),
        iconTheme: IconThemeData(color: Colors.white),
      ),
      scaffoldBackgroundColor: Colors.grey[100],
      cardTheme: CardThemeData(
        elevation: 2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
      listTileTheme: const ListTileThemeData(
        iconColor: Colors.grey,
        textColor: Colors.black87,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith<Color?>((
          Set<WidgetState> states,
        ) {
          if (states.contains(WidgetState.selected)) {
            return const Color(0xFF4CAF50); // Active thumb color
          }
          return Colors.grey; // Inactive thumb color
        }),
        trackColor: WidgetStateProperty.resolveWith<Color?>((
          Set<WidgetState> states,
        ) {
          if (states.contains(WidgetState.selected)) {
            return const Color(0xFF81C784); // Active track color
          }
          return Colors.grey[400]; // Inactive track color
        }),
      ),
      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.all(const Color(0xFF4CAF50)),
      ),
      sliderTheme: SliderTheme.of(context).copyWith(
        activeTrackColor: const Color(0xFF4CAF50),
        inactiveTrackColor: Colors.grey[300],
        thumbColor: const Color(0xFF4CAF50),
        overlayColor: const Color(0x294CAF50), // Ripple effect color
        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 10.0),
        overlayShape: const RoundSliderOverlayShape(overlayRadius: 20.0),
      ),
      textTheme: TextTheme(
        titleLarge: const TextStyle(
          fontSize: 24.0,
          fontWeight: FontWeight.bold,
          color: Colors.black87,
        ),
        titleMedium: TextStyle(
          fontSize: 18.0,
          fontWeight: FontWeight.bold,
          color: Theme.of(context).colorScheme.primary,
        ),
        bodyMedium: const TextStyle(fontSize: 16.0),
        bodySmall: TextStyle(fontSize: 12.0, color: Colors.grey[600]),
      ),
    );

    return Theme(
      data: theme,
      child: Scaffold(
        appBar: AppBar(
          title: const Text(
            'Settings',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          elevation: 0,
        ),
        body: ListView(
          padding: const EdgeInsets.all(16.0),
          children: <Widget>[
            _buildSettingsGroup(
              title: 'Account',
              children: <Widget>[
                _buildSettingsItem(
                  title: 'Profile',
                  leadingIcon: Icons.person_outline,
                  onTap: () {
                    // TODO: Navigate to profile screen
                    print('Navigate to Profile');
                  },
                ),
                _buildSettingsItem(
                  title: 'Change Password',
                  leadingIcon: Icons.lock_outline,
                  onTap: () {
                    // TODO: Implement change password functionality
                    print('Change Password');
                  },
                ),
              ],
            ),
            const SizedBox(height: 20),
            _buildSettingsGroup(
              title: 'Preferences',
              children: <Widget>[
                _buildSwitchSetting(
                  title: 'Notifications',
                  leadingIcon: Icons.notifications_outlined,
                  value: _notificationsEnabled,
                  onChanged: (bool newValue) {
                    setState(() {
                      _notificationsEnabled = newValue;
                      // TODO: Implement notification settings save
                      print('Notifications: $_notificationsEnabled');
                    });
                  },
                ),
                _buildRadioSetting(
                  title: 'Theme',
                  leadingIcon: Icons.brightness_4_outlined,
                  selectedValue: _themePreference,
                  values: const ['Light', 'Dark', 'System'],
                  onChanged: (String? newValue) {
                    setState(() {
                      _themePreference = newValue!;
                      // TODO: Implement theme change
                      print('Theme: $_themePreference');
                    });
                  },
                ),
                _buildSliderSetting(
                  title: 'Font Size',
                  leadingIcon: Icons.format_size_outlined,
                  value: _fontSize,
                  min: 12.0,
                  max: 20.0,
                  divisions: 8,
                  label: _fontSize.round().toString(),
                  onChanged: (double newValue) {
                    setState(() {
                      _fontSize = newValue;
                      // TODO: Implement font size change
                      print('Font Size: $_fontSize');
                    });
                  },
                ),
              ],
            ),
            const SizedBox(height: 20),
            _buildSettingsGroup(
              title: 'About',
              children: <Widget>[
                _buildSettingsItem(
                  title: 'App Version',
                  leadingIcon: Icons.info_outline,
                  trailing: const Text('1.0.0'),
                  onTap: () {
                    // TODO: Show app info
                    print('App Version Info');
                  },
                ),
                _buildSettingsItem(
                  title: 'Privacy Policy',
                  leadingIcon: Icons.security_outlined,
                  onTap: () {
                    // TODO: Navigate to privacy policy
                    print('Privacy Policy');
                  },
                ),
                _buildSettingsItem(
                  title: 'Terms of Service',
                  leadingIcon: Icons.description_outlined,
                  onTap: () {
                    // TODO: Navigate to terms of service
                    print('Terms of Service');
                  },
                ),
              ],
            ),
            const SizedBox(height: 30),
            Center(
              child: Text(
                'Developed by Your Name/Organization',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSettingsGroup({
    required String title,
    required List<Widget> children,
  }) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            const Divider(height: 20, thickness: 1, color: Colors.grey),
            ...children,
          ],
        ),
      ),
    );
  }

  Widget _buildSettingsItem({
    required String title,
    required IconData leadingIcon,
    Widget? trailing,
    VoidCallback? onTap,
  }) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12.0),
        child: Row(
          children: <Widget>[
            Icon(leadingIcon, color: Theme.of(context).listTileTheme.iconColor),
            const SizedBox(width: 16),
            Expanded(
              child: Text(title, style: Theme.of(context).textTheme.bodyMedium),
            ),
            if (trailing != null) trailing,
            const Icon(Icons.arrow_forward_ios, color: Colors.grey, size: 16),
          ],
        ),
      ),
    );
  }

  Widget _buildSwitchSetting({
    required String title,
    required IconData leadingIcon,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12.0),
      child: Row(
        children: <Widget>[
          Icon(leadingIcon, color: Theme.of(context).listTileTheme.iconColor),
          const SizedBox(width: 16),
          Expanded(
            child: Text(title, style: Theme.of(context).textTheme.bodyMedium),
          ),
          Switch(value: value, onChanged: onChanged),
        ],
      ),
    );
  }

  Widget _buildRadioSetting({
    required String title,
    required IconData leadingIcon,
    required String selectedValue,
    required List<String> values,
    required ValueChanged<String?> onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 12.0),
          child: Row(
            children: <Widget>[
              Icon(
                leadingIcon,
                color: Theme.of(context).listTileTheme.iconColor,
              ),
              const SizedBox(width: 16),
              Text(title, style: Theme.of(context).textTheme.bodyMedium),
            ],
          ),
        ),
        Row(
          children:
              values.map((value) {
                return Expanded(
                  child: RadioListTile<String>(
                    title: Text(
                      value,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    value: value,
                    groupValue: selectedValue,
                    onChanged: onChanged,
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                  ),
                );
              }).toList(),
        ),
      ],
    );
  }

  Widget _buildSliderSetting({
    required String title,
    required IconData leadingIcon,
    required double value,
    required double min,
    required double max,
    int? divisions,
    String? label,
    required ValueChanged<double> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12.0),
      child: Row(
        children: <Widget>[
          Icon(leadingIcon, color: Theme.of(context).listTileTheme.iconColor),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(title, style: Theme.of(context).textTheme.bodyMedium),
                Slider(
                  value: value,
                  min: min,
                  max: max,
                  divisions: divisions,
                  label: label,
                  onChanged: onChanged,
                ),
              ],
            ),
          ),
          Text(
            label ?? value.round().toString(),
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }
}
