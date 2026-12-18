import 'dart:convert';
import 'services/notification_service.dart';
import 'services/character_voice_service.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'screens/creator.dart';
import 'screens/director.dart';
import 'screens/story_details.dart';
import 'screens/edit_chapter.dart';
import 'screens/settings.dart';
import 'screens/zen_reader.dart';
import 'screens/character_chat.dart';
import 'screens/group_chat_screen.dart';
import 'screens/persona_screen.dart';
import 'screens/visual_novel_reader.dart';
import 'screens/community_feed_screen.dart';
import 'screens/main_navigation_screen.dart';
import 'screens/character_image_studio_screen.dart';
import 'screens/splash_screen.dart';
import 'screens/privacy_policy_screen.dart';
import 'screens/paywall_screen.dart';
import 'services/in_app_purchase_service.dart';


import 'package:provider/provider.dart';
import 'screens/auth.dart';
import 'theme_provider.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_quill/flutter_quill.dart' as quill;
import 'api.dart';
import 'services/real_world_sync_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await ApiService.initApiConfig();
  RealWorldSyncService.instance.init();
  try {
    await NotificationService().init();
    await CharacterVoiceService().init();
    await InAppPurchaseService.instance.initialize();
  } catch (e) {
    debugPrint('Init notification/voice error: ');
  }

  final router = GoRouter(
    initialLocation: '/splash',
    routes: <RouteBase>[
      GoRoute(
        path: '/splash',
        builder: (BuildContext context, GoRouterState state) {
          final extra = state.extra as Map<String, dynamic>?;
          return SplashScreen(
            overrideTheme: extra?['overrideTheme'] as String?,
            isPreview: extra?['isPreview'] as bool? ?? false,
          );
        },
      ),
      GoRoute(
        path: '/auth',
        builder: (BuildContext context, GoRouterState state) {
          return const AuthScreen();
        },
      ),
      GoRoute(
        path: '/',
        builder: (BuildContext context, GoRouterState state) {
          return const MainNavigationScreen();
        },
      ),
    GoRoute(
      path: '/create',
      builder: (BuildContext context, GoRouterState state) {
        return const CreatorScreen();
      },
    ),
    GoRoute(
      path: '/story/:id',
      builder: (BuildContext context, GoRouterState state) {
        final storyId = state.pathParameters['id']!;
        return StoryDetailsScreen(storyId: storyId);
      },
    ),
    GoRoute(
      path: '/story/:id/director',
      builder: (BuildContext context, GoRouterState state) {
        final storyId = state.pathParameters['id']!;
        final extra = state.extra as Map<String, dynamic>?;
        final chapterCount = extra?['chapterCount'] as int? ?? 0;
        final initialPrompt = extra?['initialPrompt'] as String?;
        final selectedChoice = extra?['selectedChoice'] as String?;
        return DirectorScreen(
          storyId: storyId,
          currentChapterCount: chapterCount,
          initialPrompt: initialPrompt,
          selectedChoice: selectedChoice,
        );
      },
    ),
    GoRoute(
      path: '/story/:id/edit_chapter',
      builder: (BuildContext context, GoRouterState state) {
        final storyId = state.pathParameters['id']!;
        final extra = state.extra as Map<String, dynamic>;
        return EditChapterScreen(
          storyId: storyId,
          chapterNumber: extra['chapterNumber'] as int,
          chapterData: extra['chapterData'] as Map<String, dynamic>,
        );
      },
    ),
    GoRoute(
      path: '/settings',
      builder: (BuildContext context, GoRouterState state) {
        return const SettingsScreen();
      },
    ),
    GoRoute(
      path: '/privacy',
      builder: (BuildContext context, GoRouterState state) {
        return const PrivacyPolicyScreen();
      },
    ),
    GoRoute(
      path: '/persona',
      builder: (BuildContext context, GoRouterState state) {
        return PersonaScreen();
      },
    ),
    GoRoute(
      path: '/zen_reader',
      builder: (BuildContext context, GoRouterState state) {
        final extra = (state.extra as Map<String, dynamic>?) ?? {};
        return ZenReaderScreen(
          title: extra['title']?.toString() ?? 'Chapter',
          content: extra['content']?.toString() ?? '',
          backgroundImage: extra['backgroundImage']?.toString(),
          storyId: extra['storyId']?.toString(),
          chapterId: extra['chapterId']?.toString(),
          choicesJson: extra['choicesJson']?.toString(),
          chapterCount: extra['chapterCount'] as int?,
          allChapters: (extra['allChapters'] as List<dynamic>?)?.cast<Map<String, dynamic>>(),
          currentIndex: extra['currentIndex'] as int?,
        );
      },
    ),
    GoRoute(
      path: '/character_chat',
      builder: (BuildContext context, GoRouterState state) {
        final extra = state.extra as Map<String, dynamic>;
        return CharacterChatScreen(
          characterId: extra['characterId'] as String,
          characterName: extra['characterName'] as String,
          avatarBase64: (extra['avatarBase64'] ?? extra['avatar_base64'] ?? extra['avatar']) as String?,
          backgroundImage: (extra['backgroundImage'] ?? extra['background_base64']) as String?,
        );
      },
    ),
    GoRoute(
      path: '/group_chat',
      builder: (BuildContext context, GoRouterState state) {
        final extra = state.extra as Map<String, dynamic>;
        return GroupChatScreen(
          storyId: extra['storyId'] as String,
          sessionId: extra['sessionId'] as String,
        );
      },
    ),
    GoRoute(
      path: '/visual_novel',
      builder: (BuildContext context, GoRouterState state) {
        final extra = state.extra as Map<String, dynamic>;
        return VisualNovelReaderScreen(
          title: extra['title'] as String,
          content: extra['content'] as String,
          backgroundImage: extra['backgroundImage'] as String?,
        );
      },
    ),
    GoRoute(
      path: '/community',
      builder: (BuildContext context, GoRouterState state) {
        return const CommunityFeedScreen();
      },
    ),
    GoRoute(
      path: '/paywall',
      builder: (BuildContext context, GoRouterState state) {
        final extra = state.extra as Map<String, dynamic>?;
        return PaywallScreen(
          initialTab: extra?['initialTab'] as String? ?? 'vip',
          featureSource: extra?['featureSource'] as String?,
          onSuccess: extra?['onSuccess'] as VoidCallback?,
        );
      },
    ),
    GoRoute(
      path: '/character_image_studio',
      builder: (BuildContext context, GoRouterState state) {
        final extra = (state.extra as Map<String, dynamic>?) ?? {};
        return CharacterImageStudioScreen(
          storyId: extra['storyId'] as String? ?? '',
          existingCharacter: extra['existingCharacter'] as Map<String, dynamic>?,
        );
      },
    ),
  ],
  );

  NotificationService.onNotificationTapped = (payload) {
    if (payload != null && payload.isNotEmpty) {
      try {
        final data = jsonDecode(payload) as Map<String, dynamic>;
        final charId = data['character_id']?.toString();
        final charName = data['character_name']?.toString() ?? 'Character';
        final avatar = data['avatar_base64']?.toString();
        if (charId != null && charId.isNotEmpty) {
          router.push('/character_chat', extra: {
            'characterId': charId,
            'characterName': charName,
            'avatarBase64': avatar,
            'backgroundImage': avatar,
          });
        }
      } catch (e) {
        debugPrint('Error navigating from notification tap: ');
      }
    }
  };
  
  runApp(
    ChangeNotifierProvider(
      create: (_) => ThemeProvider(),
      child: AiStoryGeneratorApp(router: router),
    ),
  );
}

class AiStoryGeneratorApp extends StatelessWidget {
  final GoRouter router;
  
  const AiStoryGeneratorApp({super.key, required this.router});

  @override
  Widget build(BuildContext context) {
    return Consumer<ThemeProvider>(
      builder: (context, themeProvider, child) {
        return MaterialApp.router(
          title: 'Uncensored AI Story Generator',
          theme: themeProvider.getThemeData(),
          routerConfig: router,
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
            quill.FlutterQuillLocalizations.delegate,
          ],
          supportedLocales: const [
            Locale('en', 'US'),
          ],
        );
      },
    );
  }
}
