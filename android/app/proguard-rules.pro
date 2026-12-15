# Optional ML Kit text recognition scripts not bundled (we use Latin script)
-dontwarn com.google.mlkit.vision.text.chinese.**
-dontwarn com.google.mlkit.vision.text.devanagari.**
-dontwarn com.google.mlkit.vision.text.japanese.**
-dontwarn com.google.mlkit.vision.text.korean.**

# Keep ML Kit & MediaKit native bridge classes
-keep class com.google.mlkit.** { *; }
-keep class com.alexmercerind.** { *; }
