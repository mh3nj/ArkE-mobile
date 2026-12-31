// lib/screens/about_modal.dart
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../providers/theme_provider.dart';
import '../theme/app_text_styles.dart';

class _CreditGroup {
  final String labelKey;
  final List<(String name, String url)> links;
  const _CreditGroup(this.labelKey, this.links);
}

const _kCreditGroups = [
  _CreditGroup('app.about.developer', [
    ('Mohsen Jafari', 'https://mh3n.com'),
    ('mh3n.com', 'https://mh3n.com'),
  ]),
  _CreditGroup('app.about.sponsoredBy', [('dahgan.com', 'https://dahgan.com')]),
  _CreditGroup('app.about.logoDesign', [('parsegan.com', 'https://parsegan.com')]),
  _CreditGroup('app.about.repository', [('github.com/mh3nj/arke-mobile', 'https://github.com/mh3nj/arke-mobile')]),
];

const _kLinkPills = [
  ('mh3n.com', 'https://mh3n.com'),
  ('dahgan.com', 'https://dahgan.com'),
  ('parsegan.com', 'https://parsegan.com'),
  ('report@mh3n.com', 'mailto:report@mh3n.com'),
  ('github.com/mh3nj/arke-mobile', 'https://github.com/mh3nj/arke-mobile'),
];

const _kAppVersion = '3.0.0';

class AboutModal extends ConsumerWidget {
  final VoidCallback onClose;
  const AboutModal({super.key, required this.onClose});

  void _open(String url) {
    launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(activeThemeProvider);

    return Stack(
      children: [
        GestureDetector(
          onTap: onClose,
          child: Container(color: theme.scrim),
        ),
        Align(
          alignment: Alignment.bottomCenter,
          child: SafeArea(
            child: Container(
              constraints: const BoxConstraints(maxWidth: 460, maxHeight: 720),
              margin: const EdgeInsets.only(top: 24),
              decoration: BoxDecoration(
                color: theme.bg,
                border: Border.all(color: theme.line),
                borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              ),
              clipBehavior: Clip.antiAlias,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      color: theme.bg2,
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('app.about.title'.tr(), style: AppTextStyles.mono(fontSize: 12, color: theme.fgMuted, letterSpacing: 2)),
                          Material(
                            color: theme.bg,
                            shape: const CircleBorder(),
                            child: InkWell(
                              onTap: onClose,
                              customBorder: const CircleBorder(),
                              child: SizedBox(
                                width: 28,
                                height: 28,
                                child: Center(child: Text('✕', style: AppTextStyles.mono(fontSize: 13, color: theme.fgMuted))),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(height: 1, color: theme.line),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
                      child: Column(
                        children: [
                          Container(
                            width: 64,
                            height: 64,
                            margin: const EdgeInsets.only(bottom: 10),
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: theme.bg2,
                              border: Border.all(color: theme.line),
                              borderRadius: BorderRadius.circular(18),
                            ),
                            child: Image.asset('assets/images/logo_mark.png', fit: BoxFit.contain),
                          ),
                          Text('ARK-E', style: AppTextStyles.mono(fontSize: 15, color: theme.fg, letterSpacing: 2.5, weight: FontWeight.bold)),
                          const SizedBox(height: 4),
                          Text('v$_kAppVersion', style: AppTextStyles.mono(fontSize: 10, color: theme.accent, letterSpacing: 1)),
                          const SizedBox(height: 4),
                          Text('app.tagline'.tr(), style: AppTextStyles.mono(fontSize: 10, color: theme.fgMuted)),
                          const SizedBox(height: 14),
                          Container(height: 1, color: theme.line),
                          const SizedBox(height: 14),
                          Text(
                            'app.about.attribution'.tr(),
                            textAlign: TextAlign.center,
                            style: AppTextStyles.mono(fontSize: 11, color: theme.fgMuted, height: 1.55),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'app.about.report'.tr(),
                            textAlign: TextAlign.center,
                            style: AppTextStyles.mono(fontSize: 11, color: theme.fgMuted, height: 1.55),
                          ),
                          const SizedBox(height: 14),
                          Wrap(
                            alignment: WrapAlignment.center,
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (final pill in _kLinkPills)
                                GestureDetector(
                                  onTap: () => _open(pill.$2),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                                    decoration: BoxDecoration(
                                      border: Border.all(color: theme.line),
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: Text(pill.$1, style: AppTextStyles.mono(fontSize: 10, color: theme.fg)),
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    Container(height: 1, color: theme.line),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
                      child: Column(
                        children: [
                          for (final group in _kCreditGroups) ...[
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  group.labelKey.tr().toUpperCase(),
                                  style: AppTextStyles.mono(fontSize: 10, color: theme.fgMuted, letterSpacing: 1.2),
                                ),
                                Flexible(
                                  child: Wrap(
                                    alignment: WrapAlignment.end,
                                    spacing: 8,
                                    children: [
                                      for (var i = 0; i < group.links.length; i++) ...[
                                        if (i > 0) Text('·', style: AppTextStyles.mono(fontSize: 12, color: theme.fgMuted)),
                                        GestureDetector(
                                          onTap: () => _open(group.links[i].$2),
                                          child: Text(group.links[i].$1, style: AppTextStyles.mono(fontSize: 12, color: theme.fg)),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            if (group != _kCreditGroups.last) const SizedBox(height: 14),
                          ],
                          const SizedBox(height: 18),
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton(
                              onPressed: onClose,
                              style: OutlinedButton.styleFrom(
                                side: BorderSide(color: theme.line),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                                padding: const EdgeInsets.symmetric(vertical: 12),
                              ),
                              child: Text('app.about.close'.tr(), style: AppTextStyles.mono(fontSize: 11, color: theme.fg)),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
