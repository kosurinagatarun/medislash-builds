# Flutter wrapper
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }

# WebView JavaScript bridges (InAppWebView)
-keepclassmembers class * {
    @android.webkit.JavascriptInterface <methods>;
}

# Gson / Firebase reflection (safe keep for FCM payloads)
-dontwarn com.google.firebase.**
-keep class com.google.firebase.** { *; }

# Flutter references Play Core optional APIs (deferred components). This app does not ship
# dynamic feature modules; suppress missing Play Core classes so R8 can shrink without the
# deprecated play:core artifact (incompatible with targetSdk 34+).
-dontwarn com.google.android.play.core.**

# Zoom Meeting SDK
-keep class com.zipow.** { *; }
-keep class us.zipow.** { *; }
-keep class org.webrtc.** { *; }
-dontwarn us.zoom.**
-dontwarn com.zipow.**
-dontwarn us.zipow.**
-dontwarn org.webrtc.**

# Optional Zoom / OkHttp platform classes referenced but not shipped on Android
-dontwarn com.google.zxing.Result
-dontwarn java.awt.event.ActionListener
-dontwarn javax.swing.SwingUtilities
-dontwarn javax.swing.Timer
-dontwarn org.bouncycastle.jsse.BCSSLParameters
-dontwarn org.bouncycastle.jsse.BCSSLSocket
-dontwarn org.bouncycastle.jsse.provider.BouncyCastleJsseProvider
-dontwarn org.conscrypt.Conscrypt$Version
-dontwarn org.conscrypt.Conscrypt
-dontwarn org.conscrypt.ConscryptHostnameVerifier
-dontwarn org.openjsse.javax.net.ssl.SSLParameters
-dontwarn org.openjsse.javax.net.ssl.SSLSocket
-dontwarn org.openjsse.net.ssl.OpenJSSE
