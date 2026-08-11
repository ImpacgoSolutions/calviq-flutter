# Flutter

-keep class io.flutter.app.** { *; }

-keep class io.flutter.plugin.** { *; }

-keep class io.flutter.plugins.** { *; }

-keep class io.flutter.embedding.** { *; }
 
# Keep Flutter GeneratedPluginRegistrant

-keep class io.flutter.plugins.GeneratedPluginRegistrant { *; }
 
# Prevent Flutter from removing native methods

-keepclasseswithmembernames class * {

    native <methods>;

}
 
# Keep annotations

-keepattributes *Annotation*
 
# Keep line numbers for debugging

-keepattributes SourceFile,LineNumberTable
 
# Gson (if used)

-keep class com.google.gson.** { *; }

-keepattributes Signature
 
# Retrofit / HTTP libraries

-keep class retrofit2.** { *; }

-keep interface retrofit2.** { *; }
 
# OkHttp

-dontwarn okhttp3.**

-keep class okhttp3.** { *; }
 
# Firebase (if using Firebase)

-keep class com.google.firebase.** { *; }

-dontwarn com.google.firebase.**
 
# Prevent warnings

-dontwarn javax.annotation.**

-dontwarn kotlin.**
 
# Keep model classes

-keepclassmembers class * {

    @com.google.gson.annotations.SerializedName <fields>;

}
 
# Keep Parcelable classes

-keep class * implements android.os.Parcelable {

  public static final android.os.Parcelable$Creator *;

}
 