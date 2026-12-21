# Baseline R8 / ProGuard rules for ReviewAI Android release builds.
# Flutter embedding and plugins (Firebase, Google Mobile Ads, Play Core, etc.)
# contribute their own consumer ProGuard rules automatically via AAR metadata.

# Preserve stack trace line numbers for Firebase Crashlytics.
-keepattributes SourceFile,LineNumberTable
-renamesourcefileattribute SourceFile
