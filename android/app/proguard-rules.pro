# Baseline R8 / ProGuard rules for ReviewAI Android release builds.
# Individual plugins (Firebase, Google Mobile Ads, Play Core, etc.) contribute
# their own consumer ProGuard rules automatically via AAR metadata.

# Preserve stack trace line numbers for Firebase Crashlytics.
-keepattributes SourceFile,LineNumberTable
-renamesourcefileattribute SourceFile

# Keep Flutter embedding & plugin entry points.
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }
