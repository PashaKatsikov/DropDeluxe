# ──────────────────────────────────────────────────────────────
#  ProGuard / R8 rules — Drop Deluxe
# ──────────────────────────────────────────────────────────────

# Flutter keeps its own rules in the merged consumer files;
# this file layers app-specific exceptions on top.

# Keep Flutter embedding entry points (required for hot-restart
# and plugin resolution to work in release builds).
-keep class io.flutter.** { *; }
-keep class io.flutter.embedding.** { *; }

# Firebase — the SDK relies on reflection for its initialisation.
-keep class com.google.firebase.** { *; }
-keep class com.google.android.gms.** { *; }

# AppsFlyer — the SDK also uses reflection; without this rule
# the attribution callbacks silently fail on release.
-keep class com.appsflyer.** { *; }
-dontwarn com.appsflyer.**

# flutter_secure_storage uses reflection on its platform channel.
-keep class com.it_nomads.fluttersecurestorage.** { *; }

# OkHttp / Okio (transitive from Firebase/AppsFlyer).
-dontwarn okhttp3.**
-dontwarn okio.**
-dontwarn javax.annotation.**

# Keep the Kotlin metadata annotation so kotlin-reflect still works
# inside the plugins that need it.
-keepattributes *Annotation*, Signature, InnerClasses, EnclosingMethod

# suppress warnings about missing JDK types that are irrelevant
# for Android (they are excluded by desugar anyway).
-dontwarn java.lang.instrument.**
-dontwarn sun.misc.Signal

# Play Core split-install classes: Flutter references them for
# deferred component support but we don't ship deferred modules,
# so the classes are absent at compile time. Safe to suppress.
-dontwarn com.google.android.play.core.splitcompat.SplitCompatApplication
-dontwarn com.google.android.play.core.splitinstall.SplitInstallException
-dontwarn com.google.android.play.core.splitinstall.SplitInstallManager
-dontwarn com.google.android.play.core.splitinstall.SplitInstallManagerFactory
-dontwarn com.google.android.play.core.splitinstall.SplitInstallRequest$Builder
-dontwarn com.google.android.play.core.splitinstall.SplitInstallRequest
-dontwarn com.google.android.play.core.splitinstall.SplitInstallSessionState
-dontwarn com.google.android.play.core.splitinstall.SplitInstallStateUpdatedListener
-dontwarn com.google.android.play.core.tasks.OnFailureListener
-dontwarn com.google.android.play.core.tasks.OnSuccessListener
-dontwarn com.google.android.play.core.tasks.Task
